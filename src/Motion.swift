import Foundation

// Exact solution for a critically damped spring. Same speed on 60 and 120 Hz panels.
struct Glide {
    var value=0.0, velocity=0.0
    mutating func place(_ x:Double){value=x;velocity=0}
    mutating func step(_ goal:Double, rate:Double, dt:Double) {
        let d=value-goal
        if d*velocity>0 {velocity=0}
        let b=velocity+rate*d
        let a=exp(-rate*dt)
        value=goal+(d+b*dt)*a
        velocity=(velocity-b*rate*dt)*a
        if (value-goal)*d<=0 || (abs(goal-value)<0.0004 && abs(velocity)<0.018) {place(goal)}
    }
}

struct Transport {
    var scroll=Glide(), word=Glide()
    var toScroll=0.0, toWord=0.0
    var manual=false
    var awake:Bool {scroll.value != toScroll || word.value != toWord}
    mutating func follow(_ index:Int, row:Int, range:Range<Int>, reset:Bool=false) {
        manual=false
        let progress=Double(index-range.lowerBound)/Double(max(range.count,1))
        toScroll=Double(row)+min(0.64,max(0,progress*0.76))
        toWord=Double(index)
        if reset {scroll.place(toScroll);word.place(toWord)}
        if abs(word.value-toWord)>1.99 {word.place(toWord)}
    }
    mutating func wheel(_ delta:Double, maximum:Int, direct:Bool) {
        if !manual {toScroll=scroll.value}
        manual=true
        toScroll=min(Double(maximum),max(0,toScroll+delta))
        if direct {scroll.place(toScroll)}
    }
    // Slow the pan at the two ends of the script, keeping more context visible.
    func framing(last:Int, anchor:Double, pitch:Double, height:Double) -> Double {
        let v=scroll.value
        let head=max(0,1.65-v)/1.65
        let tail=max(0,1.65+v-Double(last)-0.64)/1.65
        let up=min(0.86,max(0,anchor/pitch-0.72))
        let down=min(1.12,max(0,(height-anchor)/pitch-0.7))
        if last==0 {return 0}
        let balance=last<=2 ? 0.63:1.0
        return v+balance*(up*head-down*tail)
    }
    mutating func step(_ dt:Double) {
        scroll.step(toScroll,rate:manual ? 27 : (abs(toScroll-scroll.value)>2 ? 18:10.8),dt:dt)
        word.step(toWord,rate:26,dt:dt)
    }
}
