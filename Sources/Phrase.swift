import Foundation
struct Stems: Codable {
    let vocals,drums,bass:[Float]
    func level(_ values:[Float],_ from:Double,_ to:Double) -> Double {
        let a=min(values.count,max(0,Int(from*4)))
        let b=min(values.count,max(a+1,Int(to*4)))
        return Double(values[a..<b].reduce(0,+))/Double(max(1,b-a))
    }
}
struct Bar: Codable {
    let time,level,low,hit,offset: Double
    var change=0.0
}
struct Grid: Codable {
    let samples:Data
    let bars:[Bar]
    let phase:Int
    static func analyse(_ signal:Data, _ bpm:Double,_ cue:Double,_ duration:Double) -> Grid {
        let beat=60/bpm
        var bars=[Bar]()
        for bar in 0..<max(0,Int((duration-cue)/(beat*4))) {
            let start=cue+Double(bar)*beat*4
            let first=Int(start*40),end=Int((start+beat*4)*40)
            var sums=[Double](repeating:0,count:4)
            for j in first..<end {
                for i in 0..<4 {sums[i]+=Double(signal[j*4+i])}
            }
            let scale=Double(end-first)*255
            let offset=localShift(signal,start,beat)
            bars.append(Bar(time:start,level:(sums[0]+sums[1]+sums[2])/(3*scale),low:sums[0]/scale,hit:sums[3]/scale,offset:offset))
        }
        var score=[0.001,0.0,0.0,0.0]
        for i in bars.indices where i>=2 && i+1<bars.count {
            let a=bars[i-2],b=bars[i-1],c=bars[i],d=bars[i+1]
            let change=abs(a.level+b.level-c.level-d.level)+abs(a.low+b.low-c.low-d.low)+abs(a.hit+b.hit-c.hit-d.hit)
            bars[i].change=change
            score[i%4]+=change
        }
        return Grid(samples:signal,bars:bars,phase:score.firstIndex(of:score.max()!)!)
    }
    private static func localShift(_ signal:Data,_ start:Double,_ beat:Double)->Double {
        var best = -1.0,shift = 0
        for delta in -4...4 {
            var value=0.0
            for k in -4..<12 {
                let j=Int(((start+Double(k)*beat)*40).rounded())+delta
                if j>0 && (j+1)*4+3<signal.count {
                    value+=Double(signal[j*4+3])+0.4*(Double(signal[j*4-1])+Double(signal[j*4+7]))
                }
            }
            value*=1-0.045*Double(abs(delta))
            if value>best {best=value;shift=delta}
        }
        return Double(shift)/40
    }
}
