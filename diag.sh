#!/bin/sh
# Diagnostic only: surface swiftc typecheck errors as GitHub annotations
# (job logs require admin rights). Always exits 0.
SDK=$(xcrun --sdk iphoneos --show-sdk-path 2>/dev/null)
FW=$(find "$SRCROOT/build" -path "*ios-arm64/Libbox.framework" -type d 2>/dev/null | head -1)
if [ "$TARGET_NAME" = "PacketTunnel" ]; then
  FILES="$SRCROOT/PacketTunnel/PacketTunnelProvider.swift $SRCROOT/PacketTunnel/PlatformInterface.swift $SRCROOT/Shared/SSParser.swift $SRCROOT/Shared/ConfigBuilder.swift"
else
  FILES="$SRCROOT/HEVPN/HEVPNApp.swift $SRCROOT/HEVPN/ContentView.swift $SRCROOT/HEVPN/Store.swift $SRCROOT/HEVPN/Backend.swift $SRCROOT/Shared/SSParser.swift $SRCROOT/Shared/ConfigBuilder.swift"
fi
FWDIR=$(dirname "$FW")
xcrun swiftc -typecheck -suppress-warnings -sdk "$SDK" -target arm64-apple-ios15.0 -F "$FWDIR" $FILES 2>&1 | grep -E "\.swift:[0-9]+:[0-9]+: error:|protocol requires|NSErrorPointer" | head -60 | while IFS= read -r line; do echo "::error::TC $line"; done
# Manual link attempt to surface linker errors as annotations.
OUT="$SRCROOT/build/diag-$TARGET_NAME.dylib"
mkdir -p "$SRCROOT/build"
xcrun swiftc -emit-library -suppress-warnings -sdk "$SDK" -target arm64-apple-ios15.0 -F "$FWDIR" -framework Libbox $FILES -o "$OUT" 2>&1 | grep -E "error:|Undefined|undefined|ld: " | head -40 | while IFS= read -r line; do echo "::error::LINK $line"; done
echo "::error::DIAGLINK $TARGET_NAME done"
exit 0
