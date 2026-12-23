#!/bin/sh
# Diagnostic only: surface swiftc typecheck errors as GitHub annotations
# (job logs require admin rights). Always exits 0.
echo "::error::DIAG target=$TARGET_NAME srcroot=$SRCROOT"
SDK=$(xcrun --sdk iphoneos --show-sdk-path 2>/dev/null)
FW=$(find "$SRCROOT/build" -path "*ios-arm64/Libbox.framework" -type d 2>/dev/null | head -1)
echo "::error::DIAG sdk=$SDK fw=$FW"
if [ "$TARGET_NAME" = "PacketTunnel" ]; then
  FILES="$SRCROOT/PacketTunnel/PacketTunnelProvider.swift $SRCROOT/PacketTunnel/PlatformInterface.swift $SRCROOT/Shared/SSParser.swift $SRCROOT/Shared/ConfigBuilder.swift"
else
  FILES="$SRCROOT/HEVPN/HEVPNApp.swift $SRCROOT/HEVPN/ContentView.swift $SRCROOT/HEVPN/Store.swift $SRCROOT/HEVPN/Backend.swift $SRCROOT/Shared/SSParser.swift $SRCROOT/Shared/ConfigBuilder.swift"
fi
FWDIR=$(dirname "$FW")
xcrun swiftc -typecheck -suppress-warnings -sdk "$SDK" -target arm64-apple-ios15.0 -F "$FWDIR" $FILES 2>&1 | grep -E "\.swift:[0-9]+:[0-9]+: error:|protocol requires|NSErrorPointer" | head -60 | while IFS= read -r line; do echo "::error::TC $line"; done
echo "::error::DIAG done $TARGET_NAME"
exit 0
