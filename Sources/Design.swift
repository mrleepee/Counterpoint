import SwiftUI
extension Color {
    static let stage = Color(red:0.065,green:0.07,blue:0.086)
    static let card = Color(red:0.107,green:0.115,blue:0.14)
    static let lime = Color(red:0.78,green:0.96,blue:0.40)
    static let ice = Color(red:0.52,green:0.78,blue:1)
    static let dim = Color(white:0.69)
}
func clock(_ seconds: Double) -> String {
    let s=Int(max(0,seconds))
    return String(format:"%d:%02d",s/60,s%60)
}
struct Pill: ButtonStyle {
    var fill = Color.white.opacity(0.075)
    var ink = Color.white
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold)).lineLimit(1)
            .padding(.horizontal,15).frame(height:36).foregroundStyle(ink)
            .background(fill,in:RoundedRectangle(cornerRadius:9))
            .opacity(enabled ? (configuration.isPressed ? 0.55:1):0.4)
    }
}
