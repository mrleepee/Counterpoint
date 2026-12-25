import Foundation

struct Crate: Codable {
    var tracks: [Track] = []
    var votes: [Vote] = []
    var emptyDecks:Bool?
    var liveOnB:Bool?
    var returnHeld:Bool?
    var last: URL?
    var queued: URL?
    var method: String?
    var pairs: [SavedPair]?
    var pads:[String:[Int:Double]]?
    var lastCues: PairCues?
    // Tracks whose files are missing, usually because a drive is unplugged.
    var offline:[Track]?
    static var folder=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Counterpoint")
    static var location:URL {folder.appendingPathComponent("Crate-v2.json")}
    static var backups:URL {folder.appendingPathComponent("Backups")}
    static var warning=""
    static var writable=true
    private struct Locked:LocalizedError {
        var errorDescription:String? {"The existing crate could not be opened or copied, so it has not been replaced."}
    }

    static func read() -> Crate {
        let fm=FileManager.default
        warning="";writable=true
        let source=fm.fileExists(atPath:location.path) ? location:folder.appendingPathComponent("Crate-v1.json")
        guard fm.fileExists(atPath:source.path) else{return Crate()}
        if let saved=decode(source) {return saved}
        // Set the damaged file aside before anything can write over it.
        let copy=folder.appendingPathComponent("Crate-unreadable-"+stamp("yyyy-MM-dd-HHmmss")+".json")
        if !fm.contentsEqual(atPath:source.path,andPath:copy.path) {
            do {try fm.copyItem(at:source,to:copy)} catch {writable=false}
        }
        let kept=writable ? " The damaged file is kept as "+copy.lastPathComponent+".":" Changes will not be saved."
        for file in saves().reversed() {
            if let saved=decode(file) {
                warning="The crate could not be opened. Using the backup from "+String(file.deletingPathExtension().lastPathComponent.dropFirst(6))+"."+kept
                return saved
            }
        }
        warning="The crate could not be opened and there is no backup."+kept
        return Crate()
    }
    private static func decode(_ file:URL)->Crate? {
        guard let data=try? Data(contentsOf:file),var saved=try? JSONDecoder().decode(Self.self,from:data) else{return nil}
        func usable(_ t:Track)->Bool {t.data.count==18 && !t.wave.isEmpty && t.bpm>0}
        saved.tracks.removeAll{!usable($0)}
        saved.offline?.removeAll{!usable($0)}
        let all=saved.tracks+(saved.offline ?? [])
        _=saved.sort(Set(all.map{$0.id}.filter{!FileManager.default.fileExists(atPath:$0.path)}))
        return saved
    }
    // Move tracks between the library and the offline list. False if nothing moved.
    mutating func sort(_ missing:Set<URL>,keeping loaded:[URL]=[])->Bool {
        let away=missing.subtracting(loaded)
        var seen=Set<URL>()
        let all=(tracks+(offline ?? [])).filter{seen.insert($0.id).inserted}
        guard Set((offline ?? []).map{$0.id}) != away.intersection(seen) || all.count != tracks.count+(offline?.count ?? 0) else{return false}
        tracks=all.filter{!away.contains($0.id)}
        let out=all.filter{away.contains($0.id)}
        offline=out.isEmpty ? nil:out
        return true
    }
    func save() throws {
        guard Self.writable else{throw Locked()}
        try FileManager.default.createDirectory(at:Self.folder,withIntermediateDirectories:true)
        Self.backup()
        try JSONEncoder().encode(self).write(to:Self.location,options:.atomic)
    }
    // Copy the last saved crate once a day, before its first change. Keep two weeks.
    static func backup(_ name:String?=nil) {
        let fm=FileManager.default
        let copy=backups.appendingPathComponent((name ?? "Crate-"+stamp("yyyy-MM-dd"))+".json")
        guard fm.fileExists(atPath:location.path),!fm.fileExists(atPath:copy.path) else{return}
        try? fm.createDirectory(at:backups,withIntermediateDirectories:true)
        try? fm.copyItem(at:location,to:copy)
        for old in saves().dropLast(14) {try? fm.removeItem(at:old)}
    }
    private static func saves()->[URL] {
        let files=(try? FileManager.default.contentsOfDirectory(at:backups,includingPropertiesForKeys:nil)) ?? []
        return files.filter{$0.lastPathComponent.hasPrefix("Crate-") && $0.pathExtension=="json"}
            .sorted{$0.lastPathComponent<$1.lastPathComponent}
    }
    static func stamp(_ format:String)->String {
        let f=DateFormatter()
        f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat=format
        return f.string(from:Date())
    }
    static func expand(_ urls: [URL]) -> [URL] {
        let fm = FileManager.default
        let formats = ["mp3","aac","aif","aiff","m4a","wav","flac","caf"]
        var list = [URL](), seen = Set<URL>()
        func add(_ url: URL) {
            let u = url.standardizedFileURL
            if formats.contains(u.pathExtension.lowercased()) && seen.insert(u).inserted {list.append(u)}
        }
        for u in urls where u.isFileURL {
            if (try? u.resourceValues(forKeys:[.isDirectoryKey]).isDirectory) == true {
                if let folder = fm.enumerator(at:u,includingPropertiesForKeys:nil,options:[.skipsHiddenFiles,.skipsPackageDescendants]){
                    for case let item as URL in folder {add(item)}
                }
            } else if ["m3u","m3u8"].contains(u.pathExtension.lowercased()), let text = try? String(contentsOf:u,encoding:.utf8) {
                for line in text.components(separatedBy:.newlines) where !line.hasPrefix("#") && !line.isEmpty {
                    if let file = URL(string:line),file.isFileURL { add(file) }
                    else if !line.contains("://") { add(URL(fileURLWithPath:line,relativeTo:u.deletingLastPathComponent())) }
                }
            } else {add(u)}
        }
        return list
    }
}
