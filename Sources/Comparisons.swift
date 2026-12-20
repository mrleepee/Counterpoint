import Foundation

// Keep the comparison cache local to the open editor. Each variant owns
// immutable stereo audio. Background renders never touch the live mixer.
@MainActor final class Comparisons:ObservableObject {
    @Published private(set) var picks=[MixStyle]()
    private let queue=DispatchQueue(label:"Counterpoint.compare",qos:.userInitiated)
    private var generation=UUID()
    private var key:PairCues?
    private var ready=[MixStyle:Prepared]()

    func reset(){
        generation=UUID()
        key=nil
        ready.removeAll()
        picks=[]
    }
    private func common(_ marks:PairCues)->PairCues {
        var result=marks
        result.effect=nil
        result.intensity=marks.intensity ?? 0.72
        return result
    }
    func lookup(_ marks:PairCues)->Prepared? {
        guard key==common(marks),let style=marks.effect else{return nil}
        return ready[style]
    }
    func warm(_ a:Track,_ m:Match,_ source:Audio,_ current:Prepared,_ marks:PairCues) {
        guard m.sync,current.bars>0,current.bars<=8,let fx=current.effect else{reset();return}
        var normalized=common(marks)
        normalized.out=current.start;normalized.entry=current.entry;normalized.blendBars=current.bars
        let settings=normalized
        if key==settings {return}
        reset()
        key=settings
        let token=generation,destination=current.audio
        let styles:[MixStyle]=[.clean,.classic,fx.canCarry ? .carry:fx.context=="busy" ? .sweep:.echo]
        let preferred=StyleMemory.favorite(fx.context)
        queue.async {
            var scores=[TakeScore]()
            for style in styles {
                guard DispatchQueue.main.sync(execute:{self.generation==token}) else{return}
                var request=settings
                request.effect=style
                guard let item=try? Prepared(a,m,source,mode:.blend,loaded:destination,settings:request) else{continue}
                prepareComparison(item.ptr,source.clip(a),item.audio.clip(m.track),item.start)
                scores.append(TakeScore(item,style:style,preferred:preferred))
                DispatchQueue.main.async {
                    if self.generation==token {self.ready[style]=item}
                }
            }
            let sorted=scores.sorted{$0.penalty<$1.penalty}.map{$0.style}
            DispatchQueue.main.async {
                if self.generation==token {self.picks=sorted}
            }
            withExtendedLifetime(source) {}
        }
    }
}

extension Studio {
    func warmComparisons() {
        guard editing,let a=current,let m=next,let source=output.live,let item=output.waiting else{return}
        comparisons.warm(a,m,source,item,points)
    }
    func playComparison(){
        guard editing,!playing else{return}
        do {
            try output.start()
            if startComparison()==0 {issue="Could not start comparison."}
            tick()
        } catch {issue=error.localizedDescription}
    }
}
