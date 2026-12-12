import Foundation
import AppKit
setbuf(stdout,nil)
func check(_ value:Bool,line:Int = #line){if !value {print("FAILED",line);exit(1)}}
let s=State()
let a=Script(example)
check(a.words.count==16)
check(a.follow("Visi kartoja kad dirbtinis intelektas užpylė šlamštu",from:0)==6)
check(a.follow("as matau ka kita",from:6)==10)
check(a.follow("sumanus zmones su ai slamsta ismeta",from:10)==16)
check(a.follow("Visi kartoja",from:6)==2)
check(a.follow("Gerai, sustokime ir pabandykime dar sykį",from:10)==10)
print("Normalization, Lithuanian letters, repetition, off-script speech OK")
s.script=a
s.available=930;s.size=40;s.width=744;s.wrap()
check(s.lines.count==3)
s.row(1);check(s.pos==6)
s.row(-1);check(s.pos==0)
s.seek(900);check(s.pos==16)
s.seek(-2);check(s.pos==0)
s.mode = .active;s.voice.heard("Visi kartoja, kad AI užpylė šlamštu")
RunLoop.main.run(until:Date().addingTimeInterval(0.8))
check(s.pos==6)
s.pause();s.voice.heard("Aš matau ką kita")
check(s.pos==6)
s.edit();check(s.editing)
s.draft="...";s.save();check(!s.importError.isEmpty)
s.script=Script(String(repeating:example+"\n",count:300))
for size in [24.0,40,72] {
 for width in [360.0,740,1300] {
    s.size=size;s.width=width;s.wrap()
    check(s.lines.flatMap{Array($0)}==Array(0..<s.script.words.count))
 }
}
print("3 rows, manual controls, pause, edit, invalid input and long text 9 settings OK")
var test=Cursor()
test.jump(5)
var rows=[Int](),indices=[Int](),times=[Double]()
let lines=[0..<6,6..<10,10..<16]
test.hear(13,lines:lines,time:10)
for k in 0...100 {
 let t=10+Double(k)*0.025
 test.tick(t,lines:lines)
 let i=lines.firstIndex(where:{$0.contains(test.position)})!
 if i != rows.last {rows.append(i);times.append(t)}
 if test.position != indices.last {indices.append(test.position)}
}
print("Instant response",indices,times)
check(rows==[1,2] && times[1]-times[0]>=0.82)
check(indices==Array(6...13))
test.hear(8,lines:lines,time:14)
check(test.position==8)
print("Rewind OK")
s.script=a;s.size=40;s.width=744;s.wrap();s.seek(0)
s.mode = .active
s.wheel(2)
check(s.pos==10 && s.voice.hold && s.browsing)
s.voice.heard("Visi kartoja kad AI užpylė šlamštu")
check(s.pos==10)
s.wheel(1)
RunLoop.main.run(until:Date().addingTimeInterval(0.35))
check(s.pos==6 && !s.browsing && !s.voice.hold)
s.voice.heard("Aš matau ką kita")
RunLoop.main.run(until:Date().addingTimeInterval(0.75))
check(s.pos==10)
print("Wheel priority, reverse and resume OK")
for fps in [30,60,120] {
    var m=Transport()
    var last=0.0, difference=0.0
    for i in 0...16 {
        let row=s.rowIndex(i)
        m.follow(i,row:row,range:s.lines[row])
        for _ in 0..<(fps/4) {
            m.step(1/Double(fps))
            check(m.scroll.value>=last && m.scroll.value<=m.toScroll)
            difference=max(difference,m.scroll.value-last)
            last=m.scroll.value
        }
    }
    for _ in 0..<(fps*2) {m.step(1/Double(fps))}
    check(!m.awake)
    m.wheel(-1,maximum:2,direct:true);check(m.scroll.value<2)
    m.wheel(-50,maximum:2,direct:false)
    for _ in 0..<fps {m.step(1/Double(fps))}
    check(m.scroll.value==0)
    print("smooth",fps,"max delta rows/frame",difference)
}
for count in [1,2,3,7,500] {
    var m=Transport()
    var last = -Double.infinity
    for i in 0...(count*100-36) {
        m.scroll.place(Double(i)/100)
        let offset=m.framing(last:count-1,anchor:144.664,pitch:67.6,height:374)
        check(offset>=last)
        last=offset
    }
    print("Final row center",count,144.664+(Double(count-1)-last)*67.6)
}
