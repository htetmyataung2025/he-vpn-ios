import Foundation
enum ConfigBuilder {
 // Mirrors Android v0.8.0 SingBoxConfigBuilder (normal mode): DoH via proxy, DNS hijack, private direct.
 static func build(_ p:SSProfile)->String{
  let obj:[String:Any]=[
   "log":["level":"info","timestamp":true],
   "dns":["servers":[
      ["tag":"remote-dns","type":"https","server":"1.1.1.1","server_port":443,"path":"/dns-query","detour":"proxy"],
      ["tag":"local-dns","type":"local"]],
     "final":"remote-dns","strategy":"ipv4_only","independent_cache":true],
   "inbounds":[["type":"tun","tag":"tun-in","address":["172.19.0.1/30"],"mtu":1400,"auto_route":true,"strict_route":false,"stack":"gvisor"]],
   "outbounds":[
     ["type":"shadowsocks","tag":"proxy","server":p.host,"server_port":p.port,"method":p.method,"password":p.password],
     ["type":"direct","tag":"direct"]],
   "route":["rules":[["action":"sniff"],["protocol":"dns","action":"hijack-dns"],["ip_is_private":true,"outbound":"direct"]],
     "final":"proxy","auto_detect_interface":true,"default_domain_resolver":"local-dns"],
   "experimental":["cache_file":["enabled":true]]
  ]
  let d=try! JSONSerialization.data(withJSONObject:obj,options:[.prettyPrinted,.sortedKeys])
  return String(data:d,encoding:.utf8)!
 }
}
