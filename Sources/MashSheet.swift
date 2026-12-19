import SwiftUI
import Combine

struct MashSheet:View {
    @StateObject private var mix:MashSession
    @Environment(\.dismiss) private var dismiss
    private let tick=Timer.publish(every:0.06,on:.main,in:.common).autoconnect()
    init(_ studio:Studio){_mix=StateObject(wrappedValue:MashSession(studio))}
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack(spacing:12) {
                Image(systemName:"square.stack.3d.up.fill").font(.title2).foregroundStyle(Color.lime)
                Text("Mashup").font(.title.bold())
                if let song=mix.song {
                    Text("Take \(mix.take+1)").font(.headline).foregroundStyle(Color.dim)
                    Spacer()
                    Text(String(format:"%.1f BPM   ·   48 bars   ·   %@",song.bpm,clock(song.seconds))).monospacedDigit()
                } else {Spacer();Text("Choose 2–5 tracks").foregroundStyle(Color.dim)}
                Button("Close"){dismiss()}.keyboardShortcut(.cancelAction).disabled(mix.busy)
            }
            Divider()
            if let song=mix.song {
                MashBoard(mix:mix,song:song).disabled(mix.busy)
            } else {selection.disabled(mix.busy)}
            if !mix.error.isEmpty {Text(mix.error).foregroundStyle(.orange).lineLimit(3).fixedSize(horizontal:false,vertical:true)}
            Divider()
            if mix.busy {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(mix.message).lineLimit(1)
                    Spacer()
                    if mix.song==nil {Button("Cancel"){mix.cancel()}}
                }.frame(height:36)
            } else if mix.song==nil {buildBar}
            else {saveBar}
        }.frame(width:884).padding(24).background(Color.stage).preferredColorScheme(.dark)
        .onReceive(tick){_ in mix.poll()}
        .onDisappear{mix.reset()}
        .interactiveDismissDisabled()
    }
    var selection:some View {
        HStack(alignment:.top,spacing:20){
            VStack(spacing:12){
                HStack {
                    Picker("Source",selection:$mix.source){
                        ForEach(mix.menus,id:\.self){name in Text(name).tag(name)}
                    }.labelsHidden().frame(width:220)
                    TextField("Search tracks",text:$mix.search).textFieldStyle(.roundedBorder)
                    Button("Select all"){
                        mix.selected=mix.visible.map{$0.id}
                    }.disabled(!(2...5).contains(mix.visible.count)).help("Replace the selection with up to five visible tracks")
                }
                let list=mix.visible
                if list.isEmpty {Text("No matching tracks").foregroundStyle(Color.dim);Spacer()}
                else {
                    ScrollView {
                        LazyVStack(spacing:4) {
                            ForEach(list){item in choice(item)}
                        }
                    }
                }
            }.frame(width:538)
            Divider()
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Text("Selected  ·  \(mix.selected.count)").font(.headline)
                    Spacer()
                    Button("Use decks"){mix.selected=mix.decks}.disabled(mix.decks.count<2)
                    Button("Clear"){mix.selected=[]}
                }
                ForEach(mix.picked){item in
                    HStack {
                        VStack(alignment:.leading,spacing:3){
                            Text(item.title).fontWeight(.medium)
                            Text(item.artist).foregroundStyle(Color.dim).font(.caption)
                        }.lineLimit(1)
                        Spacer()
                        Button{mix.selected.removeAll{$0==item.id}}label:{Image(systemName:"xmark.circle.fill")}
                            .buttonStyle(.plain).foregroundStyle(Color.dim).accessibilityLabel("Remove "+item.title)
                    }.padding(9).background(Color.card,in:RoundedRectangle(cornerRadius:7))
                }
                Spacer(minLength:0)
                Text("Each record supplies at least one layer. Counterpoint finds eight-bar phrases, matches their tempo and arranges a break and a drop.").foregroundStyle(Color.dim).fixedSize(horizontal:false,vertical:true)
            }
        }.frame(height:404)
    }
    func choice(_ item:MashSource)->some View {
        let picked=mix.selected.contains(item.id)
        return Button{
            if picked {mix.selected.removeAll{$0==item.id}}
            else if mix.selected.count<5 {mix.selected.append(item.id)}
        } label:{
            HStack(spacing:12){
                Image(systemName:picked ? "checkmark.circle.fill":"circle").font(.title3).foregroundStyle(picked ? Color.lime:Color.dim)
                VStack(alignment:.leading,spacing:3){
                    Text(item.title).fontWeight(.medium)
                    Text(item.artist).font(.caption).foregroundStyle(Color.dim)
                }.frame(maxWidth:.infinity,alignment:.leading)
                if item.track?.stems != nil {Image(systemName:"waveform").foregroundStyle(Color.ice).help("Stem analysis available")}
                Text(item.info?.camelot ?? item.track?.key ?? "").frame(width:38).foregroundStyle(Color.ice)
                Text(String(format:"%.1f",item.bpm)).monospacedDigit().frame(width:56,alignment:.trailing)
            }.lineLimit(1).padding(.horizontal,12).frame(height:50)
            .background(picked ? Color.lime.opacity(0.09):Color.card,in:RoundedRectangle(cornerRadius:7)).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!picked && mix.selected.count>=5)
        .accessibilityLabel((picked ? "Selected ":"Choose ")+item.title)
    }
    var buildBar:some View {
        HStack{
            Text("Local processing  ·  First-time stem separation can take several minutes.").font(.callout).foregroundStyle(Color.dim)
            Spacer()
            Button("Build mashup"){mix.build()}.buttonStyle(Pill(fill:.lime,ink:.stage)).disabled(!(2...5).contains(mix.selected.count))
        }
    }
    var saveBar:some View {
        HStack(spacing:10){
            Button("Change tracks"){mix.reset()}
            Button("New take"){mix.variation()}.help("Try different sources and a new arrangement")
            if let url=mix.exported {Button("Show file"){NSWorkspace.shared.activateFileViewerSelecting([url])}}
            Spacer()
            if mix.mask != 31 {Text(mix.solo==0 ? "Muted tracks excluded":"Solo only").foregroundStyle(.orange)}
            Picker("Format",selection:$mix.format){
                ForEach(MixFormat.allCases,id:\.self){f in Text(f.rawValue).tag(f)}
            }.labelsHidden().frame(width:223)
            Button("Export mashup…"){mix.export()}.buttonStyle(Pill(fill:.lime,ink:.stage)).disabled(mix.mask==0)
        }
    }
}
