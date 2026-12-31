import Foundation

// One record measured in bars and beats, for the checks in the rule book.
// Bass, drums and level are relative to the busy parts of the same record.
struct Reading {
    let track:Track
    let map:Arrangement
    let bass,drums,level:[Double]
    let sings:[Bool]
    // False without stems. Nobody can say then where the singing is.
    let checked:Bool
    var count:Int {bass.count}
    var beat:Double {track.bar/4}

    init(_ t:Track,_ given:Arrangement?=nil) {
        let map=given ?? Arrangement(t),bars=map.bars
        self.track=t;self.map=map
        func relative(_ key:KeyPath<QuickMix.Window,Double>,_ floor:Double)->[Double] {
            guard !bars.isEmpty else{return []}
            let top=max(floor,bars.map{$0[keyPath:key]}.sorted()[bars.count*3/4])
            return bars.map{min(1.4,$0[keyPath:key]/top)}
        }
        bass=relative(\.bass,t.stems==nil ? 0.02:0.04)
        drums=relative(\.drums,t.stems==nil ? 0.02:0.04)
        level=relative(\.level,0.02)
        checked=t.stems != nil
        guard let s=t.stems else{sings=[];return}
        // Separation leaves a faint residue, so a fixed floor is needed too.
        let gate=max(0.05,0.22*map.voiceScale),beat=t.bar/4
        sings=(0..<bars.count*4).map{k in
            let from=t.downbeat+Double(k)*beat
            let a=min(s.vocals.count,max(0,Int(from*4))),b=min(s.vocals.count,max(a+1,Int(ceil((from+beat)*4))))
            return a<b && Double(s.vocals[a..<b].max()!)>gate
        }
    }
    func mean(_ values:[Double],_ from:Int,_ to:Int)->Double {
        let a=max(0,from),b=min(values.count,to)
        return a<b ? values[a..<b].reduce(0,+)/Double(b-a):0
    }
    func time(_ bar:Int)->Double {track.downbeat+Double(bar)*track.bar}
    func beatIndex(_ time:Double)->Int {Int(((time-track.downbeat)/beat).rounded())}
    func sings(_ from:Int,_ to:Int)->Bool {
        let a=max(0,from),b=min(sings.count,to)
        return a<b && sings[a..<b].contains(true)
    }
    // How firmly a phrase starts here. Eight bars, or four if the track itself
    // changes there. An edit can move the phrases, so a bass change counts too.
    func phrase(_ i:Int)->Double {
        let step=((i-map.phase)%8+8)%8
        if step==0 {return 1}
        guard map.changes.contains(i) else{return 0}
        if step==4 {return 0.75}
        return abs(mean(bass,i-4,i)-mean(bass,i,i+4))>0.45 ? 0.6:0
    }
    // Neither record may sing within a beat of the other.
    static func clash(_ a:Reading,_ from:Int,_ b:Reading,_ entry:Int,_ beats:Int)->Bool {
        guard a.checked && b.checked else{return false}
        for k in 0..<max(0,beats) where a.sings(from+k,from+k+1) {
            if b.sings(entry+max(0,k-1),entry+min(beats,k+2)) {return true}
        }
        return false
    }
}

// A stretch without bass, between two bars. An ending has no bass after it.
struct Rest {
    let from,to:Int
    let ending:Bool
    static func find(_ r:Reading)->[Rest] {
        var result=[Rest](),i=0
        while i<r.count {
            guard r.bass[i]<0.6 else{i+=1;continue}
            var j=i
            while j<r.count && r.bass[j]<0.6 {j+=1}
            // Bass that has not played yet cannot have dropped out.
            if r.bass[..<i].filter({$0>=0.6}).count>=8 {
                result.append(Rest(from:i,to:j,ending:r.bass[j...].filter{$0>=0.6}.count<4))
            }
            i=j
        }
        return result
    }
}
