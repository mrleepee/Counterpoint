import Foundation
enum Direction: String, CaseIterable, Codable {
    case ease = "Ease down", hold = "Stay close", lift = "Lift energy"
    var offset: Double { self == .hold ? 0 : (self == .lift ? 0.13 : -0.13) }
}
struct Vote: Codable {
    let pair: [URL]
    let input: [Double]
    let like: Bool
}
struct Match: Identifiable {
    let track: Track
    let sync: Bool
    let plan: Blend
    let features: [Double]
    let score: Int
    let delta: Double
    var id: URL { track.url }
    var explanation: String {
        if !sync { return abs(delta) > 5 ? "Tempo gap · short fade" : "Variable or weak grid" }
        if plan.vocalBreak {return "Vocal break · bass out"}
        let detail = features[1] > 0.64 ? "Similar harmony" : (features[2] > 0.8 ? "Energy fits" : "Close tempo")
        return detail + String(format:" · %+.1f%% stretch",delta)
    }
    init(_ a: Track,_ b: Track,_ direction: Direction,_ votes: [Vote]) {
        track = b
        let d = (a.bpm/b.bpm-1)*100
        delta = d
        let pulse = min(a.confidence,b.confidence)
        let lock = a.solco?.tempo != "dynamic" && b.solco?.tempo != "dynamic" && abs(d) <= 5 && pulse >= 0.36 && min(a.duration,b.duration-b.cue) > 29
        plan=Blend.make(a,b,allowed:lock)
        sync=plan.locked
        let harmonic = (zip(a.data.dropFirst(6),b.data.dropFirst(6)).reduce(0.0){$0+$1.0*$1.1}+1)/2
        let energy = exp(-pow((b.energy-a.energy-direction.offset)/0.17,2))
        let tempo = exp(-abs(d)/6)
        let tone = exp(-abs(b.data[4]-a.data[4])*5)
        let f = [tempo,harmonic,energy,pulse,tone,min(1,max(0,0.5+(b.energy-a.energy)*2))]
        features = f
        let base = 0.33*tempo + 0.22*harmonic + 0.24*energy + 0.11*pulse + 0.10*tone
        // Online kernel regression: nearby examples influence an unseen pair.
        var weight = 1.0, correction = 0.0
        for vote in votes {
            let distance = zip(f,vote.input).reduce(0.0){ $0+pow($1.0-$1.1,2) }
            let k = vote.pair == [a.id,b.id] ? 5.0 : exp(-distance*7)
            correction += (vote.like ? 1 : -1)*k
            weight += k
        }
        let adjusted = base + 0.14*(plan.quality-0.6) + (sync ? 0.09 : -0.14) + 0.25*correction/weight
        score = Int((100*min(0.99,max(0,adjusted))).rounded())
    }
}
func ranked(_ a: Track,_ library: [Track],direction: Direction = .hold,votes: [Vote] = []) -> [Match] {
    library.filter{$0.id != a.id}.map{Match(a,$0,direction,votes)}.sorted{
        $0.score == $1.score ? abs($0.delta) < abs($1.delta) : $0.score > $1.score
    }
}
