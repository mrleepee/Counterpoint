import Foundation
@main struct ReviewTest {
    static func main()throws {
        let dir=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let urls=CommandLine.arguments.dropFirst(2).map{URL(fileURLWithPath:$0)}
        let source=try Audio(urls[0]),dest=try Audio(urls[1])
        let library=try Solco.catalogue()
        func record(_ url:URL,_ audio:Audio)throws->Track {
            var t=try Track(url,audio)
            t.solco=library.first{$0.id==url}
            t.stems=StemScan.precomputed(t)
            return t
        }
        let a=try record(urls[0],source),b=try record(urls[1],dest),m=Match(a,b,.hold,[])
        print(a.title,b.title,m.plan.start,m.plan.entry,m.plan.count)
        precondition(m.plan.count==2 && m.plan.vocalBreak)
        var distinct=Set<Data>()
        for style in MixStyle.allCases {
            let settings=PairCues(blendBars:2,effect:style,intensity:0.72)
            let item=try Prepared(a,m,source,mode:.auto,loaded:dest,settings:settings)
            let fx=item.effect!
            print(style.rawValue,fx.choice.rawValue,fx.target,fx.reason)
            precondition(fx.choice==(style == .auto ? .carry:style))
            prepareComparison(item.ptr,source.clip(a),dest.clip(b),item.start)
            let n=comparisonFrames(item.ptr)
            precondition(n==960000)
            var buf=[Float](repeating:0,count:2*Int(n))
            comparisonStereo(item.ptr,&buf)
            precondition(buf.allSatisfy{$0.isFinite})
            if style != .auto {
                let key=buf[800000..<1000000].withUnsafeBytes{Data($0)}
                precondition(distinct.insert(key).inserted)
                let name="At-Night-to-Big-Fun-"+style.rawValue.replacingOccurrences(of:" ",with:"-").replacingOccurrences(of:"/",with:"-")+".m4a"
                let writer=try WaveWriter(dir.appendingPathComponent(name),format:.aac)
                try writer.append(buf)
                try writer.close()
            }
            withExtendedLifetime((source,dest,item)) {
                loadA(source.clip(a));defer{loadA(CPClip())}
                loadB(dest.clip(b),item.ptr);setBlendStart(item.start)
                seekTo(item.start-1)
                let pos=readState().time
                precondition(startComparison()==1)
                var l=[Float](repeating:0,count:Int(n)),r=l
                render(&l,&r,n)
                let state=readState()
                precondition(state.time==pos && state.preview==0 && state.swapped==0)
                for k in stride(from:0,to:Int(n),by:43) where abs(buf[k*2])<0.83 {precondition(l[k]==buf[k*2])}
                precondition(startPreview()==1)
                render(&l,&r,192000)
                var one=[Float](repeating:0,count:48000),two=one
                render(&one,&two,48000)
                stopPreview()
                setPlaying(1);render(&l,&r,48000);render(&l,&r,48000)
                let diff=one.indices.reduce(0.0){$0+Double(abs(one[$1]-l[$1]))}/48000
                precondition(diff<0.003,"Live vs preview \(diff)")
                render(&l,&r,n)
                precondition(readState().swapped==1)
            }
        }
        for kind in [EffectSource.vocal,.drums,.music] {
            let settings=PairCues(blendBars:2,effect:.wash,intensity:0.72,source:kind)
            let coded=try JSONEncoder().encode(settings)
            let saved=try JSONDecoder().decode(PairCues.self,from:coded)
            precondition(saved==settings)
            let item=try Prepared(a,m,source,mode:.blend,loaded:dest,settings:saved)
            let layer=item.effect!.layer
            precondition(layer==(kind == .vocal ? 2:kind == .drums ? 0:3))
            var pcm=[Float](repeating:0,count:96000)
            printStereo(item.ptr,48000,48000,&pcm)
            precondition(distinct.insert(pcm.withUnsafeBytes{Data($0)}).inserted)
        }
        let old=try JSONDecoder().decode(PairCues.self,from:Data("{\"blendBars\":2}".utf8))
        let plain=try Prepared(a,m,source,mode:.blend,loaded:dest,settings:old)
        precondition(plain.effect?.choice == .clean)
        let extended=try Prepared(a,m,source,mode:.auto,loaded:dest,settings:PairCues(blendBars:16,effect:.sweep))
        prepareComparison(extended.ptr,source.clip(a),dest.clip(b),extended.start)
        precondition(comparisonFrames(extended.ptr)==960000)
        precondition(source.detail.count/4==Int(ceil(a.duration*500)) && source.detail.allSatisfy{$0.isFinite})
        print("PASS • per-stem routing, 0.7 decoding, long overlap, waveform data")
        let p=CuePlan(a,m,.auto,PairCues())
        let missing=EffectPlan(a,b,p,PairCues(effect:.carry),parts:false)
        precondition(missing.choice == .clean && !missing.canCarry)
        print("PASS • all styles, distinct PCM, preview, live transport, missing stem fallback")
    }
}
