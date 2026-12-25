import Foundation
import Combine

struct BridgeOption:Identifiable {
    let match:Match
    var item:Prepared?
    var error:String?
    var id:URL {match.id}
    var detail:String {
        if let report=item?.bridge {return report.name+"  ·  "+String(format:"%.0f BPM",match.track.bpm)}
        return error == nil ? "Waiting":"Unavailable"
    }
}

@MainActor final class BridgePool:ObservableObject {
    @Published private(set) var options=[BridgeOption]()
    @Published private(set) var rendering:URL?
    private let worker=DispatchQueue(label:"Counterpoint.bridges",qos:.utility)
    private var generation=UUID()
    private var owner:ObjectIdentifier?
    var count:Int {options.filter{$0.item != nil}.count}

    func reset(){
        generation=UUID()
        owner=nil
        options=[]
        rendering=nil
    }
    func lookup(_ source:Audio,_ id:URL)->Prepared? {
        guard owner==ObjectIdentifier(source) else{return nil}
        return options.first{$0.id==id}?.item
    }
    func prepare(_ a:Track,_ source:Audio,_ ranked:[Match]) {
        let eligible=Array(ranked.lazy.filter{TransitionMode.bridge.canCompose(a,$0.track)}.prefix(5))
        let same=owner==ObjectIdentifier(source)
        if same && eligible.map({$0.id})==options.map({$0.id}) {return}
        let old=same ? options:[]
        owner=ObjectIdentifier(source)
        let request=UUID()
        generation=request
        rendering=nil
        options=eligible.map { m in BridgeOption(match:m,item:old.first{$0.id==m.id}?.item) }
        enqueue(a,source,request)
    }
    private func enqueue(_ a:Track,_ source:Audio,_ request:UUID) {
        guard request==generation else{return}
        guard let slot=options.first(where:{$0.item==nil && $0.error==nil}) else {rendering=nil;return}
        rendering=slot.id
        let match=slot.match
        // At most one background render runs. A new deck invalidates every pending result.
        worker.async { [weak self,weak source] in
            guard let source, DispatchQueue.main.sync(execute:{self?.generation==request}) else{return}
            let result=Result {try autoreleasepool{try Prepared(a,match,source,mode:.bridge)}}
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation==request,
                      let i=self.options.firstIndex(where:{$0.id==match.id}) else{return}
                switch result {
                case let .success(item):self.options[i].item=item
                case let .failure(error):self.options[i].error=error.localizedDescription
                }
                self.enqueue(a,source,request)
            }
        }
    }
}

extension Studio {
    func refreshPool(){
        guard prefetch,let a=current,let source=output.live,!working else{pool.reset();return}
        guard progress.isEmpty else{return}
        pool.prepare(a,source,choices.filter{!history.contains($0.id) && filter($0)})
    }
}
