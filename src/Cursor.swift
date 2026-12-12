import Foundation
// Audio decides the destination. Presentation catches up without skipping an intervening line.
struct Cursor {
    var position=0, target=0
    var entered=0.0, due=0.0
    mutating func jump(_ p:Int) {position=p;target=p;entered=0;due=0}
    mutating func hear(_ new:Int, lines:[Range<Int>], time:Double) {
        guard new != target else {return}
        if new < target {
            // Small corrections in overlapping hypotheses must not make the cursor flicker back.
            if new==target-1 || (new==target-2 && lines.contains(where:{$0.lowerBound==target})) {return}
            jump(new);entered=time;return
        }
        target=new
    }
    mutating func tick(_ time:Double, lines:[Range<Int>]) {
        guard position<target, time>=due, let line=lines.first(where:{$0.contains(position)}) else{return}
        let atEnd=position+1==line.upperBound
        if atEnd && time-entered<0.82 {return}
        let gap=target-position
        position+=1
        if atEnd {entered=time}
        due=time+(gap>=6 ? 0.08 : gap>=3 ? 0.113 : 0.16)
    }
}
