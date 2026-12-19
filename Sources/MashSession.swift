import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

struct MashSource:Identifiable {
    let id:URL,title:String,artist:String,bpm:Double
    let track:Track?,info:SolcoTrack?
    func load()throws->Track {
        if let track,track.modified == (try? id.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) {return track}
        var t=try Track(id,Audio(id))
        t.solco=info
        return t
    }
}
private final class MashJob: @unchecked Sendable {
    private let lock=NSLock()
    private var stopped=false
    func cancel(){lock.withLock{stopped=true}}
    func cancelled()->Bool {lock.withLock{stopped}}
}
@MainActor final class MashSession:ObservableObject {
    @Published var selected=[URL]()
    @Published var source="All tracks"
    @Published var search=""
    @Published var message=""
    @Published var error=""
    @Published var song:MashSong?
    @Published var take=0
    @Published var muted:Int32=0
    @Published var solo:Int32=0
    @Published var position=0.0
    @Published var playing=false
    @Published var format:MixFormat = .aac
    @Published var exported:URL?
    private var bank:MashBank?
    private var job:MashJob?
    private var engine:AVAudioEngine?
    let sources:[MashSource],menus:[String],decks:[URL]
    var finished:(([Track])->Void)?
    var busy:Bool { !message.isEmpty }
    var mask:Int32 {solo==0 ? 31 & ~muted:solo}
    var picked:[MashSource] {selected.compactMap{key in sources.first{$0.id==key}}}
    var visible:[MashSource] {
        sources.filter{item in
            let match:Bool
            if source=="All tracks" {match=item.track != nil}
            else if source=="Solco" {match=item.info != nil}
            else if source.hasPrefix("Solco / ") {match=item.info?.playlists?.contains(String(source.dropFirst(8)))==true}
            else {match=item.track?.crateName==source}
            return match && (search.isEmpty || (item.title+" "+item.artist).localizedCaseInsensitiveContains(search))
        }
    }
    init(_ dj:Studio) {
        let local=dj.crate.tracks
        let info=Dictionary(uniqueKeysWithValues:dj.catalogue.map{($0.id,$0)})
        let tracks=Dictionary(uniqueKeysWithValues:local.map{($0.id,$0)})
        let urls=local.map{$0.id}+dj.catalogue.filter{tracks[$0.id]==nil}.map{$0.id}
        sources=urls.map{url in
            let t=tracks[url],s=info[url]
            return MashSource(id:url,title:t?.title ?? s?.title ?? url.lastPathComponent,artist:t?.artist ?? s?.artist ?? "",bpm:t?.bpm ?? s?.bpm ?? 0,track:t,info:s)
        }.sorted{$0.title.localizedStandardCompare($1.title) == .orderedAscending}
        let lists=Set(dj.catalogue.flatMap{$0.playlists ?? []}).sorted()
        menus=["All tracks"]+dj.groups+["Solco"]+lists.map{"Solco / "+$0}
        decks=[dj.current?.id,dj.next?.id].compactMap{$0}
        let scope=dj.groups.contains(dj.scope) ? dj.scope:(dj.current?.crateName ?? "All tracks")
        source=menus.contains(scope) ? scope:"All tracks"
        selected=(2...5).contains(visible.count) ? visible.map{$0.id}:decks
        finished={ [weak dj] tracks in
            guard let dj else{return}
            for t in tracks {
                if let i=dj.crate.tracks.firstIndex(where:{$0.id==t.id && $0.modified==t.modified}) {
                    dj.crate.tracks[i].stems=t.stems
                    if dj.current?.id==t.id {dj.current=t}
                }
            }
            dj.persist();dj.pool.reset();dj.rank()
        }
    }
    func build() {
        let input=picked
        guard !busy,(2...5).contains(input.count) else{return}
        let work=MashJob()
        job=work;message="Reading recordings…";error="";exported=nil
        let progress:(String)->Void={ [weak self] value in
            DispatchQueue.main.async{if self?.job === work && !work.cancelled(){self?.message=value}}
        }
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let result=Result { () throws -> (MashBank,MashSong) in
                let tracks=try input.map{source in try autoreleasepool{try source.load()}}
                let bank=try MashBank.build(tracks,stop:work.cancelled,progress:progress)
                progress("Arranging six phrases…")
                return (bank,try MashSong(bank))
            }
            DispatchQueue.main.async {
                guard let self,self.job === work else{return}
                self.job=nil;self.message=""
                if work.cancelled(){return}
                switch result {
                case let .success((bank,mix)):
                    self.bank=bank;self.take=0;self.install(mix)
                    self.finished?(bank.tracks)
                case .failure(let e): self.error=e.localizedDescription
                }
            }
        }
    }
    func cancel(){job?.cancel();message="Stopping…"}
    func install(_ mix:MashSong){
        stop();engine=nil;muted=0;solo=0;position=0;exported=nil
        song=mix
    }
    func variation(){
        guard let bank,let current=song,!busy else{return}
        stop()
        let number=take+1
        message="Trying different parts…";error=""
        DispatchQueue.global(qos:.userInitiated).async {
            let result=Result{try MashSong(bank,take:number,previous:current.choices)}
            DispatchQueue.main.async {
                self.message=""
                switch result {
                case .success(let mix):self.take=number;self.install(mix)
                case .failure(let e):self.error=e.localizedDescription
                }
            }
        }
    }
    func reset(){
        stop();engine=nil;song=nil;bank=nil;error="";exported=nil
    }
    func stop(){engine?.pause();playing=false}
    func listen(){
        guard let song else{return}
        if playing {stop();return}
        if engine==nil {
            let audio=AVAudioEngine()
            guard let format=AVAudioFormat(standardFormatWithSampleRate:48000,channels:2) else{return}
            let node=AVAudioSourceNode(format:format){_,_,n,raw in
                let list=UnsafeMutableAudioBufferListPointer(raw)
                guard list.count==2,let l=list[0].mData,let r=list[1].mData else{return -1}
                cpHear(song.ptr,l.assumingMemoryBound(to:Float.self),r.assumingMemoryBound(to:Float.self),Int32(n))
                return 0
            }
            audio.attach(node);audio.connect(node,to:audio.mainMixerNode,format:format);engine=audio
        }
        if cpPosition(song.ptr)>=song.frames {seek(0)}
        cpListen(song.ptr,mask)
        do {try engine?.start();playing=true;error=""}
        catch {self.error=error.localizedDescription}
    }
    func seek(_ new:Double){
        guard let song else{return}
        position=min(song.seconds,max(0,new))
        cpSeek(song.ptr,Int32((position*48000).rounded()))
    }
    func poll(){
        guard let song,playing else{return}
        position=Double(cpPosition(song.ptr))/48000
        if position>=song.seconds {stop();seek(0)}
    }
    func toggle(_ i:Int,only:Bool){
        guard let song else{return}
        let bit:Int32=1<<i
        if only {solo=solo==bit ? 0:bit}
        else {muted ^= bit;solo=0}
        cpListen(song.ptr,mask)
    }
    func export(){
        guard let song,!busy,mask != 0 else{return}
        let panel=NSSavePanel(),kind=format,active=mask
        panel.nameFieldStringValue="Counterpoint Mashup."+kind.suffix
        panel.allowedContentTypes=[UTType(filenameExtension:kind.suffix) ?? .audio]
        guard panel.runModal() == .OK,let url=panel.url else{return}
        guard !sources.contains(where:{$0.id.resolvingSymlinksInPath()==url.resolvingSymlinksInPath()}) else {
            error="Choose a new file to keep the original.";return
        }
        message="Exporting…";error="";exported=nil
        DispatchQueue.global(qos:.userInitiated).async {
            let result=Result{try song.write(url,kind,mask:active)}
            DispatchQueue.main.async {
                self.message=""
                switch result {
                case .success: self.exported=url
                case .failure(let e): self.error=e.localizedDescription
                }
            }
        }
    }
}
