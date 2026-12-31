import Foundation

// Chooses where one record leaves and the next arrives, by the mixing rule
// book. A place that breaks a must rule is never offered. The scores only
// choose between places that pass.
struct Handoff {
    let match:Match
    let cues:PairCues
    let mode:TransitionMode
    let reason:String
    let score:Double
    // False when no clean place exists and an effect covers the change.
    let clean:Bool

    private struct Exit {
        let bar,length,place:Int
        let score:Double
        let returns:Bool
        let label:String
    }
    private struct Landing {
        let bar:Int
        let score:Double
        let drop:Bool
    }
    private struct Idea {
        let x:Exit,y:Landing
        let score:Double
    }

    // Stay until the record has had its moment, best in its second half.
    private static func patience(_ r:Reading,_ bar:Int)->Double {
        let f=r.time(bar)/r.track.duration
        var score = f<0.5 ? -4*(0.5-f):f>0.9 ? -4*(f-0.9):0
        if f<0.4 {score-=2}
        if r.map.sections.contains(where:{$0.label=="Drop" && $0.start+4*r.track.bar<=r.time(bar)}) {score+=1.2}
        return score
    }
    // Rules 1 and 4: inside a break, with a phrase at its start or its end.
    private static func exits(_ r:Reading,_ lengths:[Int],after:Double)->[Exit] {
        var result=[Exit]()
        for rest in Rest.find(r) {
            // Two bars only when four do not fit, four only when eight do not.
            for group in lengths.count>1 ? [[8,16],[4],[2]]:[lengths] {
                var found=[Exit]()
                for n in group where rest.to-rest.from>=n {
                    for i in rest.from...(rest.to-n) {
                        let j=i+n,start=r.time(i)
                        guard start>=after,start>=0.2*r.track.duration,r.time(j)+0.22<r.track.duration else{continue}
                        let edge=n<4 ? r.phrase(j):max(r.phrase(i),r.phrase(j))
                        guard edge>0,r.mean(r.bass,i,j)<0.36,r.mean(r.level,i,j)>0.15 else{continue}
                        let returns=j==rest.to && !rest.ending
                        var score=edge+patience(r,i)+(rest.ending ? -1.5:0)+(returns ? 0.8:0)+(i==rest.from ? 0.4:0)
                        score+=n==8 ? 1:n==16 ? 0.6:0
                        // Do not cut a singer off.
                        if r.sings(4*j-2,4*j) && r.sings(4*j,4*j+2) {score-=0.8}
                        let sung=r.sings(4*i,4*j)
                        found.append(Exit(bar:i,length:n,place:rest.from,score:score,returns:returns,
                                          label:rest.ending ? "the drums-only ending":sung ? "the vocal break":"the break"))
                    }
                }
                result+=found
                if !found.isEmpty {break}
            }
        }
        return result
    }
    // Rule 8: nothing clean, so leave over the last two bars of a phrase.
    private static func cuts(_ r:Reading,after:Double)->[Exit] {
        guard r.count>8 else{return []}
        return (8..<r.count).compactMap{j in
            let i=j-2,edge=r.phrase(j)
            guard edge>0,r.time(i)>=after,r.time(i)>=0.2*r.track.duration,r.time(j)+0.22<r.track.duration,
                  r.mean(r.level,i,j)>0.15 else{return nil}
            let quiet=r.checked && !r.sings(4*i,4*j)
            let cut=r.sings(4*j-2,4*j) && r.sings(4*j,4*j+2)
            let score=edge+patience(r,i)+(quiet ? 0.6:0)+(r.map.changes.contains(j) ? 0.8:0)-(cut ? 0.8:0)
            return Exit(bar:i,length:2,place:j,score:score,returns:false,label:quiet ? "":"voice")
        }
    }
    // Rules 4 and 6: the new record is complete on the first beat of a phrase.
    private static func landings(_ r:Reading)->[Landing] {
        guard r.count>18 else{return []}
        return (2..<(r.count-16)).compactMap{l in
            let edge=r.phrase(l),f=r.time(l)/r.track.duration
            guard edge>0,f<=0.6,min(r.bass[l],r.bass[l+1])>0.4,min(r.drums[l],r.drums[l+1])>0.4,
                  r.mean(r.bass,l,l+4)>0.6,r.mean(r.drums,l,l+4)>0.6 else{return nil}
            let drop=r.mean(r.bass,l-2,l)<0.42 && r.mean(r.bass,l,l+2)>0.65
            return Landing(bar:l,score:edge+(drop ? 2.2:0)-0.8*f-(f>0.45 ? 2:0),drop:drop)
        }
    }

