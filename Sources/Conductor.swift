import Foundation

// Score the end of the phrase on both sides. A usable drop needs a runway
// *before* it, and enough of the new record afterwards to play another phrase.
struct Handoff {
    let match:Match
    let cues:PairCues
    let mode:TransitionMode
    let reason:String
    let score:Double

    private struct Edge {
        let start:Double
        let strength,voice,drums,bass,drop:Double
        let label:String
    }
    private static func edges(_ t:Track,_ map:Arrangement,_ n:Int,exit:Bool,after:Double)->[Edge] {
        let bars=map.bars
        guard bars.count>n+3 else{return []}
        let beat=t.bar
        let scale=max(0.001,bars.map{$0.bass}.sorted()[bars.count*3/4])
        let drum=max(0.001,bars.map{$0.drums}.sorted()[bars.count*3/4])
        let typical=max(0.001,bars.map{$0.level}.sorted()[bars.count*3/4])
        let boundaries=Set(map.boundaries.map{Int((($0-t.downbeat)/beat).rounded())})
        let vocalStarts=Set(map.vocalBreaks.map{Int((($0.start-t.downbeat)/beat).rounded())})
        let drops=Set(map.sections.filter{$0.label=="Drop"}.map{Int((($0.start-t.downbeat)/beat).rounded())})
        func mean(_ k:KeyPath<QuickMix.Window,Double>,_ lo:Int,_ hi:Int,_ norm:Double)->Double{
            let s=bars[max(0,lo)..<min(bars.count,hi)]
            return min(1.35,s.reduce(0){$0+$1[keyPath:k]}/Double(max(1,s.count))/norm)
        }
        // Leave a record in its last 40 percent and enter the next in its
        // first 40 percent. Take anything else only if nothing fits there.
        let late=max(after,0.6*t.duration)
        var result=[Edge](),usual=[Edge]()
        for j in n..<(bars.count-1) {
            let i=j-n,start=bars[i].time
            if exit && start<after {continue}
            if !exit && (bars[j].time+max(8,Double(n))*beat>t.duration || start+Double(n)*beat/0.7+0.12>=t.duration){continue}
            let prior=mean(\.bass,i-3,i,scale)
            let low=mean(\.bass,i,j,scale)
            let rhythm=mean(\.drums,i,j,drum)
            let landing=mean(\.bass,j,j+2,scale)
            let kick=mean(\.drums,j,j+2,drum)
            let voice=mean(\.vocal,exit ? i-1:i,j,0.16)
            let level=mean(\.level,j,j+2,typical)
            let lift=max(0,landing-low)
            let change=max(0,prior-low)
            let drop=drops.contains(j) || (lift>0.42 && kick>0.55)
            let phrase=boundaries.contains(j)
            let strength:Double,label:String
            if exit {
                let elapsed=max(0,start-late)/beat
                let wait=0.03*max(0,elapsed-48)+0.014*elapsed
                let edge=(phrase ? 0.78:0)+(boundaries.contains(i) ? 0.55:0)
                let hook=min(1,voice)*(low<0.6 ? 1.65:0.87)
                let silence=mean(\.level,i-2,i,typical)<0.27 ? 1.7:0
                // A quiet passage, or one just before OUT, leaves the new
                // record nothing to mix with.
                let quiet=2.4*max(0,0.6-min(mean(\.level,i-2,i,typical),mean(\.level,i,j,typical)))
                strength=edge+1.6*change+hook+0.3*rhythm-wait-silence-quiet+(vocalStarts.contains(i) ? 1.8:0)
                label=voice>0.36 ? (low<0.6 ? "vocal break":"last vocal"):change>0.45 ? "bass break":"end of a phrase"
            }else{
                let pickup=mean(\.level,i,j,typical)
                let empty=pickup<0.16 ? 0.8:0
                let accent=(drop ? 1.55:0)+(phrase ? 0.64:0)+0.9*lift
                let drive=0.60*min(kick,1)+0.52*min(landing,1)+0.35*min(level,1)
                let delay=0.8*bars[j].time/t.duration
                strength=accent+drive+0.24*rhythm-empty-delay-3.5*voice
                label=drop ? "drop":kick>0.72 ? "drums":"start of a phrase"
            }
            let edge=Edge(start:start,strength:strength,voice:voice,drums:rhythm,bass:low,drop:lift,label:label)
            result.append(edge)
            if exit ? start>=late:bars[j].time<=0.4*t.duration {usual.append(edge)}
        }
        return Array((usual.isEmpty ? result:usual).sorted{$0.strength>$1.strength}.prefix(10))
    }

