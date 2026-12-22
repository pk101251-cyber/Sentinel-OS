# Get the Sentinel OS ISO without using Linux

> **WARNING:** Sentinel wipes browser history and `~/Downloads` after 3 failed logins, and anyone can trigger it. The installer also erases the whole target disk. Test in a virtual machine first. Back up everything you care about.

## 1. Build it in the cloud (free, no Linux needed)

1. Create a free account at https://github.com and create a new **private** repository named `sentinel-os`.
2. Upload this whole project folder to it (on the repo page: Add file > Upload files; drag in the folder contents, including the hidden `.github` and `.kiro` folders). Alternatively install Git for Windows and push.
3. Open the **Actions** tab, choose **Build Sentinel OS ISO**, click **Run workflow**.
4. Wait about 30 to 60 minutes. When the run turns green, open it and download the **sentinel-os-iso** artifact. It contains the `.iso` file.
5. If the run is red, download **build-logs** and send me the files (`build.log`, `unit-tests.log`, `shellcheck.log`). I will fix the problem and you run it again. A failure on the first run is likely, because this code has never been built before.

## 2. Try it in a virtual machine first (recommended)

Install VirtualBox (free). Create a new VM: Linux / Debian 64-bit, 4 GB RAM, 30 GB disk (on a drive with plenty of free space), enable EFI in the settings. Untick "Proceed with Unattended Installation". After creating it, set **Settings, Display, Graphics Controller** to **VBoxSVGA** and untick 3D Acceleration, otherwise the screen goes black. Attach the ISO as the CD, start the VM, choose **Install**, and follow `INSTALL.md` section 2. Remove the ISO after the install and confirm the VM boots from its own disk and asks for the LUKS passphrase.

## 3. Install on real hardware

Only after the VM test works. Write the ISO to a USB stick with Rufus and choose **"Write in DD Image mode"** when asked (needed for the live USB option). Boot the computer from the stick. The boot menu offers two choices:

- **Install**: put Sentinel OS on the internal drive (`INSTALL.md` section 2). **This erases the selected disk.**
- **Live system**: run it from the USB without installing (`LIVE-USB.md`).
