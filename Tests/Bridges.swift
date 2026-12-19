import Foundation
@main struct Bridges {
    static func main()throws {
        let args=CommandLine.arguments
        let catalogue=try Solco.catalogue()
        let tracks=try args.dropFirst(2).map{file in
            try autoreleasepool{()->Track in
                let url=URL(fileURLWithPath:file)
                var t=try Track(url,Audio(url))
                t.solco=catalogue.first(where:{$0.url==t.id})
                t.stems=StemScan.precomputed(t)
                print(t.title,t.downbeat,t.bpm,t.tone,t.solco?.camelot ?? "",t.confidence,t.exit(),t.pickup)
                return t
            }
        }
        let a=tracks[0],b=tracks[1],source=try Audio(a.url),m=Match(a,b,.hold,[])
        let item=try Prepared(a,m,source,mode:.bridge)
        guard let p=item.bridge else{throw BounceFailure.notReady}
        print("Bridge",p.name,p.seconds,p.start,p.entry,p.separated)
        precondition(abs(p.seconds-2*a.bar)<0.00002)
        for bars in [2,4,6,8,16] {
            let test=try Prepared(a,m,source,mode:.bridge,loaded:item.audio,settings:PairCues(bridgeBars:bars))
            let n=Int32((Double(bars)*a.bar*48000).rounded())
            precondition(printFrames(test.ptr)==n)
            withExtendedLifetime((source,test)) {
                loadA(source.clip(a));defer{loadA(CPClip())}
                queueDeck(test.audio.clip(b),test.ptr,test.start,0)
                precondition(startPreview()==1)
                var l=[Float](repeating:0,count:Int(n)),r=l
                render(&l,&r,n-1)
                precondition(readState().preview==1)
                render(&l,&r,1)
                precondition(readState().preview==0 && readState().time==0)
                precondition(l.allSatisfy{$0.isFinite && abs($0)<1})
                print("Preview",bars,Double(n)/48000,"seconds")
            }
        }
        let url=URL(fileURLWithPath:args[1])
        let format:MixFormat=url.pathExtension.lowercased()=="m4a" ? .aac:.wav
        try Bounce.excerpt(a,b,source,item,to:url,lead:10-p.seconds/2,tail:10-p.seconds/2,format:format)
        for mode:TransitionMode in [.dub,.pulse,.orbit] {
            let alt=try Prepared(a,m,source,mode:mode,loaded:item.audio)
            let file=url.deletingLastPathComponent().appendingPathComponent(mode.label+"."+url.pathExtension)
            try Bounce.excerpt(a,b,source,alt,to:file,lead:10-p.seconds/2,tail:10-p.seconds/2,format:format)
            print(mode.label,alt.bridge!.name)
        }
        try liveCheck(a,b,source,item)
        if tracks.count>2 {
            let modes:[TransitionMode]=[.bridge,.blend,.orbit,.dub,.blend,.auto]
            let slots=tracks.enumerated().map{SetSlot(track:$1,mode:modes[$0 % modes.count])}
            let route=try SetBuilder.export(slots,to:url.deletingLastPathComponent().appendingPathComponent("set.wav"),bars:64,progress:{print($0)})
            print(route.joined(separator:"\n"))
        }
    }
    static func liveCheck(_ a:Track,_ b:Track,_ source:Audio,_ item:Prepared)throws {
        try withExtendedLifetime((source,item)) {
            loadA(source.clip(a));defer{loadA(CPClip())}
            loadB(item.audio.clip(b),item.ptr);setBlendStart(item.start)
            seekTo(item.start-4)
            precondition(abs(readState().wait-4)<0.0001)
            setPlaying(1)
            var l=[Float](repeating:0,count:480),r=l,swaps=0
            for j in 0..<Int(700+item.bridge!.seconds*100) {
                if j==Int(400+item.bridge!.seconds*90) {
                    let progress=readState().progress
                    setPlaying(0)
                    render(&l,&r,480)
                    precondition(l.allSatisfy{$0==0} && r.allSatisfy{$0==0})
                    setPlaying(1)
                    precondition(progress>0.88 && progress==readState().progress)
                }
                render(&l,&r,480)
                precondition(l.allSatisfy{$0.isFinite && abs($0)<1})
                let s=readState()
                if s.swapped==1 {
                    swaps+=1
                    precondition(abs((Double(j+1)/100)-4-item.bridge!.seconds)<0.012)
                    precondition(abs(s.time-cueEnd(item.ptr))<0.013)
                    print("Live handoff",s.time)
                }
            }
            if swaps != 1 {throw BounceFailure.invalid}
        }
    }
}
