import SwiftUI

struct MashBoard:View {
    @ObservedObject var mix:MashSession
    let song:MashSong
    let colors:[Color]=[.lime,.ice,.orange,Color(red:0.73,green:0.6,blue:1),.pink]
    var body:some View {
        VStack(spacing:10){
            HStack(spacing:4) {
                Text("SOURCE  /  MAIN CUE").font(.caption.bold()).tracking(1).foregroundStyle(Color.dim).frame(width:286,alignment:.leading)
                ForEach(0..<6,id:\.self){section in
                    Button{mix.seek(song.seconds*Double(section)/6)}label:{
                        Text(MashSong.stages[section]).font(.callout.bold()).frame(maxWidth:.infinity,minHeight:26).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(Int(mix.position*6/song.seconds)==section ? Color.lime:Color.dim)
                }
                Text("M  /  S").font(.caption).foregroundStyle(Color.dim).frame(width:76)
            }
            ForEach(0..<5,id:\.self){i in layer(i)}
            HStack(spacing:12) {
                Button {mix.listen()} label:{
                    Label(mix.playing ? "Pause":"Play",systemImage:mix.playing ? "pause.fill":"play.fill").frame(width:59)
                }.keyboardShortcut(.space,modifiers:[]).buttonStyle(Pill(fill:.lime,ink:.stage))
                Text(clock(mix.position)).monospacedDigit().frame(width:40)
                Slider(value:Binding(get:{mix.position},set:mix.seek),in:0...song.seconds).tint(.lime).accessibilityLabel("Mashup position")
                Text(clock(song.seconds)).monospacedDigit().foregroundStyle(Color.dim)
                Button("All layers"){if mix.solo != 0 {mix.toggle(mix.solo.trailingZeroBitCount,only:true)}
                    mix.muted=0;cpListen(song.ptr,31)
                }.disabled(mix.mask==31)
            }
            Text("Click a section to jump. M mutes a layer and S isolates it. Export follows what you hear.").font(.callout).foregroundStyle(Color.dim).frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    func layer(_ i:Int)->some View {
        let part=song.choices[i],color=colors[i],track=song.tracks[part.source]
        let included=mix.mask & (1<<i) != 0
        return HStack(spacing:4){
            HStack(spacing:10){
                Text(part.role.name).bold().foregroundStyle(color).frame(width:69,alignment:.leading)
                VStack(alignment:.leading,spacing:4){
                    Text(track.title).fontWeight(.medium)
                    Text(clock(part.time)+"  ·  "+track.artist).font(.caption).foregroundStyle(Color.dim)
                }.lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
            }.frame(width:286)
            .help(track.artist+" — "+track.title+"\nMain phrase at "+clock(part.time))
            HStack(spacing:4){
                ForEach(0..<6,id:\.self){j in
                    let level=Double(song.arrangement[i][j])
                    RoundedRectangle(cornerRadius:5).fill(level>0 ? color.opacity(0.13+0.17*level):Color.card)
                        .overlay {
                            if level>0 {
                                HStack(spacing:2){
                                    ForEach(0..<8,id:\.self){bar in
                                        RoundedRectangle(cornerRadius:1.5).fill(color.opacity(0.45+level*0.49))
                                            .frame(height:CGFloat(10+14*level))
                                    }
                                }.padding(.horizontal,5)
                            }
                        }
                }
            }.frame(height:45).opacity(included ? 1:0.22)
            .overlay(alignment:.leading){GeometryReader {g in
                Rectangle().fill(.white).frame(width:2).offset(x:g.size.width*mix.position/song.seconds)
            }}
            HStack(spacing:5) {
                toggle(i,false,mix.muted & (1<<i) != 0)
                toggle(i,true,mix.solo & (1<<i) != 0)
            }.frame(width:76)
        }.frame(height:49)
    }
    func toggle(_ i:Int,_ only:Bool,_ active:Bool)->some View {
        Button{mix.toggle(i,only:only)}label:{
            Text(only ? "S":"M").bold().frame(width:30,height:30)
                .foregroundStyle(active ? Color.stage:Color.dim)
                .background(active ? (only ? Color.lime:Color.orange):Color.card,in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain).accessibilityLabel((only ? "Solo ":"Mute ")+song.choices[i].role.name+(active ? " on":" off"))
    }
}
