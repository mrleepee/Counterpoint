import Foundation

struct Blend {
    let start,entry:Double
    let count:Int
    let quality:Double
    let risk:Double?
    let options:Int
    var vocalBreak=false
    var locked:Bool {count>0}
    var label:String {locked ? "\(count) bars":"3 s fade"}
    static func make(_ a:Track,_ b:Track,allowed:Bool)->Blend {
        let fallback=Blend(start:max(0,a.duration-3.3),entry:0,count:0,quality:0.45,risk:nil,options:0)
        guard allowed, let x=a.grid,let y=b.grid else{return fallback}
        if let quick=QuickMix.plan(a,b) {return quick}
        let barA=240/a.bpm,barB=240/b.bpm
        var choice=fallback, best = -Double.infinity, options=0
        for n in [8,4] {
            let lower=max(0,x.bars.count-n-min(24,x.bars.count/3))
            let upper=x.bars.count-n
            guard upper>=lower,y.bars.count>=n+2 else {continue}
            for i in lower...upper where i%4==x.phase || i==upper {
                let t=max(0,x.bars[i].time+x.bars[i].offset)
                let tail=a.duration-t-Double(n)*barA
                guard tail>=0.2 else {continue}
                for j in 0...min(12,y.bars.count-n-2) where j%4==y.phase || j==0 {
                    let u=max(0,y.bars[j].time+y.bars[j].offset)
                    guard u+Double(n)*barB/0.7<b.duration else {continue}
                    let stats=compare(a,b,i,j,n)
                    let edge=min(1,x.bars[i].change+y.bars[j].change)
                    let penalty=0.009*tail+0.009*u+(n==4 ? 0.09:0)+(i%4==x.phase ? 0:0.12)
                    let score=stats.fit+edge*0.11-penalty
                    options+=1
                    if score>best {
                        best=score
                        choice=Blend(start:t,entry:u,count:n,quality:stats.fit,risk:stats.risk,options:0)
                    }
                }
            }
        }
        if !choice.locked {return fallback}
        return Blend(start:choice.start,entry:choice.entry,count:choice.count,quality:choice.quality,risk:choice.risk,options:options)
    }
    private static func compare(_ a:Track,_ b:Track,_ i:Int,_ j:Int,_ n:Int)->(fit:Double,risk:Double?) {
        let x=a.grid!.bars,y=b.grid!.bars
        var distance=0.0,clash=0.0
        for k in 0..<n {
            let l=x[i+k],r=y[j+k]
            distance+=abs(l.level-r.level)+0.6*abs(l.hit-r.hit)
            distance+=abs(l.offset-x[i].offset)+abs(r.offset-y[j].offset)
            if l.level<0.13 || r.level<0.13 {distance+=0.48}
            if let s=a.stems,let t=b.stems {
                let v=s.level(s.vocals,l.time,l.time+240/a.bpm)
                let w=t.level(t.vocals,r.time,r.time+240/b.bpm)
                clash+=min(1,v/0.25)*min(1,w/0.25)
                let kick=s.level(s.drums,l.time,l.time+240/a.bpm)+t.level(t.drums,r.time,r.time+240/b.bpm)
                if kick<0.12 {distance+=0.15}
            }
        }
        let risk:Double? = a.stems != nil && b.stems != nil ? clash/Double(n):nil
        return (max(0,1-distance/Double(n)-0.85*(risk ?? 0)),risk)
    }
}

// Look at the first two bars of a bass withdrawal. Give the incoming
// kick a clean lane, avoiding a second voice on top of a sung break.
enum QuickMix {
    struct Window {
        let time,bass,drums,vocal,level:Double
    }
    static func bars(_ t:Track)->[Window] {
        guard let grid=t.grid else{return []}
        let n=Int((t.duration-t.downbeat)/t.bar)
        guard n>0 else{return []}
        return (0..<n).map { j in
            let time=t.downbeat+Double(j)*t.bar
            let k=min(grid.bars.count-1,max(0,Int(((time-t.cue)/t.bar).rounded())))
            let bar=k>=0 ? grid.bars[k]:nil
            if let s=t.stems {
                return Window(time:time,bass:s.level(s.bass,time,time+t.bar),drums:s.level(s.drums,time,time+t.bar),vocal:s.level(s.vocals,time,time+t.bar),level:bar?.level ?? 0)
            }
            return Window(time:time,bass:bar?.low ?? 0,drums:bar?.hit ?? 0,vocal:0,level:bar?.level ?? 0)
        }
    }
    static func plan(_ a:Track,_ b:Track,after:Double=0,near:Double?=nil)->Blend? {
        let x=bars(a),y=bars(b)
        guard x.count>=4,y.count>=5 else{return nil}
        let floorTime=max(after,min(a.duration*0.42,32*a.bar))
        let common=max(0.001,x.map{$0.bass}.sorted()[x.count*3/4])
        var best = -Double.infinity, exit=0, vocal=false
        for i in 1..<(x.count-2) where x[i].time>=floorTime {
            let t=x[i].time
            let bass=(x[i].bass+x[i+1].bass)*0.5
            let previous=x[max(0,i-3)..<i].map{$0.bass}.max() ?? 0
            let voice=(x[i].vocal+x[i+1].vocal)*0.5
            let live=voice>0.102 && a.stems != nil
            let cut=bass<common*0.42 && previous>common*0.64
            let inBreak=live && bass<common*0.38 && (i%4==0 || x[i-1].vocal<0.09)
            let obvious=live && (cut || inBreak)
            let drop=min(1,max(0,(previous-bass)/common))
            let whereInTrack=near.map{-abs($0-t)/a.bar*0.19} ?? (0.6*t/a.duration)
            let score=(obvious ? 4.0:cut ? 1.65:0.0)+drop+whereInTrack
                + (live ? min(0.5,voice):0) + (i%4==0 ? 0.21:0)
                - (x[i].level<0.08 && !live ? 1.5:0) - (x[i-1].bass<common*0.45 ? 0.5:0)
            if score>best {best=score;exit=i;vocal=obvious}
        }
        guard best.isFinite else{return nil}
        var cost = -Double.infinity, entry=0
        for j in 0...min(48,y.count-5) {
            let window=y[j..<(j+3)]
            let voice=window.map{$0.vocal}.max() ?? 0
            let drums=window.map{$0.drums}.min() ?? 0
            let bass=window.map{$0.bass}.min() ?? 0
            let fit=min(1,drums*3)+min(0.68,bass*2.7)-min(1.7,voice*5)
                + (j%4==0 ? 0.27:0) - 0.013*Double(j)
            if fit>cost {entry=j;cost=fit}
        }
        let risk=a.stems != nil && b.stems != nil ? min(1,min(x[exit].vocal,y[entry].vocal)*4):nil
        return Blend(start:x[exit].time,entry:y[entry].time,count:2,quality:min(1,max(0.2,0.54+0.19*cost+(vocal ? 0.12:0))),risk:risk,options:x.count,vocalBreak:vocal)
    }
}
