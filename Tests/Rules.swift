import Foundation

// Check the rule book on every steady pair of the owner's own library, and
// optionally render a few to judge by ear. Reads the crate, never writes it.
// The limits are measured again here from the raw stem curves.
@main struct Rules {
    static func main()throws {
        let tracks=Crate.read().tracks.compactMap{t->Track? in
            var t=t
            t.stems=StemScan.precomputed(t) ?? t.stems
            return t.stems==nil ? nil:t
        }
        let readings=tracks.map{Reading($0)}
        var pairs=0,none=0,effects=0,broken=0,exits=[Int](),lengths=[Int:Int](),places=[Double]()
        var clean=[(Track,Handoff,Int)](),covered=[(Track,Handoff,Int)]()
        for (i,a) in tracks.enumerated() {
            for (j,b) in tracks.enumerated() where i != j {
                let m=Match(a,b,.hold,[])
                guard m.sync else{continue}
                pairs+=1
                let ideas=Handoff.plans(readings[i],m,after:0,lead:2)
                guard let first=ideas.first else{none+=1;continue}
                if !first.clean {effects+=1}
                exits.append(Set(ideas.map{$0.cues.out!}).count)
                for (k,h) in ideas.enumerated() {
                    let p=CuePlan(a,m,h.mode,h.cues)
                    if let wrong=fault(a,readings[i],b,readings[j],p,h) {broken+=1;if broken<=10 {print("BROKEN",wrong,p.out,p.entry,p.bars)}}
                    if h.clean {lengths[p.bars,default:0]+=1}
                    if k==0 {places.append(p.out/a.duration)}
                    if k<2 {if h.clean {clean.append((a,h,k))} else{covered.append((a,h,k))}}
                }
            }
        }
        print("tracks",tracks.count,"pairs",pairs,"clean",pairs-none-effects,"effect",effects,"nothing",none)
        print("clean ideas by bars",lengths.sorted{$0.key<$1.key}.map{"\($0.key):\($0.value)"}.joined(separator:" "))
        print("pairs with one place to leave",exits.filter{$0==1}.count,"two or more",exits.filter{$0>1}.count)
        let order=places.sorted()
        if !order.isEmpty {print("first idea leaves at",[0.1,0.5,0.9].map{String(format:"%.0f%%",100*order[Int(Double(order.count-1)*$0)])})}
        // How much of each record counts as singing, to spot a bad threshold.
        let sung=readings.map{r in Double(r.sings.filter{$0}.count)/Double(max(1,r.sings.count))}.sorted()
        if !sung.isEmpty {print("singing share",[0,0.25,0.5,0.75,1].map{String(format:"%.2f",sung[Int(Double(sung.count-1)*$0)])})}
        print("breaks per track",readings.map{r in Rest.find(r).filter{!$0.ending && $0.to-$0.from>=4}.count}.sorted())
        precondition(broken==0,"\(broken) suggestions break a rule")
        print("PASS every suggestion keeps the must rules")
        guard CommandLine.arguments.count>1 else{return}
        let folder=URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        // Four clean ones between different records, then one with an effect.
        var used=Set<URL>(),picks=[(Track,Handoff,Int)]()
        for list in [clean,covered] {
            let goal=picks.count+(list.first?.1.clean==true ? 4:1)
            for item in list.filter({$0.2==0}).sorted(by:{$0.1.score>$1.1.score}) where picks.count<goal {
                guard used.isDisjoint(with:[item.0.id,item.1.match.id]) else{continue}
                used.formUnion([item.0.id,item.1.match.id]);picks.append(item)
            }
        }
        // The second idea of the first pair, to compare.
        if let first=picks.first,let other=clean.first(where:{$0.2==1 && $0.0.id==first.0.id && $0.1.match.id==first.1.match.id}) {picks.insert(other,at:1)}
        for (n,item) in picks.enumerated() {
            let (a,h,_)=item,b=h.match.track
            let source=try Audio(a.id)
            let made=try Prepared(a,h.match,source,mode:h.mode,settings:h.cues)
            func plain(_ s:String)->String {s.components(separatedBy:CharacterSet(charactersIn:"/:")).joined(separator:"-")}
            let name="\(n+1) "+plain(a.title)+" into "+plain(b.title)+(item.2==1 ? " (another idea)":"")+".m4a"
            try Bounce.excerpt(a,b,source,made,to:folder.appendingPathComponent(name),lead:24,tail:24,format:.aac)
            print("clip",n+1,h.reason,"change starts at",String(format:"%.0f s",min(24,made.start)))
        }
    }
    static func fault(_ a:Track,_ x:Reading,_ b:Track,_ y:Reading,_ p:CuePlan,_ h:Handoff)->String? {
        let s=a.stems!,t=b.stems!
        if abs(a.bpm/b.bpm-1)>0.0501 {return "tempo"}
        // Quarter-second readings, straight across both records.
        let steps=Int((p.clear-p.out)*4)
        let low=max(0.05,0.22*x.map.voiceScale),high=max(0.05,0.22*y.map.voiceScale)
        for k in 0..<steps {
            let u=Double(k)/4,v=p.entry+u*a.bpm/b.bpm
            let i=Int((p.out+u)*4),j=Int(v*4)
            if i<s.vocals.count,j<t.vocals.count,Double(s.vocals[i])>low*1.02,Double(t.vocals[j])>high*1.02,
               u>0.3,v<p.full-0.3 {return "two vocals"}
        }
        if h.clean && s.level(s.bass,p.out,p.clear)>0.45*x.map.bassScale {return "bass"}
        if t.level(t.bass,p.full,p.full+4*b.bar)<0.4*y.map.bassScale {return "no bass on arrival"}
        let bars=(p.full-b.downbeat)/b.bar
        if abs(bars-bars.rounded())>0.01 || y.phrase(Int(bars.rounded()))==0 {return "phrase"}
        if !h.clean && p.bars>2 {return "long effect"}
        return nil
    }
}
