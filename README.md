# nightOS

A Debian based operating system with a **live mode** and a black text-mode (TTY) installer.

> Status: Tested, test it yourself / recommended to use a virtual machine (VM) or Qbox. 

## Boot menu (black, text mode)
- **Install nightOS on this computer** - step by step installer (language, keyboard, network, disk, time zone, root + user accounts, desktop, programs, extra features). "Back" is available on every screen.
- **Try nightOS live** - graphical Xfce desktop, nothing is installed (user `user`, password `live`). There is an *Install nightOS* icon on the desktop.
- **Set up network** - Wi-Fi or cable. The installer shows an **error** and refuses to continue when there is no internet.
- **Disk tools**, **command line**, **Reboot**, **Power off**.

Tip: add `nightos=live` to the kernel command line to go straight to the live desktop.

## Files in this repository
| File | What it is |
|------|------------|
| `build.sh` | builds the ISO (it generates all the live-image configuration itself) |
| `nightos-installer` | the installer / main menu (bash + dialog) |
| `dialogrc` | black theme of the installer |
| `.github/workflows/build-iso.yml` | GitHub Actions: builds the ISO and publishes Releases |
| `LICENSE`, `README.md` | license and this file |

## Get the ISO
- **Without a Linux PC:** open the **Actions** tab > **Build nightOS ISO** > **Run workflow**. When it ends, download the ISO from *Artifacts*.
  Creating a tag (for example `v0.1.0`) publishes a Release with the ISO.
  If it is split in parts: `cat nightOS-amd64.iso.part* > nightOS-amd64.iso`.
- **On Debian/Ubuntu:** `sudo bash build.sh` (needs ~15 GB free and internet).
## 🌙 Site: night2014lds-boop.github.io/NightOS
## Write to USB
`sudo dd if=nightOS-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync` (erases the stick!) or Rufus in *DD Image* mode.
![nightOS](splash.png)
## Limitations
- The installer needs internet (it downloads Debian packages).
- It uses the whole disk (GPT + EFI + ext4). No manual partitioning / dual boot yet.
- Google Chrome is downloaded from google.com during installation.
- Live mode uses Xfce only.
## 🌙 Site: night2014lds-boop.github.io/NightOS
## License
MIT for the nightOS scripts. nightOS is built from Debian packages, each with its own license.
"Debian" is a registered trademark of Software in the Public Interest, Inc.; nightOS is independent and not affiliated with Debian.

## Files in this repository

| File | Description |
|------|-------------|
| `build.sh` | Builds the nightOS ISO with Debian live-build. It generates the live system, the boot screens and the final `nightOS-amd64.iso`. |
| `nightos-installer` | The nightOS main menu and installer (bash + dialog): Install, Try live, network setup, disk tools, shell, reboot and power off. |
| `dialogrc` | Black theme of the text-mode installer. |
| `splash.png` | Boot screen background for BIOS (syslinux): the nightOS logo on the left. |
| `grub-bg.png` | Boot screen background for UEFI (GRUB): the nightOS logo on the left. |
| `index.html` | The nightOS website, published with GitHub Pages. |
| `.github/workflows/build-iso.yml` | GitHub Actions workflow that builds the ISO and attaches it to a Release. |
| `README.md` | This file. |
| `LICENSE` | MIT license of the nightOS scripts. |
