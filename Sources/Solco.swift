import Foundation
import SQLite3

struct SolcoTrack: Identifiable,Codable {
    let url: URL
    var id: URL {url}
    let title,artist,style,camelot,tempo: String
    let bpm,energy,dance,vocals,lufs,drive: Double
    var firstBar:Double?=nil
    var playlists:[String]?=nil
}
enum Solco {
    static let path = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/com.getsolco.Solco/library.sqlite3").path
    static func catalogue() throws -> [SolcoTrack] {
        var db: OpaquePointer?
        defer { if let db {sqlite3_close(db)} }
        guard sqlite3_open_v2(path,&db,SQLITE_OPEN_READONLY,nil)==SQLITE_OK else {throw CocoaError(.fileReadNoPermission)}
        sqlite3_busy_timeout(db,1000)
        let query = """
        SELECT l.path,t.title,t.artist,t.perceptual_style,t.detected_key_camelot,
        t.effective_grid_tempo_regime,coalesce(t.effective_grid_bpm,t.detected_bpm),
        t.perceptual_energy,t.perceptual_dance,t.perceptual_vocals,t.audio_profile_lufs,t.perceptual_drive
        FROM tracks t JOIN file_locations l ON l.track_id=t.id
        WHERE l.state='present' AND t.state='present' ORDER BY t.artist,t.title
        """
        var stmt:OpaquePointer?
        guard sqlite3_prepare_v2(db,query,-1,&stmt,nil)==SQLITE_OK else { throw CocoaError(.fileReadCorruptFile) }
        defer {sqlite3_finalize(stmt)}
        func value(_ i:Int32)->String {sqlite3_column_text(stmt,i).map{String(cString:$0)} ?? ""}
        func num(_ i:Int32)->Double {sqlite3_column_double(stmt,i)}
        var list=[SolcoTrack](),seen=Set<URL>()
        while true {
            let result=sqlite3_step(stmt)
            if result==SQLITE_DONE {break}
            guard result==SQLITE_ROW else {throw CocoaError(.fileReadUnknown)}
            guard value(0).hasPrefix("/") else {continue}
            let url=URL(fileURLWithPath:value(0)).standardizedFileURL
            guard seen.insert(url).inserted else {continue}
            list.append(SolcoTrack(url:url,title:value(1),artist:value(2),style:value(3),camelot:value(4),tempo:value(5),
                                   bpm:num(6),energy:num(7),dance:num(8),vocals:num(9),lufs:num(10),drive:num(11)))
        }
        enrich(db,&list)
        return list
    }
}

extension Solco {
    // All enrichment is optional. Unknown grid versions leave the local estimate intact.
    static func enrich(_ db:OpaquePointer?,_ list:inout [SolcoTrack]) {
        let map=Dictionary(uniqueKeysWithValues:list.enumerated().map{($1.id.path,$0)})
        func rows(_ sql:String,_ visit:(Int,OpaquePointer)->Void) {
            var query:OpaquePointer?
            guard sqlite3_prepare_v2(db,sql,-1,&query,nil)==SQLITE_OK,let query else{return}
            defer{sqlite3_finalize(query)}
            while sqlite3_step(query)==SQLITE_ROW {
                if let path=sqlite3_column_text(query,0),let index=map[String(cString:path)] {visit(index,query)}
            }
        }
        rows("SELECT l.path,p.name FROM playlist_nodes p JOIN playlist_entries e ON e.playlist_id=p.id JOIN file_locations l ON l.track_id=e.track_id WHERE l.state='present'"){i,q in
            guard let name=sqlite3_column_text(q,1) else{return}
            list[i].playlists=(list[i].playlists ?? [])+[String(cString:name)]
        }
        rows("SELECT l.path,substr(a.payload,1,136) FROM analysis_artifacts a JOIN file_locations l ON l.track_id=a.track_id WHERE a.kind='detected_beat_grid' AND l.state='present' ORDER BY a.created_at_ms"){i,q in
            guard sqlite3_column_bytes(q,1)==136,let ptr=sqlite3_column_blob(q,1) else{return}
            let raw=UnsafeRawBufferPointer(start:ptr,count:136)
            guard raw.loadUnaligned(as:UInt64.self)==0x0000000147424652 else{return}
            let tempo=raw.loadUnaligned(fromByteOffset:16,as:Double.self)
            guard abs(tempo-list[i].bpm)<0.12,tempo>50,tempo<220 else{return}
            for offset in stride(from:40,to:136,by:24) where raw.loadUnaligned(fromByteOffset:offset+8,as:UInt32.self)==1 {
                let t=raw.loadUnaligned(fromByteOffset:offset,as:Double.self)
                if t>=0 && t<20 {list[i].firstBar=max(0,t-0.017)}
                break
            }
        }
    }
}
