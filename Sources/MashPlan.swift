import Foundation

struct MashBank {
    let tracks:[Track]
    let bpm:Double
    let frames:Int
    let candidates:[MashLoop]
    static func build(_ input:[Track],stop:()->Bool,progress:(String)->Void)throws->MashBank {
        guard (2...5).contains(input.count),Set(input.map{$0.id}).count==input.count else{
            throw MashError.message("Choose two to five different tracks.")
        }
        for t in input {
            guard t.bpm.isFinite,(65...190).contains(t.bpm),t.confidence>=0.42,t.solco?.tempo != "dynamic",t.duration>t.downbeat+8*t.bar else{
                throw MashError.message(t.title+" needs a steadier grid with at least eight bars. Try another track.")
            }
        }
        let speeds=input.map{$0.bpm}.sorted()
        let center=(speeds[(input.count-1)/2]+speeds[input.count/2])*0.5
        let tempo=(center*10).rounded()/10
        guard speeds.allSatisfy({abs(tempo/$0-1)<=0.15}) else{
            throw MashError.message("Choose closer tempos. One record needs more than 15% stretch at the median tempo.")
        }
        let frames=Int((48000*8*240/tempo).rounded())
        var loops=[MashLoop](),tracks=input
        for (i,var t) in input.enumerated() {
            if stop(){throw CancellationError()}
            let step="\(i+1) of \(input.count)  ·  "+t.title
            try autoreleasepool {
                var data=StemCache.parts(t,seconds:t.duration)
                if data==nil {
                    guard StemScan.enabled else{throw MashError.message("Missing stems for "+t.title+". Install the StemDeck six-stem model and uv on this Mac.")}
                    progress("Separating "+step+"  ·  This can take several minutes")
                    t.stems=try StemScan.analyse(t,stop:stop)
                    data=StemCache.parts(t,seconds:t.duration)
                } else if t.stems==nil {t.stems=StemScan.precomputed(t)}
                guard let data else{throw MashError.message("No usable stems for "+t.title)}
                if stop(){throw CancellationError()}
                progress("Finding phrases "+step)
                tracks[i]=t
                let sound=try Audio(t.url)
                try withExtendedLifetime(sound) {
                    let clip=sound.clip(t)
                    try StemCache.withParts(data){parts in
                        let survey=MashSurvey(t,clip,parts)
                        loops+=try survey.candidates(i,clip,parts,frames,stop:stop)
                    }
                }
            }
        }
        return MashBank(tracks:tracks,bpm:tempo,frames:frames,candidates:loops)
    }
    func assign(take:Int,previous:[MashLoop]=[])throws->[MashLoop] {
        let instrumental = !candidates.contains{$0.role == .voice}
        let roles:[MashRole]=[.drums,.bass,.tops,.music,instrumental ? .percussion:.voice]
        let groups=roles.map{r in candidates.filter{$0.role==r}}
        var best = -Double.infinity, result=[MashLoop]()
        var selected=[MashLoop](),counts=[Int](repeating:0,count:tracks.count)
        func search(_ depth:Int,_ score:Double) {
            let remaining=5-depth
            guard counts.filter({$0==0}).count<=remaining else{return}
            if remaining==0 {
                if score>best {best=score;result=selected}
                return
            }
            for item in groups[depth] {
                let index=item.source
                if counts[index]>=(4+tracks.count)/tracks.count {continue}
                var quality=item.score
                if depth==2 && selected[0].source==index {quality-=0.28}
                if depth==3 {quality+=0.32*item.harmony(selected[1])}
                if depth==4 && !instrumental {
                    quality+=0.23*item.harmony(selected[1])+0.21*item.harmony(selected[3])
                }
                if previous.count==5 && previous[depth].source==index {
                    quality-=previous[depth].time==item.time ? 0.20:0.06
                }
                if take>0 {quality+=0.055*sin(Double((take+7)*(depth+2)*(index+3))+item.time)}
                counts[index]+=1;selected.append(item)
                search(depth+1,score+quality)
                selected.removeLast();counts[index]-=1
            }
        }
        search(0,0)
        if result.isEmpty {
            let missing=roles.filter{r in !candidates.contains{$0.role==r}}.map{$0.name}
            let reason=missing.isEmpty ? "Every track needs a distinct usable part.":"Missing a strong part for "+missing.joined(separator:", ")+"."
            throw MashError.message(reason+" Try changing one record.")
        }
        return result
    }
}
