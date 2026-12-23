import Foundation
struct SSProfile { let host:String; let port:Int; let method:String; let password:String; let name:String }
enum SSParser {
 static func parse(_ raw:String) -> SSProfile? {
  let s=raw.trimmingCharacters(in:.whitespacesAndNewlines)
  guard s.lowercased().hasPrefix("ss://") else { return nil }
  var rest=String(s.dropFirst(5)); var name="H&E Key"
  if let i=rest.firstIndex(of:"#") { name=String(rest[rest.index(after:i)...]).removingPercentEncoding ?? name; rest=String(rest[..<i]) }
  if let i=rest.firstIndex(of:"?") { rest=String(rest[..<i]) }
  var userinfo=""; var hostPort=""
  if let at=rest.lastIndex(of:"@") {
    userinfo=String(rest[..<at]); hostPort=String(rest[rest.index(after:at)...])
    if !userinfo.contains(":") { userinfo=b64(userinfo) ?? userinfo }
  } else {
    guard let dec=b64(rest), let at=dec.lastIndex(of:"@") else { return nil }
    userinfo=String(dec[..<at]); hostPort=String(dec[dec.index(after:at)...])
  }
  guard let c=userinfo.firstIndex(of:":") else { return nil }
  let method=String(userinfo[..<c]).removingPercentEncoding ?? ""
  let pass=String(userinfo[userinfo.index(after:c)...]).removingPercentEncoding ?? ""
  hostPort=hostPort.trimmingCharacters(in:CharacterSet(charactersIn:"/"))
  var host=""; var port=0
  if hostPort.hasPrefix("[") {
    guard let e=hostPort.firstIndex(of:"]") else { return nil }
    host=String(hostPort[hostPort.index(after:hostPort.startIndex)..<e])
    port=Int(hostPort[hostPort.index(after:e)...].dropFirst()) ?? 0
  } else {
    let parts=hostPort.split(separator:":"); guard parts.count==2 else { return nil }
    host=String(parts[0]); port=Int(parts[1]) ?? 0
  }
  guard !host.isEmpty, port>0, !method.isEmpty, !pass.isEmpty else { return nil }
  return SSProfile(host:host,port:port,method:method,password:pass,name:name)
 }
 static func b64(_ s:String)->String?{
  var t=s.replacingOccurrences(of:"-",with:"+").replacingOccurrences(of:"_",with:"/")
  while t.count%4 != 0 { t+="=" }
  guard let d=Data(base64Encoded:t) else { return nil }
  return String(data:d,encoding:.utf8)
 }
 static func flag(host:String,name:String)->String{
  let h=(host+" "+name).lowercased()
  if h.contains("japan")||h.contains("tokyo") { return "JP 🇯🇵" }
  if h.contains("thai")||h.contains("bangkok") { return "Thai 🇹🇭" }
  if h.contains("usa.")||h.contains("us.") { return "US 🇺🇸" }
  return "SG 🇸🇬"
 }
}
