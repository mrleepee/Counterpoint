import Foundation

struct Section: Identifiable {
    let start,end:Double
    let label:String
    var id:Double {start}
}

struct Arrangement {
    typealias Sample = QuickMix.Window
    let bars:[Sample]
    let sections:[Section]
    let boundaries:[Double]
    let cues:[Section]
    let bassScale,voiceScale:Double
    let estimated:Bool
    let vocalBreaks:[Section]
    // The bar, modulo eight, on which phrases start, and the bars where the
    // drums, bass, voice or level clearly change.
    let phase:Int
    let changes:Set<Int>

    init(_ t:Track) {
        let signal=QuickMix.bars(t)
        bars=signal
        estimated=t.confidence<0.6 || t.solco?.tempo=="dynamic"
        let scale=Levels(signal)
        bassScale=scale.bass
        voiceScale=scale.voice
        let found=Self.phrases(signal,scale)
        var cuts=found.cuts
        phase=found.phase;changes=found.changes
        // Keep a short sung pickup distinct from the instrumental gap following it.
        if t.stems != nil {
            for i in cuts where i+3<signal.count {
                let hook=scale.mean(signal[i..<i+2])
                let gap=scale.mean(signal[i+2..<i+4])
                if hook.bass<0.36 && hook.vocal>0.38 && gap.vocal<0.10 &&
                   !cuts.contains(where:{ $0>i && $0<i+4 }) {cuts.append(i+2)}
            }
            cuts.sort()
        }
        boundaries=cuts.map{signal[$0].time}+[t.duration]
        let parts=Self.classify(signal,cuts,scale,t.duration)
        sections=t.stems==nil ? parts.map{Section(start:$0.start,end:$0.end,label:$0.label=="Groove" ? "Unanalysed":$0.label)}:parts
        vocalBreaks=parts.filter { s in
            guard let stems=t.stems,s.label=="Vocal break",s.start>=t.bar,
                  s.end-s.start>=1.9*t.bar else{return false}
            let end=s.start+2*t.bar
            let voice=stems.level(stems.vocals,s.start,end)
            let bass=stems.level(stems.bass,s.start,end)
            return voice>max(0.10,scale.voice*0.32) && bass<scale.bass*0.40
        }
        cues=Self.suggest(sections,signal,t)
    }

    func remaining(at time:Double,bar:Double)->Int {
        guard let end=boundaries.first(where:{$0>time+0.00001}) else{return 0}
        return max(1,Int(ceil((end-time)/bar-0.00001)))
    }

    private struct Levels {
        let bass,voice,drums,energy:Double
        init(_ bars:[Sample]){
            func reference(_ key:KeyPath<Sample,Double>,_ floor:Double)->Double {
                guard !bars.isEmpty else{return floor}
                return max(floor,bars.map{$0[keyPath:key]}.sorted()[bars.count*4/5])
            }
            bass=reference(\.bass,0.065)
            drums=reference(\.drums,0.045)
            voice=reference(\.vocal,0.21)
            energy=reference(\.level,0.01)
        }
        func mean(_ slice:ArraySlice<Sample>)->Sample {
            let count=Double(slice.count)
            func value(_ key:KeyPath<Sample,Double>,_ scale:Double)->Double {
                slice.reduce(0){$0+min(1.4,$1[keyPath:key]/scale)}/count
            }
            return Sample(time:slice.first!.time,bass:value(\.bass,bass),drums:value(\.drums,drums),
                          vocal:value(\.vocal,voice),level:value(\.level,energy))
        }
    }

    // Contrast two bars on either side. Use the strongest repeating phase
    // as a prior, allowing off-grid breaks and shorter pickup phrases.
    private static func phrases(_ x:[Sample],_ scale:Levels)->(cuts:[Int],phase:Int,changes:Set<Int>) {
        guard x.count>=6 else{return (x.isEmpty ? []:[0],0,[])}
        var scores=[Double](repeating:0,count:x.count)
        var votes=[Double](repeating:0,count:8)
        for i in 2..<(x.count-1) {
            let a=scale.mean(x[i-2..<i]),b=scale.mean(x[i..<i+2])
            let rhythm=abs(a.bass-b.bass)+0.65*abs(a.drums-b.drums)
            scores[i]=rhythm+0.55*abs(a.vocal-b.vocal)+0.5*abs(a.level-b.level)
            votes[i%8]+=scores[i]*scores[i]
        }
        let phase=votes.firstIndex(of:votes.max()!)!
        var cuts=[0],changes=Set<Int>()
        for i in 2..<(x.count-1) {
            let gap=i-cuts.last!
            let strong=scores[i]>0.54 && scores[i]>=scores[i-1] && scores[i]>scores[i+1]
            if strong {changes.insert(i)}
            let regular=i%8==phase && gap>=4 && scores[i+1]<max(0.65,scores[i])
            if regular || (strong && gap>=2) || gap>=12 {cuts.append(i)}
        }
        return (cuts,phase,changes)
    }

