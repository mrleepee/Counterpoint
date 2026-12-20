import Foundation
final class Prepared {
    let audio:Audio
    let ptr:UnsafeMutableRawPointer
    let bridge:BridgeReport?
    let start,entry:Double
    let bars:Int
    let trim:Double
    let effect:EffectPlan?
    init(_ a:Track,_ m:Match,_ source:Audio,mode:TransitionMode,seed:Int=1,
         startAt:Double?=nil,enterAt:Double?=nil,loaded:Audio?=nil,settings:PairCues=PairCues())throws {
        let b=m.track
        let dest=try loaded ?? Audio(b.id)
        audio=dest
        var clip=dest.clip(b)
        var marks=settings
        if mode == .blend && marks.effect==nil {marks.effect = .clean}
        if let startAt {marks.out=startAt}
        if let enterAt {marks.entry=enterAt}
        let plan=CuePlan(a,m,mode,marks)
        bars=plan.bars
        start=plan.out
        entry=plan.entry
        trim=localTrim(source.clip(a),clip,plan.out,plan.full)
        if mode.canCompose(a,b) {
            effect=nil
            let leave=plan.out
            let entry=plan.entry
            let x=StemCache.parts(a,seconds:a.duration),y=StemCache.parts(b,seconds:b.duration)
            let route=StemLayers.resolve(mode,marks,a,b,plan)
            let recipe=CPRecipe(start:leave,entry:entry,rootA:a.tone,rootB:b.tone,mode:route.style,seed:Int32(seed),edgeBars:Int32(plan.bars),layers:route.mask)
            var choice:Int32=0,hasHook:Int32=0
            var wave=[Float](repeating:0,count:1280)
            let effects=(marks.breakdown ?? []).map{$0.native}
            let result=StemCache.withParts(x){xx in StemCache.withParts(y){yy in
                compose(source.clip(a),clip,xx,yy,recipe,effects,Int32(effects.count),&choice,&hasHook,&wave,1280)
            }}
            guard let result else {throw CocoaError(.coderInvalidValue)}
            ptr=result
            bridge=BridgeReport(start:leave,entry:entry,seconds:Double(printFrames(result))/48000,
                                bars:plan.bars,hasHook:hasHook != 0,chosen:Int(choice),overview:wave,separated:(x==nil ? 0:1)+(y==nil ? 0:1),layers:choice==1 && route.loop ? StemLayers(voice:false,hats:route.hats,drums:route.drums,bass:route.bass):route)
        } else {
            bridge=nil
            clip.anchor=entry
            let raw=prepareIntro(clip,a.bpm,Int32(plan.bars),m.sync ? 1:0)!
            ptr=raw
            let parts=StemCache.parts(a,seconds:a.duration)
            let fx=EffectPlan(a,b,plan,marks,parts:parts != nil)
            effect=fx
            if fx.choice == .classic {setClassic(raw)}
            else if fx.choice != .clean {
                StemCache.withParts(parts) { x in
                    styleBlend(raw,source.clip(a),clip,x,plan.out,fx.choice.code,fx.layer,Float(fx.amount))
                }
            }
            withExtendedLifetime(source) {}
        }
        setLocalTrim(ptr,trim)
        withExtendedLifetime((source,dest)) {}
    }
    deinit {freeIntro(ptr)}
}
