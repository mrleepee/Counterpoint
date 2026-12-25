import SwiftUI

// Cue, pair and hot cue edits. The same track must still be live for the mix
// itself to come back, but pads and pairs can always be restored.
struct EditState {
    struct Mix {
        let next:URL
        let mode:TransitionMode
        let points:PairCues
        let held:Bool
    }
    let label:String
    let live:URL?
    let mix:Mix?
    let pads:[String:[Int:Double]]?
    let pairs:[SavedPair]?
}

extension Studio {
    private func editState(_ label:String)->EditState {
        var mix:EditState.Mix?
        if let s=settled,s.next==next?.id {
            mix=EditState.Mix(next:s.next,mode:s.mode,points:s.points,held:held)
        }
        return EditState(label:label,live:current?.id,mix:mix,pads:crate.pads,pairs:crate.pairs)
    }
    func remember(_ label:String) {
        guard !restoring else{return}
        undoStack.append(editState(label))
        if undoStack.count>60 {undoStack.removeFirst()}
        redoStack=[]
    }
    func undo() {step(\.undoStack,\.redoStack)}
    func redo() {step(\.redoStack,\.undoStack)}
    private func step(_ from:ReferenceWritableKeyPath<Studio,[EditState]>,_ to:ReferenceWritableKeyPath<Studio,[EditState]>) {
        tick()
        guard let s=self[keyPath:from].last else{return}
        guard !blocked else{issue="Finish the mix or stop Rehearse first, then undo.";return}
        self[keyPath:from].removeLast()
        self[keyPath:to].append(editState(s.label))
        restoring=true
        defer {restoring=false}
        crate.pads=s.pads;crate.pairs=s.pairs
        if let m=s.mix,s.live==current?.id,
           draft != nil || next?.id != m.next || settled?.points != m.points || settled?.mode != m.mode,
           let match=choices.first(where:{$0.id==m.next}) {
            mode=m.mode
            cue(match,using:m.points,hold:m.held)
        }
        persist()
    }
}

struct UndoButtons:View {
    @ObservedObject var dj:Studio
    var body:some View {
        HStack(spacing:2) {
            button("arrow.uturn.backward","Undo",dj.undoStack.last){dj.undo()}
            button("arrow.uturn.forward","Redo",dj.redoStack.last){dj.redo()}
        }
    }
    func button(_ icon:String,_ name:String,_ edit:EditState?,_ action:@escaping ()->Void)->some View {
        Button(action:action){Image(systemName:icon).frame(width:26,height:26)}.buttonStyle(.plain)
            .foregroundStyle(edit==nil ? Color.white.opacity(0.25):Color.white).disabled(edit==nil || dj.blocked)
            .accessibilityLabel(name).help(edit.map{name+" "+$0.label} ?? ("Nothing to "+name.lowercased()))
    }
}
