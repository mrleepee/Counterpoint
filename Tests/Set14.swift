import Foundation
// Exercise the real recommendation and real-time transport without touching
// the user's crate, audio outputs or the application's saved mixes.
@main struct Set14 {
    static func main()throws{
        guard CommandLine.arguments.count==3 else {
            print("Usage: Tests/set14.sh plan|output.m4a playheadSeconds")
            return
        }
        let crate=Crate.read()
        let names=["Get Enough","Insomnia (Monster","Freed From Desire"]
        let picks=try names.map{ name ->Track in
            guard var t=crate.tracks.first(where:{$0.title.localizedCaseInsensitiveContains(name)}) else{throw CocoaError(.fileReadUnknown)}
            t.stems=StemScan.precomputed(t) ?? t.stems
            return t
        }
        var plans=[Handoff]()
        var at=Double(CommandLine.arguments[2]) ?? 200
        for i in 0...1 {
            let a=picks[i], b=picks[i+1]
            let m=Match(a,b,.hold,crate.votes)
            guard let h=Handoff.best(a,[m],after:at,bars:2,lead:8) else{throw CocoaError(.fileReadUnknown)}
            let p=CuePlan(a,m,h.mode,h.cues)
            precondition(p.out>at && p.bars==2)
            print(a.title,b.title,h.mode,p.out,p.entry,p.full,h.reason)
            plans.append(h)
            at=p.full
        }
        if CommandLine.arguments[1]=="plan"{return}
        let audio=try picks.map{try Audio($0.url)}
        let items=try plans.enumerated().map{i,h in
            try Prepared(picks[i],h.match,audio[i],mode:h.mode,loaded:audio[i+1],settings:h.cues)
        }
        for item in items {
            print(item.bridge?.routing ?? "FX",item.bridge?.hasHook ?? false,item.trim)
            precondition(item.bridge?.separated==2)
        }
        try withExtendedLifetime((audio,items)){
            let clips=(0...2).map{audio[$0].clip(picks[$0])}
            loadA(clips[0]);selectLiveSide(0);defer{loadA(CPClip())}
            let speed=1.0;setAssist(1,1,0)
            setDeckControls(0,1,speed);setDeckControls(1,1,1)
            let writer=try WaveWriter(URL(fileURLWithPath:CommandLine.arguments[1]),format:.aac)
            let pre=picks[0].bar*5
            let start=items[0].start-pre
            seekTo(start)
            var total=0
            func capture(_ n:Int,final:Bool=false)throws {
                guard n>0,n<48000*600 else{throw CocoaError(.fileReadCorruptFile)}
                var l=[Float](repeating:0,count:n),r=l
                render(&l,&r,Int32(n))
                var buf=[Float](repeating:0,count:n*2)
                for i in 0..<n {
                    let head=min(1,Double(total+i)/3600)
                    let gain=Float(final ? min(head,Double(n-i-1)/48000):head)
                    buf[i*2]=l[i]*gain;buf[i*2+1]=r[i]*gain
                }
                try writer.append(buf)
                total+=n
            }
            for i in 0...1 {
                let item=items[i]
                let t=readState().time
                precondition(item.start>t)
                var announced=false
                queueDeck(clips[i+1],item.ptr,item.start,0)
                setPlaying(1)
                var s=readState()
                while s.swapped==0 && s.playing != 0 && total<48000*600 {
                    try capture(1024)
                    s=readState()
                    if !announced && s.progress>0 {
                        print("transition",Double(total)/48000)
                        announced=true
                    }
                }
                precondition(s.swapped != 0 && s.playing != 0)
                print("full",Double(total)/48000,s.time)
                if i==0 {setDeckControls(0,1,1.0)}
            }
            try capture(Int(48000*picks[2].bar*6/1.0),final:true)
            try writer.close()
            print("duration",Double(total)/48000)
        }
    }
}
