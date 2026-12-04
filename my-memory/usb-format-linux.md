# Formatting a USB drive in Linux

> ⚠️ All data on the drive will be **erased**. Always double-check the device name first.

Below, `sdX` is the USB drive (e.g. `sda`) and `sdX1` is its partition.

## 1. Find the drive

```bash
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINT
```

The USB drive shows `usb` in the `TRAN` column and its size matches the stick. Never touch system disks (`nvme0n1`, etc.).

## 2. Install the tools (if missing)

```bash
sudo apt install exfatprogs      # Debian/Ubuntu/Mint
sudo dnf install exfatprogs      # Fedora
sudo pacman -S exfatprogs        # Arch
```

## 3. Unmount

```bash
sudo umount /dev/sdX1
```

## 4. Wipe signatures and create a partition table

MBR (`msdos`) is read by more devices (car stereos, TVs, set-top boxes) than GPT.

```bash
sudo wipefs -a /dev/sdX
sudo parted /dev/sdX --script mklabel msdos mkpart primary ntfs 1MiB 100%
```

> `ntfs` here only sets partition type 0x07 (used by both NTFS and exFAT). The actual filesystem is created in the next steps.

If `sdX1` doesn't show up:

```bash
sudo partprobe /dev/sdX
```

## 5. Wipe signatures inside the partition

The new partition starts at the same offset, so the old filesystem can "reappear". Without this step `mkfs.exfat` complains: `Device has existing signatures. Refusing to overwrite; use -F to force.`

```bash
sudo wipefs -a /dev/sdX1
```

## 6. Create the filesystem

```bash
sudo mkfs.exfat -L LABEL /dev/sdX1            # exFAT
sudo mkfs.vfat -F 32 -n LABEL /dev/sdX1       # FAT32 (files up to 4 GB)
sudo mkfs.ext4 -L LABEL /dev/sdX1             # ext4 (Linux only)
sudo mkfs.ntfs -f -L LABEL /dev/sdX1          # NTFS (needs the ntfs-3g package)
```

To force exFAT without wiping signatures first, add `-F`:

```bash
sudo mkfs.exfat -F -L LABEL /dev/sdX1
```

## 7. Verify

```bash
sudo blkid /dev/sdX1
lsblk -f /dev/sdX
```

If `LABEL`/`UUID` are empty, it's probably stale udev data: run `sudo partprobe /dev/sdX` or replug the drive.

## 8. Eject safely

```bash
sync
sudo eject /dev/sdX
```

## Notes

- **Which filesystem:** exFAT for sharing between Linux/Windows/macOS and large files; FAT32 for maximum compatibility with hardware (car stereos, TVs) but files ≤ 4 GB; ext4 for Linux only.
- **Hardware compatibility:** very large drives (100+ GB) are sometimes not recognized; a smaller drive or FAT32 often helps.
- **Wipe the whole device:** `sudo wipefs -a /dev/sdX` removes signatures; full overwrite with zeros: `sudo dd if=/dev/zero of=/dev/sdX bs=4M status=progress` (slow).
