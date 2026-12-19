import AppKit
import CoreGraphics
typealias Note=(CGFloat,CGFloat,CGFloat,CGFloat,String,String)
typealias Page=(String,String,String,[Note])
let practice=CommandLine.arguments.contains("--practice")
let practicePages:[Page]=[
("retry-pass","Try the mix without switching decks","Anthem   →   Big Love     /     4 bars     /     Start here if you want to hear the transition again.",[
(124,726,101,44,"Press Rehearse","Hear four seconds of A, the complete transition and six seconds of B, where available. Playback then returns to your starting position, paused. The records stay put."),
(904,359,110,93,"Adjust OUT on A","In Set bars, click a bar on the green waveform to move the start of the mix. Here it starts at bar 80. Click one bar earlier if the last word is getting cut off."),
(678,453,108,90,"Adjust IN on B","Click the blue waveform to change where B enters. Leave OUT alone. Press Rehearse again to hear the difference. Use Pairs to save a mix you like.")]),
("after-pass","You mixed into B. Now what?","Retry restores your mix. Play A switches immediately. Choose the one you mean.",[
(251,675,90,31,"Rework the handoff","Click Retry A → B. B pauses and A returns four seconds before the exit. The cues, mix length, stem choices and FX come back. Retry remembers the last handoff."),
(27,238,85,34,"Or play A directly","Play A starts the record at its IN marker. B becomes the waiting deck. This is a direct switch. To blend back instead, set the cues and schedule B → A."),
(1215,716,128,37,"Keep both records","Leave Auto queue off while practising. With it on, Counterpoint can replace the outgoing record after a transition. Both decks lock during the overlap.")]),
("pair","Check the beat match and levels","The deck readouts show individual speeds. The header shows the tempo of the overlap.",[
(202,11,205,36,"Read Auto Sync","Here Big Love is 127 BPM. During the mix it follows Anthem at 125.13 BPM, then returns to its own speed. Free Fade means there is no beat lock."),
(110,237,259,34,"Set each volume","Use VOL on the deck you want to change. Turn A down and rehearse to hear B more clearly. Click the percentage to reset the level to 100%."),
(376,237,283,34,"Adjust pitch","PITCH works like a turntable. Moving it up speeds the record up and raises the key. Click the value to reset. Manual pitch and volume affect listening only.")]),
("retry-pass","Play the real transition","Keep the selected OUT by letting the scheduled transition run.",[
(124,689,100,33,"Arm the mix","Scheduled ✓ means the mix will run at OUT. If the button says Schedule, click it once. Check your volume and pitch settings before you play."),
(315,728,102,39,"Go to mix","Jump to four seconds before OUT. The orange region marks the handoff. Mix now overrides that timing, so leave it alone for this pass."),
(15,727,111,42,"Press Play","Listen through the transition. When B takes over, you can practise again with Retry or prepare B → A. There is no need to reload either record.")])
]
let fxPages:[Page]=[
("pair","Load the decks and hold the mix","House Party   /   Vocal Rush on page 4   /   Big Room on page 7",[
(1218,837,119,42,"Load A and cue B","In the Solco browser, search House Party and click Import visible. In the library, use Load A and Cue B or drag onto the decks. You can replace an idle deck while playing."),
(123,675,132,31,"Hold the transition","Click Scheduled ✓ to put the mix on hold. The button now says Schedule, as shown here. You can keep listening to A as you edit."),
(516,13,137,33,"Check the stems","Choose Separate stems if needed. Once both records are ready, look for Stems analysed. For the first exercise, put At Night on A and Big Fun on B.")]),
("rush-cues","Click the bar you mean","At Night   →   Big Fun (Full Intention remix)     /     4 bars at 125 BPM     /     7.68 seconds",[
(85,291,245,34,"Pick four bars","Choose 4 and Set bars. Auto stems and Align phrases give you a starting point. Use Go to mix to see the approach. The 12 bars menu on the right controls zoom."),
(908,327,107,105,"Set OUT on A","Click anywhere in bar 66. The mix starts on its first beat, at 2:04.86. Drag across several bars to change the length. Seek moves playback without changing OUT."),
(680,434,109,106,"Set IN on B","Click bar 17 in the blue lane for 0:31.45. B starts here when A reaches OUT. Four bars later the full B record takes over at bar 21, around 0:39.")]),
("rush-cues","Keep the hook over the new bass","A supplies the vocal and high percussion. B supplies the kick and bass.",[
(929,689,266,35,"Keep the vocal tail","Click Auto stems. Here it selects Loop + Hats. If needed, use Voice, Loop and Hats to match the screenshot. Hats uses high frequencies from the drum stem."),
(1196,689,142,35,"Bring in the groove","Keep Drums and Bass lit on B. Try switching Bass off to hear the lighter version, then bring it back. The entire incoming track returns at FULL."),
(798,689,126,35,"Open Breakdown FX","Click Breakdown FX, then Vocal rush. A preset replaces the current selection. Tick individual rows to add effects or untick one to hear what it contributes.")]),
("rush-panel","Vocal Rush","At Night   →   Big Fun     /     Four bars of vocal, two bars of lift, half a beat of silence",[
(17,310,577,38,"1 beat down to ⅛","Stutter takes a beat of the outgoing vocal. Over 16 beats the repeats shorten to halves, quarters and eighths. At 94% the vocal sits clearly above B."),
(17,187,577,38,"Lift the final two bars","Riser starts eight beats before FULL. Mix turns down both decks as the noise rises. Try Incoming instead if you want to keep more of A."),
(17,433,577,38,"Leave half a beat","Fake Drop at 100% cuts both decks and the effect tails for about 0.24 seconds. Press Apply FX to hear the impact of the kick returning.")]),
("rush-ready","Listen before you commit","Preview plays the overlap. Go to mix and Play let you hear the approach and the landing.",[
(111,727,91,44,"Audition the stack","Pause and click Preview. To compare, stop Preview, open FX × 3, untick one row and apply again. Re-select Vocal rush to recover the preset."),
(584,730,89,37,"Save this pair","Choose Pairs → Save current pair. It remembers both cues, length, stems and FX. Saving again replaces the previous setup for these two records in this order."),
(124,690,226,32,"Arm and play","Click Schedule if held. Scheduled ✓ confirms the mix will run at OUT. Use Go to mix, then Play. Leave Mix now alone so the chosen OUT stays in place.")]),
("room-cues","Give the vocal space to ring","Big Love (The Dronez mix)   →   Digital Love (Boris Dlugosch remix)     /     4 bars at 127 BPM",[
(909,327,107,105,"Find the last phrase","Load Big Love on A and Digital Love on B. Hold the mix, select four bars, then use Auto stems and Align phrases. Check A’s OUT at bar 233, around 7:18.45."),
(680,434,109,106,"Land on the riff","Set B’s IN at bar 115, around 3:39.58. B’s riff should come through clearly at FULL, four bars later at 3:47.28. Move IN by a bar to hear how the entry changes."),
(1012,690,324,33,"Let A sing through","Keep Voice and Hats on. Leave Loop off and bring in B’s Drums and Bass. Click Breakdown FX and choose Big room.")]),
("room-panel","Big Room","Big Love   →   Digital Love     /     All three effects start two bars before FULL",[
(17,228,577,38,"Repeat the last word","Echo Freeze takes a short vocal sample near OUT and sends it into a repeating echo. Try 73%. If the sample misses the word, move OUT and replay it."),
(17,351,577,38,"Let the echo spread","Reverb Bloom adds a wide tail to the same vocal. Start at 80%. If the lyric starts to blur, lower this first and listen again."),
(17,187,577,38,"Make room for B","Riser fades the mix under a sweep. Apply FX and preview. There is no Fake Drop here. Listen for Digital Love to take over as the wash clears.")]),
("room-ready","Move the effect by moving the cue","For Spin Out and Power Down, choose where the next record should hit first.",[
(1116,434,108,106,"Work back from FULL","Pick the bar where the new hook or kick should land. For a four-bar mix, set IN four bars earlier. Shift IN to change what B plays at the drop."),
(908,327,107,105,"Protect the phrase","Shift OUT until the last lyric finishes before the effect takes over. Spin out rewinds the last three beats. Power down slows the last two, then cuts half a beat."),
(651,13,109,34,"Check a short clip","Use Go to mix and Play to hear both sides. Export → Export 20 s comparison gives you a short AAC clip. Save the pair once the entry feels right.")])
]
let pages=practice ? practicePages:fxPages
let W:CGFloat=1560,H:CGFloat=950
var box=CGRect(x:0,y:0,width:W,height:H)
let pdf=CGContext(URL(fileURLWithPath:CommandLine.arguments.dropFirst().first(where:{$0 != "--practice"}) ?? (practice ? "build/Counterpoint-012-Practice.pdf":"build/Counterpoint-011-Mixing-Guide.pdf")) as CFURL,mediaBox:&box,nil)!
let dark=NSColor(calibratedRed:0.065,green:0.07,blue:0.09,alpha:1)
let lime=NSColor(calibratedRed:0.8,green:0.97,blue:0.44,alpha:1)
let grey=NSColor(white:0.79,alpha:1)
func text(_ s:String,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ size:CGFloat,_ weight:NSFont.Weight,_ color:NSColor){
 let style=NSMutableParagraphStyle();style.lineSpacing=4
 let attr:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:size,weight:weight),.foregroundColor:color,.paragraphStyle:style]
 let r=NSRect(x:x,y:H-y-h,width:w,height:h)
 let str=NSAttributedString(string:s,attributes:attr)
 let options:NSString.DrawingOptions=[.usesLineFragmentOrigin,.usesFontLeading]
 if str.boundingRect(with:NSSize(width:w,height:1000),options:options).height>h {print("overflow",s)}
 str.draw(with:r,options:options)
}
func badge(_ n:Int,_ x:CGFloat,_ y:CGFloat){
 let r=NSRect(x:x-16,y:H-y-16,width:32,height:32)
 let path=NSBezierPath(ovalIn:r);dark.setStroke();path.lineWidth=3;path.stroke();lime.setFill();path.fill()
 text(String(n),x-6,y-12,22,26,19,.heavy,dark)
}
for (index,p) in pages.enumerated(){
 pdf.beginPDFPage(nil)
 NSGraphicsContext.current=NSGraphicsContext(cgContext:pdf,flipped:false)
 dark.setFill();NSBezierPath(rect:box).fill()
 text("COUNTERPOINT    /    "+(practice ? "0.12":"0.11")+"                                     HOUSE PARTY",36,26,1000,27,17,.bold,lime)
 text(p.1,34,58,1390,64,46,.bold,.white)
 text(p.2,36,125,1480,39,22,.medium,grey)
 text("0\(index+1)   /   0\(pages.count)",1413,28,125,32,20,.bold,grey)
 let image=NSImage(contentsOfFile:"build/"+p.0+".png")!
 let scale=min(1067/image.size.width,738/image.size.height)
 let left=35+(1067-image.size.width*scale)/2
 image.draw(in:NSRect(x:left,y:H-181-image.size.height*scale,width:image.size.width*scale,height:image.size.height*scale))
 for (i,n) in p.3.enumerated(){
  let x=left+n.0*scale,y=181+n.1*scale
  let r=NSRect(x:x,y:H-y-n.3*scale,width:n.2*scale,height:n.3*scale)
  let path=NSBezierPath(roundedRect:r,xRadius:5,yRadius:5)
  lime.setStroke();path.lineWidth=2;path.stroke()
  badge(i+1,x+6,y-6)
  let sy=203+CGFloat(i)*239
  badge(i+1,1152,sy+15)
  text(n.4,1180,sy,359,43,24,.bold,.white)
  text(n.5,1137,sy+48,385,176,21,.regular,grey)
 }
 pdf.endPDFPage()
}
pdf.closePDF()
