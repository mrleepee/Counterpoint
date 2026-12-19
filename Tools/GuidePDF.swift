import AppKit
import CoreGraphics
typealias Note=(CGFloat,CGFloat,CGFloat,CGFloat,String,String)
typealias Page=(String,String,String,[Note])
let pages:[Page]=[
("pair","Load the two records","Anthem   →   Big Love (The Dronez mix)",[
(1039,755,100,29,"Choose the pair","Load Anthem on A and cue Big Love on B from House Party. You can also drag from the library. A playing deck is locked."),
(106,574,104,28,"Hold while you work","If you see Scheduled ✓, click it to hold. The button then says Schedule. Playback can continue without starting the mix."),
(337,99,83,79,"Find the opening","Look for the pink vocal line continuing as the mint bass line fades. On Anthem, try Smart OUT → Vocal break at 2:31. Use Go to mix to get close.")]),
("draw","Put the mix on a bar","A sets OUT   /   B sets IN   /   orange marks the overlap",[
(73,249,210,28,"Choose the length","In Set bars, pick 2, 4, 6 or 8. Use 6 for this example. The 12 bars menu at the far right only changes the zoom."),
(773,279,95,139,"Click inside bar 80","Click anywhere in that bar on A. The orange edge lands on its first beat. Drag across several bars to set the length, rounded up to 2, 4, 6 or 8."),
(578,422,100,139,"Set B independently","Click a bar in the blue lane to place IN. It recentres on the new cue. Switch to Seek to move A’s playhead without editing OUT.")]),
("auto","Match the phrases","Six bars at 125.13 BPM   /   about 11.5 seconds",[
(790,587,74,28,"Choose Auto stems","If needed, separate both tracks first. Counterpoint checks for an outgoing vocal, a possible loop and incoming vocal overlap."),
(19,587,87,28,"Align phrases","Click once to move both cues to phrase starts. This favours an outgoing bass break and an incoming rhythm with room for a voice. Make manual tweaks afterwards."),
(1005,179,135,27,"Check the new entry","Here B moves from 0:15 to 2:16, where the bass and kick are stronger. A stays at 2:31. The orange marks show what will play.")]),
("manual","Keep the sound you want","The switches shape the overlap. At FULL, the whole incoming record plays.",[
(866,587,151,28,"Keep A","Voice carries the original vocal. Loop repeats a short fragment. Hats keeps high percussion from the drum stem. Here Hats is off so you can hear the vocal alone."),
(1018,587,122,28,"Bring B","Leave Drums and Bass on for the full rhythm. Turn Bass off for a lighter start, or Drums off to let the bass lead. Keep at least one on."),
(976,477,165,29,"Compare presets","Hook loops a beat. Hats drops the vocal. Phrase carries the vocal naturally. For the six-bar audio example, click Auto stems again to restore the hats.")]),
("scheduled","Hear it, then schedule it","Preview leaves the decks in place. Play runs the actual handoff.",[
(96,619,73,38,"Audition while paused","Preview plays just the stem overlap. To hear the approach, use Go to mix and then Play. For practice, save your setup under Pairs."),
(107,586,180,30,"Arm the handoff","Click Schedule if the mix is on hold. Scheduled ✓ means it will run at OUT. Here four seconds remain. Click again to cancel before the mix starts."),
(12,619,82,38,"Press Play","Let Anthem reach 2:31. Big Love takes over and A stays loaded with Auto queue off. Mix now overrides the plan, so leave it alone for this exercise.")])
]
let W:CGFloat=1560,H:CGFloat=950
var box=CGRect(x:0,y:0,width:W,height:H)
let pdf=CGContext(URL(fileURLWithPath:CommandLine.arguments.dropFirst().first ?? "build/Counterpoint-010-Mixing-Guide.pdf") as CFURL,mediaBox:&box,nil)!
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
 text("COUNTERPOINT    /    0.10                                     HOUSE PARTY",36,26,1000,27,17,.bold,lime)
 text(p.1,34,58,1390,64,46,.bold,.white)
 text(p.2,36,125,1480,39,22,.medium,grey)
 text("0\(index+1)   /   05",1413,28,125,32,20,.bold,grey)
 let image=NSImage(contentsOfFile:"build/"+p.0+".png")!
 let scale:CGFloat=0.92
 image.draw(in:NSRect(x:35,y:H-181-802*scale,width:1160*scale,height:802*scale))
 for (i,n) in p.3.enumerated(){
  let x=35+n.0*scale,y=181+n.1*scale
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
