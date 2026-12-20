import Foundation

struct PairCues:Codable,Equatable {
    var out:Double?
    var entry:Double?
    var bridgeBars:Int?
    var blendBars:Int?
    var effect:MixStyle?
    var intensity:Double?
    var source:EffectSource?
    var layers:StemLayers?
    var breakdown:[BreakSlot]?
    var changed:Bool {breakdown != nil || layers != nil || source != nil || effect != nil || intensity != nil || out != nil || entry != nil || bridgeBars != nil || blendBars != nil}
}

struct SavedPair:Codable,Identifiable {
    let from:URL
    let to:URL
    let method:String
    let points:PairCues
    var outgoing:DeckSetting?=nil
    var incoming:DeckSetting?=nil
    var assist:Assist?=nil
    var id:[URL] {[from,to]}
}

struct CuePlan {
    let out,entry,clear,full:Double
    let composed:Bool
    // Manual fades use the outgoing clock for both clips, without stretching
    // an unreliable incoming grid. Zero bars keeps the automatic 3 s default.
    let manualTiming:Bool
    let incomingBar:Double
    static let lengths=[2,4,6,8,16]
    func span(_ first:Bool,_ n:Int,_ outgoing:Track)->Double {
        n>0 ? Double(n)*(first ? outgoing.bar:incomingBar):3
    }
    let bars:Int

    init(_ a:Track,_ m:Match,_ mode:TransitionMode,_ custom:PairCues) {
        let b=m.track
        composed=mode.canCompose(a,b)
        manualTiming = !composed && !m.sync
        let incoming=manualTiming ? a.bar:b.bar
        incomingBar=incoming
        let request=custom.blendBars ?? m.plan.count
        let valid=Self.lengths.contains(request) && Double(request)*a.bar+0.3<a.duration && Double(request)*incoming/0.7+0.1<b.duration
        let wanted=custom.bridgeBars ?? custom.blendBars ?? 2
        let bridgeLength=Self.lengths.contains(wanted) && Double(wanted)*a.bar+0.3<a.duration && Double(wanted)*b.bar+0.1<b.duration ? wanted:2
        bars=composed ? bridgeLength:(valid ? request:m.plan.count)
        let lead=bars>0 ? Double(bars)*a.bar:3
        let tail=bars>0 ? Double(bars)*incoming:3
        let outLimit=max(0,a.duration-lead-0.21)
        let inLimit=max(0,b.duration-(composed ? tail+0.1:tail/0.7+0.05))
        out=min(outLimit,max(0,custom.out ?? (composed && !m.sync ? a.exit():m.plan.start)))
        entry=min(inLimit,max(0,custom.entry ?? (composed && !m.sync ? b.pickup:m.plan.entry)))
        clear=out+lead
        full=entry+tail
    }

    static func barStart(_ time:Double,_ track:Track)->Double {
        let n=floor((time-track.downbeat)/track.bar+0.000001)
        return max(0,track.downbeat+n*track.bar)
    }

    static func snap(_ time:Double,_ t:Track,limit:Double,locked:Bool)->Double {
        guard locked else{return max(0,min(limit,time))}
        let last=floor((limit-t.downbeat)/t.bar)
        let index=min(last,((time-t.downbeat)/t.bar).rounded())
        return max(0,t.downbeat+index*t.bar)
    }

    static func liveStart(_ t:Track,_ time:Double,bars:Int=2)->Double? {
        let beat=t.downbeat
        let start=beat+ceil((time+5-beat)/t.bar)*t.bar
        return start+Double(bars)*t.bar+0.22<t.duration ? start:nil
    }
}

struct Assist:Codable,Equatable {
    var key=true
    var gain=true
    var bars=0
    var duration:String {bars<0 ? "Off":bars==0 ? "Auto":"\(bars) bars"}
    func apply(){monitorKey(key ? 1:0);setAssist(key ? 1:0,gain ? 1:0,Int32(bars))}
}


struct DeckSetting:Codable,Equatable {
    var volume=1.0
    var pitch=0.0
}
