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

    init(_ t:Track) {
        let signal=QuickMix.bars(t)
        bars=signal
        estimated=t.confidence<0.6 || t.solco?.tempo=="dynamic"
        let scale=Levels(signal)
        bassScale=scale.bass
        voiceScale=scale.voice
        let cuts=Self.phrases(signal,scale)
        boundaries=cuts.map{signal[$0].time}+[t.duration]
        let parts=Self.classify(signal,cuts,scale,t.duration)
        sections=parts
        cues=Self.suggest(parts,signal,t)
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
    private static func phrases(_ x:[Sample],_ scale:Levels)->[Int] {
        guard x.count>=6 else{return x.isEmpty ? []:[0]}
        var scores=[Double](repeating:0,count:x.count)
        var votes=[Double](repeating:0,count:8)
        for i in 2..<(x.count-1) {
            let a=scale.mean(x[i-2..<i]),b=scale.mean(x[i..<i+2])
            let rhythm=abs(a.bass-b.bass)+0.65*abs(a.drums-b.drums)
            scores[i]=rhythm+0.55*abs(a.vocal-b.vocal)+0.5*abs(a.level-b.level)
            votes[i%8]+=scores[i]*scores[i]
        }
        let phase=votes.firstIndex(of:votes.max()!)!
        var cuts=[0]
        for i in 2..<(x.count-1) {
            let gap=i-cuts.last!
            let strong=scores[i]>0.54 && scores[i]>=scores[i-1] && scores[i]>scores[i+1]
            let regular=i%8==phase && gap>=4 && scores[i+1]<max(0.65,scores[i])
            if regular || (strong && gap>=2) || gap>=12 {cuts.append(i)}
        }
        return cuts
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
