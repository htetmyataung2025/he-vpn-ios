import SwiftUI
import UIKit
import NetworkExtension
// Neon Glass, matching Android v0.8.0: #070814 bg, purple/cyan/pink blobs, glass cards.
struct NeonBG: View { var body:some View{
 ZStack{ Color(red:0.027,green:0.031,blue:0.078).ignoresSafeArea()
  Circle().fill(Color.purple.opacity(0.55)).frame(width:285).blur(radius:70).offset(x:-120,y:-260)
  Circle().fill(Color.cyan.opacity(0.45)).frame(width:265).blur(radius:70).offset(x:140,y:-80)
  Circle().fill(Color.pink.opacity(0.40)).frame(width:245).blur(radius:70).offset(x:-100,y:280)
 }.ignoresSafeArea() } }
struct Glass: ViewModifier { func body(content:Content)->some View{
 content.padding(16).background(Color.white.opacity(0.065))
  .overlay(RoundedRectangle(cornerRadius:18).stroke(Color.white.opacity(0.11)))
  .cornerRadius(18) } }
extension View { func glass()->some View{ modifier(Glass()) } }

struct ContentView: View {
 @EnvironmentObject var store:Store
 var body:some View{
  TabView{
   HomeView().tabItem{ Label("Home",systemImage:"house.fill") }
   KeysView().tabItem{ Label("My Keys",systemImage:"key.fill") }
   PlansView().tabItem{ Label("Plans",systemImage:"cart.fill") }
   SettingsView().tabItem{ Label("Setting",systemImage:"gearshape.fill") }
  }.tint(.purple)
   .alert("H&E VPN",isPresented:Binding(get:{store.message != nil},set:{if !$0{store.message=nil}})){
     Button("OK"){store.message=nil} } message:{ Text(store.message ?? "") }
 }
}
struct HomeView: View {
 @EnvironmentObject var store:Store
 var connected:Bool{ store.status == .connected }
 var body:some View{ ZStack{ NeonBG()
  VStack(spacing:20){
   HStack{ Text("H&E FEATURE 🍀").font(.headline).foregroundColor(.white); Spacer()
     Text("v0.8.0").foregroundColor(.white.opacity(0.6)) }
   if let k=store.activeKey {
     VStack(spacing:6){ Text(k.serverLabel).font(.title3.bold()).foregroundColor(.white)
       Text(k.name).foregroundColor(.white.opacity(0.7)).lineLimit(1)
       if k.totalGB>0 { Text(String(format:"%.1f / %.0f GB",k.usedGB,k.totalGB)).foregroundColor(.cyan) }
     }.frame(maxWidth:.infinity).glass()
   } else { Text("Key မရှိသေးပါ — My Keys မှာ ထည့်ပါ").foregroundColor(.white).frame(maxWidth:.infinity).glass() }
   Spacer()
   Button{ Task{ await store.toggleVPN() } } label:{
     ZStack{ Circle().fill(LinearGradient(colors:connected ? [.green,.cyan] : [.purple,.pink],
        startPoint:.topLeading,endPoint:.bottomTrailing)).frame(width:190,height:190)
        .shadow(color:.purple.opacity(0.7),radius:30)
       VStack{ Image(systemName:connected ? "shield.fill" : "shield").font(.system(size:44))
         Text(connected ? "Connected" : (store.status == .connecting ? "Connecting…" : "Connect")).bold() }
        .foregroundColor(.white) } }
   Text(connected ? "ချိတ်ထားသည်" : "ချိတ်ရန် နှိပ်ပါ").foregroundColor(.white.opacity(0.7))
   Spacer()
  }.padding(18)
 } }
}
struct KeysView: View {
 @EnvironmentObject var store:Store; @State var input=""
 var body:some View{ ZStack{ NeonBG()
  VStack(spacing:14){
   Text("My Keys").font(.title2.bold()).foregroundColor(.white).frame(maxWidth:.infinity,alignment:.leading)
   HStack{ TextField("ss:// key ကူးထည့်ပါ",text:$input).textFieldStyle(.roundedBorder).autocapitalization(.none)
     Button("ထည့်"){ store.addKey(input); input="" }.buttonStyle(.borderedProminent) }
   ScrollView{ VStack(spacing:12){
     ForEach(store.keys){ k in
       HStack{ VStack(alignment:.leading){ Text(k.serverLabel).bold().foregroundColor(.white)
          Text(k.name).foregroundColor(.white.opacity(0.7)).lineLimit(1) }
         Spacer()
         if k.id==store.activeID { Text("Active").foregroundColor(.green).bold() }
         Button{ UIPasteboard.general.string=k.accessKey } label:{ Image(systemName:"doc.on.doc") }
         Button(role:.destructive){ store.delete(k) } label:{ Image(systemName:"trash") } }
       .frame(maxWidth:.infinity).glass()
       .onTapGesture{ store.activeID=k.id; store.save() }
     }
   } }
  }.padding(18)
 } }
}
struct PlansView: View {
 @EnvironmentObject var store:Store; @State var serverID="1"
 var body:some View{ ZStack{ NeonBG()
  VStack(spacing:14){
   HStack{ Text("Plans").font(.title2.bold()).foregroundColor(.white); Spacer()
     if let b=store.balance { Text("\(b) Ks").foregroundColor(.cyan).bold() } }
   Picker("Server",selection:$serverID){ ForEach(store.servers){ s in Text(s.label).tag(s.id) } }
     .pickerStyle(.segmented)
   ScrollView{ VStack(spacing:12){
     ForEach(store.plans){ p in
       HStack{ VStack(alignment:.leading){ Text(p.name).bold().foregroundColor(.white)
          Text("\(p.data) · \(p.valid_days) ရက်").foregroundColor(.white.opacity(0.7)) }
         Spacer(); Text("\(p.price_ks) Ks").foregroundColor(.cyan).bold()
         Button("Buy"){ if let s=store.servers.first(where:{$0.id==serverID}){ Task{ await store.buy(p,server:s) } } }
           .buttonStyle(.borderedProminent) }
       .frame(maxWidth:.infinity).glass()
     }
   } }.refreshable{ await store.refreshPlans() }
  }.padding(18)
 } }
}
struct SettingsView: View {
 @EnvironmentObject var store:Store
 var body:some View{ ZStack{ NeonBG()
  VStack(spacing:14){
   Text("Setting").font(.title2.bold()).foregroundColor(.white).frame(maxWidth:.infinity,alignment:.leading)
   VStack(alignment:.leading,spacing:10){
     Text(store.userName).bold().foregroundColor(.white)
     Text(store.token==nil ? "Telegram မချိတ်ရသေးပါ" : "Telegram linked ✓").foregroundColor(.white.opacity(0.7))
     if store.token==nil { Button("Telegram Link လုပ်ရန်"){ Task{ await store.linkTelegram() } }.buttonStyle(.borderedProminent) }
     else { Button("Unlink",role:.destructive){ store.token=nil } }
   }.frame(maxWidth:.infinity,alignment:.leading).glass()
   VStack(alignment:.leading,spacing:8){
     Text("About H&E VPN").bold().foregroundColor(.white)
     Text("iOS personal build · v0.8.0 · @H_E_FEATURE_Bot").foregroundColor(.white.opacity(0.7))
   }.frame(maxWidth:.infinity,alignment:.leading).glass()
   Spacer()
  }.padding(18)
 } }
}