    private static func classify(_ x:[Sample],_ cuts:[Int],_ scale:Levels,_ duration:Double)->[Section] {
        var result=[Section]()
        for (i,j) in zip(cuts,cuts.dropFirst()+[x.count]) {
            let m=scale.mean(x[i..<j])
            let before=scale.mean(x[max(0,i-2)..<max(1,i)])
            let after=scale.mean(x[min(j,x.count-1)..<min(x.count,j+2)])
            let head=scale.mean(x[i..<min(j,i+2)])
            let tail=scale.mean(x[max(i,j-2)..<j])
            let tag:String
            if m.bass<0.36 && m.vocal>0.32 {tag="Vocal break"}
            else if i==0 && m.vocal<0.32 {tag="Intro"}
            else if j==x.count && m.vocal<0.3 && (m.bass<0.55 || m.level<0.65) {tag="Outro"}
            else if before.bass<0.42 && head.bass>0.65 && head.drums>0.44 {tag="Drop"}
            else if m.bass<0.55 && after.bass>0.67 && tail.drums+tail.level>head.drums+head.level+0.25 {tag="Build"}
            else if m.bass<0.36 || m.level<0.46 {tag="Break"}
            else if m.vocal>0.32 {tag="Vocal"}
            else {tag="Groove"}
            let start=result.last?.label==tag ? result.removeLast().start:m.time
            result.append(Section(start:start,end:j<x.count ? x[j].time:duration,label:tag))
        }
        return result
    }

    private static func suggest(_ sections:[Section],_ bars:[Sample],_ t:Track)->[Section] {
        var picks=[Section]()
        func add(_ s:Section?) {
            if let s,s.start+2*t.bar+0.21<t.duration,!picks.contains(where:{abs($0.start-s.start)<t.bar*0.9}) {picks.append(s)}
        }
        add(sections.first)
        add(sections.first{$0.label=="Drop"})
        let breaks=sections.filter{$0.label=="Vocal break"}
        add(breaks.max{($0.end-$0.start)<($1.end-$1.start)})
        if let voice=bars.first(where:{$0.vocal>0.11}) {
            if let i=picks.firstIndex(where:{abs($0.start-voice.time)<t.bar*0.9}) {
                let s=picks[i]
                if !s.label.contains("Vocal") {picks[i]=Section(start:s.start,end:s.end,label:s.label+" + voice")}
            }
            add(Section(start:voice.time,end:voice.time+t.bar,label:"Voice"))
        }
        for label in ["Vocal break","Break","Build","Outro"] {
            add(sections.first{$0.label==label})
        }
        add(sections.last{$0.label=="Vocal break"})
        return picks.prefix(8).sorted{$0.start<$1.start}
    }
}
extension Track {
    var sections:[Section] {Arrangement(self).sections}
}

// Match two phrase starts. Prefer a bass withdrawal on the live record
// and a rhythm section with no competing singer on the queued record.
struct PhraseMatch {
    let out,entry:Double
    init?(_ a:Track,_ b:Track,_ x:Arrangement,_ y:Arrangement,
          bars:Int,after:Double,near:Double,preferred:Double,composed:Bool) {
        let span=Double(bars)
        guard bars>0 else{return nil}
        var exitScore = -Double.infinity,arrivalScore = -Double.infinity
        var left:Double?,right:Double?
        for t in x.boundaries where t>=after && t+span*a.bar+0.22<a.duration {
            let sound=a.stems
            let voice=sound.map{$0.level($0.vocals,t,t+min(2,span)*a.bar)} ?? 0
            let bass=sound.map{$0.level($0.bass,t,t+2*a.bar)/x.bassScale} ?? 0
            let previous=sound.map{$0.level($0.bass,t-2*a.bar,t)/x.bassScale} ?? 0
            let score=min(1,voice*5)*0.55+min(1,previous-bass)*0.8-abs(near-t)/a.bar*0.115
            if score>exitScore {exitScore=score;left=t}
        }
        for t in y.boundaries where t+span*b.bar/(composed ? 1:0.7)+0.12<b.duration {
            let stop=t+span*b.bar
            let sound=b.stems
            let voice=sound.map{$0.level($0.vocals,t,stop)} ?? 0
            let drums=sound.map{$0.level($0.drums,t,stop)} ?? 0
            let low=sound.map{$0.level($0.bass,t,t+2*b.bar)/y.bassScale} ?? 0
            let score=min(1,low)*1.3+min(1,drums*2)-min(1,voice*6)*1.5-min(1.05,abs(preferred-t)/b.bar*0.015)
            if score>arrivalScore {arrivalScore=score;right=t}
        }
        guard let left,let right else{return nil}
        out=left;entry=right
    }
}
