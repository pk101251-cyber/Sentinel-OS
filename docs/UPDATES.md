# Sentinel OS: Online updates

> **WARNING:** Sentinel wipes browser history and `~/Downloads` after 3 failed logins, and anyone can trigger it. Keep backups. Updates never reset the failure counter, but a bad core update could break the wipe, which is why the core is updated only on request.

Sentinel OS gets its own updates (new themes, new software, core changes) from an online software repository that you publish. Everything is verified with a signing key. **Nothing is installed from an unsigned source.**

## What is in the ISO now

| Piece | What it does |
|---|---|
| `sentinel-theme`, `sentinel-apps`, `sentinel-core` | Three small packages (version 0.1.0). Later versions carry the real changes, so they show up as updates. |
| `sentinel-update` | The update tool. `status`, `configure`, `check`, `install`, `core`. |
| Start menu: "Check for Sentinel OS updates" | Runs `sentinel-update check`. |
| `sentinel-core` on hold | The core (wipe, PAM) is never upgraded by Discover or `apt upgrade`, only by `sudo sentinel-update core` after you type a confirmation. |

Until you set up a signing key and a repository, the update tool says "not set up" and does nothing.

## Test it now, without GitHub

In a Sentinel OS VM (or live session), from a copy of this project:

    sudo apt-get install -y apt-utils gnupg
    bash tests/update/make-test-repo.sh
    # then follow the commands the script prints

It builds a throw-away signed repository with version 0.2.0 of all three packages, so you can watch a theme version change, a new program (`figlet`) arrive, and the core update ask for confirmation.

## Later: your real update channel

1. **Create a signing key** on your own computer (free program Gpg4win, Kleopatra). Keep the private key secret and backed up. Export the public key (`.asc` file).
2. **Create a public GitHub repository** (for example `sentinel-os-apt`) to hold the published packages. GitHub Pages serves it at `https://<name>.github.io/sentinel-os-apt`.
3. **Add the private key as a GitHub secret** and set up the publishing workflow (builds the packages, signs the repository, publishes it).
4. **Tell each Sentinel OS copy about it** once:

       sudo sentinel-update configure https://<name>.github.io/sentinel-os-apt /path/to/public-key.asc

   The tool shows the key fingerprint and asks you to type it. After that, updates appear with `sentinel-update check` and in Discover.
5. To publish an update: change the files in `packaging/`, raise the `Version:` in the package's `DEBIAN/control`, and run the publishing workflow.

## What an update can and cannot do

- **Can:** replace wallpapers, icons, boot menu theme files and other system files; install new software (add it to `Depends:` in `sentinel-apps`); change the core scripts (with confirmation).
- **Cannot:** rearrange the taskbar of a user who already has settings. Those live in the user's home folder and need a small one-time migration for each change.
- **Live USB:** updates only survive a restart when encrypted persistence is set up.

## Keep the signing key safe

Whoever holds the private key can install software as root on every copy of Sentinel OS. Never put it in the project files, never share it, and keep an offline backup.
