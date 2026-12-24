import SwiftUI
import AppKit

// Single keys drive the Perform view. Text fields and open sheets keep theirs.
extension Studio {
    static let shortcuts:[(String,[(String,String)])]=[
        ("Mix",[("Return","Main button: Schedule, Mix now or Take over"),("Esc","Cancel the schedule, or go back during a mix"),
                ("Space","Play or pause the live deck"),("M","Mix by hand, or finish on the nearer deck")]),
        ("Next record",[("/","Search"),("↑  ↓","Choose a record in the list"),("L","Load the chosen record"),
                        ("←  →","Move its start by a beat"),("⇧ ←  →","Move by a bar"),("⌥ ←  →","Move by 10 ms")]),
        ("Hot cues and headphones",[("1 – 8","Next deck: start the mix from this hot cue"),("⌘ 1 – 8","Live deck: jump to this hot cue now"),
                                    ("P","Hear the next deck in headphones"),("⇧ P","Hear the live deck in headphones")]),
        ("Everything else",[("K","Lock or unlock the live deck"),("⌘ Z","Undo a cue, pair or hot cue change"),("⇧ ⌘ Z","Redo"),
                            ("⇧ ⌘ P","Switch between Prepare and Perform"),("?","Show these shortcuts")])]

    var sheetOpen:Bool {editing || mashing || guide || presenting || inspecting != nil || showKeys}
    func watchKeys() {
        keyMonitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[weak self] event in
            guard let self,self.performing,!self.sheetOpen,event.window != nil,event.window===self.jogResponder?.window else{return event}
            return self.press(event) ? nil:event
        }
    }
    func press(_ event:NSEvent)->Bool {
        let flags=event.modifierFlags.intersection([.command,.control,.option,.shift])
        let typing=event.window?.firstResponder is NSText
        if typing {
            // Leave the search field with Escape. Return and arrows belong to the list.
            switch event.keyCode {
            case 53:event.window?.makeFirstResponder(jogResponder);return true
            case 125:moveSelection(1);return true
            case 126:moveSelection(-1);return true
            default:return false
            }
        }
        guard !flags.contains(.control) else{return false}
        switch event.keyCode {
        case 123,124:
            guard !flags.contains(.command) else{return false}
            let sign=event.keyCode==123 ? -1.0:1.0
            nudgeStart(sign*(flags.contains(.option) ? 0.01:(next?.track.bar ?? 2)/(flags.contains(.shift) ? 1:4)))
            return true
        case 125 where flags.isEmpty:moveSelection(1);return true
        case 126 where flags.isEmpty:moveSelection(-1);return true
        default:break
        }
        if let n=Self.digits.firstIndex(of:event.keyCode),flags.isEmpty || flags == .command {
            guard !event.isARepeat else{return true}
            let live=flags == .command
            if let t=live ? current:next?.track {triggerHot(t,n,isA:live)}
            return true
        }
        guard !flags.contains(.command),!flags.contains(.option) else{return false}
        let key=event.charactersIgnoringModifiers?.lowercased() ?? ""
        let known=event.keyCode==36 || event.keyCode==76 || event.keyCode==53 || event.keyCode==49 || ["l","p","k","m","/","?"].contains(key)
        guard known else{return false}
        if event.isARepeat {return true}
        switch event.keyCode {
        case 36,76:stageAction();return true
        case 53:stageCancel();return true
        case 49:toggle();return true
        default:break
        }
        switch key {
        case "l":loadSelected()
        case "p":listen(flags.contains(.shift) ? liveA:!liveA)
        case "k":unlocked.toggle();issue=""
        case "m":if manual {finishByHand()} else if mixing {takeOver()} else {toggleManual()}
        case "/":if flags.contains(.shift) {showKeys=true} else {searchRequest+=1}
        default:showKeys=true
        }
        return true
    }
    // Physical number row, so shifted layouts still reach the pads.
    private static let digits:[UInt16]=[18,19,20,21,23,22,26,28]

    func nudgeStart(_ seconds:Double) {
        guard ready,draft==nil,!blocked,let m=next,let p=plan else{return}
        let reserve=(p.full-p.entry)/(p.composed ? 1:0.7)+0.1
        let entry=p.entry+seconds
        guard entry>=0,entry+reserve<=m.track.duration else{return}
        var marks=points
        marks.entry=entry
        if marks.out==nil {marks.out=p.out}
        clearBrowse()
        cue(m,using:marks)
    }
}

struct ShortcutSheet:View {
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Text("Perform shortcuts").font(.title.bold())
                Spacer()
                Button("Done"){dismiss()}.keyboardShortcut(.cancelAction)
            }
            LazyVGrid(columns:[GridItem(.flexible(),spacing:28,alignment:.topLeading),GridItem(.flexible(),alignment:.topLeading)],alignment:.leading,spacing:22) {
                ForEach(Studio.shortcuts,id:\.0){group in
                    VStack(alignment:.leading,spacing:9) {
                        Text(group.0).font(.headline).foregroundStyle(Color.lime)
                        ForEach(group.1,id:\.0){key,text in
                            HStack(alignment:.firstTextBaseline,spacing:12) {
                                Text(key).font(.system(size:13,weight:.bold,design:.rounded)).frame(width:72,alignment:.leading)
                                Text(text).foregroundStyle(.white.opacity(0.82)).fixedSize(horizontal:false,vertical:true)
                            }
                        }
                    }
                }
            }
        }.padding(24).frame(width:760).background(Color.stage).preferredColorScheme(.dark)
    }
}
