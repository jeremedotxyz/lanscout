# Authorized controller / router API

Campus and enterprise Wi-Fi often enable **client isolation**. In that mode, phones and laptops on the same SSID cannot see each other with Bonjour, SSDP, ping, or TCP probes. LANScout does **not** bypass isolation.

If you administer the network, you can point LANScout at an inventory API the controller already maintains. That is the legitimate way to see the full client list.

## Protocol

`LANScoutCore` defines:

```swift
public protocol AuthorizedNetworkSource: Sendable {
    var displayName: String { get }
    func fetchInventory() async throws -> [ControllerInventoryRecord]
}
```

`GenericRESTControllerClient` performs an authenticated `GET` and parses JSON with `ControllerInventoryParser`.

Configure it in the Mac Settings window or the iOS Settings sheet:

| Field | Purpose |
| --- | --- |
| Base URL | `https://controller.example.edu` |
| Path | API path appended to the base URL |
| Auth header name | e.g. `Authorization` or `X-API-KEY` |
| Auth header value | Bearer token or API key you already hold |
| JSON mapping | Generic, UniFi, or Aruba field names |

Credentials stay in local `UserDefaults` on the device. Do not commit tokens.

## Generic JSON

```json
{
  "devices": [
    {
      "ip": "10.20.30.40",
      "mac": "00:1b:63:aa:bb:cc",
      "hostname": "lab-iphone",
      "name": "Lab iPhone",
      "vendor": "Apple"
    }
  ]
}
```

A bare JSON array of the same objects is also accepted. Alternate keys `ipAddress`, `macAddress`, `host_name`, and `manufacturer` are recognized.

## UniFi Network

Typical client list:

```
GET /proxy/network/api/s/default/stat/sta
```

UniFi OS consoles often expect a session cookie or an API token in `X-API-KEY`, depending on version. Map fields with the UniFi preset:

- devices path: `data`
- ip: `ip`
- mac: `mac`
- hostname: `hostname`
- name: `name`
- vendor: `oui`

Example mapping target:

```json
{
  "meta": { "rc": "ok" },
  "data": [
    {
      "ip": "10.4.0.15",
      "mac": "f0:9f:c2:11:22:33",
      "hostname": "ap-office",
      "name": "Office AP",
      "oui": "Ubiquiti"
    }
  ]
}
```

## Aruba / HPE

Aruba Central and many Aruba controllers return a `clients` array. Use the Aruba preset:

- devices path: `clients`
- ip: `ip_address`
- mac: `macaddr`
- hostname: `hostname`
- name: `name`
- vendor: `manufacturer`

```json
{
  "clients": [
    {
      "ip_address": "10.8.0.9",
      "macaddr": "1402ecabcdef",
      "hostname": "printer-3",
      "name": "Hall Printer",
      "manufacturer": "HP"
    }
  ]
}
```

## Cisco / custom endpoints

If the controller JSON does not match a preset, export or proxy it into the generic `{ "devices": [ ... ] }` shape, or change `ControllerFieldMapping` in `LANScoutCore`.

A small reverse proxy on the campus network is appropriate when the controller API is not reachable from the scanning device. The proxy should still require the same administrator credentials.

## What this does not do

- No ARP spoofing, poisoning, or isolation bypass
- No packet sniffing or monitor mode
- No credential stuffing against controllers you do not administer
- No writing configuration back to the controller
