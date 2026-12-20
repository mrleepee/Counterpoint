import SwiftUI
import UniformTypeIdentifiers
extension Studio {
    func selectMode(_ value:TransitionMode) {
        guard !blocked else{return}
        guard let next,let p=plan else{return}
        var marks=points
        marks.layers=nil;marks.effect=nil
        marks.out=p.out;marks.entry=p.entry
        if p.bars>0 {marks.bridgeBars=p.bars;marks.blendBars=p.bars}
        mode=value
        cue(next,using:marks)
    }
    func showSet(){
        guard let a=current,let b=next else{return}
        slots=SetBuilder.draft(a,b.track,choices.filter{filter($0) && !history.contains($0.id)}.map{$0.track},direction,crate.votes,mode)
        if points.changed {slots[0].pinned=SavedPair(from:a.id,to:b.id,method:mode.rawValue,points:points)}
        presenting=true
    }
    func exportSet(bars:Int,format:MixFormat){
        let draft=slots
        presenting=false
        destination("Counterpoint Set",format:format,reserved:draft.map{$0.id}){url,progress in
            let marks=try SetBuilder.export(draft,to:url,bars:bars,format:format,progress:progress)
            return marks.joined(separator:"\n")
        }
    }
    func exportReview(){exportPair(.aac,review:true)}
    func exportPair(_ format:MixFormat,review:Bool=false){
        guard let a=current,let b=next?.track,let source=output.live,let item=output.waiting else{return}
        let settings=mixSettings()
        let title=review ? a.title+" to "+b.title+" - "+(item.bridge?.name ?? item.effect?.choice.rawValue ?? "Mix"):
            (item.bridge==nil ? "Counterpoint Blend":"Counterpoint Bridge")
        destination(title,format:format,reserved:[a.id,b.id]){url,progress in
            progress("Rendering the handoff")
            let capacity=review ? 20*48000:80*48000+Int(printFrames(item.ptr))*2
            var buffer=[Float](repeating:0,count:2*capacity)
            let count=withExtendedLifetime((source,item)){
                mixExcerpt(source.clip(a),item.audio.clip(b),item.ptr,item.start,settings,review ? 1:0,&buffer,Int32(capacity))
            }
            guard count>0 else{throw BounceFailure.invalid}
            buffer.removeLast(2*(capacity-Int(count)))
            let writer=try WaveWriter(url,format:format)
            try writer.append(buffer)
            try writer.close()
            return ""
        }
    }
    private func destination(_ name:String,format:MixFormat,reserved:[URL],job:@escaping(URL,@escaping(String)->Void)throws->String){
        guard exporting.isEmpty else{return}
        let panel=NSSavePanel()
        panel.nameFieldStringValue=name+"."+format.suffix
        panel.allowedContentTypes=[UTType(filenameExtension:format.suffix) ?? .audio]
        panel.canCreateDirectories=true
        panel.begin { response in
            guard response == .OK,let url=panel.url else{return}
            let protected=reserved+self.crate.tracks.map{$0.id}
            guard !protected.contains(where:{$0.resolvingSymlinksInPath()==url.resolvingSymlinksInPath()}) else {
                self.issue="Choose a different name to protect your recording.";return
            }
            self.exporting="Preparing export"
            self.lastExport=nil
            DispatchQueue.global(qos:.utility).async {
                do {
                    let log=try job(url){msg in DispatchQueue.main.async{self.exporting=msg}}
                    if !log.isEmpty {
                        let sidecar=url.deletingPathExtension().appendingPathExtension("timings.txt")
                        try? Data(log.utf8).write(to:sidecar,options:.withoutOverwriting)
                    }
                    DispatchQueue.main.async { self.exporting="";self.lastExport=url }
                } catch { DispatchQueue.main.async {self.exporting="";self.issue=error.localizedDescription} }
            }
        }
    }
}
struct SetSheet:View {
    @ObservedObject var dj:Studio
    @State var bars=64
    @State var format:MixFormat = .aac
    var body:some View {
        VStack(alignment:.leading,spacing:16){
            HStack{
                Text("Build a set").font(.title.bold())
                Spacer()
                Picker("Bars per track",selection:$bars){
                    ForEach([32,48,64,96,128],id:\.self){n in Text("\(n)").tag(n)}
                }.frame(width:180)
            }
            Text("Choose the transition out of each track. Short recordings may play fewer bars.").foregroundStyle(Color.dim)
            ForEach(Array(dj.slots.enumerated()),id:\.element.id){i,slot in
                HStack(spacing:12){
                    Text(String(format:"%02d",i+1)).monospacedDigit().foregroundStyle(Color.lime)
                    VStack(alignment:.leading){
                        Text(slot.track.title).fontWeight(.medium)
                        Text(slot.track.artist).font(.caption).foregroundStyle(Color.dim)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    Text(String(format:"%.1f",slot.track.bpm)).monospacedDigit()
                    if i+1<dj.slots.count {
                        Picker("Transition",selection:Binding(get:{slot.mode},set:{dj.slots[i].mode=$0})){
                            ForEach(TransitionMode.allCases,id:\.self){m in Text(m.label).tag(m)}
                        }.labelsHidden().frame(width:102)
                    } else {Text("End").foregroundStyle(Color.dim).frame(width:102)}
                    Button{dj.slots.swapAt(i,i-1)}label:{Image(systemName:"chevron.up")}.disabled(i==0)
                    Button{dj.slots.swapAt(i,i+1)}label:{Image(systemName:"chevron.down")}.disabled(i+1==dj.slots.count)
                    Button{dj.slots.remove(at:i)}label:{Image(systemName:"xmark")}.disabled(dj.slots.count<=2)
                }.lineLimit(1).padding(10).background(Color.card,in:RoundedRectangle(cornerRadius:9))
            }
            Text("Edited cues follow the opening pair while its order and method stay the same.").font(.caption).foregroundStyle(Color.dim)
            HStack{
                Button("Cancel"){dj.presenting=false}.keyboardShortcut(.cancelAction)
                Spacer()
                Picker("Format",selection:$format){
                    ForEach(MixFormat.allCases,id:\.self){f in Text(f.rawValue).tag(f)}
                }.frame(width:280)
                Button("Export set…"){dj.exportSet(bars:bars,format:format)}.buttonStyle(Pill(fill:.lime,ink:.stage))
            }
        }.frame(width:680).padding(24).background(Color.stage)
    }
}
