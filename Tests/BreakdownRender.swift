import Foundation
@main struct BreakdownTest {
    static func main()throws {
        let args=CommandLine.arguments
        let dir=URL(fileURLWithPath:args[1])
        let library=try Solco.catalogue()
        let cached=Crate.read().tracks
        func load(_ prefix:String)throws ->(Track,Audio) {
            guard let item=library.first(where:{$0.title.hasPrefix(prefix) && $0.url.path.contains("House Party")}) else {throw CocoaError(.fileNoSuchFile)}
            let source=try Audio(item.url)
            var t=try cached.first(where:{$0.id==item.url}) ?? Track(item.url,source)
            t.solco=item
            t.stems=StemScan.precomputed(t)
            precondition(t.stems != nil,"Separate "+prefix)
            return (t,source)
        }
        let (a,source)=try load(args[2]),(b,dest)=try load(args[3])
        let n=Int(args[4])!,m=Match(a,b,.hold,[])
        let pair=PhraseMatch(a,b,Arrangement(a),Arrangement(b),bars:n,after:0,near:m.plan.start,preferred:m.plan.entry,composed:true)!
        var marks=PairCues(out:pair.out,entry:pair.entry,bridgeBars:n)
        if args.count>7 {marks.out=Double(args[6]);marks.entry=Double(args[7])}
        print(a.title,a.bpm,marks.out!,b.title,b.bpm,marks.entry!,n)
        func renderFX(_ slots:[BreakSlot],_ name:String?=nil)throws ->[Float] {
            marks.breakdown=slots.isEmpty ? nil:slots
            let data=try JSONEncoder().encode(marks)
            let saved=try JSONDecoder().decode(PairCues.self,from:data)
            precondition(saved==marks)
            let mix=try Prepared(a,m,source,mode:.bridge,loaded:dest,settings:saved)
            precondition(mix.bridge?.separated==2 && mix.bars==n)
            let frames=Int(printFrames(mix.ptr))
            precondition(frames==Int((a.bar*Double(n)*48000).rounded()))
            var pcm=[Float](repeating:0,count:frames*2)
            printStereo(mix.ptr,0,Int32(frames),&pcm)
            precondition(pcm.allSatisfy{$0.isFinite})
            if let name {
                print(name,mix.bridge!.routing)
                prepareComparison(mix.ptr,source.clip(a),dest.clip(b),mix.start)
                precondition(comparisonFrames(mix.ptr)==960000)
                var buf=[Float](repeating:0,count:1920000)
                comparisonStereo(mix.ptr,&buf)
                let writer=try WaveWriter(dir.appendingPathComponent(name+".m4a"),format:.aac)
                try writer.append(buf);try writer.close()
            }
            return pcm
        }
        if args[5]=="verify" {
            let baseline=try renderFX([])
            var fingerprints=Set<Data>()
            for k in BreakKind.allCases {
                let v=try renderFX([k.defaults])
                precondition(v != baseline && v.suffix(2)==baseline.suffix(2),k.name)
                precondition(fingerprints.insert(v.withUnsafeBytes{Data($0)}).inserted)
                print("PASS",k.name)
            }
            let stack=BreakKind.allCases.map{$0.defaults}
            let full=try renderFX(stack),reversed=try renderFX(stack.reversed())
            precondition(full==reversed && full != baseline)
            let zero=try renderFX(stack.map{var s=$0;s.amount=0;return s})
            precondition(zero==baseline)
            print("PASS all eight stacked, deterministic order, zero intensity and saved settings")
        }else{
            for id in args[5].split(separator:",") {
                let preset=BreakPreset.allCases[Int(id)!]
                let name=args[2].replacingOccurrences(of:" ",with:"")+"-"+preset.rawValue.replacingOccurrences(of:" ",with:"")
                _=try renderFX(preset.slots,name)
            }
        }
        withExtendedLifetime((source,dest)){}
    }
}
