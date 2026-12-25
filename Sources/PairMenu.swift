import SwiftUI
struct PairMenu:View {
    @ObservedObject var dj:Studio
    @State private var confirm=false
    var body:some View {
        Menu {
            Button(dj.savedHere ? "Pair saved":"Save current pair"){dj.savePair()}.disabled(!dj.ready || dj.savedHere)
            Button("Use two-bar mix"){dj.changeOverlap(2)}.disabled(!dj.canChangeOverlap(2))
            Button("Clear mix cues"){dj.clearMixCues()}.disabled(!dj.canMark)
            Button("Clear all hot cues on loaded decks…"){confirm=true}.disabled(dj.current==nil)
            Button("Reset cue points"){dj.resetMixCues()}
                .disabled(!dj.canMark)
            if !dj.saved.isEmpty {
                Divider()
                SwiftUI.Section("Load a saved pair") {
                    ForEach(dj.saved){pair in
                        Button(title(pair)){dj.recall(pair)}.disabled(dj.playing)
                    }
                }
                Menu("Forget a saved pair"){
                    ForEach(dj.saved){pair in
                        Button(title(pair)){dj.remember("forgetting a pair");dj.crate.pairs=dj.crate.pairs?.filter{$0.id != pair.id};dj.persist()}
                    }
                }
            }
        }label:{HStack(spacing:7){Text("Pairs");Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))}}
        .menuStyle(.button).menuIndicator(.hidden).buttonStyle(Pill()).fixedSize()
        .alert("Clear hot cues on loaded decks?",isPresented:$confirm){
            Button("Cancel",role:.cancel){}
            Button("Clear hot cues",role:.destructive){dj.clearPads()}
        }message:{Text("Removes numbered pads from these tracks. Mix points and saved pairs are kept.")}
        .disabled(dj.blocked).help("Save these cues and method, recall a pair or reset the markers")
    }
    func title(_ pair:SavedPair)->String {
        func name(_ url:URL)->String {dj.crate.tracks.first{$0.id==url}?.title ?? url.lastPathComponent}
        return name(pair.from)+" → "+name(pair.to)+"  ·  "+Studio.transitionName(TransitionMode(rawValue:pair.method) ?? .auto,pair.points)
    }
}
