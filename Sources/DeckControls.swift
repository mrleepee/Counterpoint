import SwiftUI

struct DeckControls:View {
    @ObservedObject var dj:Studio
    let left:Bool
    var live:Bool {left==dj.liveA}
    var name:String {left ? "A":"B"}
    var returning:Bool {live && dj.drive.returning != 0}
    var syncOverride:Bool {!live && dj.state.mixBPM>0}
    var pitchLabel:String {
        if syncOverride,let track=dj.next?.track {return String(format:"%+.2f%%",(dj.state.mixBPM/track.bpm-1)*100)}
        if dj.lockedTempo {return "SYNC"}
        return String(format:"%+.1f%%",returning ? (dj.drive.speed-1)*100:setting.pitch)
    }
    var setting:DeckSetting {left ? dj.leftDeck:dj.rightDeck}
    var color:Color {left ? .lime:.ice}
    func knob(_ key:WritableKeyPath<DeckSetting,Double>)->Binding<Double>{
        Binding(get:{setting[keyPath:key]},set:{v in
            var value=setting
            value[keyPath:key]=v
            dj.adjust(left,value)
        })
    }
    var body:some View {
        HStack(spacing:7){
            Text("VOL").foregroundStyle(Color.dim)
            Slider(value:knob(\.volume),in:0...1).accessibilityLabel("Deck "+name+" volume")
            Button(String(format:"%.0f%%",setting.volume*100)){knob(\.volume).wrappedValue=1}
                .frame(width:40).help("Reset volume to 100%")
            Text(dj.assist.key ? "TEMPO":"PITCH").foregroundStyle(Color.dim)
            Slider(value:syncOverride ? .constant((dj.state.mixBPM/(dj.next?.track.bpm ?? dj.state.mixBPM)-1)*100):knob(\.pitch),in:-8...8,step:0.1).disabled(dj.lockedTempo || syncOverride).accessibilityLabel("Deck "+name+" pitch")
                .help("Enable Key lock to preserve pitch while changing speed. The outgoing deck sets the speed during a mix.")
            Button(pitchLabel){
                if returning { _=returnTempo(-1);dj.tick() }
                knob(\.pitch).wrappedValue=0
            }
                .disabled(dj.lockedTempo || syncOverride).frame(width:57).help("Reset to original tempo")
        }.controlSize(.small).buttonStyle(.plain).tint(color).font(.caption.monospacedDigit())
    }
}
