import SwiftUI

struct EffectControls:View {
    @ObservedObject var dj:Studio
    let match:Match
    @State private var draft:Double?
    var fx:EffectPlan? {dj.output.waiting?.effect}
    var style:MixStyle {dj.points.effect ?? (dj.mode == .blend ? .clean:.auto)}
    var intensity:Double {draft ?? dj.points.intensity ?? 0.72}
    var options:[MixStyle] {
        var list:[MixStyle]=[.clean,.echo,.wash,.sweep]
        if fx?.canCarry==true {list.append(.carry)}
        if let selected=fx?.choice,!list.contains(selected) {list.append(selected)}
        return list
    }
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:12){
                Picker("Style",selection:Binding(get:{style},set:{choose($0,false)})){
                    ForEach(MixStyle.allCases,id:\.self) { opt in
                        Text(opt.rawValue).tag(opt).disabled(opt == .carry && fx?.canCarry != true)
                    }
                }.frame(width:186)
                if let fx {
                    if fx.hasParts && (fx.choice == .echo || fx.choice == .wash) {
                        Menu {
                            ForEach(EffectSource.allCases,id:\.self) { source in
                                Button((source==(dj.points.source ?? .auto) ? "✓  ":"")+source.rawValue) {
                                    var marks=dj.points
                                    marks.source=source
                                    dj.cue(match,using:marks)
                                }
                            }
                        } label:{Text(fx.target).foregroundStyle(Color.ice)}.frame(width:135)
                        .help("Send only the outgoing track’s vocal, drums or remaining music into the effect.")
                    } else {Text(fx.target).fontWeight(.medium).foregroundStyle(Color.ice)}
                    if fx.choice != .clean {
                        Spacer()
                        Text("Subtle").foregroundStyle(Color.dim)
                        Slider(value:Binding(get:{intensity},set:{draft=$0}),in:0...1,onEditingChanged:{editing in
                            if !editing {choose(style,false)}
                        }).frame(width:155).tint(.ice).accessibilityLabel("Effect intensity")
                        Text("Bold").foregroundStyle(Color.dim)
                        Text("\(Int((intensity*100).rounded()))%").monospacedDigit().frame(width:40)
                    }
                }
            }.disabled(!dj.ready || dj.previewing)
            if let fx {
                HStack {
                    Text("Auto  ·  "+fx.suggestion.rawValue).bold().foregroundStyle(Color.lime)
                    Text(fx.reason).lineLimit(1)
                }
                Text(style == .carry && !fx.canCarry ? "Clean fallback. Vocal Carry needs a separated voice at this cue." : fx.choice.hint)
                    .foregroundStyle(Color.dim)
            } else {
                ProgressView().controlSize(.small).frame(height:38)
            }
            HStack(spacing:8) {
                Text("Compare · 20 s").foregroundStyle(Color.dim)
                ForEach(options,id:\.self) { option in
                    Button {choose(option,true)} label:{
                        Label(option.rawValue,systemImage:"play.fill")
                            .foregroundStyle(fx?.choice==option ? Color.lime:.white)
                    }.disabled(!dj.ready).help(option.hint+" Click to audition and select.")
                }
            }.controlSize(.small)
        }.font(.callout).padding(12).frame(maxWidth:.infinity,alignment:.leading)
        .background(Color.card,in:RoundedRectangle(cornerRadius:10))
    }
    func choose(_ value:MixStyle,_ listen:Bool) {
        if dj.previewing {dj.preview()}
        var marks=dj.points
        marks.effect=value
        marks.intensity=intensity
        draft=nil
        dj.cue(match,using:marks,compare:listen)
    }
}
