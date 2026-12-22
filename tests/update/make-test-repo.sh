#!/bin/bash
# make-test-repo.sh [output-dir]
#
# Builds a throw-away, properly SIGNED test update repository that contains version 0.2.0 of the
# Sentinel packages, so you can test "sentinel-update" without GitHub or a real signing key.
# Run it inside a Sentinel OS (or Debian 13) VM. It never touches your real packages or keys.
#
# Version 0.2.0 differs visibly from 0.1.0:
#   * sentinel-theme 0.2.0 : /usr/share/sentinel/theme-version says 0.2.0
#   * sentinel-apps  0.2.0 : depends on "figlet", a small program that does not come with the image,
#                            so you can see "new software arrives with an update"
#   * sentinel-core  0.2.0 : /usr/share/sentinel/core-version says 0.2.0 (needs the explicit core update)
set -eu

command -v apt-ftparchive >/dev/null || { echo "apt-ftparchive missing (apt install apt-utils)" >&2; exit 1; }
command -v gpg >/dev/null || { echo "gpg missing (apt install gnupg)" >&2; exit 1; }

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${1:-/var/tmp/sentinel-test-repo}
case $OUT in
	/var/tmp/* | /tmp/* | "$HOME"/*) ;;
	*) echo "refusing to use $OUT: choose a directory under /var/tmp, /tmp or your home" >&2; exit 1 ;;
esac

rm -rf "$OUT"
mkdir -p "$OUT/work" "$OUT/repo/pool/main" "$OUT/repo/dists/stable/main/binary-amd64" "$OUT/gnupg"
chmod 700 "$OUT/gnupg"

# 1. Copy the packaging tree and bump every package to 0.2.0.
cp -a "$ROOT/packaging" "$OUT/work/packaging"
for pkg in core theme apps; do
	dir="$OUT/work/packaging/sentinel-$pkg"
	sed -i 's/^Version: .*/Version: 0.2.0/' "$dir/DEBIAN/control"
	echo "0.2.0" >"$dir/usr/share/sentinel/$pkg-version"
done
sed -i '/^Version:/a Depends: figlet' "$OUT/work/packaging/sentinel-apps/DEBIAN/control"
sh "$ROOT/packaging/build-debs.sh" "$OUT/repo/pool/main" "$OUT/work/packaging"

# 2. Package index.
(
	cd "$OUT/repo"
	apt-ftparchive packages pool/main >dists/stable/main/binary-amd64/Packages
	gzip -k -f dists/stable/main/binary-amd64/Packages
)

# 3. Release file.
(
	cd "$OUT/repo"
	apt-ftparchive \
		-o APT::FTPArchive::Release::Origin=SentinelTest \
		-o APT::FTPArchive::Release::Label=SentinelTest \
		-o APT::FTPArchive::Release::Suite=stable \
		-o APT::FTPArchive::Release::Codename=stable \
		-o APT::FTPArchive::Release::Architectures=amd64 \
		-o APT::FTPArchive::Release::Components=main \
		release dists/stable >dists/stable/Release
)

# 4. Throw-away signing key (no passphrase) and signatures.
export GNUPGHOME="$OUT/gnupg"
gpg --batch --pinentry-mode loopback --passphrase '' \
	--quick-generate-key "Sentinel Test Repo <test@localhost>" rsa3072 sign never >/dev/null 2>&1
gpg --batch --pinentry-mode loopback --passphrase '' --yes \
	--clearsign -o "$OUT/repo/dists/stable/InRelease" "$OUT/repo/dists/stable/Release"
gpg --batch --pinentry-mode loopback --passphrase '' --yes \
	--armor --detach-sign -o "$OUT/repo/dists/stable/Release.gpg" "$OUT/repo/dists/stable/Release"
gpg --armor --export >"$OUT/test-key.asc"
FPR=$(gpg --batch --with-colons --show-keys "$OUT/test-key.asc" | awk -F: '$1 == "fpr" { print $10; exit }')

cat <<EOF

Test repository ready: $OUT/repo
Test key             : $OUT/test-key.asc
Fingerprint          : $FPR

Now try the update flow (each as shown):

  sudo sentinel-update status
  sudo sentinel-update configure file://$OUT/repo $OUT/test-key.asc     # paste the fingerprint above
  sudo sentinel-update check          # should say UPDATE AVAILABLE for all three packages
  sudo sentinel-update install        # updates theme + apps, installs figlet
  figlet Updated                      # proves new software arrived
  cat /usr/share/sentinel/theme-version
  sudo apt-get upgrade                # must NOT touch sentinel-core (it is on hold)
  sudo sentinel-update core           # type UPDATE CORE to accept
  sudo sentinel-update status         # everything at 0.2.0, core held again

Negative test (must FAIL): edit a .deb or the Release file, then run "sudo apt-get update":
apt must refuse it because the signature no longer matches.
EOF
