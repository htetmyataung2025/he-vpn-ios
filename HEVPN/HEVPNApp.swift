import SwiftUI
@main struct HEVPNApp: App {
 @StateObject var store = Store()
 var body: some Scene { WindowGroup { ContentView().environmentObject(store).preferredColorScheme(.dark) } }
}
