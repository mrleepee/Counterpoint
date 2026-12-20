import Foundation

// Measure the actual level-matched stereo preview, not the source waveforms.
// Compare the overlap to neighbouring music and penalise a level hole,
// excessive low end or audible work from the preview limiter.
struct TakeScore {
    let style:MixStyle
    let penalty:Double

    init(_ item:Prepared,style:MixStyle,preferred:MixStyle?) {
        self.style=style
        let n=Int(comparisonFrames(item.ptr)),mix=Int(printFrames(item.ptr))
        var pcm=[Float](repeating:0,count:n*2)
        comparisonStereo(item.ptr,&pcm)
        let first=Int(comparisonLead(item.ptr)),last=first+mix
        var lowL=0.0,lowR=0.0,peaks=0
        var bed=Levels(),overlap=Levels()
        for i in stride(from:6000,to:n-13200,by:4) {
            let l=Double(pcm[2*i]),r=Double(pcm[2*i+1])
            lowL+=0.061*(l-lowL)
            lowR+=0.061*(r-lowR)
            let power=l*l+r*r,bass=lowL*lowL+lowR*lowR
            if i>=first && i<last {
                overlap.add(power,bass)
                if max(abs(l),abs(r))>0.83 {peaks+=1}
            } else {bed.add(power,bass)}
        }
        let body=abs(overlap.db-bed.db)
        let excess=max(0,overlap.bassDB-bed.bassDB-1)
        let cost=body+0.6*excess+100*Double(peaks)/max(1,overlap.count)
        penalty=(bed.count>2400 && overlap.count>2400 ? cost:0) - (style==preferred ? 0.8:0)
    }

    private struct Levels {
        var count=0.0,energy=0.0,bassEnergy=0.0
        mutating func add(_ power:Double,_ bass:Double){
            energy+=power;bassEnergy+=bass;count+=1
        }
        var db:Double {10*log10(1e-9+energy/max(1,count))}
        var bassDB:Double {10*log10(1e-9+bassEnergy/max(1,count))}
    }
}
