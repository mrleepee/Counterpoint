import SwiftUI

// A drag spans boundaries, so ending on the fifth downbeat selects four bars.
// Measure the duration against the same clock as the prepared audio.
struct BarBrush {
    let start:Double
    let count:Int
    let duration:Double
    init(_ a:Double,_ b:Double,bar:Double,snap:(Double)->Double) {
        let lo=max(0,min(a,b)),hi=max(0,max(a,b))
        start=max(0,snap(lo))
        let span=(hi-lo)/bar
        count=CuePlan.lengths.min{abs(Double($0)-span)<abs(Double($1)-span)} ?? 2
        duration=Double(count)*bar
    }
    func overlay(_ from:Double,_ span:Double,_ width:Double)->some View {
        let length=duration/span*width
        return Rectangle().fill(.orange.opacity(0.28)).overlay(Rectangle().stroke(.orange,lineWidth:2))
            .frame(width:length)
            .overlay(Text("\(count) bars").bold().fixedSize().padding(4).background(.black,in:Capsule()))
            .offset(x:(start-from)/span*width)
    }
}

struct DrawnView {
    let start,center:Double
    let zoom:Int
}

extension Studio {
    // Keep the selected audio under the pointer when the mix is prepared.
    func waveCenter(_ first:Bool,_ zoom:Int)->Double {
        if !previewing && !mixing {
            if first && browsingLive {return state.time}
            if !first,let dragTime {return dragTime}
        }
        if first,draft==nil,plan?.manualTiming==true,points.out==nil,!playing,!previewing,!mixing {
            return state.time
        }
        guard !anchoring,let kept=drawnViews[first],kept.zoom==zoom,
              let t=first ? current:next?.track,startCue(first)==kept.start else{return cueCenter(first)}
        let half=Double(zoom)*t.bar/2
        let length=windowDuration(first,cueLength)
        guard length<1.9*half else{return kept.start+length/2}
        let edge=half*0.95
        return min(kept.start+edge,max(kept.center,kept.start+length-edge))
    }
    func range(_ first:Bool,_ a:Double,_ b:Double,_ track:Track)->BarBrush {
        BarBrush(a,b,bar:windowDuration(first,1)) { time in
            snapUnit.snap(time,track,first ? liveMap:idleMap)
        }
    }
    @discardableResult func drawBars(_ first:Bool,_ start:Double,_ n:Int,viewCenter:Double?=nil,zoom:Int=12)->Bool {
        tick()
        guard canMark else{return false}
        guard let marks=fittingMarks(n,placing:first,at:start) else{
            issue="Leave room on both tracks for the whole window. During playback, choose a future OUT or hold the mix."
            return false
        }
        finishBrowse(first)
        if let center=viewCenter {
            drawnViews[first]=DrawnView(start:start,center:center,zoom:zoom)
            if anchoring,let other=startCue(!first) {
                drawnViews[!first]=DrawnView(start:other,center:waveCenter(!first,zoom),zoom:zoom)
            }
        }
        waveTool = .start
        if draft != nil {
            draft?.bars=n
            markWave(first,start,snap:false)
        } else {
            applyAnchors(marks)
        }
        return true
    }
}
