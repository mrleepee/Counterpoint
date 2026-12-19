import Foundation
import AVFoundation

@main struct Session06 {
    @MainActor static func main()async throws {
        let args=CommandLine.arguments
        let folder=URL(fileURLWithPath:args[1],isDirectory:true)
        let tracks=try args.dropFirst(2).map {path in
            try autoreleasepool{ () -> Track in
                let url=URL(fileURLWithPath:path)
                return try Track(url,Audio(url))
            }
        }
        let a=tracks[0],source=try Audio(a.url)
        let order=ranked(a,tracks)
        let pool=BridgePool(),t0=Date()
        loadA(source.clip(a));defer{loadA(CPClip())}
        setPlaying(1)
        pool.prepare(a,source,Array(order.prefix(2)))
        pool.prepare(a,source,order)
        var l=[Float](repeating:0,count:480),r=l
        for _ in 0..<9000 {
            render(&l,&r,480)
            precondition(l.allSatisfy{$0.isFinite})
            if pool.rendering==nil {break}
            try await Task.sleep(nanoseconds:10_000_000)
        }
        let expected=order.filter{TransitionMode.bridge.canCompose(a,$0.track)}.prefix(5).map{$0.id}
        precondition(pool.count==5 && pool.options.map{$0.id}==expected)
        let seconds=Date().timeIntervalSince(t0)
        print("Five ready in",seconds,"s",pool.options.map{$0.detail})
        for slot in pool.options {
            let item=pool.lookup(source,slot.id)!
            precondition(item.bridge != nil && item === slot.item)
            let before=readState()
            precondition(before.playing==1 && before.swapped==0)
            loadB(item.audio.clip(slot.match.track),item.ptr)
            setBlendStart(item.start)
            let after=readState()
            precondition(after.time==before.time && after.queued==1)
            precondition(removeB()==1)
        }
        setPlaying(0)
        let chosen=pool.options[0],b=chosen.match.track
        let item=try Prepared(a,chosen.match,source,mode:.bridge,loaded:chosen.item!.audio,settings:PairCues(out:48,entry:17,bridgeBars:2))
        precondition(item.bars==2 && abs(cueEnd(item.ptr)-17-2*b.bar)<0.0001)
        let blend=try Prepared(a,chosen.match,source,mode:.blend,loaded:item.audio,settings:PairCues(out:48,entry:17,blendBars:16))
        precondition(blend.bars==16 && abs(cueEnd(blend.ptr)-17-16*b.bar)<0.05)
        for fmt:MixFormat in [.aac,.alac] {
            let url=folder.appendingPathComponent(fmt == .aac ? "bridge.m4a":"lossless.m4a")
            try Bounce.excerpt(a,b,source,item,to:url,lead:5,tail:5,format:fmt)
            let roundTrip=try Track(url,Audio(url))
            precondition(abs(roundTrip.duration-item.bridge!.seconds-10)<0.1)
            print("Bridge",fmt.rawValue,roundTrip.duration,roundTrip.rms)
        }
        pool.reset()
        precondition(pool.count==0 && pool.lookup(source,chosen.id)==nil)
        let files=["record-aac.m4a","record-alac.m4a","record.wav","record.mp3"]
        for file in files {
            let url=folder.appendingPathComponent(file)
            let track=try Track(url,Audio(url))
            precondition(abs(track.bpm-120)<0.1)
            print(file,track.duration,track.bpm)
        }
        let two=try files.prefix(2).map{path -> Track in
            let url=folder.appendingPathComponent(path)
            return try Track(url,Audio(url))
        }
        let cues=PairCues(out:30,entry:8,blendBars:4)
        let pin=SavedPair(from:two[0].id,to:two[1].id,method:"Blend",points:cues)
        let slots=[SetSlot(track:two[0],mode:.blend,pinned:pin),SetSlot(track:two[1],mode:.auto)]
        for fmt:MixFormat in [.aac,.alac] {
            let url=folder.appendingPathComponent(fmt == .aac ? "aac-set.m4a":"alac-set.m4a")
            let marks=try SetBuilder.export(slots,to:url,bars:32,format:fmt,progress:{_ in})
            let rendered=try Track(url,Audio(url))
            precondition(rendered.duration>70 && marks[1].contains("4 bars"))
            print("M4A set",fmt.rawValue,rendered.duration,marks[1])
        }
        withExtendedLifetime(source){}
    }
}
