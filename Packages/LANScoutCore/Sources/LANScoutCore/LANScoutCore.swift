/// LANScoutCore discovers and classifies devices on the current local network
/// using only standard, OS-permitted APIs: interface enumeration, Bonjour,
/// SSDP, reverse DNS, TCP reachability, and (on macOS) ping plus the ARP table.
///
/// Isolated campus networks can additionally supply an authorized controller API
/// through ``AuthorizedNetworkSource``. The library never spoofs ARP, sniffs
/// packets, or bypasses client isolation.
public enum LANScoutCore {
    public static let version = "1.0.0"
}
