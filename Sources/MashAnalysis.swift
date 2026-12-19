import Foundation

enum MashRole:Int,CaseIterable {
    case drums,bass,tops,music,voice,percussion
    var name:String {["Drums","Bass","Hi-hats","Music","Vocals","Percussion"][rawValue]}
    var target:Double {[0.32,0.26,0.14,0.28,0.22,0.18][rawValue]}
}
enum MashError:LocalizedError {
    case message(String)
    var errorDescription:String? {switch self {case .message(let text):return text}}
}
struct MashLoop {
    let source:Int,role:MashRole
    let time,score:Double
    let pitch:[Double]
    let audio:[Float]
    func harmony(_ other:MashLoop)->Double {
        zip(pitch,other.pitch).reduce(0){$0+$1.0*$1.1}
    }
}
struct MashSurvey {
    let track:Track,energy:[Float],count:Int
    init(_ t:Track,_ clip:CPClip,_ parts:CPParts) {
        track=t
        count=max(0,Int((t.duration-t.downbeat)/t.bar))
        var values=[Float](repeating:0,count:count*24)
        cpSurvey(clip,parts,t.downbeat,Int32(count*4),&values)
        energy=values
    }
    func strengths(_ role:MashRole)->[Double] {
        let scale=1/max(track.rms,0.0001)
        return (0..<(count*4)).map{Double(energy[6*$0+role.rawValue])*scale}
    }
    // Prefer changes which recur at the same place in an eight-bar phrase.
    func boundaries()->[Double] {
        var change=[Double](repeating:0,count:8)
        for k in 1..<count {
            for j in 0..<5 {
                let later=(0..<4).reduce(0.0){$0+Double(energy[k*24+$1*6+j])}
                let early=(0..<4).reduce(0.0){$0+Double(energy[(k-1)*24+$1*6+j])}
                change[k%8]+=abs(later-early)
            }
        }
        let maxValue=max(change.max() ?? 0,0.0001)
        return change.map{$0/maxValue}
    }
    func windows(_ role:MashRole,_ phase:[Double])->[(bar:Int,score:Double)] {
        guard count>=8 else{return []}
        let levels=strengths(role)
        let vocals=strengths(.voice)
        var options=[(bar:Int,score:Double)]()
        for bar in 0...(count-8) {
            let span=bar*4..<(bar*4+32)
            let group=levels[span]
            let avg=group.reduce(0,+)/32
            let active=Double(group.filter{$0>role.target*0.52}.count)/32
            if avg<role.target*0.27 || active<0.24 {continue}
            let varSum=group.reduce(0.0){$0+abs($1-avg)}/32
            let stable=1-min(1,varSum/max(0.001,avg))
            let strength=min(1.35,avg/role.target)
            var score=0.36*strength+0.32*active+0.17*stable+0.24*phase[bar%8]
            if role == .voice {
                let presence=track.solco.map{$0.vocals/100} ?? 0.6
                score=0.43*strength+0.2*active+0.23*phase[bar%8]+0.18*presence
                score+=min(0.13,0.45*varSum)
                if levels[bar*4] < 0.06 {score+=0.04}
            }
            if role == .music || role == .tops {
                score-=min(0.19,vocals[span].reduce(0,+)/52)
            }
            if role == .bass {
                score+=min(0.16,varSum*0.6)
            }
            options.append((bar,score))
        }
        return options.sorted{$0.score>$1.score}
    }
    func candidates(_ source:Int,_ clip:CPClip,_ parts:CPParts,_ frames:Int,stop:()->Bool)throws->[MashLoop] {
        let phase=boundaries()
        var loops=[MashLoop]()
        for role in MashRole.allCases {
            if stop(){throw CancellationError()}
            let ranked=windows(role,phase)
            guard let first=ranked.first else{continue}
            var picks=[first]
            if [.voice,.music,.bass].contains(role),let other=ranked.first(where:{abs($0.bar-first.bar)>=8 && $0.score>first.score*0.68}) {
                picks.append(other)
            }
            for pick in picks {
                let start=track.downbeat+Double(pick.bar)*track.bar
                var samples=[Float](repeating:0,count:2*frames)
                var pitch=[Double](repeating:0,count:12)
                let level=cpLoop(clip,parts,Int32(role.rawValue),start,Int32(frames),&samples,&pitch)
                guard level>0.008,level.isFinite,pitch.allSatisfy({$0.isFinite}) else{continue}
                loops.append(MashLoop(source:source,role:role,time:start,score:pick.score,pitch:pitch,audio:samples))
            }
        }
        return loops
    }
}
