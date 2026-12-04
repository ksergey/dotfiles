# MikroTik: restrict one device to MESH only

Goal: one LAN device (`192.168.1.50`) can reach only MESH (`mos.ru`) and a few allowed domains. Restriction is switched on/off manually with one button.

Requires RouterOS 7.x. Adjust IPs to your network.

## How it works

1. The device uses the router as its DNS (forced via NAT redirect).
2. Static DNS entries (`FWD`) with `address-list=mesh_allowed` make the router collect the IPs of allowed domains.
3. Firewall: the device may reach `mesh_allowed` only; everything else is dropped.
4. The single rule `MESH LIMIT` is the on/off switch.

## 1. One-time setup

### Static IP for the device
IP -> DHCP Server -> Leases -> Make Static. Also make the DHCP network hand out the router as DNS.

### DNS on the router

```
/ip dns set allow-remote-requests=yes servers=1.1.1.1,8.8.8.8
```

### Force the device to use the router's DNS

```
/ip firewall nat
add chain=dstnat src-address=192.168.1.50 protocol=udp dst-port=53 action=redirect comment="MESH dns redirect udp"
add chain=dstnat src-address=192.168.1.50 protocol=tcp dst-port=53 action=redirect comment="MESH dns redirect tcp"
```

### Firewall rules

`place-before=0` puts each rule at the TOP, so the commands are entered in reverse order. Final order must be:

- `input`: dns udp (accept) -> dns tcp (accept) -> no router access (drop)
- `forward`: MESH allow (accept) -> MESH LIMIT (drop)

```
/ip firewall filter
add chain=input src-address=192.168.1.50 action=drop place-before=0 comment="MESH no router access"
add chain=input src-address=192.168.1.50 protocol=tcp dst-port=53 action=accept place-before=0 comment="MESH dns in tcp"
add chain=input src-address=192.168.1.50 protocol=udp dst-port=53 action=accept place-before=0 comment="MESH dns in udp"
add chain=forward src-address=192.168.1.50 action=drop place-before=0 comment="MESH LIMIT"
add chain=forward src-address=192.168.1.50 dst-address-list=mesh_allowed action=accept place-before=0 comment="MESH allow"
```

Verify with `/ip firewall filter print` (use `move` if the order is wrong). If IPv6 is enabled, duplicate the rules in `/ipv6 firewall` or disable IPv6 for this device.

## 2. Allowed domains list (edit here)

Script `mesh_apply` rebuilds all DNS entries from one list. Safe to run repeatedly.

```
/system script
add name=mesh_apply policy=read,write,test source={
  :local domains {"mos.ru";"gosuslugi.ru";"example.ru"}
  /ip dns static remove [find comment="mesh-auto"]
  :foreach d in=$domains do={
    /ip dns static add name=$d type=FWD forward-to=1.1.1.1 match-subdomain=yes address-list=mesh_allowed comment="mesh-auto"
  }
  /ip dns cache flush
}
```

- To add/remove a domain: System -> Scripts -> `mesh_apply` -> edit the `:local domains {...}` line -> run:

```
/system script run mesh_apply
```

- Names only (`mos.ru`), no paths. Subdomains are included automatically.
- To drop already collected IPs immediately: `/ip firewall address-list remove [find list=mesh_allowed]`

### Finding out which domains are needed
1. Disable the restriction, run `/ip dns cache flush`.
2. Open MESH on the device and click through the needed links.
3. Check `/ip dns cache print` (best when other devices are idle).
4. Or temporarily log DNS: `/system logging add topics=dns,packet action=memory`, then `/log print where message~"192.168.1.50"`. Remove the logging rule afterwards.
5. Add the domains to the list, run `mesh_apply`, enable the restriction.

## 3. The on/off button

### Toggle script

```
/system script
add name=mesh_toggle policy=read,write,test source={
  :local id [/ip firewall filter find comment="MESH LIMIT"]
  :if ([/ip firewall filter get $id disabled]) do={
    /ip firewall filter enable $id
    /ip firewall connection remove [find src-address~"192.168.1.50"]
  } else={
    /ip firewall filter disable $id
  }
}
```

Enabling also kills existing connections so old sessions don't keep working.

### Easiest option (no setup)
MikroTik app -> IP -> Firewall -> rule `MESH LIMIT` -> Enable / Disable.

### One-tap button on the phone (REST API)

Dedicated user, allowed only from the phone's IP (give the phone a static DHCP lease):

```
/user group add name=toggle-group policy=read,write,test,rest-api
/user add name=toggle group=toggle-group password=YOUR_PASSWORD address=192.168.1.10
```

(`rest-api` policy exists in 7.9+; remove it on older versions.)

HTTPS service:

```
/certificate add name=local-cert common-name=router.lan days-valid=3650
/certificate sign local-cert
/ip service set www-ssl certificate=local-cert disabled=no address=192.168.1.10/32
```

Phone shortcut:
- **Android:** HTTP Shortcuts app. POST to `https://192.168.1.1/rest/system/script/run`, body `{"number":"mesh_toggle"}`, Basic auth user `toggle`, accept self-signed certificates. Put the shortcut on the home screen.
- **iPhone:** Shortcuts app -> "Get Contents of URL", same URL, method POST, JSON body, `Authorization: Basic ...` header. Add to Home Screen.

Test from a computer:

```
curl -k -u toggle:YOUR_PASSWORD -X POST https://192.168.1.1/rest/system/script/run -H "content-type: application/json" -d '{"number":"mesh_toggle"}'
```

## Quick reference

| Task | Command |
| --- | --- |
| Restriction ON | `/ip firewall filter enable [find comment="MESH LIMIT"]` |
| Restriction OFF | `/ip firewall filter disable [find comment="MESH LIMIT"]` |
| Toggle | `/system script run mesh_toggle` |
| Apply domain list | `/system script run mesh_apply` |
| Show collected IPs | `/ip firewall address-list print where list=mesh_allowed` |
| Show managed DNS entries | `/ip dns static print where comment="mesh-auto"` |

## Caveats

- Filtering is by IP, not by name. Sites behind shared CDNs (Cloudflare, Google) may expose other sites on the same IPs.
- YouTube needs several domains (`youtube.com`, `googlevideo.com`, `ytimg.com`, `ggpht.com`) and opens the rest of YouTube too.
- Collected IPs stay in `mesh_allowed` until their timeout expires, so removing a domain doesn't cut access instantly.
- DoH/DoT are blocked automatically since their servers are not in the whitelist.
