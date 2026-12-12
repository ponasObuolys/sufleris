import AppKit
import SwiftUI
import Darwin
signal(SIGPIPE,SIG_IGN)
if CommandLine.arguments.contains("--verify") {
    try verify(CommandLine.arguments.last!,fast:!CommandLine.arguments.contains("--large"))
    exit(0)
}
class Delegate:NSObject,NSApplicationDelegate,NSWindowDelegate{
    let s=State()
    var win:NSWindow!
    var monitor:Any?
    func applicationDidFinishLaunching(_ notification:Notification){
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let menu=NSMenu()
        func submenu(_ title:String)->NSMenu{
            let m=NSMenu(title:title);menu.addItem(withTitle:title,action:nil,keyEquivalent:"").submenu=m;return m
        }
        let app=submenu("Sufleris")
        app.addItem(withTitle:"Slėpti suflerį",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"Baigti darbą",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit=submenu("Redagavimas")
        for (t,a,k) in [("Atšaukti","undo:","z"),("Grąžinti","redo:","Z"),("Iškirpti","cut:","x"),("Kopijuoti","copy:","c"),("Įklijuoti","paste:","v"),("Pažymėti viską","selectAll:","a")]{
            edit.addItem(withTitle:t,action:Selector(a),keyEquivalent:k)
        }
        let reading=submenu("Skaitymas")
        for (t,a,k) in [("Keisti tekstą",#selector(editor),"e"),("Į pradžią",#selector(reset),"r"),("Centruoti po kamera",#selector(top),"k"),("Nuostatos",#selector(settings),",")] {
            reading.addItem(withTitle:t,action:a,keyEquivalent:k).target=self
        }
        let window=submenu("Langas")
        window.addItem(withTitle:"Sumažinti",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        window.addItem(withTitle:"Užverti",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        NSApp.windowsMenu=window; NSApp.mainMenu=menu
        win=NSWindow(contentRect:NSRect(x:0,y:0,width:930,height:508),styleMask:[.titled,.resizable,.closable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
        win.title="Sufleris 1.2";win.titlebarAppearsTransparent=true;win.titleVisibility = .hidden
        win.titlebarSeparatorStyle = .none;win.isMovableByWindowBackground=true
        win.minSize=NSSize(width:600,height:320);win.isReleasedWhenClosed=false
        win.backgroundColor=NSColor(paper);win.delegate=self
        let host=NSHostingView(rootView:Reader(s:s).ignoresSafeArea())
        host.safeAreaRegions=[]
        win.contentView=host
        s.window=win;s.configure()
        s.top(s.screens.first);win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        monitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[weak self] e in
            guard let self=self, self.ok, !self.s.options, e.modifierFlags.intersection([.command,.control,.option]).isEmpty else{return e}
            switch e.keyCode {
            case 49:if !e.isARepeat {self.s.toggle()}
            case 126:self.s.row(-1)
            case 125:self.s.row(1)
            case 123:self.s.seek(self.s.pos-1)
            case 124:self.s.seek(self.s.pos+1)
            case 115:self.s.seek(0)
            case 53:if self.s.isOn {self.s.pause()} else {return e}
            default:return e
            }
            return nil
        }
    }
    var ok:Bool {win.isKeyWindow && !s.editing && s.warning.isEmpty && win.attachedSheet==nil}
    @objc func editor(){if ok {s.edit()}}
    @objc func reset(){if ok {s.seek(0)}}
    @objc func top(){if ok {s.top()}}
    @objc func settings(){if ok {s.options.toggle()}}
    func windowWillMiniaturize(_ notification:Notification){if s.isOn {s.pause()}}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
    func applicationWillTerminate(_ notification:Notification){s.voice.stop(release:true)}
}
let app=NSApplication.shared
let delegate=Delegate()
app.setActivationPolicy(.regular)
app.delegate=delegate
app.run()
