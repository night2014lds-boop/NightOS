# nightOS

A Debian based operating system with a **live mode** and a black text-mode (TTY) installer.

> Status: early / experimental. Test in a virtual machine first.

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
## 🌙 **Site:** [night2014lds-boop.github.io/NightOS](https://night2014lds-boop.github.io/NightOS/)
## Write to USB
`sudo dd if=nightOS-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync` (erases the stick!) or Rufus in *DD Image* mode.

## Limitations
- The installer needs internet (it downloads Debian packages).
- It uses the whole disk (GPT + EFI + ext4). No manual partitioning / dual boot yet.
- Google Chrome is downloaded from google.com during installation.
- Live mode uses Xfce only.
## The download 🌙 **Site:** [night2014lds-boop.github.io/NightOS](https://night2014lds-boop.github.io/NightOS/)
## License
MIT for the nightOS scripts. nightOS is built from Debian packages, each with its own license.
"Debian" is a registered trademark of Software in the Public Interest, Inc.; nightOS is independent and not affiliated with Debian.
