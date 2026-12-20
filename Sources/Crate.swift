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
    static var location: URL {
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Counterpoint/Crate-v2.json")
    }
    static func read() -> Crate {
        let source = FileManager.default.fileExists(atPath:location.path) ? location : location.deletingLastPathComponent().appendingPathComponent("Crate-v1.json")
        guard let data = try? Data(contentsOf:source), var saved = try? JSONDecoder().decode(Self.self,from:data) else {return Crate()}
        saved.tracks.removeAll { $0.data.count != 18 || $0.wave.isEmpty || $0.bpm <= 0 || !FileManager.default.fileExists(atPath:$0.url.path) }
        return saved
    }
    func save() throws {
        try FileManager.default.createDirectory(at:Self.location.deletingLastPathComponent(),withIntermediateDirectories:true)
        try JSONEncoder().encode(self).write(to:Self.location,options:.atomic)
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
