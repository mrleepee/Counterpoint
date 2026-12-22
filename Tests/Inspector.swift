import SwiftUI
@main struct InspectTest {
    @MainActor static func main()throws{
        let base=URL(fileURLWithPath:"build/inspect17/test.stems")
        let music=base.deletingPathExtension().appendingPathExtension("music")
        let seconds=Double(try base.resourceValues(forKeys:[.fileSizeKey]).fileSize!)/529200
        let a=try InspectorAudio(base,music,seconds:seconds)
        let old=try InspectorAudio(base,nil,seconds:seconds)
        precondition(a.peaks.count==6 && old.peaks.count==3)
        let n=44100
        var left=[Float](repeating:0,count:n),right=left
        for row in 0..<6 {
            let peaks=a.peaks[row]
            let high=peaks.max()!
            let sec=Double(peaks.firstIndex(of:high)!)/80
            let start=Int32(max(0,min(seconds-1.1,sec-0.4))*44100)
            inspectorSet(a.ptr,1<<row,start,start+22050,start,1,1)
            inspectorRender(a.ptr,&left,&right,Int32(n))
            precondition(left[500..<22050].elementsEqual(left[22550..<44100]))
            let samples=(row<3 ? a.core:a.music!).bytes.assumingMemoryBound(to:Int16.self)
            for i in stride(from:500,to:21800,by:17){
                let index=(Int(start)+i)*6+(row%3)*2
                precondition(abs(left[i]-max(-0.98,min(0.98,Float(samples[index])/32768)))<0.00001)
                precondition(abs(right[i]-max(-0.98,min(0.98,Float(samples[index+1])/32768)))<0.00001)
            }
            print("PASS stereo solo & repeat",row,high)
        }
        inspectorSet(a.ptr,0,0,a.frames,0,1,0)
        inspectorRender(a.ptr,&left,&right,Int32(n))
        precondition(left.dropFirst(300).allSatisfy{$0==0})
        inspectorSet(old.ptr,56,0,old.frames,old.frames-100,1,0)
        inspectorRender(old.ptr,&left,&right,Int32(n))
        var play:Int32=1
        precondition(inspectorPosition(old.ptr,&play)==old.frames && play==0)
        precondition(left.allSatisfy{$0==0})
        print("PASS mute, legacy cache, end stop")
    }
}
