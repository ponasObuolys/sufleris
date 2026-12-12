import Foundation
let example = """
Visi kartoja, kad AI užpylė šlamštu.
Aš matau ką kita.
Sumanūs žmonės su AI šlamštą išmeta.
"""
func key(_ s:String)->String {
    let v = s.lowercased().folding(options:.diacriticInsensitive, locale:Locale(identifier:"lt_LT")).filter{$0.isLetter || $0.isNumber}
    return ["ejaj":"ai","ejai":"ai","aiai":"ai","jutub":"youtube","jutube":"youtube","aifonas":"iphone"][v] ?? v
}
struct Script {
    var words = [String](), keys = [String](), breaks = Set<Int>()
    init(_ text:String){
        for line in text.split(whereSeparator:{$0.isNewline}) {
            var prefix = ""
            for part in line.split(whereSeparator:{$0.isWhitespace}) {
                let w=String(part), k=key(w)
                if k.isEmpty {
                    if words.isEmpty || breaks.contains(words.count-1) { prefix += w+" " }
                    else { words[words.count-1] += " "+w }
                    continue
                }
                words.append(prefix+w); prefix=""; keys.append(k)
                if let last=w.trimmingCharacters(in:CharacterSet(charactersIn:"”’«»\")“")).last, ".?!…".contains(last) { breaks.insert(words.count-1) }
            }
            if !words.isEmpty {breaks.insert(words.count-1)}
        }
    }
    // Align the end of the rolling transcript to a neighbourhood of the reading cursor.
    // Return the index of the next word. A repeat can move the cursor back.
    func follow(_ text:String, from pos:Int,lines:[Range<Int>]=[]) -> Int {
        let raw=text.lowercased()
        let cleaned=keys.contains("ai") ? raw.replacingOccurrences(of:"dirbtin(?:is|io|iam|į|iu) intelekt(?:as|o|ui|ą|u)",with:"ai",options:.regularExpression).replacingOccurrences(of:"(?:ei|ey|ej|e|a)[ ,.–-]+(?:ai|aj|i)\\b",with:"ai",options:.regularExpression) : raw
        let tokens = cleaned.split(whereSeparator:{!$0.isLetter && !$0.isNumber}).map{key(String($0))}.filter{!$0.isEmpty}
        guard !tokens.isEmpty && !words.isEmpty else {return pos}
        var heard=[String]()
        let nearby=max(0,pos-20)..<max(0,min(pos+20,keys.count-1))
        for t in tokens.suffix(14) {
            if t.count>=7, let j=nearby.first(where:{ idx in
                let joined=keys[idx]+keys[idx+1]
                return abs(joined.count-t.count)<=1 && t.prefix(2)==joined.prefix(2) && t.suffix(3)==joined.suffix(3) && similarity(t,joined)>0
            }) {heard += [keys[j],keys[j+1]]} else {heard.append(t)}
        }
        let lo=max(0,pos-60), hi=min(keys.count,pos+38)
        var prev=[Double](repeating:0,count:hi-lo+1), matches=[Int](repeating:0,count:prev.count)
        var best=0.0, result=pos
        for (i,t) in heard.enumerated(){
            var now=[Double](repeating:0,count:prev.count), counts=[Int](repeating:0,count:prev.count)
            for j in lo..<hi {
                let x=j-lo+1, strength=similarity(t,keys[j])
                let base=prev[x-1]+strength
                if base>0 {now[x]=base; counts[x]=matches[x-1]+(strength>0 ? 1 : 0)}
                if prev[x]-1.12>now[x] {now[x]=prev[x]-1.12;counts[x]=matches[x]}
                if now[x-1]-1.12>now[x] {now[x]=now[x-1]-1.12;counts[x]=counts[x-1]}
                let left=heard.count-1-i, offset=j+1-pos
                guard left<=2, strength>0, base>0 else {continue}
                let count=matches[x-1]+1
                if count==1 {
                    let close = offset>0 && offset<=3 && t.count>=4 && t==keys[j] && left==0
                    let ending = offset==1 && left==0 && t.count>=4 && lines.contains(where:{$0.upperBound==j+1})
                    if !close && !ending {continue}
                    if ending && strength>0 && best<1.42 {best=1.42;result=j+1}
                }
                if abs(offset)>16 && count<3 {continue}
                if offset<0 && (count<2 || base<3.15) {continue}
                let score=base-Double(left)*1.24-min(1.7,Double(abs(offset))*0.048)-(offset<0 ? 0.26 : 0)
                if score>best && score>=1.51 { best=score; result=j+1 }
            }
            prev=now;matches=counts
        }
        // A newly repeated phrase should win over a longer older match in the same window.
        if heard.count>=2 {
            let a=heard[heard.count-2], b=heard.last!
            if a.count+b.count>=7 && pos>=3 {
                let starts=(lo..<min(pos-2,hi-1)).filter { ($0==0 || breaks.contains($0-1)) && keys[$0]==a && keys[$0+1]==b }
                if let start=starts.last, !(result>=2 && keys[result-2]==a && keys[result-1]==b) && !(pos+1<hi && keys[pos]==a && keys[pos+1]==b) {return start+2}
            }
        }
        // Tolerate a split or misheard last word, but do not finish a line on silence alone.
        if let row=lines.first(where:{$0.contains(result)}),result==row.upperBound-1,
           row.count>=3, result>=2, result>=pos, heard.count>=2 {
            let last=keys[result]
            let tail=heard.suffix(3)
            if let prior=tail.lastIndex(where:{similarity($0,keys[result-1])>0}), prior<heard.count-1 {
                let remainder=heard[(prior+1)...].joined()
                if last.count>=3 && remainder.count>=3 &&
                    (remainder.prefix(3)==last.prefix(3) || remainder.suffix(3)==last.suffix(3) || similarity(remainder,last)>0) {return result+1}
            }
        }
        return result
    }
}
private func similarity(_ a:String,_ b:String)->Double {
    if a==b {return a.count<3 ? 1.16 : 2.15}
    let n=a.count, m=b.count
    guard min(n,m)>=4, abs(n-m)<=3, max(n,m)<42 else {return -1.05}
    if a.prefix(4)==b.prefix(4) && abs(n-m)<3 && min(n,m)>=5 {return 1.55}
    if a.first != b.first && a.last != b.last {return -1.05}
    var row=Array(0...m)
    for (i,c) in a.enumerated(){
        var next=[i+1]
        for (j,d) in b.enumerated(){next.append(min(row[j+1]+1,next[j]+1,row[j]+(c==d ? 0 : 1)))}
        row=next
    }
    return row[m]<=max(1,max(n,m)/3) ? 1.42 : -1.05
}
