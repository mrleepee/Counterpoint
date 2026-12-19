import Foundation
import CryptoKit
enum StemCache {
    static let local=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("Counterpoint/Parts")
    static var included:URL {
        let base=Bundle.main.bundleURL
        let folder=base.pathExtension=="app" ? (Bundle.main.resourceURL ?? base):URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("build")
        return folder.appendingPathComponent("Analysis")
    }
    static func digest(_ t:Track)->String? {
        guard let data=try? Data(contentsOf:t.url,options:.mappedIfSafe) else{return nil}
        return SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
    }
    static func file(_ t:Track,_ ext:String)->URL? {
        guard let id=digest(t) else{return nil}
        return [local,included].map{$0.appendingPathComponent(id+"."+ext)}.first{FileManager.default.fileExists(atPath:$0.path)}
    }
    static func parts(_ t:Track,seconds:Double)->Data? {
        guard let url=file(t,"stems"),let data=try? Data(contentsOf:url,options:.alwaysMapped),
              data.count%12==0, abs(Double(data.count)/529200-seconds)<0.1 else{return nil}
        return data
    }
    static func withParts<R>(_ data:Data?,_ body:(CPParts)throws->R) rethrows ->R {
        guard let data else{return try body(CPParts())}
        return try data.withUnsafeBytes{raw in
            try body(CPParts(data:raw.bindMemory(to:Int16.self).baseAddress,frames:Int32(data.count/12)))
        }
    }
}
