import Foundation
import NetworkExtension
struct VpnKey: Identifiable, Codable, Equatable {
 var id:String = UUID().uuidString; var name:String; var accessKey:String
 var usedGB:Double = 0; var totalGB:Double = 0; var daysLeft:Int? = nil
 var serverLabel:String { if let p=SSParser.parse(accessKey) { return SSParser.flag(host:p.host,name:name) }; return "SG 🇸🇬" }
}
@MainActor final class Store: ObservableObject {
 @Published var keys:[VpnKey]=[]; @Published var activeID:String?
 @Published var status:NEVPNStatus = .invalid; @Published var plans:[Plan]=[]; @Published var servers:[ServerInfo]=[]
 @Published var balance:Int?; @Published var userName:String="Guest"; @Published var message:String?
 @Published var token:String? { didSet { defaults.set(token, forKey:"token") } }
 private let defaults = UserDefaults(suiteName:"group.com.hefeature.vpn.ios") ?? .standard
 private var manager: NETunnelProviderManager?
 var activeKey:VpnKey? { keys.first{$0.id==activeID} ?? keys.first }
 init(){
  token = defaults.string(forKey:"token")
  if let d=defaults.data(forKey:"keys"), let k=try? JSONDecoder().decode([VpnKey].self,from:d){ keys=k }
  activeID = defaults.string(forKey:"activeID")
  NotificationCenter.default.addObserver(forName:.NEVPNStatusDidChange, object:nil, queue:.main){ [weak self] n in
    if let c=n.object as? NEVPNConnection { Task{@MainActor in self?.status=c.status} } }
  Task{ await loadManager(); await refreshPlans(); await refreshAccount() }
 }
 func save(){ defaults.set(try? JSONEncoder().encode(keys),forKey:"keys"); defaults.set(activeID,forKey:"activeID") }
 func addKey(_ raw:String){
  guard let p=SSParser.parse(raw) else { message="Key format မမှန်ပါ"; return }
  let k=VpnKey(name:p.name,accessKey:raw.trimmingCharacters(in:.whitespacesAndNewlines))
  keys.insert(k,at:0); activeID=k.id; save(); message="Key ထည့်ပြီးပြီ ✓"
 }
 func delete(_ k:VpnKey){ keys.removeAll{$0.id==k.id}; if activeID==k.id{activeID=keys.first?.id}; save() }
 func refreshPlans() async { if let r=try? await Backend.plans(){ plans=r.plans; servers=r.servers } }
 func refreshAccount() async {
  guard let token else { return }
  let r=(try? await Backend.request("api/app/account",token:token)) ?? [:]
  balance = (r["balance_total_ks"] as? NSNumber)?.intValue ?? (r["balance_ks"] as? NSNumber)?.intValue
  if let u=r["user"] as? [String:Any], let n=u["name"] as? String { userName=n }
  let p=(try? await Backend.request("api/app/purchases",token:token)) ?? [:]
  if let list=p["purchases"] as? [[String:Any]] {
   for item in list {
    guard let url=(item["vpn_key"] as? String) ?? (item["access_key"] as? String), url.hasPrefix("ss://"),
          !keys.contains(where:{$0.accessKey==url}) else { continue }
    keys.append(VpnKey(name:(item["plan_name"] as? String) ?? "H&E Key", accessKey:url))
   }
   if activeID==nil { activeID=keys.first?.id }; save()
  }
 }
 func linkTelegram() async {
  let alphabet="ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  let code=String((0..<12).map{_ in alphabet.randomElement()!})
  if let url=URL(string:"https://t.me/H_E_FEATURE_Bot?start=link_\(code)") {
    await MainActor.run{ UIApplication.shared.open(url) }
  }
  for _ in 0..<60 {
   try? await Task.sleep(nanoseconds:3_000_000_000)
   let r=(try? await Backend.request("api/app/auth/poll",method:"POST",body:["code":code])) ?? [:]
   if let t=(r["token"] as? String) ?? (r["app_token"] as? String), !t.isEmpty {
     token=t; message="Telegram linked ✓"; await refreshAccount(); return
   }
  }
  message="Link မအောင်မြင်ပါ၊ ပြန်စမ်းပါ"
 }
 func buy(_ plan:Plan, server:ServerInfo) async {
  guard let token else { message="Telegram အရင် link ပါ"; return }
  let r=(try? await Backend.request("api/app/buy",method:"POST",
    body:["action":"buy","plan_code":plan.code,"server_id":server.id,"renew_key_id":"new",
          "idempotency_key":UUID().uuidString],token:token)) ?? [:]
  if let url=(r["access_key"] as? String) ?? (r["vpn_key"] as? String) { addKey(url); await refreshAccount() }
  else { message=(r["message"] as? String) ?? (r["error"] as? String) ?? "ဝယ်မရပါ" }
 }
 private func loadManager() async {
  let managers=(try? await NETunnelProviderManager.loadAllFromPreferences()) ?? []
  manager=managers.first; status=manager?.connection.status ?? .invalid
 }
 func toggleVPN() async {
  if status==.connected || status==.connecting { manager?.connection.stopVPNTunnel(); return }
  guard let key=activeKey, let p=SSParser.parse(key.accessKey) else { message="Key အရင်ထည့်ပါ"; return }
  let config=ConfigBuilder.build(p)
  if let group=FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.com.hefeature.vpn.ios") {
    try? config.write(to:group.appendingPathComponent("config.json"),atomically:true,encoding:.utf8)
  }
  do {
   if manager==nil { manager=NETunnelProviderManager() }
   guard let manager else { return }
   let proto=NETunnelProviderProtocol()
   proto.providerBundleIdentifier="com.hefeature.vpn.ios.PacketTunnel"
   proto.serverAddress=p.host
   proto.providerConfiguration=["configContent":config]
   manager.protocolConfiguration=proto
   manager.localizedDescription="H&E VPN"
   manager.isEnabled=true
   try await manager.saveToPreferences()
   try await manager.loadFromPreferences()
   try manager.connection.startVPNTunnel(options:["configContent":config as NSString])
  } catch { message="VPN စမရပါ: \(error.localizedDescription)" }
 }
}
import UIKit