    static func plan(_ a:Track,_ m:Match,after:Double,bars n:Int=2,lead:Double=4)->Handoff? {
        plans(a,m,after:after,bars:n,lead:lead,limit:1).first
    }
    // Best first. Each one is at least four bars away from the others on one
    // of the records, so that another idea sounds like another idea.
    static func plans(_ a:Track,_ m:Match,after:Double,bars n:Int,lead:Double,limit:Int=4)->[Handoff] {
        let b=m.track
        guard m.sync,CuePlan.lengths.contains(n) else{return []}
        let exits=edges(a,Arrangement(a),n,exit:true,after:after+lead)
        let entries=edges(b,Arrangement(b),n,exit:false,after:0)
        var found=[(Edge,Edge,Double)]()
        for x in exits {
            for y in entries {
                let clash=1.6*min(x.voice,y.voice)+0.45*min(x.bass,y.bass)
                let space=x.voice*min(1,y.drums)*0.45
                let score=x.strength+y.strength+space-clash
                found.append((x,y,score))
            }
        }
        found.sort{$0.2>$1.2}
        var picks=[(Edge,Edge,Double)]()
        for f in found where picks.count<limit && f.2>found[0].2-3 {
            if picks.allSatisfy({abs($0.0.start-f.0.start)>3.9*a.bar || abs($0.1.start-f.1.start)>3.9*b.bar}) {picks.append(f)}
        }
        return picks.map{build(a,m,n,$0.0,$0.1,$0.2)}
    }
    private static func build(_ a:Track,_ m:Match,_ n:Int,_ x:Edge,_ y:Edge,_ fit:Double)->Handoff {
        let b=m.track
        var marks=PairCues(out:x.start,entry:y.start,bridgeBars:n,blendBars:n)
        let stems=a.stems != nil && b.stems != nil && TransitionMode.bridge.canCompose(a,b)
        let voice=x.voice>0.32 && y.voice<0.39
        let action:String
        if stems {
            let bringKick=y.drums>0.22
            marks.layers=StemLayers(voice:voice,hats:true,drums:true,bass:true,loop:voice && bringKick)
            func fx(_ kind:BreakKind,_ length:Double,_ depth:Double,_ target:BreakTarget)->BreakSlot {
                BreakSlot(kind:kind,beats:min(Double(n*4),length),amount:depth,target:target)
            }
            if voice && y.drop>0.26 {
                marks.breakdown=[fx(.stutter,4,0.80,.voice),fx(.riser,6,0.43,.mix),fx(.gap,0.5,0.96,.mix)]
                action="Vocal stutter + half-beat gap"
            }else if voice {
                marks.breakdown=[fx(.echo,6,0.66,.voice),fx(.bloom,4,0.41,.voice),fx(.riser,4,0.32,.mix)]
                action="Vocal echo + reverb"
            }else{
                marks.breakdown=[fx(.echo,4,0.58,.record),fx(.bloom,4,0.35,.record),fx(.riser,4,0.30,.mix)]
                action="Hats + echo freeze"
            }
        }else{
            marks.effect=y.drop>0.38 ? .roll:.echo
            marks.intensity=0.55
            action=y.drop>0.38 ? "Percussion roll":"Echo exit"
        }
        let reason="Out on the "+x.label+", in on the "+y.label+"  ·  "+action
        return Handoff(match:m,cues:marks,mode:stems ? .bridge:.auto,reason:reason,
                       score:Double(m.score)+fit*2.7+(stems ? 2:0))
    }

    static func best(_ a:Track,_ choices:[Match],after:Double,bars:Int,lead:Double)->Handoff? {
        let available=choices.filter{$0.sync}.prefix(8)
        return available.compactMap{plan(a,$0,after:after,bars:bars,lead:lead)}.max{$0.score<$1.score}
    }
}
