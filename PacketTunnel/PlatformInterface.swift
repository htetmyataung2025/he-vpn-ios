import Foundation
import Libbox
import Network
import NetworkExtension
import UserNotifications
import UIKit

// Minimal Libbox platform bridge for iOS, modelled on the official sing-box Apple client behaviour.
final class PlatformInterface: NSObject, LibboxPlatformInterfaceProtocol, LibboxCommandServerHandlerProtocol {
    private weak var provider: PacketTunnelProvider?
    private var monitor: NWPathMonitor?
    private var networkSettings: NEPacketTunnelNetworkSettings?
    init(provider: PacketTunnelProvider) { self.provider = provider }

    func reset() { monitor?.cancel(); monitor = nil; networkSettings = nil }

    private func strings(_ it: LibboxStringIteratorProtocol?) -> [String] {
        guard let it else { return [] }
        var out: [String] = []
        while it.hasNext() { out.append(it.next()) }
        return out
    }
    private func prefixes(_ it: LibboxRoutePrefixIteratorProtocol?) -> [LibboxRoutePrefix] {
        guard let it else { return [] }
        var out: [LibboxRoutePrefix] = []
        while it.hasNext() { if let p = it.next() { out.append(p) } }
        return out
    }

    func openTun(_ options: LibboxTunOptionsProtocol?, ret0_: UnsafeMutablePointer<Int32>?) throws {
        guard let provider, let options else { throw NSError(domain: "HEVPN", code: 2) }
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        settings.mtu = NSNumber(value: options.getMTU())
        let v4 = prefixes(options.getInet4Address())
        let v6 = prefixes(options.getInet6Address())
        if options.getAutoRoute() {
            let ipv4 = NEIPv4Settings(addresses: v4.map { $0.address() }, subnetMasks: v4.map { $0.mask() })
            let routes = prefixes(try? options.getInet4RouteAddress())
            ipv4.includedRoutes = routes.isEmpty ? [NEIPv4Route.default()]
                : routes.map { NEIPv4Route(destinationAddress: $0.address(), subnetMask: $0.mask()) }
            ipv4.excludedRoutes = prefixes(try? options.getInet4RouteExcludeAddress())
                .map { NEIPv4Route(destinationAddress: $0.address(), subnetMask: $0.mask()) }
            settings.ipv4Settings = ipv4
            if !v6.isEmpty {
                let ipv6 = NEIPv6Settings(addresses: v6.map { $0.address() },
                                          networkPrefixLengths: v6.map { NSNumber(value: $0.prefix()) })
                let r6 = prefixes(try? options.getInet6RouteAddress())
                ipv6.includedRoutes = r6.isEmpty ? [NEIPv6Route.default()]
                    : r6.map { NEIPv6Route(destinationAddress: $0.address(), networkPrefixLength: NSNumber(value: $0.prefix())) }
                ipv6.excludedRoutes = prefixes(try? options.getInet6RouteExcludeAddress())
                    .map { NEIPv6Route(destinationAddress: $0.address(), networkPrefixLength: NSNumber(value: $0.prefix())) }
                settings.ipv6Settings = ipv6
            }
            let dns = strings(try? options.getDNSServerAddress())
            if !dns.isEmpty { settings.dnsSettings = NEDNSSettings(servers: dns) }
        } else if !v4.isEmpty {
            settings.ipv4Settings = NEIPv4Settings(addresses: v4.map { $0.address() }, subnetMasks: v4.map { $0.mask() })
        }
        if options.isHTTPProxyEnabled() {
            let proxy = NEProxySettings()
            let server = NEProxyServer(address: options.getHTTPProxyServer(), port: Int(options.getHTTPProxyServerPort()))
            proxy.httpServer = server; proxy.httpsServer = server
            proxy.httpEnabled = true; proxy.httpsEnabled = true
            let bypass = strings(options.getHTTPProxyBypassDomain())
            if !bypass.isEmpty { proxy.exceptionList = bypass }
            let match = strings(options.getHTTPProxyMatchDomain())
            if !match.isEmpty { proxy.matchDomains = match }
            settings.proxySettings = proxy
        }
        networkSettings = settings
        let sem = DispatchSemaphore(value: 0)
        var applyError: Error?
        provider.setTunnelNetworkSettings(settings) { err in applyError = err; sem.signal() }
        sem.wait()
        if let applyError { throw applyError }
        if let fd = provider.packetFlow.value(forKeyPath: "socket.fileDescriptor") as? Int32 { ret0_?.pointee = fd; return }
        let fd = LibboxGetTunnelFileDescriptor()
        if fd != -1 { ret0_?.pointee = fd; return }
        throw NSError(domain: "HEVPN", code: 3, userInfo: [NSLocalizedDescriptionKey: "Missing tunnel file descriptor"])
    }

