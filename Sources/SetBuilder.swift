import Foundation

struct SetSlot:Identifiable {
    let track:Track
    var mode:TransitionMode
    var pinned:SavedPair?
    var id:URL {track.id}
}
enum SetBuilder {
    static func draft(_ a:Track,_ b:Track,_ pool:[Track],_ direction:Direction,_ votes:[Vote],_ mode:TransitionMode)->[SetSlot] {
        var slots=[SetSlot(track:a,mode:mode), SetSlot(track:b,mode:.auto)]
        for _ in 2..<6 {
            let from=slots.last!.track
            let used=Set(slots.map{base($0.track)})
            let candidates=pool.filter{!used.contains(base($0)) && TransitionMode.bridge.canCompose(from,$0)}
            let scores=ranked(from,candidates,direction:direction,votes:votes)
            guard let best=scores.max(by:{fit(from,$0)<fit(from,$1)}) else {break}
            slots.append(SetSlot(track:best.track,mode:.auto))
        }
        return slots
    }
    private static func base(_ t:Track)->String {
        String(t.title.prefix(while:{$0 != "("})).lowercased().trimmingCharacters(in:.whitespaces)
    }
    private static func fit(_ a:Track,_ m:Match)->Double {
        let b=m.track
        let gap=abs(a.tone%12-b.tone%12)
        let bonus=[0,5,7].contains(gap) ? 12:0
        return Double(m.score+bonus-(a.artist==b.artist ? 15:0))
    }
    // Select an exit with drums still present, preferring an eight-bar boundary.
    static func leave(_ t:Track,_ entry:Double,_ bars:Int)->Double {
        let center=t.exit(after:entry,playBars:bars)
        guard let g=t.grid else{return center}
        let offsets:[Double]=[0,-8,8,-16,16]
        let possible=offsets.map{center + $0*t.bar}
        let times=possible.filter{$0 >= entry+8.0*t.bar && $0 <= t.exit()+0.01}
        func score(_ time:Double)->Double {
            let j=max(0,Int(((time-t.cue)/t.bar).rounded()))
            guard j+3<g.bars.count else{return -1}
            let bass=g.bars[j...j+3].reduce(0){$0+$1.low}/4
            let voice=t.stems.map{$0.level($0.vocals,time,time+4*t.bar)} ?? 0
            return bass-voice*0.18-0.011*abs(time-center)/t.bar
        }
        let chosen=times.max(by:{score($0)<score($1)}) ?? center
        // Let a returning kick establish the groove before the next handoff.
        if let drop=t.sections.last(where:{$0.label=="Drop" && $0.start<=chosen+2*t.bar && $0.start>chosen-8*t.bar}) {
            let later=t.phrase(drop.start)+8*t.bar
            if later<=t.exit()+0.01 {return later}
        }
        return chosen
    }
    static func export(_ slots:[SetSlot],to url:URL,bars:Int,format:MixFormat = .wav,progress:(String)->Void)throws->[String] {
        guard let first=slots.first,slots.count>1 else{throw BounceFailure.noRoute}
        let writer=try WaveWriter(url,format:format)
        var audio=try Audio(first.id),entry=first.track.downbeat
        var log=[String]()
        func mark(_ text:String){
            let mark=Double(writer.frames)/48000
            log.append(String(format:"%02d:%05.2f  ",Int(mark/60),mark.truncatingRemainder(dividingBy:60))+text)
        }
        for i in 0..<(slots.count-1) {
            try autoreleasepool {
                let a=slots[i].track,b=slots[i+1].track
                let mode=slots[i].mode
                let m=Match(a,b,.hold,[])
                let make=mode.canCompose(a,b)
                let saved=slots[i].pinned
                let marks=saved?.to==b.id && saved?.method==mode.rawValue ? saved?.points:nil
                let leave=marks?.out ?? leave(a,entry,bars)
                guard leave>=entry || (i==0 && leave>=0) else{throw BounceFailure.invalid}
                progress("Rendering \(i+1) of \(slots.count-1)")
                mark(a.artist+" — "+a.title)
                let target=(make || marks?.out != nil || !m.sync) ? leave:(QuickMix.plan(a,b,after:entry+8*a.bar,near:leave)?.start ?? leave)
                let item=try Prepared(a,m,audio,mode:mode,seed:i+1,startAt:target,settings:marks ?? PairCues())
                let at=item.start
                if i==0 {entry=min(entry,at)}
                guard at>=entry else{throw BounceFailure.invalid}
                try writer.track(audio,a,entry,at,fadeIn:i==0)
                if let p=item.bridge {
                    mark(p.name+" bridge · "+String(format:"%.1f → %.1f BPM",a.bpm,b.bpm))
                    entry=cueEnd(item.ptr)
                } else {
                    mark((item.bars==0 ? "3 s fade":"\(item.bars) bars")+" · "+(item.effect?.choice.rawValue ?? "Clean")+" · "+b.title)
                    entry=flattenBlend(audio.clip(a),item.audio.clip(b),at,item.ptr)
                }
                try writer.bridge(item)
                audio=item.audio
            }
        }
        let last=slots.last!.track
        mark(last.artist+" — "+last.title)
        try writer.track(audio,last,entry,min(last.duration,entry+Double(bars)*last.bar),fadeOut:true)
        mark("End")
        try writer.close()
        return log
    }
}
