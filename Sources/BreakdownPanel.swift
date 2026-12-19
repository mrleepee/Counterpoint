import SwiftUI

extension Studio {
    func applyBreakdown(_ slots:[BreakSlot]) {
        tick()
        guard ready,!blocked,let a=current,let m=next,let p=plan,
              TransitionMode.bridge.canCompose(a,m.track) else{return}
        var marks=points
        marks.breakdown=slots.isEmpty ? nil:slots
        if !p.composed {
            if slots.isEmpty {return}
            marks.bridgeBars=p.bars>0 ? p.bars:2
            marks.out=p.out; marks.entry=p.entry
            mode = .bridge
        }
        cue(m,using:marks)
    }
}

struct BreakdownButton:View {
    @ObservedObject var dj:Studio
    @State private var open=false
    var body:some View {
        let n=dj.points.breakdown?.count ?? 0
        Button {open=true} label:{
            Label(n==0 ? "Breakdown FX":"FX × \(n)",systemImage:"waveform.path.badge.plus")
                .foregroundStyle(n==0 ? Color.ice:Color.lime)
        }
        .help("Layer beat-synced effects ending at FULL. Applying FX uses a stem mix.")
        .disabled(!dj.ready || dj.blocked)
        .popover(isPresented:$open){
            if let a=dj.current,let b=dj.next?.track {
                BreakdownPanel(dj:dj,from:a.id,to:b.id,slots:dj.points.breakdown ?? [])
            }
        }
    }
}

struct BreakdownPanel:View {
    @ObservedObject var dj:Studio
    let from,to:URL
    @State var slots:[BreakSlot]
    @Environment(\.dismiss) private var dismiss
    var beats:Double {Double(max(2,dj.plan?.bars ?? 2)*4)}
    var body:some View {
        VStack(alignment:.leading,spacing:13){
            HStack {
                Text("Breakdown FX").font(.title2.bold())
                Spacer()
                Text("\(Int(beats)/4) bars   →   FULL").foregroundStyle(Color.ice)
            }
            Text("Pick a preset or combine effects. Every layer counts back from FULL.")
                .foregroundStyle(Color.dim)
            HStack {
                ForEach(BreakPreset.allCases,id:\.self){preset in
                    Button(preset.rawValue){slots=preset.slots}
                }
                Spacer()
                Button("Clear"){slots=[]}
            }
            HStack {
                Text("EFFECT").frame(width:154,alignment:.leading)
                Text("LENGTH").frame(width:104)
                Text("INTENSITY").frame(width:160)
                Text("SOURCE / DUCK").frame(width:117)
            }.font(.caption.bold()).foregroundStyle(Color.dim)
            VStack(spacing:4){
                ForEach(BreakKind.allCases){kind in
                    lane(kind)
                }
            }
            Text("Vocal, Drums and Record sample the outgoing deck. For Riser, Snare Build and Fake Drop, choose which audio to turn down. Mix includes both decks.")
                .foregroundStyle(Color.dim).fixedSize(horizontal:false,vertical:true)
            if slots.contains(where:{$0.beats>beats}) {
                Text("Longer effects will use the full \(Int(beats)) beats.").foregroundStyle(.orange)
            }
            HStack {
                Button("Cancel"){dismiss()}.keyboardShortcut(.cancelAction)
                Spacer()
                Text("Apply, then Preview while paused.").foregroundStyle(Color.dim)
                Button(slots.isEmpty ? "Remove FX":"Apply FX"){
                    dj.applyBreakdown(slots);dismiss()
                }.buttonStyle(Pill(fill:.lime,ink:.stage))
                .disabled(dj.blocked || !dj.ready || dj.current?.id != from || dj.next?.id != to)
            }
        }.controlSize(.regular).padding(20).frame(width:626)
        .background(Color.stage).preferredColorScheme(.dark)
    }
    func lane(_ kind:BreakKind)->some View {
        let on=slots.contains{$0.kind==kind}
        let value=Binding<BreakSlot>(get:{slots.first{$0.kind==kind} ?? kind.defaults},
            set:{new in if let i=slots.firstIndex(where:{$0.kind==kind}) {slots[i]=new}})
        let targets:[BreakTarget]=kind.generated ? [.mix,.outgoing,.incoming]:[.record,.voice,.drums]
        return HStack {
            Toggle(kind.name,isOn:Binding(get:{on},set:{enabled in
                slots.removeAll{$0.kind==kind}
                if enabled {slots.append(kind.defaults)}
            })).toggleStyle(.checkbox).frame(width:154,alignment:.leading)
            Group {
                Picker("Length",selection:value.beats) {
                    ForEach(kind.lengths,id:\.self){n in
                        Text(String(format:"%g",n)+(n==1 ? " beat":" beats")).tag(n)
                    }
                }.labelsHidden().frame(width:104)
                HStack {
                    Slider(value:value.amount,in:0...1,step:0.01)
                    Text("\(Int((100*value.wrappedValue.amount).rounded()))%").monospacedDigit().frame(width:45)
                }.frame(width:160)
                Picker(kind.generated ? "Duck":"Source",selection:value.target) {
                    ForEach(targets,id:\.self){t in Text(t.label).tag(t)}
                }.labelsHidden().frame(width:117)
            }.disabled(!on)
        }.controlSize(.small).padding(.horizontal,6).frame(height:37)
        .background(on ? Color.lime.opacity(0.08):Color.card,in:RoundedRectangle(cornerRadius:6))
    }
}
