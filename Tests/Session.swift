import Foundation
@main struct Session {
 static func main() throws {
    let urls = CommandLine.arguments.dropFirst().map{URL(fileURLWithPath:$0)}
    let library = try urls.map{url in try autoreleasepool{try Track(url,Audio(url))}}
    let current = library[0]
    let matches = ranked(current,library)
    for m in matches {print(m.score,m.track.name,m.explanation)}
    let next = matches[0]
    let down = Vote(pair:[current.id,next.id],input:next.features,like:false)
    precondition(Match(current,next.track,.hold,[down]).score < next.score)
    let a = try Audio(current.id), b = try Audio(next.id)
    try withExtendedLifetime((a,b)) {
        loadA(a.clip(current))
        var clip=b.clip(next.track);clip.anchor=next.plan.entry
        let intro=prepareIntro(clip,current.bpm,Int32(next.plan.count),next.sync ? 1:0)
        defer {loadA(CPClip());freeIntro(intro)}
        loadB(b.clip(next.track),intro)
        setBlendStart(next.plan.start)
        seekTo(min(current.duration/3,64))
        var l=[Float](repeating:0,count:480), r=l
        render(&l,&r,480)
        precondition(l.allSatisfy{$0==0})
        setPlaying(1)
        var out=[Float](),changes=0
        for j in 0..<4300 {
            if j==800 {mixSoon()}
            render(&l,&r,480)
            let state=readState()
            if state.swapped != 0 { changes+=1; print("handoff",Double(j)/100,"incoming position",state.time) }
            for i in l.indices {out.append(l[i]);out.append(r[i])}
        }
        precondition(changes==1 && readState().playing==1)
        precondition(out.allSatisfy{$0.isFinite && abs($0)<1})
        try out.withUnsafeBytes {try Data($0).write(to:URL(fileURLWithPath:"build/session.raw"))}
        loadA(a.clip(current));loadB(b.clip(next.track),intro)
        setBlendStart(next.plan.start)
        seekTo(current.duration-4);setPlaying(1)
        for _ in 0..<2400 {render(&l,&r,480)}
        precondition(readState().swapped==1)
        print("Automatic transition, manual transition, pause, voting and level checks passed")
    }
 }
}
