import SwiftUI
struct Browser:View {
    @ObservedObject var dj:Studio
    @State private var solco=false
    @State private var query=""
    @State private var sort="Match"
    @State private var reverse=false
    var body:some View {
        HStack(alignment:.top,spacing:15) {
            sidebar
            VStack(spacing:7) {
                HStack(spacing:12) {
                    Text(solco ? "Solco":dj.scope).font(.system(size:18,weight:.semibold)).lineLimit(1)
                    Spacer()
                    TextField("Search tracks",text:$query).textFieldStyle(.roundedBorder).frame(width:145)
                    if solco {
                        Button("Refresh"){dj.refreshSolco()}
                        Button("Import visible (\(visible.count))"){dj.add(visible.map{$0.url},group:importGroup)}
                            .disabled(visible.isEmpty || !dj.progress.isEmpty)
                    } else {
                        Picker("Direction",selection:$dj.direction){
                            ForEach(Direction.allCases,id:\.self){d in Text(d.rawValue).tag(d)}
                        }.labelsHidden().pickerStyle(.segmented).frame(width:282)
                            .onChange(of:dj.direction){_,_ in dj.rank(allowAuto:false)}
                            .help("Reorder this list. The cued record stays where it is.")
                        Button("Find best"){dj.chooseBest()}.accessibilityLabel("Find best").help("Compare unplayed tracks and choose a future phrase, landing and mix treatment.").disabled(dj.blocked || dj.choices.isEmpty)
                    }
                }.frame(height:32)
                if solco {catalogue} else if dj.scope=="Offline" {offline} else if dj.current==nil {unloaded} else {matches}
            }
        }
    }
    var sidebar:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:3) {
                heading("LIBRARY")
                item("All tracks","square.stack",dj.crate.tracks.count)
                item("Beatmatched","waveform",dj.choices.filter{$0.sync}.count)
                item("Unplayed","play.circle",dj.choices.filter{!dj.history.contains($0.id)}.count)
                item("Stem analysed","mic",dj.crate.tracks.filter{$0.stems != nil}.count)
                item("Solco","link",dj.catalogue.count)
                if let away=dj.crate.offline {item("Offline","externaldrive.badge.xmark",away.count)}
                if !dj.groups.isEmpty {heading("CRATES").padding(.top,8)}
                ForEach(dj.groups,id:\.self){group in
                    item(group,"music.note.list",dj.crate.tracks.filter{$0.crateName==group}.count)
                }
            }
        }.frame(width:176).padding(.trailing,12).overlay(alignment:.trailing){Divider()}
    }
    func heading(_ name:String)->some View {
        Text(name).font(.system(size:10,weight:.bold)).foregroundStyle(Color.dim).tracking(1.5).padding(.vertical,5)
    }
    func item(_ name:String,_ icon:String,_ count:Int)->some View {
        let selected=solco ? name=="Solco" : dj.scope==name
        return Button {
            solco=name=="Solco";query="";sort=solco ? "Title":"Match";reverse=false
            if !solco {dj.scope=name}
        } label:{
            HStack(spacing:8) {
                Image(systemName:icon).frame(width:15)
                Text(name).lineLimit(1)
                Spacer(minLength:2)
                Text("\(count)").foregroundStyle(Color.dim).monospacedDigit()
            }.padding(.horizontal,8).frame(height:29).contentShape(Rectangle())
            .foregroundStyle(selected ? Color.lime:Color.white)
            .background(selected ? Color.lime.opacity(0.09):.clear,in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain)
    }
    func column(_ title:String,_ size:CGFloat?=nil)->some View {
        Button {
            if sort==title {reverse.toggle()} else {sort=title;reverse=false}
        } label:{
            HStack(spacing:3) {
                Text(title)
                if sort==title {Image(systemName:reverse ? "chevron.up":"chevron.down").font(.system(size:8))}
            }.frame(width:size).frame(maxWidth:size==nil ? .infinity:nil,alignment:.leading)
        }.buttonStyle(.plain).foregroundStyle(sort==title ? Color.white:Color.dim)
    }
    var filtered:[Match] {
        var list=dj.choices.filter{dj.filter($0) && (query.isEmpty || $0.track.name.localizedCaseInsensitiveContains(query))}
        switch sort {
        case "BPM":list.sort{$0.track.bpm>$1.track.bpm}
        case "Key":list.sort{$0.track.key<$1.track.key}
        case "Energy":list.sort{$0.track.energy>$1.track.energy}
        case "Title":list.sort{$0.track.title<$1.track.title}
        default:break
        }
        return reverse ? list.reversed():list
    }
    var available:[Track] {
        dj.crate.tracks.filter { track in
            let group=["All tracks","Unplayed","Beatmatched"].contains(dj.scope) || dj.scope==track.crateName ||
                (dj.scope=="Stem analysed" && track.stems != nil)
            return group && (query.isEmpty || track.name.localizedCaseInsensitiveContains(query))
        }
    }
    var offline:some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Text("These files are missing. Their cues, ratings and pairs are kept. Reconnect the drive to use them.").foregroundStyle(Color.dim)
                Spacer()
                Button("Check again"){dj.checkFiles()}
            }
            ScrollView {
                LazyVStack(spacing:3){
                    ForEach((dj.crate.offline ?? []).filter{query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)}){ t in
                        HStack {
                            names(t.title,t.artist)
                            Text(t.url.deletingLastPathComponent().path).font(.caption).foregroundStyle(Color.dim).truncationMode(.middle)
                                .frame(maxWidth:360,alignment:.trailing)
                            Button("Remove"){dj.remove(t)}.disabled(dj.blocked)
                        }.lineLimit(1).padding(8).background(Color.card,in:RoundedRectangle(cornerRadius:6))
                    }
                }
            }
        }
    }
    var unloaded:some View {
        ScrollView {
            LazyVStack(spacing:3){
                if available.isEmpty {Text("Add music or select All tracks.").foregroundStyle(Color.dim)}
                ForEach(available){ t in
                    HStack {
                        Strip(track:t,start:0,span:t.duration,color:.ice).frame(width:85,height:26)
                        names(t.title,t.artist).frame(maxWidth:.infinity,alignment:.leading)
                            .overlay(LibraryDrag(dj:dj,url:t.id,title:t.title))
                        Text(String(format:"%.1f BPM",t.bpm)).foregroundStyle(Color.dim)
                        Button("Load A"){dj.dropTrack(t.id,onA:true)}
                        Button("Load B"){dj.dropTrack(t.id,onA:false)}
                    }.padding(8).background(Color.card,in:RoundedRectangle(cornerRadius:6))
                }
            }
        }
    }
    var matches:some View {
        VStack(spacing:4){
            HStack(spacing:10){
                column("Match",49);column("Title");column("BPM",57);column("Key",41);column("Energy",57)
                Text("Transition").frame(width:144,alignment:.leading)
                Color.clear.frame(width:121,height:1)
            }.font(.caption).foregroundStyle(Color.dim).padding(.horizontal,8).frame(height:20)
            let list=filtered
            if list.isEmpty {empty(dj.choices.isEmpty ? "Add two local tracks to compare transitions.":"No matching tracks in this view.")}
            else {ScrollView{LazyVStack(spacing:2){ForEach(list){m in row(m)}}}}
        }
    }
    func empty(_ text:String)->some View {
        Text(text).foregroundStyle(Color.dim).frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func isBridge(_ m:Match)->Bool {
        guard let a=dj.current else{return false}
        return dj.mode.canCompose(a,m.track)
    }
    func transition(_ m:Match)->String {
        if dj.next?.id==m.id {
            if dj.draft != nil {return "Set cues"}
            if dj.cueLength==0 {return "Free fade · 3 s"}
            if dj.plan?.manualTiming==true {return "~\(dj.cueLength) bars · no sync"}
            return "\(dj.cueLength) bars · "+dj.transitionName
        }
        if dj.history.contains(m.id) {return "Played"}
        if isBridge(m) {return "Stem bridge"}
        return m.sync ? m.plan.label+String(format:"  ·  %+.1f%%",m.delta):"Short fade"
    }
    func row(_ m:Match)->some View {
        let selected=dj.next?.id==m.id
        let t=m.track
        return HStack(spacing:10){
            Text("\(m.score)").font(.system(size:16,weight:.bold,design:.rounded)).foregroundStyle(m.sync ? Color.lime:Color.dim).frame(width:49)
            HStack(spacing:9){
                Strip(track:t,start:0,span:t.duration,color:m.sync ? .lime:.ice).frame(width:68,height:29)
                names(t.title,t.artist)
            }.frame(maxWidth:.infinity,alignment:.leading)
            .contentShape(Rectangle())
            .overlay(LibraryDrag(dj:dj,url:t.id,title:t.title))
            .help("Drag onto either paused deck")
            Text(String(format:"%.1f",t.bpm)).monospacedDigit().frame(width:57)
            Text(t.key).frame(width:41)
            Text("\(Int(t.energy*100))").foregroundStyle(Color.ice).frame(width:57)
            Text(transition(m)).font(.caption).foregroundStyle(Color.dim).frame(width:144,alignment:.leading).help(m.explanation)
            HStack {
                Button("Load "+dj.liveName){dj.dropTrack(t.id,onA:dj.liveA)}.buttonStyle(.plain).disabled(dj.blocked || dj.playing)
                Button(selected ? "Loaded":"Cue "+dj.idleName){dj.cue(m,hold:false)}.disabled(dj.blocked || selected).tint(selected ? Color.ice:nil)
            }.frame(width:105)
        }.lineLimit(1).padding(.horizontal,8).frame(height:45)
        .background(selected ? Color.ice.opacity(0.13):Color.card,in:RoundedRectangle(cornerRadius:6))
        .contextMenu {
            Button("Load on "+dj.liveName){dj.dropTrack(t.id,onA:dj.liveA)}.disabled(dj.blocked || dj.playing)
            Button("Bridge to this track"){dj.bridgeNow(m)}
                .disabled(!dj.playing || dj.blocked || !(dj.current.map{TransitionMode.bridge.canCompose($0,t)} ?? false))
            Button("Show in Finder"){NSWorkspace.shared.activateFileViewerSelecting([m.id])}
            Button("Remove from crate"){dj.remove(t)}.disabled(dj.blocked || dj.playing)
        }
    }
    func names(_ title:String,_ artist:String)->some View {
        VStack(alignment:.leading,spacing:2){Text(title).fontWeight(.medium);Text(artist).font(.caption).foregroundStyle(Color.dim)}.lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
    }
    var importGroup:String {
        let folders=Set(visible.map{$0.url.deletingLastPathComponent()})
        guard folders.count==1,let folder=folders.first else{return "Solco imports"}
        let groups=Set(dj.crate.tracks.filter{$0.url.deletingLastPathComponent()==folder}.compactMap{$0.crateName})
        return groups.count==1 ? groups.first! : folder.lastPathComponent
    }
    var visible:[SolcoTrack] {
        var list=dj.catalogue.filter{query.isEmpty || ($0.title+" "+$0.artist+" "+$0.style+" "+$0.url.deletingLastPathComponent().lastPathComponent).localizedCaseInsensitiveContains(query)}
        switch sort {
        case "BPM":list.sort{$0.bpm>$1.bpm}
        case "Key":list.sort{$0.camelot<$1.camelot}
        case "Energy":list.sort{$0.energy>$1.energy}
        case "Drive":list.sort{$0.drive>$1.drive}
        case "Dance":list.sort{$0.dance>$1.dance}
        case "Vocals":list.sort{$0.vocals>$1.vocals}
        case "LUFS":list.sort{$0.lufs>$1.lufs}
        default:list.sort{$0.title<$1.title}
        }
        return reverse ? list.reversed():list
    }
    var catalogue:some View {
        VStack(spacing:4) {
            HStack(spacing:8) {
                column("Title");column("BPM",65);column("Key",40)
                ForEach(["Energy","Drive","Dance","Vocals","LUFS"],id:\.self){column($0,55)}
                Text("Read only").frame(width:80)
            }.font(.caption).padding(.horizontal,8).frame(height:20)
            let records=visible
            if records.isEmpty {empty(dj.solcoIssue.isEmpty ? "No matching Solco tracks.":dj.solcoIssue)}
            else {
                ScrollView{LazyVStack(spacing:2){
                    ForEach(records){r in
                        HStack(spacing:8){
                            names(r.title,r.artist+"  ·  "+r.style).contentShape(Rectangle()).overlay(LibraryDrag(dj:dj,url:r.id,title:r.title))
                            Text((r.tempo=="dynamic" ? "~":"")+String(format:"%.1f",r.bpm)).frame(width:65)
                            Text(r.camelot).frame(width:40).foregroundStyle(Color.ice)
                            Text("\(Int(r.energy.rounded()))").frame(width:55).foregroundStyle(Color.lime)
                            Text("\(Int(r.drive.rounded()))").frame(width:55)
                            Text("\(Int(r.dance.rounded()))").frame(width:55)
                            Text("\(Int(r.vocals.rounded()))").frame(width:55)
                            Text(String(format:"%.1f",r.lufs)).frame(width:55)
                            let added=dj.crate.tracks.contains{$0.id==r.id}
                            Button(added ? "Added":"Add"){dj.add([r.url],group:"Solco imports")}.disabled(added || !dj.progress.isEmpty).frame(width:80)
                        }.lineLimit(1).padding(.horizontal,8).frame(height:43).background(Color.card,in:RoundedRectangle(cornerRadius:6))
                    }
                }}
            }
        }
    }
}
