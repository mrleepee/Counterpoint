import Foundation
import CryptoKit

enum StemScan {
    // Off by default: separation rests between passes so the Mac stays usable.
    static var fullSpeed:Bool {
        get {UserDefaults.standard.bool(forKey:"FullSpeedStems")}
        set {UserDefaults.standard.set(newValue,forKey:"FullSpeedStems")}
    }
    static let root=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/StemDeck")
    // Interface tests must not start a real separation.
    static var paused=false
    static var enabled:Bool {
        if paused {return false}
        let paths=["/opt/homebrew/bin/uv",root.appendingPathComponent("runtime/python/bin/python3").path,root.appendingPathComponent("models/torch/hub/checkpoints/5c90dfd2-34c22ccb.th").path]
        return paths.allSatisfy{FileManager.default.fileExists(atPath:$0)}
    }
    static func precomputed(_ track:Track)->Stems? {
        guard let url=StemCache.file(track,"json"),let file=try? Data(contentsOf:url) else{return nil}
        return try? validated(file,track.duration)
    }
    static func validated(_ raw:Data,_ duration:Double)throws->Stems {
        let result=try JSONDecoder().decode(Stems.self,from:raw)
        for channel in [result.vocals,result.drums,result.bass] {
            guard abs(Double(channel.count)/4-duration)<4,channel.allSatisfy({$0.isFinite && $0>=0}) else {throw CocoaError(.fileReadCorruptFile)}
        }
        return result
    }
    static func analyse(_ track:Track,six:Bool=false,stop:()->Bool = {false})throws->Stems {
        guard let tool=Bundle.main.url(forResource:"run-voices",withExtension:"sh") else {throw CocoaError(.fileNoSuchFile)}
        let task=Process(),done=DispatchSemaphore(value:0)
        let fm=FileManager.default
        let log=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString+".json")
        try Data().write(to:log,options:.withoutOverwriting)
        defer {try? fm.removeItem(at:log)}
        let file=try FileHandle(forWritingTo:log)
        defer {try? file.close()}
        task.executableURL=URL(fileURLWithPath:"/bin/bash")
        try FileManager.default.createDirectory(at:StemCache.local,withIntermediateDirectories:true)
        guard let hash=StemCache.digest(track) else{throw CocoaError(.fileReadUnknown)}
        task.arguments=[tool.path,track.id.path,StemCache.local.appendingPathComponent(hash+".stems").path]
        let music=StemCache.local.appendingPathComponent(hash+".music")
        let scratch=StemCache.local.appendingPathComponent(UUID().uuidString+".tmp")
        defer {try? fm.removeItem(at:scratch)}
        if six {task.arguments?.append(scratch.path)}
        task.environment=ProcessInfo.processInfo.environment.merging(["COUNTERPOINT_STEM_PACE":fullSpeed ? "full":"gentle"]){_,new in new}
        task.standardOutput=file
        task.terminationHandler={_ in done.signal()}
        task.qualityOfService = .utility
        try task.run()
        while done.wait(timeout:.now()+0.25) == .timedOut {
            if stop() && task.isRunning {task.terminate()}
        }
        if stop() {throw CancellationError()}
        let raw=try Data(contentsOf:log)
        guard task.terminationStatus==0 else {throw CocoaError(.fileReadUnknown)}
        let curves=try validated(raw,track.duration)
        if six {
            let bytes=try scratch.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
            guard bytes%12==0,abs(Double(bytes)/529200-track.duration)<0.1 else{throw CocoaError(.fileReadCorruptFile)}
            if fm.fileExists(atPath:music.path) {_ = try fm.replaceItemAt(music,withItemAt:scratch)}
            else {try fm.moveItem(at:scratch,to:music)}
        }
        try raw.write(to:StemCache.local.appendingPathComponent(hash+".json"),options:.atomic)
        return curves
    }
}
