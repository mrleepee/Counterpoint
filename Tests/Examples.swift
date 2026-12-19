import Foundation
@main struct Examples {
    static func main()throws {
        let tracks=Crate.read().tracks
        let dir=URL(fileURLWithPath:CommandLine.arguments[1])
        for (from,to,n) in [("At Night","Big Fun",4),("Anthem","Big Love",6),("Big Fun","At Night",2)] {
            let a=tracks.first{$0.title.hasPrefix(from)}!,b=tracks.first{$0.title.hasPrefix(to)}!
            let m=Match(a,b,.hold,[])
            let x=Arrangement(a),y=Arrangement(b)
            let pair=PhraseMatch(a,b,x,y,bars:n,after:0,near:m.plan.start,preferred:m.plan.entry,composed:true)!
            precondition(x.boundaries.contains(pair.out) && y.boundaries.contains(pair.entry))
            print(from,to,"suggestion",m.plan.start,m.plan.entry,"aligned",pair.out,pair.entry,"bars",n)
            let source=try Audio(a.url),dest=try Audio(b.url)
            let cases:[(String,TransitionMode,StemLayers?)]=[("Clean",.blend,nil),("Auto",.bridge,nil),("Voice",.bridge,StemLayers(hats:false)),("Hats",.pulse,nil)]
            for (name,mode,layers) in cases {
                let marks=PairCues(out:pair.out,entry:pair.entry,bridgeBars:n,blendBars:n,layers:layers)
                let mix=try Prepared(a,m,source,mode:mode,loaded:dest,settings:marks)
                precondition(mix.bars==n && abs(Double(printFrames(mix.ptr))/48000-Double(n)*a.bar)<0.00002)
                if let p=mix.bridge {precondition(p.separated==2);print(name,p.routing)}
                prepareComparison(mix.ptr,source.clip(a),dest.clip(b),mix.start)
                precondition(comparisonFrames(mix.ptr)==960000)
                var buf=[Float](repeating:0,count:1920000)
                comparisonStereo(mix.ptr,&buf)
                let writer=try WaveWriter(dir.appendingPathComponent(from.replacingOccurrences(of:" ",with:"")+"-"+name+".m4a"),format:.aac)
                try writer.append(buf);try writer.close()
                withExtendedLifetime((source,dest,mix)){}
            }
        }
    }
}
