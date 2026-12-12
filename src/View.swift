import SwiftUI
import AppKit

struct ActionStyle:ButtonStyle {
    let primary:Bool
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:16,weight:.semibold)).frame(width:164,height:46)
        .foregroundStyle(primary ? ink:Color.white)
        .background(primary ? lime:Color.white.opacity(0.085),in:RoundedRectangle(cornerRadius:13))
        .overlay(RoundedRectangle(cornerRadius:13).stroke(.white.opacity(primary ? 0 : 0.12)))
        .opacity(configuration.isPressed ? 0.68 : 1)
    }
}
struct Editor:View {
    @ObservedObject var s:State
    @FocusState var active:Bool
    var body: some View{
        VStack(alignment:.leading,spacing:16){
            HStack{
                Text("Skaitymo tekstas").font(.title2.bold())
                Spacer()
                Button("Įkelti failą…"){s.load()}.controlSize(.large)
            }
            Text("Įklijuok tekstą arba įkelk TXT, MD, RTF ar PDF su tekstu. Nauja pastraipa visada prasidės naujoje eilutėje.").foregroundStyle(subtle).fixedSize(horizontal:false,vertical:true)
            TextEditor(text:$s.draft).font(.system(size:19)).lineSpacing(6)
                .scrollContentBackground(.hidden).padding(12)
                .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12)).focused($active)
            if !s.importError.isEmpty {Text(s.importError).foregroundStyle(coral)}
            HStack {
                Button("Eskizo pavyzdys"){s.draft=example}
                Spacer()
                Button("Atšaukti"){s.editing=false}.keyboardShortcut(.cancelAction)
                Button("Naudoti tekstą"){s.save()}.keyboardShortcut(.defaultAction)
            }.controlSize(.large)
        }.padding(24).frame(width:620,height:428).background(paper).onAppear {active=true}
    }
}
struct Options:View{
    @ObservedObject var s:State
    var body:some View {
        VStack(alignment:.leading,spacing:16){
            Text("Skaitymo nuostatos").font(.headline)
            VStack(spacing:4){
                HStack{Text("Raidžių dydis");Spacer();Text("\(Int(s.size)) pt").monospacedDigit()}
                Slider(value:$s.size,in:24...72,step:2)
            }
            VStack(spacing:4){
                HStack{Text("Teksto plotis");Spacer();Text("\(Int(min(s.width,s.available-116))) pt").monospacedDigit()}
                Slider(value:$s.width,in:360...1300,step:16)
                Text("Plotį riboja ir lango kraštai.").font(.caption).foregroundStyle(subtle).frame(maxWidth:.infinity,alignment:.leading)
            }
            Divider()
            Toggle("Laikyti virš kitų langų",isOn:$s.pinned)
            Toggle("Greitas atpažinimas („Turbo“)",isOn:$s.fast).disabled(s.isOn)
            Text(s.isOn ? "Modelį gali keisti pristabdęs skaitymą." : "Išjungus naudojamas didesnis „Whisper large-v3“ modelis.").font(.caption).foregroundStyle(subtle).fixedSize(horizontal:false,vertical:true)
            Divider()
            Text("Kameros ekranas").font(.headline)
            ForEach(s.screens,id:\.self) { monitor in
                Button{ s.options=false;DispatchQueue.main.async {s.top(monitor)} } label:{
                    Label(monitor.localizedName, systemImage:"display")
                }
            }
        }.padding(20).frame(width:316)
        .onChange(of:s.width){s.configure()}.onChange(of:s.size){s.configure()}
        .onChange(of:s.pinned){s.configure()}.onChange(of:s.fast){s.pause(true);s.configure()}
    }
}
struct Reader:View {
    @ObservedObject var s:State
    var info:some View{
        VStack(spacing:5){
            HStack(spacing:7){
                if s.mode == .loading {ProgressView().controlSize(.small)}
                else if s.mode == .active {
                    HStack(spacing:3){
                        ForEach(0..<5,id:\.self){i in
                            Capsule().fill(lime).frame(width:3,height:4+CGFloat([9,16,12,17,7][i])*s.level)
                        }
                    }.frame(height:18)
                } else {Image(systemName:"mic.slash").foregroundStyle(subtle)}
                Text(s.status).font(.system(size:14,weight:.medium))
            }.lineLimit(1).minimumScaleFactor(0.8)
            Text("\(s.current+1) iš \(s.lines.count) eil.   ·   \(Int(Double(s.pos)*100/Double(max(1,s.script.words.count)))) %")
                .monospacedDigit().foregroundStyle(subtle).font(.system(size:12))
        }
    }
    var body: some View{
        VStack(spacing:0){
            HStack(spacing:17){
                Spacer()
                Text("1.2").font(.system(size:11,weight:.medium)).foregroundStyle(subtle.opacity(0.7))
                Button{s.seek(0)}label:{Image(systemName:"arrow.counterclockwise")}.help("Į pradžią (⌘R)")
                Button{s.top()}label:{Image(systemName:"rectangle.topthird.inset.filled")}.help("Centruoti po kamera (⌘K)")
                Button{s.options.toggle()}label:{Image(systemName:"slider.horizontal.3")}.help("Dydis, plotis ir ekranas")
                    .popover(isPresented:$s.options,arrowEdge:.bottom){Options(s:s)}
            }.font(.system(size:14,weight:.medium)).buttonStyle(.plain).foregroundStyle(subtle)
            .padding(.horizontal,20).frame(height:44)
            GeometryReader { geo in
                Stage(s:s).frame(width:geo.size.width,height:geo.size.height)
                    .onAppear{s.available=geo.size.width;s.wrap()}
                    .onChange(of:geo.size.width){s.available=geo.size.width;s.wrap()}
            }
            GeometryReader { geo in
                ZStack(alignment:.leading){
                    Capsule().fill(.white.opacity(0.11))
                    Capsule().fill(lime).frame(width:geo.size.width*Double(s.pos)/Double(max(1,s.script.words.count))).animation(.easeOut(duration:0.21),value:s.pos)
                }.frame(height:3).frame(height:18).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged{v in
                    s.seek(Int(max(0,min(1,v.location.x/geo.size.width))*Double(max(0,s.script.words.count-1))))
                })
            }.frame(height:18).padding(.horizontal,28)
            HStack(spacing:0){
                Button{s.edit()}label:{Label("Keisti tekstą",systemImage:"square.and.pencil")}.buttonStyle(ActionStyle(primary:false)).help("Įklijuoti arba įkelti tekstą (⌘E)")
                Spacer(minLength:8)
                info
                Spacer(minLength:8)
                Button{s.toggle()}label:{Label(s.label,systemImage:s.isOn ? "pause.fill":"play.fill")}.buttonStyle(ActionStyle(primary:true)).help("Tarpas")
            }.padding(.horizontal,28).padding(.top,7).padding(.bottom,19).frame(maxWidth:930)
        }.frame(minWidth:600,minHeight:320).background(paper).foregroundStyle(Color.white)
        .sheet(isPresented:$s.editing){Editor(s:s)}
        .alert("Sufleris",isPresented:Binding(get:{!s.warning.isEmpty},set:{if !$0{s.warning=""}})){
            Button("Gerai"){s.warning=""}
        } message:{Text(s.warning)}
    }
}
