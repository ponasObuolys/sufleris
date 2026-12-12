import AppKit
import SwiftUI
import QuartzCore

struct Stage:NSViewRepresentable {
    @ObservedObject var s:State
    func makeNSView(context:Context)->PageView {PageView(s)}
    func updateNSView(_ view:PageView,context:Context){view.sync()}
    static func dismantleNSView(_ view:PageView,coordinator:()){view.disconnect()}
}

private let accent=NSColor(srgbRed:0.87,green:0.965,blue:0.46,alpha:1).cgColor
private let quietText=NSColor(srgbRed:0.47,green:0.515,blue:0.59,alpha:1).cgColor
private let nearbyText=NSColor(srgbRed:0.73,green:0.765,blue:0.81,alpha:1).cgColor

// Keep the same glyphs on screen at all times. Only opacity and layer positions change.
private final class PrintedRow {
    let group=CALayer(), marker=CALayer(), arrow=CAShapeLayer()
    let range:Range<Int>
    var boxes=[CGRect](), lit=[CATextLayer](), near=[CATextLayer]()
    var previous=Double.nan
    init(_ state:State,_ row:Int,_ width:CGFloat,_ pitch:CGFloat,_ scale:CGFloat){
        range=state.lines[row]
        group.anchorPoint = .zero
        group.bounds=CGRect(x:0,y:0,width:width,height:pitch)
        let limit=min(width-80,state.width-20)
        let original=NSFont.systemFont(ofSize:state.size,weight:.semibold)
        func measure(_ word:String,_ font:NSFont)->Double {
            (word as NSString).size(withAttributes:[.font:font]).width
        }
        let maxWidth=range.map{measure(state.script.words[$0],original)}.max() ?? 1
        let font=NSFont.systemFont(ofSize:state.size*min(1,limit/max(1,maxWidth)),weight:.semibold)
        let gap=measure(" ",font)+0.4
        let widths=range.map{measure(state.script.words[$0],font)}
        let total=widths.reduce(0,+)+gap*Double(range.count-1)
        let h=ceil(font.ascender-font.descender+font.leading)+3
        let top=round((pitch-h)/2)
        var x=(width-total)/2
        for (i,w) in widths.enumerated() {
            let rect=CGRect(x:(x*scale).rounded()/scale,y:top,width:ceil(w*scale)/scale,height:h)
            boxes.append(rect)
            func type(_ color:CGColor,shown:Bool)->CATextLayer {
                let t=CATextLayer()
                t.contentsScale=scale;t.frame=rect.insetBy(dx:-3,dy:0)
                t.font=font;t.fontSize=font.pointSize
                t.foregroundColor=color;t.alignmentMode = .center
                t.string=state.script.words[range.lowerBound+i]
                t.opacity=shown ? 1:0
                t.allowsFontSubpixelQuantization=true
                group.addSublayer(t);return t
            }
            _=type(quietText,shown:true)
            near.append(type(nearbyText,shown:false))
            lit.append(type(accent,shown:false))
            x+=w+gap
        }
        let d=min(8,state.size*0.18)
        let path=CGMutablePath();path.move(to:CGPoint(x:0,y:0));path.addLine(to:CGPoint(x:d,y:d));path.addLine(to:CGPoint(x:0,y:2*d))
        arrow.path=path;arrow.strokeColor=accent;arrow.fillColor=nil
        arrow.lineWidth=3.4;arrow.lineJoin = .round;arrow.lineCap = .round
        arrow.position=CGPoint(x:(width-min(width-116,state.width))/2-18,y:pitch/2-d)
        arrow.opacity=0
        group.addSublayer(arrow)
        marker.backgroundColor=accent;marker.cornerRadius=1.8;marker.opacity=0
        group.addSublayer(marker)
    }
    func update(_ word:Double){
        let t=word-Double(range.lowerBound)
        let high=Double(boxes.count-1)
        let local=min(high+1,max(-1,t))
        guard local != previous else{return}
        previous=local
        let visible=min(1,min(local+1,high+1-local))
        for i in boxes.indices {
            let delta=Double(i)-local
            let amount=max(0,1-abs(delta))
            lit[i].opacity=Float(amount*amount*(3-2*amount))
            near[i].opacity=Float(visible*(delta>0 ? 0.78:0.23))
        }
        arrow.opacity=Float(visible);marker.opacity=Float(visible)
        if visible<=0 {return}
        let a=min(high,max(0,local))
        let first=Int(a), f=a-Double(first), last=min(boxes.count-1,first+1)
        let x=boxes[first], y=boxes[last]
        let mix=f*f*(3-2*f)
        marker.frame=CGRect(x:x.minX+(y.minX-x.minX)*mix,y:x.maxY-1,width:x.width+(y.width-x.width)*mix,height:3.5)
    }
}

