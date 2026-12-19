import Foundation
@main struct Probe {
 static func main() {
 for path in CommandLine.arguments.dropFirst() {
  autoreleasepool {
   do {let url=URL(fileURLWithPath:path);let t=try Track(url,Audio(url));print(t.name,String(format:"%.2f bpm  cue %.3f  conf %.2f  energy %.2f",t.bpm,t.cue,t.confidence,t.energy),t.key)}
   catch{print(error)}
  }
 }
 }
}
