import AVFoundation

// Generated house loops, so the interface tests need no music library.
enum Synthetic {
    static func track(_ folder:URL,_ name:String,bpm:Double,root:Double,bars:Int=72)throws->Track {
        let url=folder.appendingPathComponent(name+".wav")
        let rate=44100.0,beat=60/bpm
        let count=Int(Double(bars)*4*beat*rate)
        let format=AVAudioFormat(standardFormatWithSampleRate:rate,channels:2)!
        let buffer=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:UInt32(count))!
        buffer.frameLength=UInt32(count)
        let l=buffer.floatChannelData![0],r=buffer.floatChannelData![1]
        var seed:UInt32=7
        for i in 0..<count {
            let t=Double(i)/rate,phase=t.truncatingRemainder(dividingBy:beat)
            let bar=Int(t/(4*beat)),quiet=(32..<40).contains(bar)
            seed=seed &* 1664525 &+ 1013904223
            let noise=Double(seed)/Double(UInt32.max)*2-1
            let kick=quiet ? 0:0.7*exp(-phase*18)*sin(2 * .pi*(48*phase+9*(1-exp(-phase*30))))
            let off=(phase+beat/2).truncatingRemainder(dividingBy:beat)
            let hat=0.12*exp(-off*55)*noise
            let step=[0.0,3,5,7][(bar/2)%4],f=root*pow(2,step/12)
            let bass=quiet ? 0:0.16*sin(2 * .pi*f*t)*(phase>beat*0.3 ? 1:0.2)
            let chord=0.05*(sin(2 * .pi*4*f*t)+sin(2 * .pi*4.76*f*t)+sin(2 * .pi*6*f*t))
            l[i]=Float(kick+hat+bass+chord);r[i]=Float(kick+hat*0.8+bass+chord*0.9)
        }
        do {
            let file=try AVAudioFile(forWriting:url,settings:[AVFormatIDKey:kAudioFormatLinearPCM,AVSampleRateKey:rate,
                AVNumberOfChannelsKey:2,AVLinearPCMBitDepthKey:16,AVLinearPCMIsFloatKey:false])
            try file.write(from:buffer)
        }
        let id=url.standardizedFileURL
        var t=try Track(id,Audio(id))
        t.crateName="House"
        return t
    }
}
