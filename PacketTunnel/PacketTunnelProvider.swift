import Foundation
import Libbox
import NetworkExtension
import os.log

final class PacketTunnelProvider: NEPacketTunnelProvider {
    private var commandServer: LibboxCommandServer?
    private var platform: PlatformInterface?
    private let log = OSLog(subsystem: "com.hefeature.vpn.ios", category: "PacketTunnel")

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.hefeature.vpn.ios")
        let base = group ?? FileManager.default.temporaryDirectory
        let working = base.appendingPathComponent("Working", isDirectory: true)
        let temp = base.appendingPathComponent("Temp", isDirectory: true)
        try? FileManager.default.createDirectory(at: working, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)

        var config = options?["configContent"] as? String
        if config == nil {
            config = try? String(contentsOf: base.appendingPathComponent("config.json"), encoding: .utf8)
        }
        guard let configContent = config, !configContent.isEmpty else {
            completionHandler(NSError(domain: "HEVPN", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing VPN config"]))
            return
        }
        do {
            let setup = LibboxSetupOptions()
            setup.basePath = base.path
            setup.workingPath = working.path
            setup.tempPath = temp.path
            setup.logMaxLines = 3000
            setup.debug = false
            setup.oomKillerEnabled = true
            setup.crashReportSource = "NetworkExtension"
            var setupError: NSError?
            if !LibboxSetup(setup, &setupError) { throw setupError ?? NSError(domain: "HEVPN", code: 20) }
            let platform = PlatformInterface(provider: self)
            self.platform = platform
            var serverError: NSError?
            let server = LibboxNewCommandServer(platform, platform, &serverError)
            if let serverError { throw serverError }
            commandServer = server
            try server?.start()
            let override = LibboxOverrideOptions()
            override.autoRedirect = false
            try server?.startOrReloadService(configContent, options: override)
            os_log("H&E tunnel started", log: log, type: .info)
            completionHandler(nil)
        } catch {
            os_log("H&E tunnel failed: %{public}@", log: log, type: .error, error.localizedDescription)
            completionHandler(error)
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        try? commandServer?.closeService()
        commandServer?.close()
        commandServer = nil
        platform?.reset()
        platform = nil
        completionHandler()
    }

    override func sleep(completionHandler: @escaping () -> Void) {
        commandServer?.pause()
        completionHandler()
    }
    override func wake() { commandServer?.wake() }

    func stopService() { try? commandServer?.closeService() }
    func writeLog(_ message: String) { commandServer?.writeMessage(3, message: message) }
}
