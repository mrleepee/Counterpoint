import SwiftUI

enum CueStep:String,CaseIterable {
    case bar="1 bar", beat="1 beat", fine="10 ms"
    func duration(_ track:Track)->Double {
        switch self {
        case .bar:return track.bar
        case .beat:return track.bar/4
        case .fine:return 0.01
        }
    }
}

struct CueNudges:View {
    @ObservedObject var dj:Studio
    let first:Bool
    let track:Track
    let endpoint:Double
    let tag:String
    @State private var step=CueStep.beat
    var body:some View {
        HStack(spacing:4) {
            arrow(-1)
            Picker("Nudge "+tag,selection:$step) {
                ForEach(CueStep.allCases,id:\.self){s in Text(s.rawValue).tag(s)}
            }.labelsHidden().frame(width:82)
            arrow(1)
        }.controlSize(.small).padding(4)
            .background(Color.stage.opacity(0.94),in:RoundedRectangle(cornerRadius:6))
            .disabled(!dj.canMark || dj.startCue(first)==nil)
            .help(dj.previewing ? "Stop rehearsal to adjust this cue." : "Move this window without snapping or changing its length.")
    }
    func arrow(_ sign:Int)->some View {
        Button {
            dj.focusJog(first==dj.liveA,edit:true)
            dj.markWave(first,endpoint+Double(sign)*step.duration(track),snap:false)
        } label:{
            Image(systemName:sign<0 ? "chevron.left":"chevron.right").frame(width:15,height:15)
        }.accessibilityLabel(tag+(sign<0 ? " earlier by ":" later by ")+step.rawValue)
    }
}