    // Best first. Each idea leaves from a different break for as long as there
    // is one, and moves where the new record comes in too.
    static func plans(_ a:Track,_ m:Match,after:Double,bars wanted:Int?=nil,lead:Double,limit:Int=6)->[Handoff] {
        plans(Reading(a),m,after:after,bars:wanted,lead:lead,limit:limit)
    }
    static func plans(_ x:Reading,_ m:Match,after:Double,bars wanted:Int?=nil,lead:Double,limit:Int=6)->[Handoff] {
        guard m.sync else{return []}
        let y=Reading(m.track),arrivals=landings(y)
        guard !arrivals.isEmpty else{return []}
        let melody=keysFit(x.track,m.track) ? 0.3:-0.3
        func ideas(_ exits:[Exit])->[Idea] {
            var result=[Idea]()
            for e in exits {
                for l in arrivals {
                    let i=l.bar-e.length
                    guard i>=0,!Reading.clash(x,4*e.bar,y,4*i,4*e.length) else{continue}
                    var score=e.score+l.score+(e.returns && l.drop ? 1.5:0)
                    // Someone has to keep the floor moving.
                    let busy=max(x.mean(x.drums,e.bar,e.bar+e.length),y.mean(y.drums,i,l.bar))
                    score+=busy>0.5 ? 0.6:-1.2
                    if y.mean(y.level,i,l.bar)>0.5 {score+=melody}
                    result.append(Idea(x:e,y:l,score:score))
                }
            }
            return result
        }
        var clean=true
        var found=[Idea]()
        if let n=wanted {found=ideas(exits(x,[n],after:after+lead))}
        if found.isEmpty {found=ideas(exits(x,[8,16,4,2],after:after+lead))}
        if found.isEmpty {clean=false;found=ideas(cuts(x,after:after+lead))}
        var picks=[Idea](),result=[Handoff]()
        while result.count<limit,!found.isEmpty {
            func worth(_ f:Idea)->Double {
                var value=f.score
                for p in picks {
                    let sameExit=clean ? p.x.place==f.x.place:abs(p.x.place-f.x.place)<8
                    if sameExit {value-=100}
                    if abs(p.y.bar-f.y.bar)<4 {value-=1.5}
                }
                return value
            }
            let values=found.map(worth)
            let k=values.indices.max(by:{values[$0]<values[$1]})!
            let pick=found.remove(at:k)
            guard let h=build(x,y,m,pick,clean:clean,index:result.count) else{continue}
            picks.append(pick);result.append(h)
            // Without another break, the landing may still move.
            found.removeAll{abs($0.x.bar-pick.x.bar)<4 && abs($0.y.bar-pick.y.bar)<4}
        }
        return result
    }
    private static func build(_ x:Reading,_ y:Reading,_ m:Match,_ idea:Idea,clean:Bool,index:Int)->Handoff? {
        let n=idea.x.length,a=x.track,b=m.track
        var marks=PairCues(out:x.time(idea.x.bar),entry:y.time(idea.y.bar-n),bridgeBars:n,blendBars:n)
        var mode=TransitionMode.blend
        let arrival=idea.y.drop ? "the drop":"a full beat"
        var reason:String
        if clean {
            marks.effect = .clean
            reason="Out in "+idea.x.label+", in on "+arrival+" · \(n) bars"
        } else {
            let name:String
            if x.checked && y.checked && TransitionMode.bridge.canCompose(a,b) {
                // The stem mix drops A's bass and voice at OUT, and holds back
                // the rest of B. The effect covers the join.
                mode = .bridge
                marks.layers=StemLayers(voice:false,hats:true,drums:true,bass:true)
                let kind:BreakKind=(idea.x.label=="voice") == (index%2==0) ? .echo:.spinback
                var slot=kind.defaults
                slot.target = .record
                marks.breakdown=[slot]
                name=kind == .echo ? "an echo":"a spinback"
            } else {
                marks.effect = .echo
                name="an echo"
            }
            reason="No clean break, so "+name+" takes you out, in on "+arrival
        }
        if !(x.checked && y.checked) {reason+=" · Vocals not checked"}
        // The schedule must keep these points exactly, or the rules no longer hold.
        let p=CuePlan(a,m,mode,marks)
        guard p.bars==n,abs(p.out-marks.out!)<0.001,abs(p.entry-marks.entry!)<0.001 else{return nil}
        return Handoff(match:m,cues:marks,mode:mode,reason:reason,
                       score:Double(m.score)+idea.score*2.7+(clean ? 25:0),clean:clean)
    }
    // The same or a neighbouring Camelot number.
    private static func keysFit(_ a:Track,_ b:Track)->Bool {
        func place(_ t:Track)->Int {
            let n=Int(t.tone)
            return (n>=12 ? n-12+9:n)*7%12
        }
        let gap=abs(place(a)-place(b))
        return min(gap,12-gap)<=1
    }

    static func plan(_ a:Track,_ m:Match,after:Double,bars:Int?=nil,lead:Double=4)->Handoff? {
        plans(a,m,after:after,bars:bars,lead:lead,limit:1).first
    }
    // Partners whose singing is known come first. The others are guesses.
    static func best(_ a:Track,_ choices:[Match],after:Double,bars:Int?=nil,lead:Double)->Handoff? {
        let steady=choices.filter{$0.sync},x=Reading(a)
        for group in [steady.filter{$0.track.stems != nil},steady.filter{$0.track.stems==nil}] {
            let found=group.prefix(10).compactMap{plans(x,$0,after:after,bars:bars,lead:lead,limit:1).first}
            if let h=found.max(by:{$0.score<$1.score}) {return h}
        }
        return nil
    }
}
