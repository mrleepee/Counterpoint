import Foundation

// Audio planes are immutable after init. Only the audio callback updates ramp gains.
// Transport and lane-mask changes cross threads through C++ atomics.
final class MashSong: @unchecked Sendable {
    let ptr:UnsafeMutableRawPointer
    let frames:Int,block:Int
    let bpm:Double
    let choices:[MashLoop]
    let tracks:[Track]
    let arrangement:[[Float]]
    static let stages=["Intro","Groove","Hook","Break","All in","Outro"]
    init(_ bank:MashBank,take:Int=0,previous:[MashLoop]=[])throws {
        choices=try bank.assign(take:take,previous:previous)
        bpm=bank.bpm;block=bank.frames;frames=bank.frames*6
        tracks=bank.tracks
        guard let song=cpSong(Int32(frames)) else{throw MashError.message("Insufficient memory for the mix.")}
        ptr=song
        let variations:[[Float]]=[
            [1,1,1,0,1,1], [0,1,1,0,1,1], [0.85,1,0.65,0.55,1,1],
            [0.67,1,0.54,0.87,0.86,0], [0,0,1,0.8,1,0]
        ]
        var grid=variations
        if take%2==1 {
            grid[3]=[0,0.85,1,0.6,1,0.78]
            grid[4]=[0.87,0,1,0,1,0]
            grid[1][0]=0.84
        }
        arrangement=grid
        for (i,pick) in choices.enumerated() {
            let other=bank.candidates.first{$0.role==pick.role && $0.source==pick.source && $0.time != pick.time}
            for section in 0..<6 where grid[i][section]>0 {
                var clip=pick
                if let other, (section==3 || (section==1 && i==3) || (section==5 && i==1)) {clip=other}
                var shape:Int32=0
                if section==5 {shape=3}
                else if section==0 && i==3 || section==3 && i==2 {shape=2}
                else if i>=3 && (section==3 || section==4 || section==0) {shape=1}
                cpPlace(song,Int32(i),clip.audio,Int32(block),Int32(section*block),grid[i][section],shape)
            }
        }
    }
    deinit{cpDestroySong(ptr)}
    var seconds:Double {Double(frames)/48000}
    func write(_ url:URL,_ format:MixFormat,mask:Int32=31)throws {
        let writer=try WaveWriter(url,format:format)
        for start in stride(from:0,to:frames,by:16384) {
            let count=min(frames-start,16384)
            var values=[Float](repeating:0,count:2*count)
            cpBounce(ptr,mask,Int32(start),Int32(count),&values)
            try writer.append(values)
        }
        try writer.close()
    }
}
