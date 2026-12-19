import Foundation
@main struct MashTests {
    static func main()throws {
        let dir=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let urls=CommandLine.arguments.dropFirst(2).map{URL(fileURLWithPath:$0)}
        let catalogue=try Solco.catalogue()
        print("Solco",catalogue.count,catalogue.filter{$0.playlists?.contains("House Party")==true}.count)
        let tracks=try urls.map {u in
            try autoreleasepool{ () -> Track in
                var t=try Track(u,Audio(u))
                t.stems=StemScan.precomputed(t)
                t.solco=catalogue.first{$0.id==u}
                print(t.title,t.bpm,t.downbeat)
                return t
            }
        }
        let start=Date()
        let bank=try MashBank.build(tracks,stop:{false},progress:{print($0)})
        guard tracks.count>=2 else{throw BounceFailure.noRoute}
        for n in 2...tracks.count {
            let subset=MashBank(tracks:Array(tracks.prefix(n)),bpm:bank.bpm,frames:bank.frames,candidates:bank.candidates.filter{$0.source<n})
            let song=try MashSong(subset)
            precondition(Set(song.choices.map{$0.source}).count==n)
            let other=try MashSong(subset,take:1,previous:song.choices)
            print("Layers",n,song.bpm,song.seconds,other.choices.map{$0.source})
            for (index,c) in song.choices.enumerated() {
                let t=tracks[c.source]
                print(c.role.name,t.title,c.time,c.score)
                var buffer=[Float](repeating:0,count:bank.frames*2)
                cpBounce(song.ptr,1<<index,Int32(4*bank.frames),Int32(bank.frames),&buffer)
                let level=sqrt(buffer.reduce(0.0){$0+Double($1*$1)}/Double(buffer.count))
                precondition(level.isFinite && level>0.007 && level<0.14)
            }
            if n==tracks.count {
                let startFrame=4*bank.frames
                var left=[Float](repeating:0,count:8192),right=left
                var bounce=[Float](repeating:0,count:16384)
                cpSeek(song.ptr,Int32(startFrame));cpListen(song.ptr,31)
                cpHear(song.ptr,&left,&right,8192)
                cpBounce(song.ptr,31,Int32(startFrame),8192,&bounce)
                precondition(left.indices.allSatisfy{bounce[2*$0]==left[$0] && bounce[2*$0+1]==right[$0]})
                cpListen(song.ptr,0);cpHear(song.ptr,&left,&right,8192)
                precondition(abs(left.last!)<0.00001 && cpPosition(song.ptr)==startFrame+16384)
                let url=dir.appendingPathComponent("Counterpoint-07-House-Party.m4a")
                try song.write(url,.aac)
                let audio=try Audio(url)
                let rendered=try Track(url,audio)
                precondition(abs(rendered.duration-song.seconds)<0.1 && rendered.rms>0.05 && rendered.rms<0.21)
                print("Rendered",rendered.duration,rendered.bpm,rendered.rms,Date().timeIntervalSince(start))
            }
        }
        for a in tracks {
            if let b=tracks.first(where:{$0.id != a.id && abs(a.bpm/$0.bpm-1)<0.05}) {
                let m=Match(a,b,.hold,[])
                print(a.title,"→",b.title,m.plan.start,m.plan.entry,m.plan.count,m.plan.vocalBreak)
                precondition(m.plan.count==2)
                if a.title=="At Night" {
                    let source=try Audio(a.url)
                    let item=try Prepared(a,m,source,mode:.auto)
                    precondition(item.bars==2 && item.bridge==nil && m.plan.vocalBreak)
                    let url=dir.appendingPathComponent("Counterpoint-07-Two-Bars.m4a")
                    try Bounce.excerpt(a,b,source,item,to:url,lead:8*a.bar,tail:8*b.bar,format:.aac)
                    let check=try Audio(url)
                    print("Two bars",item.start,item.entry,Double(printFrames(item.ptr))/48000,check.clip().frames)
                }
            }
        }
    }
}
