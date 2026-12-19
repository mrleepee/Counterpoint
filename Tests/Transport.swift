import Foundation

@main struct Transport {
    static func main()throws {
        let urls=CommandLine.arguments.dropFirst().map {URL(fileURLWithPath:$0)}
        let source=try Audio(urls[0]),dest=try Audio(urls[1])
        let a=try Track(urls[0],source),b=try Track(urls[1],dest)
        let m=Match(a,b,.hold,[])
        let start=CuePlan.liveStart(a,63.3)!
        precondition(start>=68.3 && start<68.3+a.bar)
        precondition(CuePlan.liveStart(a,a.duration-3)==nil)
        let entry=CuePlan.snap(35,b,limit:b.duration-30,locked:true)
        let saved=SavedPair(from:a.id,to:b.id,method:"Pulse",points:PairCues(out:start,entry:entry))
        let data=try JSONEncoder().encode(saved)
        let pair=try JSONDecoder().decode(SavedPair.self,from:data)
        precondition(pair.points==saved.points && pair.id==saved.id)
        for mode:TransitionMode in [.pulse,.blend] {
            let item=try Prepared(a,m,source,mode:mode,startAt:pair.points.out,enterAt:pair.points.entry,loaded:dest)
            precondition(item.entry==entry && item.start==start)
            precondition((item.bridge != nil)==(mode == .pulse))
            withExtendedLifetime((item,source,dest)) {
                loadA(source.clip(a))
                defer{loadA(CPClip())}
                loadB(dest.clip(b),item.ptr)
                setBlendStart(start)
                seekTo(63.3)
                checkPreview(item)
                checkMix(item)
                print("PASS",mode.rawValue,"cue",start,"entry",entry,"end",cueEnd(item.ptr))
            }
        }
    }
    static func checkPreview(_ item:Prepared){
        var l=[Float](repeating:0,count:480),r=l
        let original=readState()
        precondition(startPreview()==1)
        render(&l,&r,480)
        stopPreview()
        let stopped=readState()
        precondition(stopped.time==original.time && stopped.wait==original.wait)
        precondition(startPreview()==1)
        var sound:Float=0,seen=false
        for _ in 0..<Int(printFrames(item.ptr))/480+1100 {
            render(&l,&r,480)
            let s=readState()
            precondition(s.swapped==0 && s.queued==1 && s.playing==0)
            if s.progress>0.1 && s.progress<0.9 {
                seen=true
                sound+=l.reduce(0){$0+abs($1)}
            }
        }
        let s=readState()
        precondition(seen && sound>10 && s.preview==0 && s.time==original.time && s.wait==original.wait)
        precondition(l.allSatisfy{$0==0})
    }
    static func checkMix(_ item:Prepared){
        var l=[Float](repeating:0,count:480),r=l,swaps=0
        setPlaying(1)
        precondition(startPreview()==0)
        for _ in 0..<Int(printFrames(item.ptr))/480+900 {
            render(&l,&r,480)
            let s=readState()
            if s.swapped==1 {
                precondition(abs(s.time-cueEnd(item.ptr))<0.011)
                swaps+=1
            }
        }
        precondition(swaps==1)
    }
}
