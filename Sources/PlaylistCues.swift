import Foundation

// Optional cue metadata in an otherwise standard extended M3U playlist.
// References are zero-based indexes into the playlist's unique local recordings.
struct PlaylistCues: Decodable {
    struct Link: Decodable {
        let a,b:Int
        let method:String
        let points:PairCues
    }
    let pads:[[Double]]
    let pairs:[Link]

    static func read(_ urls:[URL]) -> PlaylistCues? {
        guard urls.count==1,let url=urls.first,
              ["m3u8","m3u"].contains(url.pathExtension.lowercased()),
              let text=try? String(contentsOf:url,encoding:.utf8) else{return nil}
        let prefix="#COUNTERPOINT:1:"
        guard let line=text.split(whereSeparator:{$0.isNewline}).first(where:{$0.hasPrefix(prefix)}),
              line.utf8.count<=1048576 else{return nil}
        return try? JSONDecoder().decode(Self.self,from:Data(line.dropFirst(prefix.count).utf8))
    }
    func merge(into crate:inout Crate,files:[URL]) {
        guard pads.count==files.count else{return}
        let library=Dictionary(crate.tracks.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        let tracks=files.compactMap{library[$0]}
        guard tracks.count==files.count else{return}
        var hot=crate.pads ?? [:]
        for (t,marks) in zip(tracks,pads) {
            for (j,time) in marks.prefix(8).enumerated() where time>=0 && time<t.duration {
                if hot[t.id.path]?[j]==nil {hot[t.id.path,default:[:]][j]=time}
            }
        }
        crate.pads=hot
        let prior=crate.pairs ?? []
        var used=Set(prior.map{$0.id})
        var added=[SavedPair]()
        for link in pairs {
            let p=link.points
            guard tracks.indices.contains(link.a),tracks.indices.contains(link.b),link.a != link.b,
                  TransitionMode(rawValue:link.method) != nil,
                  let out=p.out, out>=0, out<tracks[link.a].duration,
                  let entry=p.entry,entry>=0,entry<tracks[link.b].duration,
                  [2,3,4,6,8,16].contains(p.bridgeBars ?? 2),[2,4,6,8,16].contains(p.blendBars ?? 8) else{continue}
            let pair=SavedPair(from:files[link.a],to:files[link.b],method:link.method,points:p)
            if used.insert(pair.id).inserted {added.append(pair)}
        }
        crate.pairs=added+prior
    }
}
