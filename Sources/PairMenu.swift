import SwiftUI
struct PairMenu:View {
    @ObservedObject var dj:Studio
    var body:some View {
        Menu {
            Button(dj.savedHere ? "Pair saved":"Save current pair"){dj.savePair()}.disabled(!dj.ready || dj.savedHere)
            Button("Use two-bar mix") {
                if let m=dj.next {dj.mode = .blend;dj.cue(m,using:PairCues(blendBars:2))}
            }.disabled(dj.next?.sync != true)
            Button("Reset cue points"){if let m=dj.next {dj.cue(m,using:PairCues())}}
                .disabled(!dj.points.changed || dj.playing)
            if !dj.saved.isEmpty {
                Divider()
                SwiftUI.Section("Load a saved pair") {
                    ForEach(dj.saved){pair in
                        Button(title(pair)){dj.recall(pair)}.disabled(dj.playing)
                    }
                }
                Menu("Forget a saved pair"){
                    ForEach(dj.saved){pair in
                        Button(title(pair)){dj.crate.pairs=dj.saved.filter{$0.id != pair.id};dj.persist()}
                    }
                }
            }
        }label:{Text(dj.savedHere ? "Saved ✓":"Pairs")}.frame(width:84)
        .disabled(dj.blocked).help("Save these cues and method, recall a pair or reset the markers")
    }
    func title(_ pair:SavedPair)->String {
        func name(_ url:URL)->String {dj.crate.tracks.first{$0.id==url}?.title ?? url.lastPathComponent}
        return name(pair.from)+" → "+name(pair.to)+"  ·  "+(TransitionMode(rawValue:pair.method)?.label ?? pair.method)
    }
}
