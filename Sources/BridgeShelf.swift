import SwiftUI

extension Studio {
    func refreshPool(){
        guard prefetch,let a=current,let source=output.live,!working else{pool.reset();return}
        guard progress.isEmpty else{return}
        pool.prepare(a,source,choices.filter{!history.contains($0.id) && filter($0)})
    }
    func useOption(_ id:URL) {
        tick()
        guard !blocked,let source=output.live,let item=pool.lookup(source,id),
              let m=choices.first(where:{$0.id==id}) else{return}
        if playing && item.start<state.time+0.15 {bridgeNow(m);return}
        let length=plan?.bars ?? 2
        mode = .bridge
        cue(m,using:length>2 ? PairCues(bridgeBars:length):PairCues())
    }
}
struct BridgeShelf:View {
    @ObservedObject var dj:Studio
    @ObservedObject var pool:BridgePool
    var body:some View {
        HStack(spacing:8){
            VStack(alignment:.leading,spacing:4){
                Text("BRIDGES").tracking(1.1).font(.caption.bold()).foregroundStyle(Color.dim)
                Text("\(pool.count) / \(pool.options.count) ready").font(.caption.monospacedDigit())
            }.frame(width:84,alignment:.leading)
            if pool.options.isEmpty {
                Text("No unplayed tracks with a compatible beat grid in this crate.").font(.caption).foregroundStyle(Color.dim)
                Spacer()
            }
            ForEach(pool.options){slot in
                tile(slot)
            }
            if pool.options.count<4 {Spacer(minLength:0)}
        }.frame(height:49)
    }
    func tile(_ slot:BridgeOption)->some View {
        let selected=dj.next?.id==slot.id && dj.output.waiting === slot.item && slot.item != nil
        let available=slot.item != nil
        let busy=slot.id==pool.rendering
        return Button{dj.useOption(slot.id)}label:{
            HStack(spacing:8){
                Image(systemName:selected ? "checkmark.circle.fill":available ? "waveform":busy ? "hourglass":"circle.dotted")
                    .foregroundStyle(available ? Color.lime:Color.dim)
                VStack(alignment:.leading,spacing:3){
                    Text(slot.match.track.title).font(.system(size:12,weight:.semibold))
                    Text(busy ? "Rendering…":slot.detail).font(.caption).foregroundStyle(selected ? Color.lime:Color.dim)
                }.lineLimit(1)
                Spacer(minLength:0)
            }.padding(.horizontal,10).frame(maxWidth:.infinity,minHeight:47)
            .background(selected ? Color.lime.opacity(0.1):Color.card,in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).stroke(selected ? Color.lime.opacity(0.65):Color.white.opacity(0.08)))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!available || dj.blocked)
        .help(slot.error ?? (slot.match.track.artist+" — "+slot.match.track.title+"\nCue this stem mix on the idle deck."))
    }
}
