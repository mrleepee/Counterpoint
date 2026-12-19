import Foundation

// Keep the comparison cache local to the open editor. Each variant owns
// immutable stereo audio. Background renders never touch the live mixer.
@MainActor final class Comparisons {
    private let queue=DispatchQueue(label:"Counterpoint.compare",qos:.userInitiated)
    private var generation=UUID()
    private var key:PairCues?
    private var ready=[MixStyle:Prepared]()

    func reset(){
        generation=UUID()
        key=nil
        ready.removeAll()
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
        guard current.bars>0,current.bars<=8,let fx=current.effect else{reset();return}
        let settings=common(marks)
        if key==settings {return}
        reset()
        key=settings
        let token=generation,destination=current.audio
        let styles:[MixStyle]=fx.canCarry ? [.clean,.carry,.echo,.wash,.sweep]:[.clean,.echo,.wash,.sweep]
        queue.async {
            for style in styles {
                guard DispatchQueue.main.sync(execute:{self.generation==token}) else{return}
                var request=settings
                request.effect=style
                guard let item=try? Prepared(a,m,source,mode:.blend,loaded:destination,settings:request) else{continue}
                prepareComparison(item.ptr,source.clip(a),item.audio.clip(m.track),item.start)
                DispatchQueue.main.async {
                    if self.generation==token {self.ready[style]=item}
                }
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
