import AVFoundation
import Foundation

extension Audio {
    static func decode(_ file: AVAudioFile, _ url: URL, _ buffer: AVAudioPCMBuffer) throws {
        do { try file.read(into: buffer); return }
        catch {
            let fm = FileManager.default
            guard let binary = ["/opt/homebrew/bin/ffmpeg","/usr/local/bin/ffmpeg"].first(where:fm.isExecutableFile(atPath:)) else {throw error}
            try fallback(binary,url,buffer)
        }
    }

    // Write into a private temporary file. Never leave the producer waiting
    // for a pipe reader or block the scanner indefinitely on a child process.
    private static func fallback(_ binary:String,_ url:URL,_ buffer:AVAudioPCMBuffer)throws {
        let proc=Process(), finished=DispatchSemaphore(value:0)
        let channels=Int(buffer.format.channelCount)
        let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".f32")
        defer {try? FileManager.default.removeItem(at:temp)}
        proc.executableURL=URL(fileURLWithPath:binary)
        proc.qualityOfService = .userInitiated
        proc.standardInput=FileHandle.nullDevice
        proc.standardError=FileHandle.nullDevice
        proc.standardOutput=FileHandle.nullDevice
        proc.arguments=["-nostdin","-loglevel","error","-n","-protocol_whitelist","file,pipe","-threads","1","-i",url.path,"-vn","-t","900","-ac",String(channels),"-ar",String(Int(buffer.format.sampleRate)),"-f","f32le",temp.path]
        proc.terminationHandler={_ in finished.signal()}
        try proc.run()
        if finished.wait(timeout:.now()+30) == .timedOut {
            if proc.isRunning {proc.terminate()}
            throw TrackError.timedOut
        }
        guard proc.terminationStatus==0 else {throw CocoaError(.fileReadCorruptFile)}
        let bytes=try Data(contentsOf:temp,options:.alwaysMapped)
        let n=min(Int(buffer.frameCapacity),bytes.count/(4*channels))
        guard n>0,let output=buffer.floatChannelData else {throw TrackError.quiet}
        bytes.withUnsafeBytes { raw in
            let input=raw.bindMemory(to:Float.self).baseAddress!
            for ch in 0..<channels {
                for j in 0..<n {output[ch][j]=input[j*channels+ch]}
            }
        }
        buffer.frameLength=UInt32(n)
    }
}
