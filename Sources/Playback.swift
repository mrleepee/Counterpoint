import AVFoundation
import Foundation

final class Playback {
    let engine = AVAudioEngine()
    var node: AVAudioSourceNode?
    private(set) var live: Audio?
    private(set) var waiting: Prepared?
    // True once playback has been asked for, so a stopped engine means a lost device.
    private(set) var wanted = false
    // Interface tests render by hand and must never reach the speakers.
    static var silent = false
    var stopped: Bool { wanted && !engine.isRunning }
    var onChange: (() -> Void)?
    private var watcher: NSObjectProtocol?
    init() {
        watcher = NotificationCenter.default.addObserver(forName:.AVAudioEngineConfigurationChange,object:engine,queue:.main) { [weak self] _ in
            self?.onChange?()
        }
    }
    struct NoOutput: LocalizedError {
        var errorDescription: String? { "No sound output is connected." }
    }
    // The engine stops itself when the device or its format changes.
    func restart() throws {
        engine.stop()
        guard engine.outputNode.outputFormat(forBus:0).sampleRate > 0 else { throw NoOutput() }
        engine.connect(engine.mainMixerNode,to:engine.outputNode,format:nil)
        try engine.start()
    }
    func start() throws {
        guard !Self.silent else {return}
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
        if !engine.isRunning {try wanted ? restart():engine.start()}
        wanted = true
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
    deinit {
        if let watcher {NotificationCenter.default.removeObserver(watcher)}
        engine.stop();reset()
    }
}