final class PageView:NSView {
    let state:State
    private var display:CADisplayLink?
    private var rows=[Int:PrintedRow]()
    private var motion=Transport()
    private var pitch:Double {state.size*1.54+6}
    private var anchor:Double {min(bounds.height*0.435,pitch*2.14)}
    private var frameOffset:Double {
        motion.framing(last:max(0,state.lines.count-1),anchor:anchor,pitch:pitch,height:bounds.height)
    }
    private var lastTime=0.0, lastSize=CGSize.zero, pixelScale=0.0
    private var revision = -1, lastPos = -1, lastRow = -1
    private let fade=CAGradientLayer()
    private let scrollThumb=CALayer()
    override var isFlipped:Bool {true}
    override var mouseDownCanMoveWindow:Bool {false}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    init(_ s:State) {
        state=s;super.init(frame:.zero)
        wantsLayer=true;layer?.masksToBounds=true
        fade.colors=[NSColor.clear.cgColor,NSColor.black.cgColor,NSColor.black.cgColor,NSColor.clear.cgColor]
        fade.startPoint=CGPoint(x:0.5,y:0);fade.endPoint=CGPoint(x:0.5,y:1)
        layer?.mask=fade
        scrollThumb.backgroundColor=NSColor(white:0.8,alpha:0.56).cgColor
        scrollThumb.cornerRadius=2.5
        layer?.addSublayer(scrollThumb)
        setAccessibilityElement(true);setAccessibilityRole(.staticText)
        setAccessibilityLabel("Skaitymo tekstas")
        toolTip="Slink ratuku arba dviem pirštais. Spustelėk žodį, nuo kurio nori skaityti."
    }
    required init?(coder:NSCoder){fatalError()}
    func disconnect(){display?.invalidate();display=nil}
    override func viewDidMoveToWindow(){
        super.viewDidMoveToWindow()
        disconnect()
        if window != nil {
            let link=displayLink(target:self,selector:#selector(frameTick(_:)))
            link.isPaused=true;link.add(to:.main,forMode:.common);display=link
            sync()
        }
    }
    override func layout(){super.layout();sync()}
    override func viewDidChangeBackingProperties(){super.viewDidChangeBackingProperties();sync()}
    private func start(){
        if display?.isPaused == true {lastTime=CACurrentMediaTime();display?.isPaused=false}
    }
    func sync(){
        guard bounds.width>150,bounds.height>50,!state.lines.isEmpty else{return}
        let scale=window?.backingScaleFactor ?? 2
        let reset=revision != state.revision || bounds.size != lastSize || scale != pixelScale
        let row=state.current
        guard reset || lastPos != state.pos || lastRow != row || motion.manual != state.browsing else{return}
        CATransaction.begin();CATransaction.setDisableActions(true)
        if reset {
            rows.values.forEach{$0.group.removeFromSuperlayer()};rows=[:]
            revision=state.revision;pixelScale=scale;lastSize=bounds.size
            fade.frame=bounds
            let edge=min(0.09,21/bounds.height)
            fade.locations=[0,NSNumber(value:edge),NSNumber(value:1-edge),1]
        }
        if !state.browsing {
            let remap=reset || abs(Double(row)-motion.scroll.value)>12
            motion.follow(state.pos,row:row,range:state.lines[row],reset:remap)
        } else {
            motion.word.place(Double(state.pos));motion.toWord=Double(state.pos)
        }
        lastPos=state.pos;lastRow=row
        setAccessibilityValue(state.script.words[state.lines[row]].joined(separator:" "))
        render()
        CATransaction.commit()
        if motion.awake {start()}
    }
    @objc private func frameTick(_ link:CADisplayLink) {
        let now=CACurrentMediaTime()
        let dt=min(0.05,max(0,now-lastTime));lastTime=now
        motion.step(dt)
        CATransaction.begin();CATransaction.setDisableActions(true)
        render()
        CATransaction.commit()
        if !motion.awake {link.isPaused=true}
    }
    private func render(){
        guard bounds.width>150,bounds.height>50,!state.lines.isEmpty else{return}
        let offset=frameOffset
        let first=max(0,Int(floor(offset-anchor/pitch))-1)
        let end=min(state.lines.count,Int(ceil(offset+(bounds.height-anchor)/pitch))+2)
        guard first<end else{return}
        for i in Array(rows.keys) where !(first..<end).contains(i) {
            rows.removeValue(forKey:i)?.group.removeFromSuperlayer()
        }
        for i in first..<end {
            if rows[i]==nil {
                let printed=PrintedRow(state,i,bounds.width,pitch,pixelScale)
                rows[i]=printed;layer?.addSublayer(printed.group)
            }
            let printed=rows[i]!
            let y=anchor+(Double(i)-offset-0.5)*pitch
            printed.group.position=CGPoint(x:0,y:motion.awake ? y:(y*pixelScale).rounded()/pixelScale)
            printed.update(motion.word.value)
        }
        let h=max(24,min(bounds.height-48,bounds.height*bounds.height/(Double(state.lines.count)*pitch)))
        let y=24+(bounds.height-48-h)*min(1,motion.scroll.value/Double(max(1,state.lines.count-1)))
        scrollThumb.frame=CGRect(x:bounds.width-12,y:y,width:5,height:h)
        scrollThumb.opacity=state.browsing ? 1 : 0
    }
    override func scrollWheel(with event:NSEvent){
        guard event.scrollingDeltaY != 0, !state.lines.isEmpty else{return}
        let units=event.hasPreciseScrollingDeltas ? event.scrollingDeltaY/pitch : event.scrollingDeltaY
        motion.wheel(-units,maximum:state.lines.count-1,direct:event.hasPreciseScrollingDeltas)
        state.wheel(Int(motion.toScroll.rounded()))
        sync()
        CATransaction.begin();CATransaction.setDisableActions(true);render();CATransaction.commit()
        if motion.awake {start()}
    }
    override func mouseDown(with event:NSEvent){
        let p=convert(event.locationInWindow,from:nil)
        let i=Int(((p.y-anchor)/pitch+frameOffset).rounded())
        guard let r=rows[i],state.lines.indices.contains(i) else{return}
        guard let word=r.boxes.enumerated().min(by:{abs($0.element.midX-p.x)<abs($1.element.midX-p.x)}) else{return}
        state.seek(r.range.lowerBound+word.offset)
        sync()
    }
    override func resetCursorRects(){addCursorRect(bounds,cursor:.pointingHand)}
}
