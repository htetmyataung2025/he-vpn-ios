import Foundation
struct Plan: Identifiable, Decodable { let code:String; let name:String; let data:String; let price_ks:Int; let valid_days:Int; var id:String{code} }
struct ServerInfo: Identifiable, Decodable { let id:String; let label:String }
struct PlansResponse: Decodable { let plans:[Plan]; let servers:[ServerInfo] }
enum Backend {
 static let base = URL(string:"https://outline-key-bot.vercel.app")!
 static func request(_ path:String, method:String="GET", body:[String:Any]?=nil, token:String?=nil) async throws -> [String:Any] {
  var req = URLRequest(url: base.appendingPathComponent(path))
  req.httpMethod = method
  req.setValue("0.8.0", forHTTPHeaderField:"X-App-Version")
  if let token, !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField:"Authorization") }
  if let body { req.setValue("application/json", forHTTPHeaderField:"Content-Type")
    req.httpBody = try JSONSerialization.data(withJSONObject:body) }
  let (data,_) = try await URLSession.shared.data(for:req)
  return (try? JSONSerialization.jsonObject(with:data)) as? [String:Any] ?? [:]
 }
 static func plans() async throws -> PlansResponse {
  let (data,_) = try await URLSession.shared.data(from: base.appendingPathComponent("api/app/plans"))
  return try JSONDecoder().decode(PlansResponse.self, from:data)
 }
}
