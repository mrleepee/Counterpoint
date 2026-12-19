import AVFoundation
@main struct Formats {
    static func main()throws {
        let folder=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        for fmt in MixFormat.allCases {
            let dest=folder.appendingPathComponent((fmt == .aac ? "AAC":fmt == .alac ? "ALAC":"PCM")+"."+fmt.suffix)
            let stream=try WaveWriter(dest,format:fmt)
            for block in 0..<120 {
                var chunk=[Float](repeating:0,count:9600)
                for i in 0..<4800 {
                    let t=Double(block*4800+i)/48000
                    chunk[i*2]=Float(sin(t*440*2*Double.pi)*0.12)
                    chunk[i*2+1]=Float(sin(t*553*2*Double.pi)*0.17)
                }
                try stream.append(chunk)
            }
            try stream.close()
            let audio=try AVAudioFile(forReading:dest)
            precondition(audio.fileFormat.streamDescription.pointee.mFormatID == (fmt == .aac ? kAudioFormatMPEG4AAC:fmt == .alac ? kAudioFormatAppleLossless:kAudioFormatLinearPCM))
            print(fmt.rawValue,audio.length)
        }
    }
}
