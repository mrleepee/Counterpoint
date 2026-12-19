import SwiftUI

struct DeckControls:View {
    @ObservedObject var dj:Studio
    let left:Bool
    var live:Bool {left==dj.liveA}
    var name:String {left ? "A":"B"}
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
            Button{dj.playDeck(left)}label:{
                Label((live && dj.playing ? "Pause ":"Play ")+name,
                      systemImage:live && dj.playing ? "pause.fill":"play.fill")
                    .font(.caption.bold()).frame(width:76,height:26)
                    .background(live ? color:Color.stage,in:RoundedRectangle(cornerRadius:6))
                    .foregroundStyle(live ? Color.stage:color)
            }.buttonStyle(.plain)
             .disabled(dj.previewing || dj.working || (!live && (!dj.ready || dj.mixing)))
             .help(live ? "Play or pause this deck":"Switch directly to "+name+" at IN. The other deck stays loaded on hold.")
            Text("VOL").foregroundStyle(Color.dim)
            Slider(value:knob(\.volume),in:0...1).accessibilityLabel("Deck "+name+" volume")
            Button(String(format:"%.0f%%",setting.volume*100)){knob(\.volume).wrappedValue=1}
                .frame(width:40).help("Reset volume to 100%")
            Text("PITCH").foregroundStyle(Color.dim)
            Slider(value:knob(\.pitch),in:-8...8,step:0.1).accessibilityLabel("Deck "+name+" pitch")
                .help("Turntable speed changes both tempo and pitch. The outgoing deck sets the speed during a mix.")
            Button(String(format:"%+.1f%%",setting.pitch)){knob(\.pitch).wrappedValue=0}
                .frame(width:50).help("Reset to original tempo")
        }.controlSize(.small).buttonStyle(.plain).tint(color).font(.caption.monospacedDigit())
    }
}
