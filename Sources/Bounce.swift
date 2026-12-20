import Foundation
enum BounceFailure:LocalizedError {
    case notReady,tooLarge,noRoute,invalid
    var errorDescription:String? {
        switch self {
        case .notReady:return "Select two steady tracks of at least one minute, within 25% tempo."
        case .tooLarge:return "This export is too large for a standard WAV."
        case .noRoute:return "No compatible tracks in the active crate."
        case .invalid:return "The selected entry leaves too little room for this bridge."
        }
    }
}
final class WaveWriter {
    let handle:FileHandle?
    let encoder:M4AEncoder?
    var frames:Int=0
    var level:Float=0
    private let url:URL
    private let destination:URL
    private var done=false
    init(_ destination:URL,format:MixFormat = .wav)throws {
        self.destination=destination
        guard destination.pathExtension.lowercased()==format.suffix else {throw CocoaError(.fileWriteInvalidFileName)}
        url=destination.deletingLastPathComponent().appendingPathComponent("."+UUID().uuidString+"."+format.suffix)
        do {
            if format == .wav {
                encoder=nil
                try Data(count:44).write(to:url,options:.withoutOverwriting)
                let file=try FileHandle(forWritingTo:url)
                handle=file
                try file.seekToEnd()
            } else {
                handle=nil
                encoder=try M4AEncoder(url,format)
            }
        } catch {try? FileManager.default.removeItem(at:url);throw error}
    }
    func append(_ samples:[Float])throws {
        if let encoder {
            var block=samples
            for j in block.indices {
                let v=block[j],m=abs(v)
                guard v.isFinite else {throw BounceFailure.invalid}
                let limit=m<0.83 ? m:0.83+0.16*tanh((m-0.83)/0.16)
                block[j]=(v<0 ? -1:1)*limit*(31000.0/32768.0)
            }
            try encoder.write(block)
            frames+=block.count/2
            return
        }
        guard let handle else {throw BounceFailure.invalid}
        guard (frames+samples.count/2)*4<Int(UInt32.max)-44 else{throw BounceFailure.tooLarge}
        var pcm=[Int16](repeating:0,count:samples.count)
        for j in samples.indices {
            let v=samples[j]
            guard v.isFinite else{throw BounceFailure.invalid}
            let m=abs(v)
            let limit=m<0.83 ? m:0.83+0.16*tanh((m-0.83)/0.16)
            level=max(level,limit)
            pcm[j]=Int16((v<0 ? -1:1)*limit*31000)
        }
        try pcm.withUnsafeBytes{try handle.write(contentsOf:Data($0))}
        frames+=samples.count/2
    }
    private func finalizeWAV(_ handle:FileHandle)throws {
        var header=Data()
        func word(_ x:UInt32){var v=x.littleEndian;withUnsafeBytes(of:&v){header.append(contentsOf:$0)}}
        word(0x46464952);word(UInt32(frames*4+36));word(0x45564157);word(0x20746d66)
        word(16);word(0x00020001);word(48000);word(192000);word(0x00100004)
        word(0x61746164);word(UInt32(frames*4))
        try handle.seek(toOffset:0);try handle.write(contentsOf:header);try handle.close()
    }
    func close()throws {
        if let handle {try finalizeWAV(handle)}
        if let encoder {try encoder.finish()}
        let fm=FileManager.default
        if fm.fileExists(atPath:destination.path) {
            _=try fm.replaceItemAt(destination,withItemAt:url)
        } else {try fm.moveItem(at:url,to:destination)}
        done=true
    }
    deinit {if !done {try? FileManager.default.removeItem(at:url)}}
}
extension WaveWriter {
    func track(_ audio:Audio,_ t:Track,_ begin:Double,_ end:Double,fadeIn:Bool=false,fadeOut:Bool=false)throws {
        let clip=audio.clip(t)
        let n=Int(((end-begin)*48000).rounded())
        guard n>=0 else{throw BounceFailure.invalid}
        defer {withExtendedLifetime(audio){}}
        let l=clip.left!,r=clip.right!
        for start in stride(from:0,to:n,by:16384) {
            let count=min(16384,n-start)
            var block=[Float](repeating:0,count:2*count)
            for j in 0..<count {
                let index=start+j
                let source=(begin+Double(index)/48000)*clip.hz
                let i=Int(source),f=Float(source-Double(i))
                guard i>=0 && i+1<clip.frames else{continue}
                var gain=Float(clip.gain)
                if fadeIn {gain*=min(1,Float(index)/16000)}
                if fadeOut {gain*=min(1,Float(n-index)/144000)}
                block[2*j]=(l[i]+(l[i+1]-l[i])*f)*gain
                block[2*j+1]=(r[i]+(r[i+1]-r[i])*f)*gain
            }
            try append(block)
        }
    }
    func bridge(_ item:Prepared)throws {
        let n=Int(printFrames(item.ptr))
        for start in stride(from:0,to:n,by:16384) {
            let count=min(16384,n-start)
            var block=[Float](repeating:0,count:count*2)
            printStereo(item.ptr,Int32(start),Int32(count),&block)
            try append(block)
        }
    }
}
enum Bounce {
    static func excerpt(_ a:Track,_ b:Track,_ source:Audio,_ item:Prepared,to url:URL,lead:Double=32,tail:Double=46,format:MixFormat = .wav)throws {
        let writer=try WaveWriter(url,format:format)
        try writer.track(source,a,max(0,item.start-lead),item.start,fadeIn:true)
        if item.bridge != nil || item.effect?.choice != .clean && item.effect?.choice != .classic {
            try writer.bridge(item)
        } else {
            // Flatten only a private render. The queued intro remains reusable.
            let match=Match(a,b,.hold,[])
            let settings=PairCues(out:item.start,entry:item.entry,blendBars:item.bars,effect:item.effect?.choice ?? .clean)
            let copy=try Prepared(a,match,source,mode:.blend,loaded:item.audio,settings:settings)
            _=flattenBlend(source.clip(a),copy.audio.clip(b),copy.start,copy.ptr)
            try writer.bridge(copy)
        }
        let drop=cueEnd(item.ptr)
        try writer.track(item.audio,b,drop,min(b.duration,drop+tail),fadeOut:true)
        try writer.close()
    }
}
