# H&E VPN iOS (personal use, v0.8.0)

SwiftUI app + Packet Tunnel Network Extension, sing-box core via Libbox
(Swift Package `singbox-libbox/libbox-apple` 1.14.10), same backend and
sing-box config as Android v0.8.0 (DoH detour via proxy, DNS hijack,
private-IP direct, TUN 172.19.0.1/30 MTU 1400 gVisor).

## Build (no Mac needed)
GitHub Actions `Build unsigned IPA` (macos-14): XcodeGen generates the
project from `project.yml`, xcodebuild Release iphoneos with signing off,
packages `HEVPN-v0.8.0-unsigned.ipa` as an artifact.

## Install via ESign — READ THIS FIRST
The IPA is unsigned. ESign re-signs it with your certificate. The tunnel
only works if that certificate + provisioning profile include BOTH:
- Network Extension (packet-tunnel-provider) entitlement
- App Groups entitlement (`group.com.hefeature.vpn.ios`), and the
  extension bundle ID `com.hefeature.vpn.ios.PacketTunnel` must be covered
  (wildcard App ID usually covers it; App Group must match the profile).

Most cheap/shared ESign certificates do NOT include Network Extension.
With such a cert the app installs and opens, but Connect fails / the VPN
profile cannot start. That is a certificate limit, not an app bug.
A paid Apple Developer account ($99/yr) always includes these entitlements.

## Status
- Not yet compiled: no Mac/Xcode in the build environment where this was
  written; first GitHub Actions run is the first real compile.
- Libbox calls written against the actual 1.14.10 ObjC headers.
- UI: Home connect disc, My Keys (paste ss://), Plans + Buy, Telegram link,
  Settings. Top Up / Support / Points / Per-App (impossible on iOS) not included.

Build retry: previous run was cancelled before a macOS runner was acquired (capacity).
Build retry 2: runner capacity cancel again.
Build retry 3.
Build retry 4.
Build retry 5.