    func usePlatformAutoDetectControl() -> Bool { false }
    func autoDetectControl(_ fd: Int32) throws {}
    func findConnectionOwner(_ ipProtocol: Int32, sourceAddress: String?, sourcePort: Int32,
                             destinationAddress: String?, destinationPort: Int32) throws -> LibboxConnectionOwner {
        throw NSError(domain: "HEVPN", code: 4, userInfo: [NSLocalizedDescriptionKey: "Not implemented"])
    }
    func startDefaultInterfaceMonitor(_ listener: LibboxInterfaceUpdateListenerProtocol?) throws {
        guard let listener else { return }
        let monitor = NWPathMonitor(); self.monitor = monitor
        let sem = DispatchSemaphore(value: 0); var first = true
        monitor.pathUpdateHandler = { path in
            if let iface = path.availableInterfaces.first, path.status == .satisfied {
                listener.updateDefaultInterface(iface.name, interfaceIndex: Int32(iface.index),
                                                isExpensive: path.isExpensive, isConstrained: path.isConstrained)
            } else {
                listener.updateDefaultInterface("", interfaceIndex: -1, isExpensive: false, isConstrained: false)
            }
            if first { first = false; sem.signal() }
        }
        monitor.start(queue: DispatchQueue.global())
        sem.wait()
    }
    func closeDefaultInterfaceMonitor(_ listener: LibboxInterfaceUpdateListenerProtocol?) throws {
        monitor?.cancel(); monitor = nil
    }
    func getInterfaces() throws -> LibboxNetworkInterfaceIteratorProtocol {
        // libbox only needs this for interface listing; NWPathMonitor data is not an iterator, so report empty via error-free stub is not possible.
        throw NSError(domain: "HEVPN", code: 5, userInfo: [NSLocalizedDescriptionKey: "NWMonitor interfaces unavailable"])
    }
    func underNetworkExtension() -> Bool { true }
    func underAppStore() -> Bool { false }
    func includeAllNetworks() -> Bool { false }
    func clearDNSCache() {
        guard let provider, let networkSettings else { return }
        provider.reasserting = true
        provider.setTunnelNetworkSettings(nil) { _ in
            provider.setTunnelNetworkSettings(networkSettings) { _ in provider.reasserting = false }
        }
    }
    func readWIFIState() -> LibboxWIFIState? {
        let sem = DispatchSemaphore(value: 0); var result: LibboxWIFIState?
        NEHotspotNetwork.fetchCurrent { network in
            result = LibboxWIFIState(network?.ssid ?? "", wifiBSSID: network?.bssid ?? "")
            sem.signal()
        }
        sem.wait(); return result
    }
    func send(_ notification: LibboxNotification?) throws {
        guard let notification else { return }
        let content = UNMutableNotificationContent()
        content.title = notification.title; content.subtitle = notification.subtitle; content.body = notification.body
        let req = UNNotificationRequest(identifier: notification.identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }
    func cancelNotification(_ identifier: String?, typeID: Int32) throws {
        if let identifier { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier]) }
    }
    // CommandServerHandler
    func connectSSHAgent(_ ret0_: UnsafeMutablePointer<Int32>?) throws { throw NSError(domain: "HEVPN", code: 6) }
    func serviceStop() throws { provider?.stopService() }
    func serviceReload() throws { throw NSError(domain: "HEVPN", code: 7) }
    func getSystemProxyStatus() throws -> LibboxSystemProxyStatus {
        let s = LibboxSystemProxyStatus()
        s.available = networkSettings?.proxySettings?.httpServer != nil
        s.enabled = networkSettings?.proxySettings?.httpEnabled ?? false
        return s
    }
    func setSystemProxyEnabled(_ enabled: Bool) throws {
        guard let provider, let networkSettings, let proxy = networkSettings.proxySettings else { return }
        proxy.httpEnabled = enabled; proxy.httpsEnabled = enabled
        networkSettings.proxySettings = proxy
        let sem = DispatchSemaphore(value: 0)
        provider.setTunnelNetworkSettings(networkSettings) { _ in sem.signal() }
        sem.wait()
    }
    func triggerNativeCrash() throws {}
    func writeDebugMessage(_ message: String?) { if let message { provider?.writeLog(message) } }
    // Unsupported platform features
    func checkPlatformShell() throws { throw NSError(domain: "HEVPN", code: 8) }
    func usePlatformShell() -> Bool { false }
    func usePlatformBridge() -> Bool { false }
    func createBridge(_ options: LibboxBridgeOptions?) throws -> LibboxBridgeSessionProtocol {
        throw NSError(domain: "HEVPN", code: 9)
    }
    func startNeighborMonitor(_ listener: LibboxNeighborUpdateListenerProtocol?) throws {}
    func closeNeighborMonitor(_ listener: LibboxNeighborUpdateListenerProtocol?) throws {}
    func registerMyInterface(_ name: String?) {}
    func localDNSTransport() -> LibboxLocalDNSTransportProtocol? { nil }
    func lookupSFTPServer(_ error: NSErrorPointer) -> String { error?.pointee = NSError(domain: "HEVPN", code: 10); return "" }
    func lookupUser(_ username: String?) throws -> LibboxPlatformUser { throw NSError(domain: "HEVPN", code: 11) }
    func openShellSession(_ user: LibboxPlatformUser?, command: String?, environ: LibboxStringIteratorProtocol?,
                          term: String?, rows: Int32, cols: Int32) throws -> LibboxShellSessionProtocol {
        throw NSError(domain: "HEVPN", code: 12)
    }
    func readSystemSSHHostKey(_ error: NSErrorPointer) -> String { error?.pointee = NSError(domain: "HEVPN", code: 13); return "" }
    func tailscaleHostname() -> String { UIDevice.current.name }
}
