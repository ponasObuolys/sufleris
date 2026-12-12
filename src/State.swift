import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

let paper=Color(red:0.065,green:0.082,blue:0.117)
let lime=Color(red:0.864,green:0.958,blue:0.47)
let coral=Color(red:1,green:0.51,blue:0.37)
let subtle=Color(red:0.63,green:0.68,blue:0.76)
let ink=Color(red:0.08,green:0.116,blue:0.18)
enum Mode {case idle,loading,active,paused}
final class State:ObservableObject {
    weak var window:NSWindow?
    let defaults=UserDefaults.standard
    let voice=Voice()
    @Published var text:String
    @Published var pos=0
    @Published var browsing=false
    var revision=0
    var manualRelease:Timer?
    @Published var lines=[Range<Int>]()
    @Published var mode:Mode = .idle
    @Published var editing=false
    @Published var options=false
    @Published var warning=""
    @Published var draft=""
    @Published var importError=""
    @Published var size:Double
    @Published var width:Double
    @Published var fast:Bool
    @Published var pinned:Bool
    @Published var level:CGFloat=0
    @Published var hint=""
    var cursor=Cursor()
    private var moving:Timer?
    var script:Script, available:Double=900, lastMove=Date(),lastSpeech=Date()
    var screens:[NSScreen]{NSScreen.screens.sorted{$0.frame.width>$1.frame.width}}
    var current:Int {rowIndex(pos)}
    func rowIndex(_ word:Int)->Int {
        var a=0, b=lines.count
        while a<b {
            let m=(a+b)/2
            if lines[m].upperBound<=word {a=m+1} else {b=m}
        }
        return max(0,min(a,lines.count-1))
    }
    var isOn:Bool {mode == .loading || mode == .active}
    var label:String {switch mode {case .idle:return "Pradėti";case .loading:return "Atšaukti";case .active:return "Pauzė";case .paused:return "Tęsti"}}
    var status:String {
        if browsing {return "Renkama eilutė"}
        if mode == .loading {return "Ruošiamas mikrofonas…"}
        if pos==script.words.count {return "Teksto pabaiga"}
        if mode == .active {return hint.isEmpty ? "Klausau lietuviškai" : hint}
        return mode == .paused ? "Pauzė" : "Paruošta skaityti"
    }
    init(){
        let saved=UserDefaults.standard.string(forKey:"script") ?? example
        text=saved;script=Script(saved)
        size=UserDefaults.standard.object(forKey:"size") as? Double ?? 40
        width=UserDefaults.standard.object(forKey:"width") as? Double ?? 744
        fast=UserDefaults.standard.object(forKey:"fast") as? Bool ?? true
        pinned=UserDefaults.standard.object(forKey:"pinned") as? Bool ?? true
        voice.ready={[weak self] in self?.mode = .active;self?.lastMove=Date();self?.lastSpeech = .distantPast}
        voice.error={[weak self] error in self?.pause(true);self?.warning=error}
        voice.meter={[weak self] rms in
            guard let s=self else{return}
            let volume=max(s.level*0.76,min(1,CGFloat(rms)*13))
            if abs(s.level-volume)>0.008 {s.level=volume}
            if rms>0.004 {s.lastSpeech=Date()}
            let message=Date().timeIntervalSince(s.lastSpeech)>1.1 ? "Laukiu balso" : (Date().timeIntervalSince(s.lastMove)>7 ? "Pakartok kelis žodžius":"")
            if s.hint != message {s.hint=message}
        }
        voice.heard={[weak self] value in
            guard let s=self, s.mode == .active, !s.browsing else{return}
            let next=s.script.follow(value,from:s.cursor.target,lines:s.lines)
            s.cursor.hear(next,lines:s.lines,time:ProcessInfo.processInfo.systemUptime)
            s.updateCursor()
        }
        wrap()
    }
    func updateCursor(){
        cursor.tick(ProcessInfo.processInfo.systemUptime,lines:lines)
        if pos != cursor.position {pos=cursor.position; lastMove=Date()}
        if cursor.position==cursor.target {moving?.invalidate();moving=nil}
        else if moving==nil {
            let timer=Timer(timeInterval:0.025,repeats:true){[weak self] _ in self?.updateCursor()}
            moving=timer;RunLoop.main.add(timer,forMode:.common)
        }
    }
    func freeze(){moving?.invalidate();moving=nil;cursor.jump(pos)}
    func wrap(){
        let maxWidth=min(width,available-116)-36
        let font=NSFont.systemFont(ofSize:size,weight:.semibold)
        func measure(_ word:String)->Double {(word as NSString).size(withAttributes:[.font:font]).width}
        let gap=measure(" ")+0.4
        var rows=[Range<Int>](), start=0,used=0.0
        for (i,w) in script.words.enumerated(){
            let l=measure(w)
            if i>start && (used+gap+l>maxWidth || script.breaks.contains(i-1)){
                rows.append(start..<i);start=i;used=0
            }
            used+=l+(i==start ? 0 : gap)
        }
        if start<script.words.count {rows.append(start..<script.words.count)}
        revision+=1
        lines=rows
    }
    func finishWheel(){
        manualRelease?.invalidate();manualRelease=nil
        if browsing {
            voice.clear();voice.hold=false;browsing=false;lastMove=Date()
        }
    }
    func wheel(_ index:Int){
        guard lines.indices.contains(index) else{return}
        if !browsing {
            freeze();voice.hold=true;voice.clear();browsing=true
        }
        if current != index || pos==script.words.count {pos=lines[index].lowerBound;cursor.jump(pos)}
        manualRelease?.invalidate()
        let timer=Timer(timeInterval:0.26,repeats:false){[weak self] _ in self?.finishWheel()}
        manualRelease=timer;RunLoop.main.add(timer,forMode:.common)
    }
    func seek(_ new:Int){finishWheel();voice.clear();pos=max(0,min(new,script.words.count));freeze();lastMove=Date()}
    func row(_ step:Int){if !lines.isEmpty {seek(lines[max(0,min(lines.count-1,current+step))].lowerBound)}}
    func pause(_ release:Bool=false) {finishWheel();freeze();voice.stop(release:release);mode = .paused;level=0;hint=""}
    func toggle(){
        finishWheel()
        if isOn {pause();return}
        if pos>=script.words.count {seek(0)}
        mode = .loading
        voice.start(fast:fast)
    }
    func edit(){if isOn {pause()};importError="";draft=text;editing=true}
    func save(){
        let new=Script(draft)
        guard !new.words.isEmpty else {importError="Įrašyk bent vieną žodį.";return}
        if text != draft {
            seek(0);script=new;text=draft;wrap();mode = .idle;defaults.set(text,forKey:"script")
        }
        editing=false
    }
    func load(){
        let panel=NSOpenPanel()
        panel.allowedContentTypes=[.plainText,.utf8PlainText,.pdf,.rtf,UTType(filenameExtension:"md")!]
        panel.prompt="Įkelti";panel.allowsMultipleSelection=false
        guard panel.runModal() == .OK, let url=panel.url else{return}
        let result:String?
        switch url.pathExtension.lowercased(){
        case "pdf":result=PDFDocument(url:url)?.string
        case "rtf":result=(try? NSAttributedString(url:url,options:[:],documentAttributes:nil))?.string
        default:result=try? String(contentsOf:url,encoding:.utf8)
        }
        if let result=result,!Script(result).words.isEmpty {draft=result;importError=""}
        else {importError="Nepavyko perskaityti teksto. Įklijuok jį ranka arba rinkis UTF-8 failą."}
    }
    func top(_ screen:NSScreen?=nil){
        guard let w=window,let monitor=screen ?? w.screen ?? screens.first else{return}
        let f=monitor.visibleFrame
        let size=NSSize(width:min(f.width,w.frame.width),height:min(f.height,w.frame.height))
        w.setFrame(NSRect(x:round(f.midX-size.width/2),y:f.maxY-size.height,width:size.width,height:size.height),display:true)
    }
    func configure(){defaults.set(size,forKey:"size");defaults.set(width,forKey:"width");defaults.set(pinned,forKey:"pinned");defaults.set(fast,forKey:"fast");window?.level=pinned ? .floating : .normal;wrap()}
}
