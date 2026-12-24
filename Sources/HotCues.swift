import SwiftUI

enum HotCues {
    static let colors:[Color]=[.lime,.ice,.orange,.pink,.mint,.purple,.yellow,.cyan]
    static func color(_ i:Int)->Color {colors[i % colors.count]}
}
extension Studio {
    func hot(_ t:Track,_ index:Int)->Double? {
        guard let time=crate.pads?[t.id.path]?[index],time.isFinite,time>=0,time<t.duration else{return nil}
        return time
    }
    func storeHot(_ t:Track,_ index:Int,_ position:Double?) {
        guard (!blocked || manual),(0..<8).contains(index) else{return}
        remember(position==nil ? "clearing hot cue \(index+1)":"hot cue \(index+1)")
        var pads=crate.pads ?? [:]
        pads[t.id.path,default:[:]][index]=position.map{min(t.duration-0.01,max(0,$0))}
        crate.pads=pads
        persist()
    }
    func triggerHot(_ t:Track,_ index:Int,isA:Bool) {
        tick()
        guard (!blocked || manual),(isA ? current?.id:next?.id)==t.id else{return}
        let left=isA==liveA
        guard let time=hot(t,index) else {
            storeHot(t,index,auditionSide==left ? phonePosition:deckTime(left))
            return
        }
        if manual || auditionSide==left {scrub(left,time,true);return}
        if isA {if allowLive("play this hot cue") {seekTo(time);tick()}}
        else if draft != nil {markWave(false,time,snap:false)}
        else if let m=next {
            var marks=points
            marks.entry=time
            cue(m,using:marks)
        }
    }
}

struct PadRow:View {
    @ObservedObject var dj:Studio
    let track:Track
    let isA:Bool
    let position:Double
    var body:some View {
        HStack(spacing:5) {
            Text("HOT CUES").font(.system(size:10,weight:.bold)).foregroundStyle(Color.dim).tracking(0.7).fixedSize()
            ForEach(0..<8,id:\.self) { i in pad(i) }
        }.frame(height:26)
    }
    private func pad(_ i:Int)->some View {
        let saved=dj.hot(track,i)
        let position=dj.auditionSide==(isA==dj.liveA) ? dj.phonePosition:self.position
        let tint=HotCues.color(i)
        let name=saved.map{clock($0)} ?? "Empty"
        return Button {
            dj.triggerHot(track,i,isA:isA)
        } label:{
            HStack(spacing:3) {
                Text(String(i+1)).fontWeight(.bold)
                if let saved {Text(clock(saved)).font(.system(size:10,design:.monospaced))}
                else {Image(systemName:"plus").font(.system(size:8))}
            }.font(.caption).frame(maxWidth:.infinity,minHeight:25)
            .foregroundStyle(saved==nil ? Color.dim:tint)
            .background((saved==nil ? Color.white:tint).opacity(saved==nil ? 0.045:0.14),in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).stroke(saved==nil ? Color.white.opacity(0.08):tint.opacity(0.6)))
            .minimumScaleFactor(0.75)
        }.buttonStyle(.plain)
        .accessibilityLabel("Deck "+(isA ? dj.liveName:dj.idleName)+" hot cue \(i+1), "+name)
        .help(saved==nil ? "Store "+clock(position):"Recall "+name+" · Right-click to replace or clear")
        .disabled((dj.blocked && !dj.manual) || (!isA && !dj.ready && dj.draft==nil))
        .contextMenu{
            Button("Store "+clock(position)){dj.storeHot(track,i,position)}
            if saved != nil {Button("Clear cue"){dj.storeHot(track,i,nil)}}
        }
    }
}
struct CueFlags:View {
    let markers:[Int:Double]
    let duration:Double
    var body:some View {
        GeometryReader { g in
            ForEach(0..<8,id:\.self){i in
                if let time=markers[i],time>=0,time<duration {
                    let x=(time/duration)*g.size.width
                    let color=HotCues.color(i)
                    Rectangle().fill(color).frame(width:2).offset(x:x)
                    Text(String(i+1)).font(.system(size:10,weight:.heavy)).foregroundStyle(Color.stage)
                        .frame(width:14,height:14).background(color,in:RoundedRectangle(cornerRadius:3))
                        .offset(x:min(g.size.width-14,x))
                }
            }
        }.allowsHitTesting(false)
    }
}
