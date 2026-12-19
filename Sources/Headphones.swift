import AVFoundation
import AudioToolbox
import CoreAudio

struct Speaker: Identifiable {
    let id: AudioDeviceID
    let name: String
}

enum Routes {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static func property<T>(_ id:AudioObjectID,_ key:AudioObjectPropertySelector,_ fallback:T)->T {
        var addr=AudioObjectPropertyAddress(mSelector:key,mScope:kAudioObjectPropertyScopeGlobal,mElement:0)
        var size=UInt32(MemoryLayout<T>.size)
        var value=fallback
        let status=withUnsafeMutableBytes(of:&value) {
            AudioObjectGetPropertyData(id,&addr,0,nil,&size,$0.baseAddress!)
        }
        return status == noErr ? value:fallback
    }
    static var master:AudioDeviceID {property(system,kAudioHardwarePropertyDefaultOutputDevice,UInt32(0))}
    static func name(_ id:AudioDeviceID)->String {
        guard id != 0,let label=property(id,kAudioObjectPropertyName,Optional<Unmanaged<CFString>>.none) else{return "Unavailable"}
        return label.takeRetainedValue() as String
    }
    static func stereo(_ id:AudioDeviceID)->Bool {
        var addr=AudioObjectPropertyAddress(mSelector:kAudioDevicePropertyStreamConfiguration,mScope:kAudioDevicePropertyScopeOutput,mElement:0)
        var size:UInt32=0
        guard AudioObjectGetPropertyDataSize(id,&addr,0,nil,&size)==noErr,size>=MemoryLayout<AudioBufferList>.size else{return false}
        let raw=UnsafeMutableRawPointer.allocate(byteCount:Int(size),alignment:MemoryLayout<AudioBufferList>.alignment)
        defer {raw.deallocate()}
        guard AudioObjectGetPropertyData(id,&addr,0,nil,&size,raw)==noErr else{return false}
        return UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to:AudioBufferList.self)).reduce(0){$0+$1.mNumberChannels}>=2
    }
    static func outputs()->[Speaker] {
        var addr=AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDevices,mScope:kAudioObjectPropertyScopeGlobal,mElement:0)
        var size:UInt32=0
        guard AudioObjectGetPropertyDataSize(system,&addr,0,nil,&size)==noErr,size>0 else{return []}
        var ids=[AudioDeviceID](repeating:0,count:Int(size)/4)
        guard AudioObjectGetPropertyData(system,&addr,0,nil,&size,&ids)==noErr else{return []}
        return ids.filter(stereo).map{Speaker(id:$0,name:name($0))}
    }
    static func device(_ unit:AudioUnit?)->AudioDeviceID {
        var id:UInt32=0,size:UInt32=4
        guard let unit,AudioUnitGetProperty(unit,kAudioOutputUnitProperty_CurrentDevice,kAudioUnitScope_Global,0,&id,&size)==noErr else{return 0}
        return id
    }
    static func separate(_ id:AudioDeviceID,defaultID:AudioDeviceID,active:AudioDeviceID)->Bool {
        id != 0 && active != 0 && defaultID != 0 && id != defaultID && id != active
    }
}

// Bind a dedicated HAL output explicitly. Never connect this bus to the
// default output or to AVAudioEngine's main mixer.
final class Headphones {
    private var unit:AudioUnit?
    private let rate=UnsafeMutablePointer<Double>.allocate(capacity:1)
    private var owner:Audio?
    init(){rate.initialize(to:48000)}
    deinit {stop();rate.deinitialize(count:1);rate.deallocate()}
    func stop(){
        monitorSource(CPClip(),0,1)
        if let unit {
            AudioOutputUnitStop(unit)
            AudioUnitUninitialize(unit)
            AudioComponentInstanceDispose(unit)
        }
        unit=nil
        owner=nil
    }
    func valid(_ id:AudioDeviceID)->Bool {
        Routes.device(unit)==id && Routes.property(id,kAudioDevicePropertyDeviceIsAlive,UInt32(0)) != 0 &&
        Routes.property(id,kAudioDevicePropertyNominalSampleRate,0.0)==rate.pointee
    }
    func start(_ id:AudioDeviceID,audio:Audio,clip:CPClip,time:Double,speed:Double)throws {
        stop()
        var desc=AudioComponentDescription(componentType:kAudioUnitType_Output,componentSubType:kAudioUnitSubType_HALOutput,componentManufacturer:kAudioUnitManufacturer_Apple,componentFlags:0,componentFlagsMask:0)
        guard let component=AudioComponentFindNext(nil,&desc) else{throw Failure()}
        try check(AudioComponentInstanceNew(component,&unit))
        guard let unit else{throw Failure()}
        var output=id
        try check(AudioUnitSetProperty(unit,kAudioOutputUnitProperty_CurrentDevice,kAudioUnitScope_Global,0,&output,4))
        rate.pointee=Routes.property(id,kAudioDevicePropertyNominalSampleRate,0.0)
        guard rate.pointee>0,let format=AVAudioFormat(standardFormatWithSampleRate:rate.pointee,channels:2) else{throw Failure()}
        try check(AudioUnitSetProperty(unit,kAudioUnitProperty_StreamFormat,kAudioUnitScope_Input,0,format.streamDescription,UInt32(MemoryLayout<AudioStreamBasicDescription>.size)))
        var callback=AURenderCallbackStruct(inputProc:{ context,_,_,_,frames,data in
            guard let data else{return kAudio_ParamError}
            let list=UnsafeMutableAudioBufferListPointer(data)
            guard list.count==2,let l=list[0].mData,let r=list[1].mData else{return kAudio_ParamError}
            monitorRender(l.assumingMemoryBound(to:Float.self),r.assumingMemoryBound(to:Float.self),Int32(frames),context.load(as:Double.self))
            return noErr
        },inputProcRefCon:UnsafeMutableRawPointer(rate))
        try check(AudioUnitSetProperty(unit,kAudioUnitProperty_SetRenderCallback,kAudioUnitScope_Input,0,&callback,UInt32(MemoryLayout<AURenderCallbackStruct>.size)))
        try check(AudioUnitInitialize(unit))
        try check(AudioOutputUnitStart(unit))
        guard valid(id),id != Routes.master else{throw Failure()}
        owner=audio
        monitorSource(clip,time,speed)
    }
    private struct Failure:Error {}
    private func check(_ status:OSStatus)throws {if status != noErr {throw Failure()}}
}
