# DNS-провайдеры и команды для MikroTik RouterOS

Источник списка: [AdGuard DNS Knowledge Base](https://adguard-dns.io/kb/ru/general/dns-providers/) (подробности в сноске[^src]).

Команды рассчитаны на RouterOS 7.21 и новее (стабильная на 20.11.2026 — 7.25.2). Они составлены по документации и на роутере не проверялись. Доступность самих DNS-серверов тоже не проверялась.

## Что поддерживает RouterOS

| Протокол | Поддержка |
|---|---|
| Обычный DNS (UDP/TCP 53) | да |
| DNS-over-HTTPS (DoH) | да, один DoH-сервер одновременно |
| DNS-over-TLS, DNS-over-QUIC, DNSCrypt, DoH по HTTP/3 (`h3://`) | нативной поддержки клиента нет |

## Проверка резолва YouTube через разные DNS (drill)

`drill` запускается на компьютере (Linux, macOS, OpenWrt), в RouterOS его нет. Установка: `apt install ldnsutils` (Debian/Ubuntu), `brew install ldns` (macOS).

```bash
drill youtube.com @8.8.8.8          # Google
drill youtube.com @1.1.1.1          # Cloudflare
drill youtube.com @9.9.9.9          # Quad9
drill youtube.com @94.140.14.14     # AdGuard
drill youtube.com @77.88.8.8        # Yandex
drill youtube.com @208.67.222.222   # OpenDNS

drill youtube.com @8.8.8.8 AAAA     # IPv6-адреса
drill -t youtube.com @8.8.8.8       # по TCP вместо UDP

# Сравнить ответы нескольких серверов разом
for s in 8.8.8.8 1.1.1.1 9.9.9.9 94.140.14.14 77.88.8.8; do
  echo "== $s"
  drill youtube.com @"$s" | grep -E '^youtube\.com\.|Query time'
done
```

Разные IP в ответах — это нормально: YouTube раздаёт адреса в зависимости от расположения и нагрузки. `drill` проверяет только обычный DNS, не DoH.

То же самое с самого роутера:

```routeros
:put [:resolve youtube.com server=8.8.8.8]
:put [:resolve youtube.com server=1.1.1.1]
:put [:resolve youtube.com server=94.140.14.14]
```

## Подготовка (выполнить один раз)

```routeros
# Время должно быть точным, иначе проверка сертификата DoH не пройдёт
/system ntp client set enabled=yes servers=pool.ntp.org

# Не брать DNS от провайдера интернета (выполните нужную строку)
/ip dhcp-client set [find] use-peer-dns=no
/interface pppoe-client set [find] use-peer-dns=no

# Только для RouterOS 7.19–7.20: включить встроенные корневые сертификаты
/certificate settings set builtin-trust-anchors=trusted

# Если роутер должен отвечать на DNS-запросы устройств в сети
/ip dns set allow-remote-requests=yes
```

> **Важно:** при `allow-remote-requests=yes` закройте порт 53 (UDP и TCP) со стороны WAN в firewall, иначе роутер станет открытым резолвером.

## Как пользоваться

Выберите **одну** команду из нужного раздела, затем очистите кэш и проверьте:

```routeros
/ip dns cache flush
/ip dns print
:put [:resolve google.com]
/log print where topics~"dns"
```

- Когда задан `use-doh-server`, запросы идут через DoH, а `servers` нужны, чтобы найти адрес самого DoH-сервера.
- Если у провайдера нет обычных IP-адресов, для этого используются `1.1.1.1` и `8.8.8.8`.
- Если DoH не работает с ошибкой сертификата, значит, его центра сертификации может не быть во встроенном хранилище. Импортируйте нужный CA, а не отключайте проверку.


---

## Публичные anycast-резолверы

### AdGuard DNS

#### Стандартный

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `94.140.14.14` и `94.140.15.15` |
| DNS, IPv6 | `2a10:50c0::ad1:ff` и `2a10:50c0::ad2:ff` |
| DNS-over-HTTPS | `https://dns.adguard-dns.com/dns-query` |
| DNS-over-TLS | `tls://dns.adguard-dns.com` |
| DNS-over-QUIC | `quic://dns.adguard-dns.com` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt.default.ns1.adguard.com` IP-адрес: `94.140.14.14:5443` |
| DNSCrypt, IPv6 | Провайдер: `2.dnscrypt.default.ns1.adguard.com` IP-адрес: `[2a10:50c0::ad1:ff]:5443` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=94.140.14.14,94.140.15.15 use-doh-server="https://dns.adguard-dns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=94.140.14.14,94.140.15.15
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=94.140.14.14,94.140.15.15,2a10:50c0::ad1:ff,2a10:50c0::ad2:ff
```

#### Семейная защита

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `94.140.14.15` и `94.140.15.16` |
| DNS, IPv6 | `2a10:50c0::bad1:ff` и `2a10:50c0::bad2:ff` |
| DNS-over-HTTPS | `https://family.adguard-dns.com/dns-query` |
| DNS-over-TLS | `tls://family.adguard-dns.com` |
| DNS-over-QUIC | `quic://family.adguard-dns.com` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt.family.ns1.adguard.com` IP-адрес: `94.140.14.15:5443` |
| DNSCrypt, IPv6 | Провайдер: `2.dnscrypt.family.ns1.adguard.com` IP-адрес: `[2a10:50c0::bad1:ff]:5443` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=94.140.14.15,94.140.15.16 use-doh-server="https://family.adguard-dns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=94.140.14.15,94.140.15.16
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=94.140.14.15,94.140.15.16,2a10:50c0::bad1:ff,2a10:50c0::bad2:ff
```

#### Нефильтрующий

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `94.140.14.140` и `94.140.14.141` |
| DNS, IPv6 | `2a10:50c0::1:ff` и `2a10:50c0::2:ff` |
| DNS-over-HTTPS | `https://unfiltered.adguard-dns.com/dns-query` |
| DNS-over-TLS | `tls://unfiltered.adguard-dns.com` |
| DNS-over-QUIC | `quic://unfiltered.adguard-dns.com` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt.unfiltered.ns1.adguard.com` IP-адрес: `94.140.14.140:5443` |
| DNSCrypt, IPv6 | Провайдер: `2.dnscrypt.unfiltered.ns1.adguard.com` IP-адрес: `[2a10:50c0::1:ff]:5443` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=94.140.14.140,94.140.14.141 use-doh-server="https://unfiltered.adguard-dns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=94.140.14.140,94.140.14.141
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=94.140.14.140,94.140.14.141,2a10:50c0::1:ff,2a10:50c0::2:ff
```

### 360 Secure DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `101.226.4.6` и `218.30.118.6` |
| DNS, IPv4 | `123.125.81.6` и `140.207.198.6` |
| DNS-over-HTTPS | `https://doh.360.cn/dns-query` |
| DNS-over-TLS | `tls://dot.360.cn` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=101.226.4.6,218.30.118.6 use-doh-server="https://doh.360.cn/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=101.226.4.6,218.30.118.6,123.125.81.6,140.207.198.6
```

### Ali DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `223.5.5.5` и `223.6.6.6` |
| DNS, IPv6 | `2400:3200::1` и `2400:3200:baba::1` |
| DNS-over-HTTPS | `https://dns.alidns.com/dns-query` |
| DNS-over-TLS | `tls://dns.alidns.com` |
| DNS-over-QUIC | `quic://dns.alidns.com:853` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=223.5.5.5,223.6.6.6 use-doh-server="https://dns.alidns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=223.5.5.5,223.6.6.6
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=223.5.5.5,223.6.6.6,2400:3200::1,2400:3200:baba::1
```

### BebasDNS от BebasID

#### Стандартный

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.bebasid.com/dns-query` |
| DNS-over-TLS | `tls://dns.bebasid.com:853` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.dns.bebasid.com` IP: `103.87.68.194:8443` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.bebasid.com/dns-query" verify-doh-cert=yes
```

#### Нефильтрующий

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.bebasid.com/unfiltered` |
| DNS-over-TLS | `tls://unfiltered.dns.bebasid.com:853` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.bebasid.com/unfiltered" verify-doh-cert=yes
```

#### Безопасность

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://antivirus.bebasid.com/dns-query` |
| DNS-over-TLS | `tls://antivirus.bebasid.com:853` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://antivirus.bebasid.com/dns-query" verify-doh-cert=yes
```

#### Семейный

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://internetsehat.bebasid.com/dns-query` |
| DNS-over-TLS | `tls://internetsehat.bebasid.com:853` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.internetsehat.bebasid.com` IP: `103.87.68.196:8443` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://internetsehat.bebasid.com/dns-query" verify-doh-cert=yes
```

#### Семейный с фильтрацией рекламы

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://internetsehat.bebasid.com/adblock` |
| DNS-over-TLS | `tls://family-adblock.bebasid.com:853` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://internetsehat.bebasid.com/adblock" verify-doh-cert=yes
```

#### OISD Filter

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.bebasid.com/dns-oisd` |
| DNS-over-TLS | `tls://oisd.dns.bebasid.com:853` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.bebasid.com/dns-oisd" verify-doh-cert=yes
```

#### Hagezi Multi Normal Filter

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.bebasid.com/dns-hagezi` |
| DNS-over-TLS | `tls://hagezi.dns.bebasid.com:853` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.bebasid.com/dns-hagezi" verify-doh-cert=yes
```

### Caliph DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `160.19.167.150` |
| DNS, IPv6 | `2001:df7:5300:3::51e` |
| DNS-over-HTTPS | `https://dns.caliph.dev/dns-query` |
| DNS-over-TLS | `tls://dns.caliph.dev:853` |
| DNS-over-QUIC | `quic://dns.caliph.dev:853` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=160.19.167.150 use-doh-server="https://dns.caliph.dev/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=160.19.167.150
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=160.19.167.150,2001:df7:5300:3::51e
```

### Cisco OpenDNS

#### Стандартный

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `208.67.222.222` и `208.67.220.220` |
| DNS, IPv6 | `2620:119:35::35` и `2620:119:53::53` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.opendns.com` IP-адрес: `208.67.220.220` |
| DNSCrypt, IPv6 | Провайдер: `2.dnscrypt-cert.opendns.com` IP-адрес: `[2620:0:ccc::2]` |
| DNS-over-HTTPS | `https://doh.opendns.com/dns-query` |
| DNS-over-TLS | `tls://dns.opendns.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=208.67.222.222,208.67.220.220 use-doh-server="https://doh.opendns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=208.67.222.222,208.67.220.220
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=208.67.222.222,208.67.220.220,2620:119:35::35,2620:119:53::53
```

#### FamilyShield

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `208.67.222.123` и `208.67.220.123` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.opendns.com` IP: `208.67.220.123` |
| DNS-over-HTTPS | `https://doh.familyshield.opendns.com/dns-query` |
| DNS-over-TLS | `tls://familyshield.opendns.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=208.67.222.123,208.67.220.123 use-doh-server="https://doh.familyshield.opendns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=208.67.222.123,208.67.220.123
```

#### Sandbox

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `208.67.222.2` и `208.67.220.2` |
| DNS, IPv6 | `2620:0:ccc::2` IP: `2620:0:ccd::2` |
| DNS-over-HTTPS | `https://doh.sandbox.opendns.com/dns-query` |
| DNS-over-TLS | `tls://sandbox.opendns.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=208.67.222.2,208.67.220.2 use-doh-server="https://doh.sandbox.opendns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=208.67.222.2,208.67.220.2
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=208.67.222.2,208.67.220.2,2620:0:ccc::2,2620:0:ccd::2
```

### CleanBrowsing

#### Семейный фильтр

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `185.228.168.168` и `185.228.169.168` |
| DNS, IPv6 | `2a0d:2a00:1::` и `2a0d:2a00:2::` |
| DNSCrypt, IPv4 | Провайдер: `cleanbrowsing.org` IP-адрес: `185.228.168.168:8443` |
| DNSCrypt, IPv6 | Провайдер: `cleanbrowsing.org` IP-адрес: `[2a0d:2a00:1::]:8443` |
| DNS-over-HTTPS | `https://doh.cleanbrowsing.org/doh/family-filter/` |
| DNS-over-TLS | `tls://family-filter-dns.cleanbrowsing.org` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=185.228.168.168,185.228.169.168 use-doh-server="https://doh.cleanbrowsing.org/doh/family-filter/" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.228.168.168,185.228.169.168
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.228.168.168,185.228.169.168,2a0d:2a00:1::,2a0d:2a00:2::
```

#### Фильтр контента для взрослых

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `185.228.168.10` и `185.228.169.11` |
| DNS, IPv6 | `2a0d:2a00:1::1` и `2a0d:2a00:2::1` |
| DNSCrypt, IPv4 | Провайдер: `cleanbrowsing.org` IP-адрес: `185.228.168.10:8443` |
| DNSCrypt, IPv6 | Провайдер: `cleanbrowsing.org` IP-адрес: `[2a0d:2a00:1::1]:8443` |
| DNS-over-HTTPS | `https://doh.cleanbrowsing.org/doh/adult-filter/` |
| DNS-over-TLS | `tls://adult-filter-dns.cleanbrowsing.org` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=185.228.168.10,185.228.169.11 use-doh-server="https://doh.cleanbrowsing.org/doh/adult-filter/" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.228.168.10,185.228.169.11
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.228.168.10,185.228.169.11,2a0d:2a00:1::1,2a0d:2a00:2::1
```

#### Фильтр безопасности

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `185.228.168.9` и `185.228.169.9` |
| DNS, IPv6 | `2a0d:2a00:1::2` и `2a0d:2a00:2::2` |
| DNS-over-HTTPS | `https://doh.cleanbrowsing.org/doh/security-filter/` |
| DNS-over-TLS | `tls://security-filter-dns.cleanbrowsing.org` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=185.228.168.9,185.228.169.9 use-doh-server="https://doh.cleanbrowsing.org/doh/security-filter/" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.228.168.9,185.228.169.9
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.228.168.9,185.228.169.9,2a0d:2a00:1::2,2a0d:2a00:2::2
```

### Cloudflare DNS

#### Стандартный

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `1.1.1.1` и `1.0.0.1` |
| DNS, IPv6 | `2606:4700:4700::1111` и `2606:4700:4700::1001` |
| DNS-over-HTTPS, IPv4 | `https://cloudflare-dns.com/dns-query` |
| DNS-over-HTTPS, IPv6 | `https://cloudflare-dns.com/dns-query` |
| DNS-over-TLS | `tls://one.one.one.one` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,1.0.0.1 use-doh-server="https://cloudflare-dns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=1.1.1.1,1.0.0.1
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=1.1.1.1,1.0.0.1,2606:4700:4700::1111,2606:4700:4700::1001
```

#### Блокировка вредоносных сайтов

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `1.1.1.2` и `1.0.0.2` |
| DNS, IPv6 | `2606:4700:4700::1112` и `2606:4700:4700::1002` |
| DNS-over-HTTPS | `https://security.cloudflare-dns.com/dns-query` |
| DNS-over-TLS | `tls://security.cloudflare-dns.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.2,1.0.0.2 use-doh-server="https://security.cloudflare-dns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=1.1.1.2,1.0.0.2
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=1.1.1.2,1.0.0.2,2606:4700:4700::1112,2606:4700:4700::1002
```

#### Блокировка вредоносных и «взрослых» сайтов

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `1.1.1.3` и `1.0.0.3` |
| DNS, IPv6 | `2606:4700:4700::1113` и `2606:4700:4700::1003` |
| DNS-over-HTTPS, IPv4 | `https://family.cloudflare-dns.com/dns-query` |
| DNS-over-TLS | `tls://family.cloudflare-dns.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.3,1.0.0.3 use-doh-server="https://family.cloudflare-dns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=1.1.1.3,1.0.0.3
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=1.1.1.3,1.0.0.3,2606:4700:4700::1113,2606:4700:4700::1003
```

### Comodo Secure DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `8.26.56.26` и `8.20.247.20` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.shield-2.dnsbycomodo.com` IP: `8.20.247.2` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=8.26.56.26,8.20.247.20
```

### ControlD

#### Нефильтрующий

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `76.76.2.0` и `76.76.10.0` |
| DNS, IPv6 | `2606:1a40::` и `2606:1a40:1::` |
| DNS-over-HTTPS | `https://freedns.controld.com/p0` |
| DNS-over-TLS | `tls://p0.freedns.controld.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=76.76.2.0,76.76.10.0 use-doh-server="https://freedns.controld.com/p0" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=76.76.2.0,76.76.10.0
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=76.76.2.0,76.76.10.0,2606:1a40::,2606:1a40:1::
```

#### Блокировка вредоносного ПО

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `76.76.2.1` |
| DNS-over-HTTPS | `https://freedns.controld.com/p1` |
| DNS-over-TLS | `tls://p1.freedns.controld.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=76.76.2.1 use-doh-server="https://freedns.controld.com/p1" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=76.76.2.1
```

#### Блокировка вредоносного ПО и рекламы

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `76.76.2.2` |
| DNS-over-HTTPS | `https://freedns.controld.com/p2` |
| DNS-over-TLS | `tls://p2.freedns.controld.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=76.76.2.2 use-doh-server="https://freedns.controld.com/p2" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=76.76.2.2
```

#### Блокировка вредоносного ПО, рекламы и кнопок социальных сетей

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `76.76.2.3` |
| DNS-over-HTTPS | `https://freedns.controld.com/p3` |
| DNS-over-TLS | `tls://p3.freedns.controld.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=76.76.2.3 use-doh-server="https://freedns.controld.com/p3" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=76.76.2.3
```

### DeCloudUs DNS

| Протокол | Адрес |
|---|---|
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.DeCloudUs-test` IP: `78.47.212.211:9443` |
| DNSCrypt, IPv6 | Провайдер: `2.dnscrypt-cert.DeCloudUs-test` IP: `[2a01:4f8:13a:250b::30]:9443` |
| DNS-over-HTTPS | `https://dns.decloudus.com/dns-query` |
| DNS-over-TLS | `tls://dns.decloudus.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.decloudus.com/dns-query" verify-doh-cert=yes
```

### DNS Privacy

#### DNS-серверы, управляемые Stubby developers

| Протокол | Адрес |
|---|---|
| DNS-over-TLS | Имя хоста: `tls://getdnsapi.net` IP: `185.49.141.37` и IPv6: `2a04:b900:0:100::37` |
| DNS-over-TLS | Провайдер: `Surfnet` Имя хоста: `tls://dnsovertls.sinodun.com` IP-адрес: `145.100.185.15` и IPv6: `2001:610:1:40ba:145:100:185:15` |
| DNS-over-TLS | Провайдер: `Surfnet` Имя хоста: `tls://dnsovertls1.sinodun.com` IP-адрес: `145.100.185.16` и IPv6: `2001:610:1:40ba:145:100:185:16` |

_Для RouterOS команды нет: провайдер указал только протоколы без нативной поддержки._

#### Другие DNS-серверы с политикой без логов

| Протокол | Адрес |
|---|---|
| DNS-over-TLS | Провайдер: `UncensoredDNS` Имя хоста: `tls://unicast.censurfridns.dk` IP: `89.233.43.71` и IPv6: `2a01:3a0:53:53::0` |
| DNS-over-TLS | Провайдер: `UncensoredDNS` Имя хоста: `tls://anycast.censurfridns.dk` IP: `91.239.100.100` и IPv6: `2001:67c:28a4::` |
| DNS-over-TLS | Провайдер: `dkg` Имя хоста: `tls://dns.cmrg.net`  IP: `199.58.81.218` и IPv6: `2001:470:1c:76d::53` |
| DNS-over-TLS, IPv4 | Имя хоста: `tls://dns.larsdebruin.net` IP-адрес: `51.15.70.167` |
| DNS-over-TLS | Имя хоста: `tls://dns-tls.bitwiseshift.net` IP-адрес: `81.187.221.24` и IPv6: `2001:8b0:24:24::24` |
| DNS-over-TLS | Имя хоста: `tls://ns1.dnsprivacy.at` IP-адрес: `94.130.110.185` и IPv6: `2a01:4f8:c0c:3c03::2` |
| DNS-over-TLS | Имя хоста: `tls://ns2.dnsprivacy.at` IP-адрес: `94.130.110.178` и IPv6: `2a01:4f8:c0c:3bfc::2` |
| DNS-over-TLS, IPv4 | Имя хоста: `tls://dns.bitgeek.in` IP-адрес: `139.59.51.46` |
| DNS-over-TLS | Имя хоста: `tls://dns.neutopia.org` IP-адрес: `89.234.186.112` и IPv6: `2a00:5884:8209::2` |
| DNS-over-TLS | Провайдер: `Go6Lab` Имя хоста `tls://privacydns.go6lab.si` IPv6: `2001:67c:27e4::35` |
| DNS-over-TLS | Имя хоста: `tls://dot.securedns.eu` IP-адрес: `146.185.167.43` и IPv6: `2a03:b0c0:0:1010::e9a:3001` |

_Для RouterOS команды нет: провайдер указал только протоколы без нативной поддержки._

#### DNS-серверы с минимальным логированием/ограничениями

| Протокол | Адрес |
|---|---|
| DNS-over-TLS | Провайдер: `NIC Chile` Имя хоста: `dnsotls.lab.nic.cl` IP-адрес: `200.1.123.46` и IPv6: `2001:1398:1:0:200:1:123:46` |
| DNS-over-TLS | Провайдер: `OARC` Имя хоста: `tls-dns-u.odvr.dns-oarc.net` IP-адрес: `184.105.193.78` и IPv6: `2620:ff:c000:0:1::64:25` |

_Для RouterOS команды нет: провайдер указал только протоколы без нативной поддержки._

### DNS.SB

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `185.222.222.222` и `45.11.45.11` |
| DNS, IPv6 | `2a09::` и `2a11::` |
| DNS-over-HTTPS | `https://doh.dns.sb/dns-query` |
| DNS-over-TLS | `tls://dot.sb` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=185.222.222.222,45.11.45.11 use-doh-server="https://doh.dns.sb/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.222.222.222,45.11.45.11
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.222.222.222,45.11.45.11,2a09::,2a11::
```

### DNSPod Public DNS+

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `119.29.29.29` |
| DNS, IPv6 | `2402:4e00::` |
| DNS-over-HTTPS | `https://dns.pub/dns-query` |
| DNS-over-HTTPS | `https://sm2.doh.pub/dns-query` |
| DNS-over-TLS | `tls://dot.pub` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=119.29.29.29 use-doh-server="https://dns.pub/dns-query" verify-doh-cert=yes
# DoH, альтернативный адрес
/ip dns set servers=119.29.29.29 use-doh-server="https://sm2.doh.pub/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=119.29.29.29
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=119.29.29.29,2402:4e00::
```

### DNSWatchGO

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `54.174.40.213` и `52.3.100.184` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=54.174.40.213,52.3.100.184
```

### Dyn DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `216.146.35.35` и `216.146.36.36` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=216.146.35.35,216.146.36.36
```

### Freenom World

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `80.80.80.80` и `80.80.81.81` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=80.80.80.80,80.80.81.81
```

### Google DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `8.8.8.8` и `8.8.4.4` |
| DNS, IPv6 | `2001:4860:4860::8888` и `2001:4860:4860::8844` |
| DNS-over-HTTPS | `https://dns.google/dns-query` |
| DNS-over-TLS | `tls://dns.google` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=8.8.8.8,8.8.4.4 use-doh-server="https://dns.google/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=8.8.8.8,8.8.4.4
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=8.8.8.8,8.8.4.4,2001:4860:4860::8888,2001:4860:4860::8844
```

### Hurricane Electric Public Recursor

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `74.82.42.42` |
| DNS, IPv6 | `2001:470:20::2` |
| DNS-over-HTTPS | `https://ordns.he.net/dns-query` |
| DNS-over-TLS | `tls://ordns.he.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=74.82.42.42 use-doh-server="https://ordns.he.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=74.82.42.42
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=74.82.42.42,2001:470:20::2
```

### Nawala Childprotection DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `180.131.144.144` и `180.131.145.145` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.nawala.id` IP-адрес: `180.131.144.144` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=180.131.144.144,180.131.145.145
```

### Neustar Recursive DNS

#### Надёжность и производительность 1

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `156.154.70.1` и `156.154.71.1` |
| DNS, IPv6 | `2610:a1:1018::1` и `2610:a1:1019::1` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.1,156.154.71.1
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.1,156.154.71.1,2610:a1:1018::1,2610:a1:1019::1
```

#### Надёжность и производительность 2

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `156.154.70.5` и `156.154.71.5` |
| DNS, IPv6 | `2610:a1:1018::5` и `2610:a1:1019::5` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.5,156.154.71.5
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.5,156.154.71.5,2610:a1:1018::5,2610:a1:1019::5
```

#### Защита от угроз

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `156.154.70.2` и `156.154.71.2` |
| DNS, IPv6 | `2610:a1:1018::2` и `2610:a1:1019::2` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.2,156.154.71.2
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.2,156.154.71.2,2610:a1:1018::2,2610:a1:1019::2
```

#### Семейный DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `156.154.70.3` и `156.154.71.3` |
| DNS, IPv6 | `2610:a1:1018::3` и `2610:a1:1019::3` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.3,156.154.71.3
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.3,156.154.71.3,2610:a1:1018::3,2610:a1:1019::3
```

#### DNS для бизнеса

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `156.154.70.4` и `156.154.71.4` |
| DNS, IPv6 | `2610:a1:1018::4` и `2610:a1:1019::4` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.4,156.154.71.4
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=156.154.70.4,156.154.71.4,2610:a1:1018::4,2610:a1:1019::4
```

### NextDNS

#### Сверхнизкая задержка

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.nextdns.io` |
| DNS-over-TLS | `tls://dns.nextdns.io` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.nextdns.io/dns-query" verify-doh-cert=yes
```

#### Anycast

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://anycast.dns.nextdns.io` |
| DNS-over-TLS | `tls://anycast.dns.nextdns.io` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://anycast.dns.nextdns.io/dns-query" verify-doh-cert=yes
```

### OpenBLD.net DNS

#### Adaptive Filtering (ADA)

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://ada.openbld.net/dns-query` |
| DNS-over-TLS | `tls://ada.openbld.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://ada.openbld.net/dns-query" verify-doh-cert=yes
```

#### Strict Filtering (RIC)

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://ric.openbld.net/dns-query` |
| DNS-over-TLS | `tls://ric.openbld.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://ric.openbld.net/dns-query" verify-doh-cert=yes
```

### Quad9 DNS

#### Стандартный

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `9.9.9.9` и `149.112.112.112` |
| DNS, IPv6 | `2620:fe::fe` и `2620:fe::9` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.quad9.net` IP-адрес: `9.9.9.9:8443` |
| DNSCrypt, IPv6 | Провайдер: `2.dnscrypt-cert.quad9.net` IP-адрес: `[2620:fe::fe]:8443` |
| DNS-over-HTTPS | `https://dns.quad9.net/dns-query` |
| DNS-over-TLS | `tls://dns.quad9.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=9.9.9.9,149.112.112.112 use-doh-server="https://dns.quad9.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=9.9.9.9,149.112.112.112
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=9.9.9.9,149.112.112.112,2620:fe::fe,2620:fe::9
```

#### Незащищённый

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `9.9.9.10` и `149.112.112.10` |
| DNS, IPv6 | `2620:fe::10` IP-адрес: `2620:fe::fe:10` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.quad9.net` IP-адрес: `9.9.9.10:8443` |
| DNSCrypt, IPv6 | Провайдер: `2.dnscrypt-cert.quad9.net` IP-адрес: `[2620:fe::fe:10]:8443` |
| DNS-over-HTTPS | `https://dns10.quad9.net/dns-query` |
| DNS-over-TLS | `tls://dns10.quad9.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=9.9.9.10,149.112.112.10 use-doh-server="https://dns10.quad9.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=9.9.9.10,149.112.112.10
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=9.9.9.10,149.112.112.10,2620:fe::10,2620:fe::fe:10
```

#### Поддержка ECS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `9.9.9.11` и `149.112.112.11` |
| DNS, IPv6 | `2620:fe::11` IP: `2620:fe::fe:11` |
| DNSCrypt, IPv4 | Провайдер: `2.dnscrypt-cert.quad9.net` IP: `9.9.9.11:8443` |
| DNSCrypt, IPv6 | Провайдер: `2.dnscrypt-cert.quad9.net` IP: `[2620:fe::11]:8443` |
| DNS-over-HTTPS | `https://dns11.quad9.net/dns-query` |
| DNS-over-TLS | `tls://dns11.quad9.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=9.9.9.11,149.112.112.11 use-doh-server="https://dns11.quad9.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=9.9.9.11,149.112.112.11
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=9.9.9.11,149.112.112.11,2620:fe::11,2620:fe::fe:11
```

### RethinkDNS

#### Нефильтрующий

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://basic.rethinkdns.com/` |
| DNS-over-TLS | `tls://max.rethinkdns.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://basic.rethinkdns.com/" verify-doh-cert=yes
```

### Safe DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `195.46.39.39` и `195.46.39.40` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=195.46.39.39,195.46.39.40
```

### Safe Surfer

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `104.155.237.225` и `104.197.28.121` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.safesurfer.co.nz` IP: `104.197.28.121` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=104.155.237.225,104.197.28.121
```

### Surfshark DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `194.169.169.169` |
| DNS, IPv6 | `2a09:a707:169::` |
| DNS-over-HTTPS | `https://dns.surfsharkdns.com/dns-query` |
| DNS-over-TLS | `tls://dns.surfsharkdns.com` |
| DNS-over-QUIC | `quic://dns.surfsharkdns.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=194.169.169.169 use-doh-server="https://dns.surfsharkdns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=194.169.169.169
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=194.169.169.169,2a09:a707:169::
```

### v.recipes DNS (former 0ms.dev)

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://v.recipes/dns-query` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://v.recipes/dns-query" verify-doh-cert=yes
```

### Verisign Public DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `64.6.64.6` и `64.6.65.6` |
| DNS, IPv6 | `2620:74:1b::1:1` и `2620:74:1c::2:2` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=64.6.64.6,64.6.65.6
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=64.6.64.6,64.6.65.6,2620:74:1b::1:1,2620:74:1c::2:2
```

### Wikimedia DNS

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://wikimedia-dns.org/dns-query` |
| DNS-over-TLS | Hostname: `wikimedia-dns.org` IP: `185.71.138.138` и IPv6: `2001:67c:930::1` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://wikimedia-dns.org/dns-query" verify-doh-cert=yes
```

---

## Региональные резолверы

### 114DNS

#### Normal

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `114.114.114.114` и `114.114.115.115` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=114.114.114.114,114.114.115.115
```

#### Safe

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `114.114.114.119` и `114.114.115.119` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=114.114.114.119,114.114.115.119
```

#### Семейный

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `114.114.114.110` и `114.114.115.110` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=114.114.114.110,114.114.115.110
```

### Applied Privacy DNS

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://doh.applied-privacy.net/query` |
| DNS-over-TLS | `tls://dot1.applied-privacy.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://doh.applied-privacy.net/query" verify-doh-cert=yes
```

### ByteDance Public DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `180.184.1.1` и `180.184.2.2` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=180.184.1.1,180.184.2.2
```

### CERT-EE

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.cert.ee/dns-query` |
| DNS-over-TLS | `tls://dns.cert.ee` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.cert.ee/dns-query" verify-doh-cert=yes
```

### CIRA Canadian Shield DNS

#### Приватный

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `149.112.121.10` и `149.112.122.10` |
| DNS, IPv6 | `2620:10A:80BB::10` и `2620:10A:80BC::10` |
| DNS-over-HTTPS | `https://private.canadianshield.cira.ca/dns-query` |
| DNS-over-TLS — Private | Hostname: `tls://private.canadianshield.cira.ca` IP: `149.112.121.10` и IPv6: `2620:10A:80BB::10` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=149.112.121.10,149.112.122.10 use-doh-server="https://private.canadianshield.cira.ca/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=149.112.121.10,149.112.122.10
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=149.112.121.10,149.112.122.10,2620:10A:80BB::10,2620:10A:80BC::10
```

#### Защищённый

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `149.112.121.20` и `149.112.122.20` |
| DNS, IPv6 | `2620:10A:80BB::20` и `2620:10A:80BC::20` |
| DNS-over-HTTPS | `https://protected.canadianshield.cira.ca/dns-query` |
| DNS-over-TLS — Protected | Hostname: `tls://protected.canadianshield.cira.ca` IP: `149.112.121.20` и IPv6: `2620:10A:80BB::20` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=149.112.121.20,149.112.122.20 use-doh-server="https://protected.canadianshield.cira.ca/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=149.112.121.20,149.112.122.20
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=149.112.121.20,149.112.122.20,2620:10A:80BB::20,2620:10A:80BC::20
```

#### Семейный

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `149.112.121.30` и `149.112.122.30` |
| DNS, IPv6 | `2620:10A:80BB::30` и `2620:10A:80BC::30` |
| DNS-over-HTTPS | `https://family.canadianshield.cira.ca/dns-query` |
| DNS-over-TLS — Family | Hostname: `tls://family.canadianshield.cira.ca` IP: `149.112.121.30` и IPv6: `2620:10A:80BB::30` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=149.112.121.30,149.112.122.30 use-doh-server="https://family.canadianshield.cira.ca/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=149.112.121.30,149.112.122.30
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=149.112.121.30,149.112.122.30,2620:10A:80BB::30,2620:10A:80BC::30
```

### Comss.one DNS

#### Обход геоблокировки

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `83.220.169.155` и `212.109.195.93` |
| DNS-over-HTTPS | `https://dns.comss.one/dns-query` |
| DNS-over-TLS | `tls://dns.comss.one` |
| DNS-over-QUIC | `quic://dns.comss.one` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=83.220.169.155,212.109.195.93 use-doh-server="https://dns.comss.one/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=83.220.169.155,212.109.195.93
```

#### Обход геоблокировки с фильтрацией рекламы

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `195.133.25.16` |
| DNS-over-HTTPS | `https://router.comss.one/dns-query` |
| DNS-over-TLS | `tls://router.comss.one` |
| DNS-over-QUIC | `quic://router.comss.one` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=195.133.25.16 use-doh-server="https://router.comss.one/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=195.133.25.16
```

### CZ.NIC ODVR

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `193.17.47.1` и `185.43.135.1` |
| DNS, IPv6 | `2001:148f:ffff::1` и `2001:148f:fffe::1` |
| DNS-over-HTTPS | `https://odvr.nic.cz/doh` |
| DNS-over-TLS | `tls://odvr.nic.cz` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=193.17.47.1,185.43.135.1 use-doh-server="https://odvr.nic.cz/doh" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=193.17.47.1,185.43.135.1
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=193.17.47.1,185.43.135.1,2001:148f:ffff::1,2001:148f:fffe::1
```

### Digitale Gesellschaft DNS

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.digitale-gesellschaft.ch/dns-query` IP: `185.95.218.42` и IPv6: `2a05:fc84::42` |
| DNS-over-TLS | `tls://dns.digitale-gesellschaft.ch` IP: `185.95.218.43` и IPv6: `2a05:fc84::43` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.digitale-gesellschaft.ch/dns-query" verify-doh-cert=yes
```

### DNS for Family

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns-doh.dnsforfamily.com/dns-query` |
| DNS-over-TLS | `tls://dns-dot.dnsforfamily.com` |
| DNS, IPv4 | `94.130.180.225` и `78.47.64.161` |
| DNS, IPv6 | `2a01:4f8:1c0c:40db::1` и `2a01:4f8:1c17:4df8::1` |
| DNSCrypt, IPv4 | Provider: `dnsforfamily.com` IP: `94.130.180.225` |
| DNSCrypt, IPv6 | Provider: `dnsforfamily.com` IP: `[2a01:4f8:1c0c:40db::1]` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=94.130.180.225,78.47.64.161 use-doh-server="https://dns-doh.dnsforfamily.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=94.130.180.225,78.47.64.161
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=94.130.180.225,78.47.64.161,2a01:4f8:1c0c:40db::1,2a01:4f8:1c17:4df8::1
```

### DNS4EU

#### Защитное решение

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `86.54.11.1` и `86.54.11.201` |
| DNS, IPv6 | `2a13:1001::86:54:11:1` и `2a13:1001::86:54:11:201` |
| DNS-over-HTTPS | `https://protective.joindns4.eu/dns-query` |
| DNS-over-TLS | `tls://protective.joindns4.eu` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=86.54.11.1,86.54.11.201 use-doh-server="https://protective.joindns4.eu/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.1,86.54.11.201
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.1,86.54.11.201,2a13:1001::86:54:11:1,2a13:1001::86:54:11:201
```

#### Защитное решение с защитой детей

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `86.54.11.12` и `86.54.11.212` |
| DNS, IPv6 | `2a13:1001::86:54:11:12` и `2a13:1001::86:54:11:212` |
| DNS-over-HTTPS | `https://child.joindns4.eu/dns-query` |
| DNS-over-TLS | `tls://child.joindns4.eu` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=86.54.11.12,86.54.11.212 use-doh-server="https://child.joindns4.eu/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.12,86.54.11.212
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.12,86.54.11.212,2a13:1001::86:54:11:12,2a13:1001::86:54:11:212
```

#### Защитное решение с блокировкой рекламы

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `86.54.11.13` и `86.54.11.213` |
| DNS, IPv6 | `2a13:1001::86:54:11:13` и `2a13:1001::86:54:11:213` |
| DNS-over-HTTPS | `https://noads.joindns4.eu/dns-query` |
| DNS-over-TLS | `tls://noads.joindns4.eu` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=86.54.11.13,86.54.11.213 use-doh-server="https://noads.joindns4.eu/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.13,86.54.11.213
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.13,86.54.11.213,2a13:1001::86:54:11:13,2a13:1001::86:54:11:213
```

#### Защитное решение с защитой детей и блокировкой рекламы

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `86.54.11.11` и `86.54.11.211` |
| DNS, IPv6 | `2a13:1001::86:54:11:11` и `2a13:1001::86:54:11:211` |
| DNS-over-HTTPS | `https://child-noads.joindns4.eu/dns-query` |
| DNS-over-TLS | `tls://child-noads.joindns4.eu` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=86.54.11.11,86.54.11.211 use-doh-server="https://child-noads.joindns4.eu/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.11,86.54.11.211
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.11,86.54.11.211,2a13:1001::86:54:11:11,2a13:1001::86:54:11:211
```

#### Решение без фильтрации

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `86.54.11.100` и `86.54.11.200` |
| DNS, IPv6 | `2a13:1001::86:54:11:100` и `2a13:1001::86:54:11:100` |
| DNS-over-HTTPS | `https://unfiltered.joindns4.eu/dns-query` |
| DNS-over-TLS | `tls://unfiltered.joindns4.eu` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=86.54.11.100,86.54.11.200 use-doh-server="https://unfiltered.joindns4.eu/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.100,86.54.11.200
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=86.54.11.100,86.54.11.200,2a13:1001::86:54:11:100
```

### IIJ.JP DNS

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://public.dns.iij.jp/dns-query` |
| DNS-over-TLS | `tls://public.dns.iij.jp` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://public.dns.iij.jp/dns-query" verify-doh-cert=yes
```

### JupitrDNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `155.248.232.226` |
| DNS-over-HTTPS | `https://dns.jupitrdns.com/dns-query` |
| DNS-over-TLS | `tls://dns.jupitrdns.com` |
| DNS-over-QUIC | `quic://dns.jupitrdns.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=155.248.232.226 use-doh-server="https://dns.jupitrdns.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=155.248.232.226
```

### LibreDNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `88.198.92.222` |
| DNS-over-HTTPS | `https://doh.libredns.gr/dns-query` |
| DNS-over-HTTPS | `https://doh.libredns.gr/ads` |
| DNS-over-TLS | `tls://dot.libredns.gr` IP: `116.202.176.26` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=88.198.92.222 use-doh-server="https://doh.libredns.gr/dns-query" verify-doh-cert=yes
# DoH, альтернативный адрес
/ip dns set servers=88.198.92.222 use-doh-server="https://doh.libredns.gr/ads" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=88.198.92.222
```

### OneDNS

#### Pure Edition

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `117.50.10.10` и `52.80.52.52` |
| DNS, IPv6 | `2400:7fc0:849e:200::8` и `2404:c2c0:85d8:901::8` |
| DNS-over-HTTPS | `https://doh-pure.onedns.net/dns-query` |
| DNS-over-TLS | `tls://dot-pure.onedns.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=117.50.10.10,52.80.52.52 use-doh-server="https://doh-pure.onedns.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=117.50.10.10,52.80.52.52
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=117.50.10.10,52.80.52.52,2400:7fc0:849e:200::8,2404:c2c0:85d8:901::8
```

#### Block Edition

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `52.80.66.66` и `117.50.22.22` |
| DNS, IPv6 | `2400:7fc0:849e:200::4` и `2404:c2c0:85d8:901::4` |
| DNS-over-HTTPS | `https://doh.onedns.net/dns-query` |
| DNS-over-TLS | `tls://dot.onedns.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=52.80.66.66,117.50.22.22 use-doh-server="https://doh.onedns.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=52.80.66.66,117.50.22.22
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=52.80.66.66,117.50.22.22,2400:7fc0:849e:200::4,2404:c2c0:85d8:901::4
```

#### Family Edition

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `117.50.60.30` и `52.80.60.30` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=117.50.60.30,52.80.60.30
```

### OpenNIC DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `217.160.70.42` |
| DNS, IPv6 | `2001:8d8:1801:86e7::1` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=217.160.70.42
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=217.160.70.42,2001:8d8:1801:86e7::1
```

### Quad101

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `101.101.101.101` и `101.102.103.104` |
| DNS, IPv6 | `2001:de4::101` и `2001:de4::102` |
| DNS-over-TLS | `tls://101.101.101.101` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=101.101.101.101,101.102.103.104
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=101.101.101.101,101.102.103.104,2001:de4::101,2001:de4::102
```

### SkyDNS RU

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `193.58.251.251` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=193.58.251.251
```

### SWITCH DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | Provider: `dns.switch.ch` IP: `130.59.31.248` |
| DNS, IPv6 | Provider: `dns.switch.ch` IPv6: `2001:620:0:ff::2` |
| DNS-over-HTTPS | `https://dns.switch.ch/dns-query` |
| DNS-over-TLS | Hostname: `tls://dns.switch.ch` IP: `130.59.31.248` и IPv6: `2001:620:0:ff::2` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=130.59.31.248 use-doh-server="https://dns.switch.ch/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=130.59.31.248
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=130.59.31.248,2001:620:0:ff::2
```

### UK DNS Privacy Project

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `209.250.227.42` и `64.176.190.82` |
| DNS, IPv6 | `2001:19f0:7400:13c7:5400:05ff:fe40:d1ad` |
| DNS-over-HTTPS | `https://resolver.dnsprivacy.org.uk/dns-query` |
| DNS-over-TLS | `tls://resolver.dnsprivacy.org.uk` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=209.250.227.42,64.176.190.82 use-doh-server="https://resolver.dnsprivacy.org.uk/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=209.250.227.42,64.176.190.82
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=209.250.227.42,64.176.190.82,2001:19f0:7400:13c7:5400:05ff:fe40:d1ad
```

### Xstl DNS

#### SK Broadband

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.seia.io/dns-query` |
| DNS-over-TLS | `tls://dns.seia.io` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.seia.io/dns-query" verify-doh-cert=yes
```

#### Oracle Cloud South Korea

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://secondary.dns.seia.io/dns-query` |
| DNS-over-TLS | `tls://secondary.dns.seia.io` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://secondary.dns.seia.io/dns-query" verify-doh-cert=yes
```

### Yandex DNS

#### Basic

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `77.88.8.8` и `77.88.8.1` |
| DNS, IPv6 | `2a02:6b8::feed:0ff` и `2a02:6b8:0:1::feed:0ff` |
| DNS-over-HTTPS | `https://common.dot.dns.yandex.net/dns-query` |
| DNS-over-TLS | `tls://common.dot.dns.yandex.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=77.88.8.8,77.88.8.1 use-doh-server="https://common.dot.dns.yandex.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=77.88.8.8,77.88.8.1
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=77.88.8.8,77.88.8.1,2a02:6b8::feed:0ff,2a02:6b8:0:1::feed:0ff
```

#### Safe

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `77.88.8.88` и `77.88.8.2` |
| DNS, IPv6 | `2a02:6b8::feed:bad` и `2a02:6b8:0:1::feed:bad` |
| DNS-over-HTTPS | `https://safe.dot.dns.yandex.net/dns-query` |
| DNS-over-TLS | `tls://safe.dot.dns.yandex.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=77.88.8.88,77.88.8.2 use-doh-server="https://safe.dot.dns.yandex.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=77.88.8.88,77.88.8.2
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=77.88.8.88,77.88.8.2,2a02:6b8::feed:bad,2a02:6b8:0:1::feed:bad
```

#### Семейный

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `77.88.8.3` и `77.88.8.7` |
| DNS, IPv6 | `2a02:6b8::feed:a11` и `2a02:6b8:0:1::feed:a11` |
| DNS-over-HTTPS | `https://family.dot.dns.yandex.net/dns-query` |
| DNS-over-TLS | `tls://family.dot.dns.yandex.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=77.88.8.3,77.88.8.7 use-doh-server="https://family.dot.dns.yandex.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=77.88.8.3,77.88.8.7
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=77.88.8.3,77.88.8.7,2a02:6b8::feed:a11,2a02:6b8:0:1::feed:a11
```

---

## Небольшие персональные резолверы

### 18Bit DNS

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://doh.18bit.cn/dns-query` |
| DNS-over-TLS | `tls://dns.18bit.cn` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://doh.18bit.cn/dns-query" verify-doh-cert=yes
```

### AhaDNS

#### Netherlands

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `5.2.75.75` |
| DNS, IPv6 | `2a04:52c0:101:75::75` |
| DNS-over-HTTPS | `https://doh.nl.ahadns.net/dns-query` |
| DNS-over-TLS | `tls://dot.nl.ahadns.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=5.2.75.75 use-doh-server="https://doh.nl.ahadns.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=5.2.75.75
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=5.2.75.75,2a04:52c0:101:75::75
```

#### Los Angeles

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `45.67.219.208` |
| DNS, IPv6 | `2a04:bdc7:100:70::70` |
| DNS-over-HTTPS | `https://doh.la.ahadns.net/dns-query` |
| DNS-over-TLS | `tls://dot.la.ahadns.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=45.67.219.208 use-doh-server="https://doh.la.ahadns.net/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=45.67.219.208
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=45.67.219.208,2a04:bdc7:100:70::70
```

### ASTRACAT DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `85.209.2.112` |
| DNS-over-HTTPS | `https://frd4wvnobp.cloudflare-gateway.com/dns-query` |
| DNS-over-TLS | `tls://frd4wvnobp.cloudflare-gateway.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=85.209.2.112 use-doh-server="https://frd4wvnobp.cloudflare-gateway.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=85.209.2.112
```

### BlackMagicc DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `103.70.12.129` |
| DNS, IPv6 | `2001:df4:4c0:1::399:1` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=103.70.12.129
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=103.70.12.129,2001:df4:4c0:1::399:1
```

### Captnemo DNS

| Протокол | Адрес |
|---|---|
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.captnemo.in` IP: `139.59.48.222:4434` |

_Для RouterOS команды нет: провайдер указал только протоколы без нативной поддержки._

### DNS Forge

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `176.9.93.198` и `176.9.1.117` |
| DNS, IPv6 | `2a01:4f8:151:34aa::198` и `2a01:4f8:141:316d::117` |
| DNS-over-HTTPS | `https://dnsforge.de/dns-query` |
| DNS-over-TLS | `tls://dnsforge.de` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=176.9.93.198,176.9.1.117 use-doh-server="https://dnsforge.de/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=176.9.93.198,176.9.1.117
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=176.9.93.198,176.9.1.117,2a01:4f8:151:34aa::198,2a01:4f8:141:316d::117
```

### DNSGuard

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `62.192.153.242` и `62.192.153.243` |
| DNS, IPv6 | `2a0c:4ac1:29::2` и `2a0c:4ac1:29::3` |
| DNS-over-HTTPS | `https://dns.dnsguard.pub/dns-query` |
| DNS-over-TLS | `tls://dns.dnsguard.pub` |
| DNS-over-QUIC | `quic://dns.dnsguard.pub` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=62.192.153.242,62.192.153.243 use-doh-server="https://dns.dnsguard.pub/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=62.192.153.242,62.192.153.243
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=62.192.153.242,62.192.153.243,2a0c:4ac1:29::2,2a0c:4ac1:29::3
```

### Dremaxx DNS

#### Нефильтрующий

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `185.44.82.158`, `194.28.99.248` и `185.121.169.47` |
| DNS, IPv6 | `2a0c:9a40:e100::53` и `2a0c:9a40:e101::53` |
| DNS-over-HTTPS | `https://open.dns.dremaxx.com/dns-query` |
| DNS-over-HTTP/3 | `h3://open.dns.dremaxx.com/dns-query` |
| DNS-over-TLS | `tls://open.dns.dremaxx.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=185.44.82.158,194.28.99.248 use-doh-server="https://open.dns.dremaxx.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.44.82.158,194.28.99.248,185.121.169.47
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.44.82.158,194.28.99.248,185.121.169.47,2a0c:9a40:e100::53,2a0c:9a40:e101::53
```

#### Adult content blocking

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `185.44.82.150`, `62.3.50.42` и `185.121.169.45` |
| DNS, IPv6 | `2a0c:9a40:e100::f53` и `2a0c:9a40:e101::f53` |
| DNS-over-HTTPS | `https://family.dns.dremaxx.com/dns-query` |
| DNS-over-HTTP/3 | `h3://family.dns.dremaxx.com/dns-query` |
| DNS-over-TLS | `tls://family.dns.dremaxx.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=185.44.82.150,62.3.50.42 use-doh-server="https://family.dns.dremaxx.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.44.82.150,62.3.50.42,185.121.169.45
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=185.44.82.150,62.3.50.42,185.121.169.45,2a0c:9a40:e100::f53,2a0c:9a40:e101::f53
```

### FFMUC DNS

| Протокол | Адрес |
|---|---|
| DNS-over-TLS | Hostname: `tls://dot.ffmuc.net` |
| DNS-over-HTTPS | Hostname: `https://doh.ffmuc.net/dns-query` |
| DNS-over-HTTP/3 | Hostname: `h3://doh.ffmuc.net/dns-query` |
| DNS-over-QUIC | Hostname: `quic://doq.ffmuc.net` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.ffmuc.net` IP: `5.1.66.255:8443` |
| DNSCrypt, IPv6 | Provider: `2.dnscrypt-cert.ffmuc.net` IP: `[2001:678:e68:f000::]:8443` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://doh.ffmuc.net/dns-query" verify-doh-cert=yes
```

### fvz DNS

| Протокол | Адрес |
|---|---|
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.dnsrec.meo.ws` IP: `185.121.177.177:5353` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.dnsrec.meo.ws` IP: `169.239.202.202:5353` |

_Для RouterOS команды нет: провайдер указал только протоколы без нативной поддержки._

### HaGeZi DNS

#### Germany, Falkenstein

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://root.hagezi.org/dns-query` |
| DNS-over-TLS | `tls://root.hagezi.org` |
| DNS-over-QUIC | `quic://root.hagezi.org` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://root.hagezi.org/dns-query" verify-doh-cert=yes
```

#### Germany, Nuremberg

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://wurzn.hagezi.org/dns-query` |
| DNS-over-TLS | `tls://wurzn.hagezi.org` |
| DNS-over-QUIC | `quic://wurzn.hagezi.org` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://wurzn.hagezi.org/dns-query" verify-doh-cert=yes
```

#### Finland, Helsinki

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://juuri.hagezi.org/dns-query` |
| DNS-over-TLS | `tls://juuri.hagezi.org` |
| DNS-over-QUIC | `quic://juuri.hagezi.org` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://juuri.hagezi.org/dns-query" verify-doh-cert=yes
```

### ibksturm DNS

| Протокол | Адрес |
|---|---|
| DNS-over-TLS, IPv4 | Hostname: `tls://ibksturm.synology.me` IP: `213.196.191.96` |
| DNS-over-QUIC, IPv4 | Hostname: `quic://ibksturm.synology.me` IP: `213.196.191.96` |
| DNS-over-HTTPS, IPv4 | Hostname: `https://ibksturm.synology.me/dns-query` IP: `213.196.191.96` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.ibksturm` IP: `213.196.191.96:8443` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://ibksturm.synology.me/dns-query" verify-doh-cert=yes
```

### Marbled Fennec

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://dns.marbledfennec.net/dns-query` |
| DNS-over-TLS | `tls://dns.marbledfennec.net` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://dns.marbledfennec.net/dns-query" verify-doh-cert=yes
```

### NWPS.fi DNS

#### Стандартный

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://public.ns.nwps.fi/dns-query` |
| DNS-over-TLS | `tls://public.ns.nwps.fi` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://public.ns.nwps.fi/dns-query" verify-doh-cert=yes
```

#### Kids

| Протокол | Адрес |
|---|---|
| DNS-over-HTTPS | `https://kids.ns.nwps.fi/dns-query` |
| DNS-over-TLS | `tls://kids.ns.nwps.fi` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=1.1.1.1,8.8.8.8 use-doh-server="https://kids.ns.nwps.fi/dns-query" verify-doh-cert=yes
```

### OSZX DNS

#### OSZX DNS

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `51.38.83.141` |
| DNS, IPv6 | `2001:41d0:801:2000::d64` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.oszx.co` IP: `51.38.83.141:5353` |
| DNSCrypt, IPv6 | Provider: `2.dnscrypt-cert.oszx.co` IP: `[2001:41d0:801:2000::d64]:5353` |
| DNS-over-HTTPS | `https://dns.oszx.co/dns-query` |
| DNS-over-TLS | `tls://dns.oszx.co` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=51.38.83.141 use-doh-server="https://dns.oszx.co/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=51.38.83.141
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=51.38.83.141,2001:41d0:801:2000::d64
```

#### PumpleX

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `51.38.82.198` |
| DNS, IPv6 | `2001:41d0:801:2000::1b28` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.pumplex.com` IP: `51.38.82.198:5353` |
| DNSCrypt, IPv6 | Provider: `2.dnscrypt-cert.pumplex.com` IP: `[2001:41d0:801:2000::1b28]:5353` |
| DNS-over-HTTPS | `https://dns.pumplex.com/dns-query` |
| DNS-over-TLS | `tls://dns.pumplex.com` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=51.38.82.198 use-doh-server="https://dns.pumplex.com/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=51.38.82.198
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=51.38.82.198,2001:41d0:801:2000::1b28
```

### Privacy-First DNS

#### Singapore DNS Server

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `174.138.21.128` |
| DNS, IPv6 | `2400:6180:0:d0::5f6e:4001` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.dns.tiar.app` IP: `174.138.21.128` |
| DNSCrypt, IPv6 | Provider: `2.dnscrypt-cert.dns.tiar.app` IP: `[2400:6180:0:d0::5f6e:4001]` |
| DNS-over-HTTPS | `https://doh.tiarap.org/dns-query` (cached via third-party) |
| DNS-over-HTTPS | `https://doh.tiar.app/dns-query` |
| DNS-over-QUIC | `quic://doh.tiar.app` |
| DNS-over-TLS | `tls://dot.tiar.app` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=174.138.21.128 use-doh-server="https://doh.tiarap.org/dns-query" verify-doh-cert=yes
# DoH, альтернативный адрес
/ip dns set servers=174.138.21.128 use-doh-server="https://doh.tiar.app/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=174.138.21.128
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=174.138.21.128,2400:6180:0:d0::5f6e:4001
```

#### Japan DNS Server

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `172.104.93.80` |
| DNS, IPv6 | `2400:8902::f03c:91ff:feda:c514` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.jp.tiar.app` IP: `172.104.93.80` |
| DNSCrypt, IPv6 | Provider: `2.dnscrypt-cert.jp.tiar.app` IP: `[2400:8902::f03c:91ff:feda:c514]` |
| DNS-over-HTTPS | `https://jp.tiarap.org/dns-query` |
| DNS-over-HTTPS | `https://jp.tiar.app/dns-query` |
| DNS-over-TLS | `tls://jp.tiar.app` |

```routeros
# DoH (рекомендуется)
/ip dns set servers=172.104.93.80 use-doh-server="https://jp.tiarap.org/dns-query" verify-doh-cert=yes
# DoH, альтернативный адрес
/ip dns set servers=172.104.93.80 use-doh-server="https://jp.tiar.app/dns-query" verify-doh-cert=yes
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=172.104.93.80
# Обычный DNS, IPv4 + IPv6
/ip dns set use-doh-server="" verify-doh-cert=no servers=172.104.93.80,2400:8902::f03c:91ff:feda:c514
```

### Seby DNS

#### DNS Server 1

| Протокол | Адрес |
|---|---|
| DNS, IPv4 | `45.76.113.31` |
| DNSCrypt, IPv4 | Provider: `2.dnscrypt-cert.dns.seby.io` IP: `45.76.113.31` |
| DNS-over-TLS | `tls://dot.seby.io` |

```routeros
# Обычный DNS, IPv4
/ip dns set use-doh-server="" verify-doh-cert=no servers=45.76.113.31
```

---

[^src]: Провайдеры и адреса: [AdGuard DNS Knowledge Base, «Известные DNS-провайдеры»](https://adguard-dns.io/kb/ru/general/dns-providers/), текст взят из репозитория [AdguardTeam/KnowledgeBaseDNS](https://github.com/AdguardTeam/KnowledgeBaseDNS) 21.12.2026. Сведения о RouterOS: [документация MikroTik по DNS](https://help.mikrotik.com/docs/display/ROS/DNS) (по фрагментам из поиска), [инструкция Control D для MikroTik](https://docs.controld.com/docs/mikrotik-routeros), [анонс RouterOS 7.25.2](https://forum.mikrotik.com/t/7-25-2-stable-is-released/274638). Команды для RouterOS и примеры с `drill` составлены Claude и в исходном списке AdGuard отсутствуют.
