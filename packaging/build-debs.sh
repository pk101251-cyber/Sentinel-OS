#!/bin/sh
# build-debs.sh <output-dir> [packaging-dir]
#
# Builds every package under packaging/ (one directory per package, each with DEBIAN/control)
# into <output-dir>/<name>_<version>_<arch>.deb. Used by auto/build to put the Sentinel packages
# into the ISO, and by tests/update/make-test-repo.sh.
set -eu

out=${1:?usage: build-debs.sh <output-dir> [packaging-dir]}
src=${2:-$(cd "$(dirname "$0")" && pwd)}

command -v dpkg-deb >/dev/null 2>&1 || {
	echo "dpkg-deb not found (needs a Debian/Ubuntu host)" >&2
	exit 1
}

mkdir -p "$out"
count=0
for dir in "$src"/*/; do
	[ -f "${dir}DEBIAN/control" ] || continue
	# Files that came through a Windows checkout or a web upload lose their permissions.
	chmod 0755 "${dir}DEBIAN"
	for script in preinst postinst prerm postrm; do
		[ -f "${dir}DEBIAN/$script" ] && chmod 0755 "${dir}DEBIAN/$script"
	done
	dpkg-deb --root-owner-group --build "$dir" "$out" >/dev/null
	count=$((count + 1))
done

[ "$count" -gt 0 ] || {
	echo "no packages found in $src" >&2
	exit 1
}
echo "built $count package(s) into $out"
