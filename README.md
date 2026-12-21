# LANScout

LANScout is a native **macOS + iOS** SwiftUI app that inventories devices on the current local Wi-Fi network using only standard, OS-permitted discovery.

It is an Xcode project, not a web app.

## What it does

Shared discovery lives in the `LANScoutCore` Swift package:

- Local interface and subnet detection via `getifaddrs` (IPv4, netmask, CIDR, safe host range)
- Multi-type Bonjour / mDNS browsing with `NWBrowser`, including TXT metadata such as Apple `model` / `am`
- SSDP / UPnP `M-SEARCH` to `239.255.255.250:1900` and XML description parsing
- Reverse DNS with `getnameinfo`
- Bounded concurrent TCP reachability checks on common service ports: 22, 80, 443, 445, 548, 631, 5000, 7000, 8008, 8080, 62078
- Device category inference and SF Symbol mapping
- Bundled IEEE OUI vendor table (12,000+ consumer and networking prefixes)
- JSON and CSV export
- Optional **authorized** controller / router API adapter for managed campus networks

The macOS app adds a local ping sweep and reads the system ARP table (`arp -an`) so it can show MAC addresses and OUI vendors.

The iOS app uses every discovery layer iOS allows, and explains the sandbox limits in the UI.

## Platform visibility

| Capability | macOS | iOS |
| --- | --- | --- |
| Bonjour / mDNS + TXT | Yes | Yes, after Local Network permission |
| SSDP / UPnP | Yes | Yes, subject to Local Network / multicast policy |
| Subnet detection | Yes | Yes |
| TCP port reachability | Yes | Yes |
| Reverse DNS | Yes | Yes |
| Ping sweep | Yes | No |
| ARP table / MAC addresses | Yes | No, unless a controller API supplies them |
| Hardware vendor from OUI | Yes, when a MAC is known | Only when a MAC is known |
| Private Wi-Fi Address | This Mac’s MAC may be randomized | This iPhone/iPad MAC is typically randomized |
| Client-isolated campus Wi-Fi | Peers may be invisible | Peers may be invisible |
| Authorized controller API | Yes | Yes |

LANScout never implements AP/client isolation bypasses, ARP spoofing, raw packet sniffing, monitor mode, or other offensive techniques.

On isolated university or corporate SSIDs, use an inventory API you are authorized to administer. See [docs/CONTROLLER_API.md](docs/CONTROLLER_API.md).

## Requirements

- macOS 14+
- iOS 17+
- Xcode 16+ (developed with Xcode 27)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) if you need to regenerate the project

## Setup

```bash
# Optional: regenerate the Xcode project
xcodegen generate

open LANScout.xcodeproj
```

Schemes:

- `LANScoutMac` — macOS app
- `LANScoutMobile` — iOS app

Grant **Local Network** access when the system prompt appears. Without it, Bonjour and LAN probes return nothing.

The macOS target is unsandboxed so it can run the system `ping` and `arp` tools as a normal user process. Those tools are the same ones available in Terminal.

## Build and test

```bash
# Package tests
cd Packages/LANScoutCore && swift test

# Xcode tests
xcodebuild test -scheme LANScoutMac -destination 'platform=macOS'

# macOS app
xcodebuild -scheme LANScoutMac -destination 'platform=macOS' -configuration Debug build

# iOS Simulator app
xcodebuild -scheme LANScoutMobile -destination 'platform=iOS Simulator,name=iPhone 17' -configuration Debug build
```

## Project layout

```
LANScout.xcodeproj
project.yml
Packages/LANScoutCore/     Shared models, discovery, OUI table, parsers, tests
LANScoutMac/               macOS SwiftUI app
LANScoutMobile/            iOS SwiftUI app
docs/CONTROLLER_API.md     Authorized controller integration
```

## Discovery notes

- Host probing is limited to the local `/24` even when the interface mask is larger, so a campus `/16` is not swept.
- TCP probes open a connection and close it immediately. No payloads are sent.
- SSDP uses the standard multicast M-SEARCH. Some iOS builds need Apple’s multicast entitlement for device installs; the Simulator is more permissive. Bonjour remains available either way.
- Device categories are inferred: iPhone/iPad, Mac, Apple TV/HomePod, Android/Phone, Windows/Linux PC, Printer, Smart TV/Streaming, Smart Home/Speaker, Router/AP, Unknown.

## Privacy

LANScout scans the network you are currently attached to. Use it only on networks you own or are authorized to inspect. Controller credentials are stored locally on the device.
