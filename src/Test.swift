import Foundation
func verify(_ dir:String,fast:Bool)throws {
    let d=Decoder()
    try d.start(fast:fast)
    let script=Script(try String(contentsOfFile:dir+"/test.txt",encoding:.utf8))
    var gate=Gate(),cursor=Cursor()
    var start=0, lines=[Range<Int>]()
    for end in script.breaks.sorted(){lines.append(start..<end+1);start=end+1}
    var clock=0.0, presentations=[Int]()
    let names=FileManager.default.fileExists(atPath:dir+"/read.f32") ? ["read"] : ["17","23","28","15","10","10part","10","17"]
    for name in names {
        let data=try Data(contentsOf:URL(fileURLWithPath:dir+"/"+name+".f32"))
        var samples=data.withUnsafeBytes{Array($0.bindMemory(to:Float.self))}
        samples += [Float](repeating:0,count:48000+800-samples.count%800)
        var snap:Int?
        for i in stride(from:0,to:samples.count,by:800){
            let a=Array(samples[i..<i+800])
            if let clip=gate.step(a,level(a)){
                let heard=try d.recognize(clip)
                let new=script.follow(heard,from:cursor.target,lines:lines)
                cursor.hear(new,lines:lines,time:clock)
                print(name,String(format:"%.2f",clock),heard,"|",cursor.position,"→",cursor.target)
            }
            for _ in 0..<2 {
                clock+=0.025;cursor.tick(clock,lines:lines)
                let row=lines.firstIndex(where:{$0.contains(min(cursor.position,script.words.count-1))}) ?? 0
                if row != presentations.last {presentations.append(row);print("ROW",row+1,String(format:"%.2f",clock))}
            }
            if i==samples.count-32000 {snap=cursor.position}
        }
        print("End",name,cursor.position,"stable in silence",snap==cursor.position)
        fflush(stdout)
    }
    d.stop()
}
