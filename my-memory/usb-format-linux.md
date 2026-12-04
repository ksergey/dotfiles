# Форматирование флешки в Linux

> ⚠️ Все данные на флешке будут **удалены**. Всегда сначала проверяй имя устройства.

Дальше `sdX` — это флешка (например, `sda`), `sdX1` — её раздел.

## 1. Найти флешку

```bash
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINT
```

У флешки в колонке `TRAN` будет `usb`, а размер совпадёт с её объёмом. Системные диски (`nvme0n1` и т. п.) не трогаем.

## 2. Установить утилиты (если нет)

```bash
sudo apt install exfatprogs      # Debian/Ubuntu/Mint
sudo dnf install exfatprogs      # Fedora
sudo pacman -S exfatprogs        # Arch
```

## 3. Размонтировать

```bash
sudo umount /dev/sdX1
```

## 4. Стереть сигнатуры и создать таблицу разделов

MBR (`msdos`) лучше читается разными устройствами (магнитолы, ТВ, приставки), чем GPT.

```bash
sudo wipefs -a /dev/sdX
sudo parted /dev/sdX --script mklabel msdos mkpart primary ntfs 1MiB 100%
```

> `ntfs` здесь только задаёт тип раздела 0x07 (его используют NTFS и exFAT). Файловая система создаётся на следующем шаге.

Если `sdX1` не появился:

```bash
sudo partprobe /dev/sdX
```

## 5. Стереть сигнатуры внутри раздела

Новый раздел создаётся с того же места, поэтому старая файловая система может «проявиться» заново. Без этого шага `mkfs.exfat` ругается: `Device has existing signatures. Refusing to overwrite; use -F to force.`

```bash
sudo wipefs -a /dev/sdX1
```

## 6. Создать файловую систему

```bash
sudo mkfs.exfat -L МЕТКА /dev/sdX1            # exFAT
sudo mkfs.vfat -F 32 -n МЕТКА /dev/sdX1       # FAT32 (файлы до 4 ГБ)
sudo mkfs.ext4 -L МЕТКА /dev/sdX1             # ext4 (только Linux)
sudo mkfs.ntfs -f -L МЕТКА /dev/sdX1          # NTFS (нужен пакет ntfs-3g)
```

Форсировать, не стирая сигнатуры заранее (exFAT): добавить `-F`:

```bash
sudo mkfs.exfat -F -L МЕТКА /dev/sdX1
```

## 7. Проверить

```bash
sudo blkid /dev/sdX1
lsblk -f /dev/sdX
```

Если `LABEL`/`UUID` пустые, это может быть кэш udev: `sudo partprobe /dev/sdX` или переподключить флешку.

## 8. Корректно извлечь

```bash
sync
sudo eject /dev/sdX
```

## Заметки

- **Что выбрать:** exFAT — для обмена между Linux/Windows/macOS и больших файлов; FAT32 — максимальная совместимость с техникой (магнитолы, ТВ), но файл ≤ 4 ГБ; ext4 — только для Linux.
- **Совместимость с техникой:** флешки очень большого объёма (100+ ГБ) иногда не читаются, помогает накопитель поменьше или FAT32.
- **Быстрая очистка всего устройства** (если нужно стереть всё без следов): `sudo wipefs -a /dev/sdX`; полная перезапись нулями: `sudo dd if=/dev/zero of=/dev/sdX bs=4M status=progress` (долго).
