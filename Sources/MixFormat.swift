import Foundation
enum MixFormat:String,CaseIterable {
    case aac="M4A · AAC 256 kbps"
    case alac="M4A · Apple Lossless 24-bit"
    case wav="WAV · 16-bit PCM"
    var suffix:String { self == .wav ? "wav":"m4a" }
}

enum EncodingError:LocalizedError {
    case missing,failed
    var errorDescription:String? {
        switch self {
        case .missing:return "M4A export needs FFmpeg. Use WAV or install FFmpeg with Homebrew."
        case .failed:return "Could not finish the M4A file. Check the destination and free space."
        }
    }
}

// One encoder per export. Supply the stereo float mix in blocks, never a 16-bit intermediate.
final class M4AEncoder {
    private let process=Process(),pipe=Pipe()
    private let finished=DispatchSemaphore(value:0)
    init(_ url:URL,_ format:MixFormat)throws {
        let home=FileManager.default.homeDirectoryForCurrentUser
        let paths=["/opt/homebrew/bin/ffmpeg","/usr/local/bin/ffmpeg",home.appendingPathComponent("Library/Application Support/StemDeck/ffmpeg/ffmpeg").path]
        guard let path=paths.first(where:FileManager.default.isExecutableFile(atPath:)) else {throw EncodingError.missing}
        let options=format == .alac ? ["-c:a","alac","-sample_fmt","s32p"]:["-c:a","aac","-b:a","256k"]
        process.executableURL=URL(fileURLWithPath:path)
        process.arguments=["-v","error","-nostdin","-n","-f","f32le","-ar","48000","-ac","2","-i","pipe:0"]+options+[url.path]
        process.standardInput=pipe
        process.standardOutput=FileHandle.nullDevice
        process.standardError=FileHandle.nullDevice
        let done=finished
        process.terminationHandler={_ in done.signal()}
        _=fcntl(pipe.fileHandleForWriting.fileDescriptor,F_SETNOSIGPIPE,1)
        try process.run()
    }
    func write(_ data:[Float])throws {
        try data.withUnsafeBytes {try pipe.fileHandleForWriting.write(contentsOf:Data($0))}
    }
    func finish()throws {
        try pipe.fileHandleForWriting.close()
        guard finished.wait(timeout:.now()+60) == .success,process.terminationStatus==0 else {throw EncodingError.failed}
    }
    deinit {
        try? pipe.fileHandleForWriting.close()
        if process.isRunning {process.terminate()}
    }
}
