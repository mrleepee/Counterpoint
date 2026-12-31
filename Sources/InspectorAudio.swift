import AVFoundation

// NSData keeps both stable sample addresses alive for the lifetime of the source node.
final class InspectorAudio: @unchecked Sendable {
    let core:NSData
    let music:NSData?
    let ptr:UnsafeMutableRawPointer
    let frames:Int32
    let peaks:[[Float]]
    var duration:Double {Double(frames)/44100}
    init(_ url:URL,_ extra:URL?,seconds:Double)throws {
        let a=try NSData(contentsOf:url,options:.alwaysMapped)
        let b=extra.flatMap{try? NSData(contentsOf:$0,options:.alwaysMapped)}
        guard a.length>0,a.length%12==0,abs(Double(a.length)/529200-seconds)<0.1 else{throw CocoaError(.fileReadCorruptFile)}
        core=a;music=b?.length==a.length ? b:nil
        frames=Int32(a.length/12)
        let handle=inspectorNew(a.bytes.assumingMemoryBound(to:Int16.self),music?.bytes.assumingMemoryBound(to:Int16.self),frames)!
        ptr=handle
        let bins=Int(seconds*80),rows=music==nil ? 3:6
        var data=[Float](repeating:0,count:bins*rows)
        inspectorPeaks(handle,&data,Int32(bins))
        peaks=(0..<rows).map{Array(data[$0*bins..<($0+1)*bins])}
    }
    deinit {inspectorFree(ptr)}
    static func cached(_ t:Track)throws->InspectorAudio? {
        guard let url=StemCache.file(t,"stems") else{return nil}
        return try InspectorAudio(url,StemCache.file(t,"music"),seconds:t.duration)
    }
    func engine()throws->AVAudioEngine {
        let engine=AVAudioEngine()
        let fmt=AVAudioFormat(standardFormatWithSampleRate:44100,channels:2)!
        let node=AVAudioSourceNode(format:fmt){[self] _,_,n,raw in
            let list=UnsafeMutableAudioBufferListPointer(raw)
            guard list.count==2,let l=list[0].mData,let r=list[1].mData else{return -1}
            inspectorRender(ptr,l.assumingMemoryBound(to:Float.self),r.assumingMemoryBound(to:Float.self),Int32(n))
            return noErr
        }
        engine.attach(node);engine.connect(node,to:engine.mainMixerNode,format:fmt)
        try engine.start()
        return engine
    }
}

@MainActor final class InspectorSession:ObservableObject {
    @Published var audio:InspectorAudio?
    @Published var position=0.0
    @Published var running=false
    @Published var loading=false
    @Published var error=""
    @Published var solo=0
    @Published var mute=0
    @Published var loop:ClosedRange<Double>?
    @Published var frozenLeft:Double?
    @Published var zoom=1
    var engine:AVAudioEngine?
    var request=UUID()
    var mask:Int {(solo==0 ? 63:solo) & ~mute}
    func update(position time:Double?=nil,play:Int32 = -1){
        guard let audio else{return}
        if let time {position=time}
        if play>=0 {running=play==1}
        inspectorSet(audio.ptr,Int32(mask),Int32((loop?.lowerBound ?? 0)*44100),
                     loop.map{Int32($0.upperBound*44100)} ?? audio.frames,
                     time.map{Int32($0*44100)} ?? -1,play,loop==nil ? 0:1)
    }
    func tick(){
        guard running,let audio else{return}
        var play:Int32=0
        position=Double(inspectorPosition(audio.ptr,&play))/44100
        running=play != 0
    }
    func toggle(){
        guard let audio else{return}
        if running {update(play:0);return}
        do {
            if engine?.isRunning != true {engine=try audio.engine()}
            let end=loop?.upperBound ?? audio.duration
            update(position:position>=end-0.0001 ? loop?.lowerBound ?? 0:position,play:1)
        }catch{self.error=error.localizedDescription}
    }
    func close(){
        request=UUID();engine?.stop();engine=nil;running=false;audio=nil
    }
    func load(_ track:Track,at time:Double,dj:Studio,expand:Bool=false){
        close()
        let token=request
        position=time;solo=0;mute=0;loop=nil;zoom=1;error="";loading=true
        if expand {dj.scanning=track.title}
        DispatchQueue.global(qos:.utility).async {
            do {
                let profile=expand ? try StemScan.analyse(track,six:true):nil
                let decoded=try InspectorAudio.cached(track)
                DispatchQueue.main.async {
                    if expand {
                        dj.scanning=""
                        if let profile,let index=dj.crate.tracks.firstIndex(where:{$0.id==track.id && $0.modified==track.modified}){
                            dj.crate.tracks[index].stems=profile
                            if dj.current?.id==track.id {dj.current=dj.crate.tracks[index]}
                            dj.pool.reset();dj.rank(allowAuto:false)
                            if let next=dj.choices.first(where:{$0.id==dj.next?.id}) {dj.next=next}
                            dj.persist();dj.suggestAfterStems()
                        }
                    }
                    guard self.request==token else{return}
                    self.loading=false;self.audio=decoded;self.update(position:time)
                    if expand && decoded?.music==nil {self.error="Six stems unavailable. Check available storage."}
                }
            }catch{
                DispatchQueue.main.async {
                    if expand {dj.scanning="";dj.suggestWhenReady=nil}
                    guard self.request==token else{return}
                    self.loading=false;self.error=error.localizedDescription
                }
            }
        }
    }
}
