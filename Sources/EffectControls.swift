import SwiftUI

struct EffectControls:View {
    @ObservedObject var dj:Studio
    let match:Match
    @State private var draft:Double?
    var fx:EffectPlan? {dj.output.waiting?.effect}
    var style:MixStyle {dj.points.effect ?? (dj.mode == .blend ? .clean:.auto)}
    var intensity:Double {draft ?? dj.points.intensity ?? 0.72}
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:12){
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
                    if fx.choice != .clean && fx.choice != .classic {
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
                    Text((style == .auto ? "Auto  ·  ":"Selected  ·  ")+fx.choice.rawValue).bold().foregroundStyle(Color.lime)
                    if style == .auto {Text(fx.reason).lineLimit(1)}
                }
                Text(style == .carry && !fx.canCarry ? "Clean fallback. Vocal Carry needs a separated voice at this cue." : fx.choice.hint)
                    .foregroundStyle(Color.dim)
            } else {
                ProgressView().controlSize(.small).frame(height:38)
            }
            HStack {
                CompareRow(cache:dj.comparisons,selected:fx?.choice,enabled:dj.ready,bars:dj.cueLength) {choose($0,true)}
                Spacer()
                Menu("More…"){
                    ForEach(MixStyle.allCases.filter{$0 != .auto},id:\.self){candidate in
                        Button(candidate.rawValue){choose(candidate,true)}.disabled(candidate == .carry && fx?.canCarry != true)
                    }
                }.frame(width:88).disabled(!dj.ready).help("Audition any style at these cues.")
            }
        }.font(.callout).padding(12).frame(maxWidth:.infinity,alignment:.leading)
        .background(Color.card,in:RoundedRectangle(cornerRadius:10))
    }
    func choose(_ value:MixStyle,_ listen:Bool) {
        if dj.previewing {dj.preview()}
        dj.chooseStyle(value,amount:intensity,listen:listen)
        draft=nil
    }
}

private struct CompareRow:View {
    @ObservedObject var cache:Comparisons
    let selected:MixStyle?
    let enabled:Bool
    let bars:Int
    let play:(MixStyle)->Void
    var body:some View {
        HStack(spacing:8) {
            let ranked=cache.picks.count==3
            Text(ranked ? "Compare · best first":"Compare · 20 s").foregroundStyle(Color.dim)
            ForEach(ranked ? cache.picks:[MixStyle.clean,.classic,.echo],id:\.self) { option in
                Button {play(option)} label:{
                    Label(option.rawValue,systemImage:"play.fill")
                        .foregroundStyle(selected==option ? Color.lime:.white)
                }.disabled(!enabled).help(option.hint+" Click to audition and select.")
            }
            if ranked {Text("20 s · level and bass balance").foregroundStyle(Color.dim)}
            else if bars<=8 && enabled {ProgressView().controlSize(.small)}
        }.controlSize(.small)
    }
}
