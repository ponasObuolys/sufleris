import Foundation
import AVFoundation

enum Failure: String, Error {
    case missing = "Nerastas vietinis „Whisper“ modelis."
    case engine = "Nepavyko paleisti „Whisper“. Patikrink „whisper.cpp“ ir „ggml“."
    case input = "Mikrofonas nepasiekiamas. Patikrink „Mac“ garso įvestį."
}
final class Decoder {
    private var task:Process?
    private var output:FileHandle!, input:FileHandle!
    private func line() throws -> String {
        var data=Data()
        while data.count<16384 {
            guard let byte=try output.read(upToCount:1), !byte.isEmpty else {throw Failure.engine}
            if byte[0]==10 {return String(decoding:data,as:UTF8.self)}
            data.append(byte)
        }
        throw Failure.engine
    }
    func start(fast:Bool) throws {
        if task?.isRunning==true {return}
        let root=FileManager.default.homeDirectoryForCurrentUser
        let paths=[".local/share/whisper/ggml-large-v3.bin","Tools/whisper-models/ggml-large-v3-turbo.bin"]
        guard let model=(fast ? Array(paths.reversed()) : paths).map({root.appendingPathComponent($0).path}).first(where:{FileManager.default.fileExists(atPath:$0)}) else {throw Failure.missing}
        let process=Process(), a=Pipe(),b=Pipe()
        process.executableURL=Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("balsas")
        process.arguments=[model]
        process.standardInput=a;process.standardOutput=b;process.standardError=FileHandle.nullDevice
        try process.run()
        input=a.fileHandleForWriting;output=b.fileHandleForReading; task=process
        guard try line()=="OK" else {throw Failure.engine}
    }
    func recognize(_ samples:[Float])throws ->String{
        var n=Int32(samples.count)
        try input.write(contentsOf:Data(bytes:&n,count:4))
        try samples.withUnsafeBytes {try input.write(contentsOf:Data($0))}
        return try line()
    }
    func stop(){try? input?.close(); if task?.isRunning==true {task?.terminate()}; task=nil}
    deinit {stop()}
}

// The input is processed in 50 ms slices. No recognition jobs are created during silence.
struct Gate {
    var buffer=[Float](), recent=[Float](), quiet=0, voice=0, since=0
    var noise:Float=0.0007
    mutating func step(_ audio:[Float], _ rms:Float) -> [Float]? {
        let sound=rms>max(0.00155,min(0.012,noise*2.7))
        if !sound {noise=noise*0.94+rms*0.06}
        if voice==0 && !sound {recent+=audio; if recent.count>4800 {recent.removeFirst(audio.count)};return nil}
        if voice==0 {buffer=recent; recent=[]}
        buffer+=audio
        if buffer.count>76800 {buffer.removeFirst(buffer.count-76800)}
        if sound {voice+=1;quiet=0} else {quiet+=1}
        since+=1
        if quiet>=9 {
            let final=voice>=4 && since>=4 ? buffer : nil
            recent=Array(buffer.suffix(4000)); buffer=[];voice=0;since=0;quiet=0
            return final
        }
        if voice>=4 && buffer.count>=10800 && ((since>=7 && quiet<2) || (quiet==3 && since>=3)) {since=0;return buffer}
        return nil
    }
}
func level(_ a:[Float])->Float {sqrt(a.reduce(0){$0+$1*$1}/Float(max(1,a.count)))}

final class Voice {
    private let worker=DispatchQueue(label:"lt.sufleris.model",qos:.userInitiated)
    private let decoder=Decoder()
    private var mic:AVAudioEngine?
    private var listener:NSObjectProtocol?
    private var gate=Gate(), rest=[Float](), waiting:[Float]?
    private var busy=false, generation=0, session=0
    var heard: (String)->Void={_ in}
    var meter:(Float)->Void={_ in}
    var ready:()->Void={}
    var error:(String)->Void={_ in}
    func start(fast:Bool) {
        let id=session
        AVCaptureDevice.requestAccess(for:.audio){ok in
            DispatchQueue.main.async {
                guard self.session==id else{return}
                guard ok else {self.error("Leisk naudoti mikrofoną „System Settings“ → „Privacy & Security“ → „Microphone“.");return}
                self.worker.async {
                    do {
                        try self.decoder.start(fast:fast)
                        DispatchQueue.main.async {
                            guard self.session==id else{return}
                            do {try self.listen(id); self.ready()} catch {self.error(Failure.input.rawValue)}
                        }
                    } catch {DispatchQueue.main.async {if self.session==id {self.error((error as? Failure)?.rawValue ?? Failure.engine.rawValue)}}}
                }
            }
        }
    }
    func clear() {generation+=1; gate=Gate();waiting=nil;rest=[];busy=false}
    func stop(release:Bool=false) {
        session+=1;clear()
        if let listener=listener {NotificationCenter.default.removeObserver(listener);self.listener=nil}
        mic?.stop();mic?.inputNode.removeTap(onBus:0);mic=nil
        if release {worker.async {self.decoder.stop()}}
    }
    private func listen(_ id:Int)throws{
        let engine=AVAudioEngine(), node=engine.inputNode, fmt=node.outputFormat(forBus:0)
        guard fmt.sampleRate>0,fmt.channelCount>0,let mono=AVAudioFormat(standardFormatWithSampleRate:16000,channels:1),let converter=AVAudioConverter(from:fmt,to:mono) else {throw Failure.input}
        mic=engine
        node.installTap(onBus:0,bufferSize:2048,format:fmt){buffer,_ in
            let length=AVAudioFrameCount(ceil(Double(buffer.frameLength)*16000/fmt.sampleRate)+128)
            guard let out=AVAudioPCMBuffer(pcmFormat:mono,frameCapacity:length) else{return}
            var consumed=false
            var err:NSError?
            let status=converter.convert(to:out,error:&err){_,flag in
                if consumed {flag.pointee = .noDataNow;return nil}
                consumed=true;flag.pointee = .haveData;return buffer
            }
            guard status != .error, let ptr=out.floatChannelData?[0] else {DispatchQueue.main.async {if self.session==id {self.error(Failure.input.rawValue)}};return}
            let samples=Array(UnsafeBufferPointer(start:ptr,count:Int(out.frameLength)))
            DispatchQueue.main.async {if self.session==id {self.push(samples)}}
        }
        engine.prepare();try engine.start()
        listener=NotificationCenter.default.addObserver(forName:.AVAudioEngineConfigurationChange,object:engine,queue:.main){[weak self] _ in
            if self?.session==id {self?.error("Pasikeitė garso įvestis. Paspausk „Tęsti“.")}
        }
    }
    var hold=false
    func push(_ samples:[Float]){
        guard !hold else{return}
        rest+=samples
        while rest.count>=800 {
            let a=Array(rest.prefix(800));rest.removeFirst(800)
            let rms=level(a);meter(rms)
            if let data=gate.step(a,rms) {if busy {waiting=data} else {submit(data)}}
        }
    }
    private func submit(_ samples:[Float]){
        busy=true
        let id=generation
        worker.async {
            do {
                let text=try self.decoder.recognize(samples)
                DispatchQueue.main.async {
                    guard self.generation==id else{return}
                    self.busy=false;self.heard(text)
                    if let data=self.waiting {self.waiting=nil;self.submit(data)}
                }
            } catch {DispatchQueue.main.async {if self.generation==id {self.error(Failure.engine.rawValue)}}}
        }
    }
}
