import Foundation
import AVFoundation

enum TrackError: LocalizedError {
    case duration, quiet, timedOut
    var errorDescription: String? {
        switch self {
        case .duration: return "Use a track from 10 seconds to 15 minutes (up to 60 million frames)."
        case .quiet: return "No usable audio detected."
        case .timedOut: return "Audio decoding took longer than 30 seconds."
        }
    }
}
// Decoded once during init. Only immutable sample pointers leave this owner.
final class Audio: @unchecked Sendable {
    private let pcm: AVAudioPCMBuffer
    let detail:[Float]
    init(_ url: URL) throws {
        let file = try AVAudioFile(forReading: url)
        let fmt = file.processingFormat
        guard file.length >= Int64(10*fmt.sampleRate), file.length <= Int64(900*fmt.sampleRate),
              file.length <= 60000000, fmt.channelCount <= 2,
              let buffer = AVAudioPCMBuffer(pcmFormat: fmt,frameCapacity: AVAudioFrameCount(file.length))
        else { throw TrackError.duration }
        try Self.decode(file,url,buffer)
        guard buffer.frameLength >= UInt32(10*fmt.sampleRate) else { throw TrackError.duration }
        pcm = buffer
        var bins=[Float](repeating:0,count:4*Int(ceil(Double(buffer.frameLength)*500/fmt.sampleRate)))
        let p=buffer.floatChannelData!
        let samples=CPClip(left:p[0],right:p[fmt.channelCount>1 ? 1:0],frames:Int32(buffer.frameLength),hz:fmt.sampleRate,bpm:0,anchor:0,gain:1,confidence:0)
        waveDetail(samples,&bins,Int32(bins.count/4))
        detail=bins
    }
    func clip(_ t: Track? = nil) -> CPClip {
        let p = pcm.floatChannelData!
        return CPClip(left:p[0],right:p[pcm.format.channelCount > 1 ? 1 : 0],frames:Int32(pcm.frameLength),
                      hz:pcm.format.sampleRate,bpm:t?.bpm ?? 0,anchor:t?.downbeat ?? 0,
                      gain:min((t?.solco?.lufs ?? 0) < -25 ? 7.0:2.4,0.127/(t?.rms ?? 0.127)),confidence:t?.confidence ?? 0)
    }
}

struct Track: Identifiable, Codable {
    let url: URL
    var id: URL { url }
    let duration: Double
    let data: [Double]
    let wave: [Float]
    let modified: Date?
    var grid: Grid?
    var stems: Stems?
    var solco: SolcoTrack?
    var crateName: String?
    var bpm: Double { data[0] }
    var cue: Double { data[1] }
    var confidence: Double { data[2] }
    var rms: Double { data[3] }
    var energy: Double { min(1, data[4]*0.86 + data[5]*0.55 + rms) }
    var name: String { url.deletingPathExtension().lastPathComponent.replacingOccurrences(of:"^[0-9]{1,3}[. _-]+",with:"",options:.regularExpression) }
    var title: String { solco?.title ?? name.components(separatedBy:" - ").last! }
    var artist: String { if let s=solco {return s.artist};return name.contains(" - ") ? name.components(separatedBy:" - ").dropLast().joined(separator:" – ") : url.deletingLastPathComponent().lastPathComponent }
    var key: String {
        if let label=solco?.camelot,let code=Int(label.dropLast()),(1...12).contains(code),["A","B"].contains(String(label.suffix(1))) {
            let minor=label.hasSuffix("A")
            let root=((code-1)*7+8+(minor ? 0:3))%12
            return ["C","D♭","D","E♭","E","F","F♯","G","A♭","A","B♭","B"][root]+(minor ? "m":"")
        }
        let profiles = [[6.35,2.23,3.48,2.33,4.38,4.09,2.52,5.19,2.39,3.66,2.29,2.88],
                        [6.33,2.68,3.52,5.38,2.60,3.53,2.54,4.75,3.98,2.69,3.34,3.17]]
        var best = -Double.infinity, label = ""
        for mode in 0...1 {
            for root in 0..<12 {
                var score = 0.0
                for j in 0..<12 { score += data[6+(root+j)%12]*profiles[mode][j] }
                if score > best {
                    best = score
                    label = ["C","D♭","D","E♭","E","F","F♯","G","A♭","A","B♭","B"][root] + (mode == 1 ? "m" : "")
                }
            }
        }
        return label
    }
    init(_ url: URL, _ audio: Audio) throws {
        self.url = url
        modified = try? url.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate
        let a = audio.clip()
        duration = Double(a.frames)/a.hz
        var s = [Double](repeating:0,count:18), w = [Float](repeating:0,count:720)
        var bands=[UInt8](repeating:0,count:(Int(duration*40)+2)*4)
        inspectClip(a,&s,&w,Int32(w.count),&bands)
        guard s[3] > 0.0001, s.allSatisfy({$0.isFinite}) else { throw TrackError.quiet }
        if s[2] > 0.8 && s[1] > 0.15 {
            let phase = s[1].truncatingRemainder(dividingBy:60/s[0])
            let firstBeat = min(phase,60/s[0]-phase)
            if firstBeat < 0.035 && stride(from:3,to:24,by:4).contains(where:{bands[$0]>110}) {s[1]=0}
        }
        data = s
        grid = Grid.analyse(Data(bands),s[0],s[1],duration)
        let peak = w.max() ?? 1
        wave = w.map { sqrt($0/max(peak,0.001)) }
    }
}

extension Track {
    var bar:Double { 240/bpm }
    var downbeat:Double {
        if let info=solco,let anchor=info.firstBar,abs(info.bpm-bpm)<0.12 {return anchor}
        guard let g=grid,confidence>0.7 else{return cue}
        let beat=bar/4
        let first=(0..<min(200,g.samples.count/4)).first {
            let p=$0*4
            return max(g.samples[p],g.samples[p+1],g.samples[p+2])>90 && g.samples[p+3]>40
        }
        guard let j=first else{return cue}
        let t=Double(j)/40
        let anchor=cue+((t-cue)/beat).rounded()*beat
        return abs(t-anchor)<0.07 ? max(0,anchor):cue
    }
}
