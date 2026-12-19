import AVFoundation
import Foundation

final class Playback {
    let engine = AVAudioEngine()
    var node: AVAudioSourceNode?
    private(set) var live: Audio?
    private(set) var waiting: Prepared?
    func start() throws {
        if node == nil {
            let format = AVAudioFormat(standardFormatWithSampleRate:48000,channels:2)!
            let source = AVAudioSourceNode(format:format) { _,_,n,raw in
                let list = UnsafeMutableAudioBufferListPointer(raw)
                guard list.count == 2,let l = list[0].mData,let r = list[1].mData else {return -1}
                render(l.assumingMemoryBound(to:Float.self),r.assumingMemoryBound(to:Float.self),Int32(n))
                return noErr
            }
            engine.attach(source)
            engine.connect(source,to:engine.mainMixerNode,format:format)
            node = source
        }
        if !engine.isRunning {try engine.start()}
    }
    func current(_ t: Track, _ audio: Audio) {
        loadA(audio.clip(t))
        live = audio
        waiting = nil
    }
    func queue(_ m: Match,_ item: Prepared,hold:Bool=false) {
        queueDeck(item.audio.clip(m.track),item.ptr,item.start,hold ? 1:0)
        waiting = item
    }
    func clearNext() -> Bool {
        guard removeB() != 0 else {return false}
        waiting = nil
        return true
    }
    func advance() {
        live = waiting?.audio
        waiting = nil
    }
    func reset() {
        loadA(CPClip())
        live = nil
        waiting = nil
    }
    deinit {engine.stop();reset()}
}
