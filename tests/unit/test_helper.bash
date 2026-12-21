# Shared fixtures for the bats unit tests. Everything runs inside a temp dir with stubbed
# getent/pkill/pgrep/shred/rm; nothing touches a real home directory or /var/lib/sentinel.

REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
LIB="$REPO/config/includes.chroot/usr/local/lib/sentinel"
COUNTER="$REPO/config/includes.chroot/usr/local/sbin/sentinel-counter"
WIPE="$REPO/config/includes.chroot/usr/local/sbin/sentinel-wipe"
WORKER="$LIB/sentinel-wipe-worker"

common_setup() {
	ORIG_PATH=$PATH
	REAL_SHRED=$(command -v shred)
	REAL_RM=$(command -v rm)
	T=$(realpath "$(mktemp -d)")
	export T ORIG_PATH REAL_RM

	export SENTINEL_TEST=1
	export SENTINEL_LIB_DIR="$LIB"
	export SENTINEL_CONF="$T/sentinel.conf"
	export SENTINEL_LOG="$T/log"
	export SENTINEL_WORKER="$WORKER"
	export FAKE_HOME="$T/home/alice"
	export SHRED_CALLS="$T/shred.calls"
	export PKILL_CALLS="$T/pkill.calls"
	export RM_CALLS="$T/rm.calls"
	unset PAM_TYPE PAM_USER PAM_SERVICE

	chmod +x "$WORKER" 2>/dev/null || true

	mkdir -p "$T/state" "$T/bin" "$FAKE_HOME"
	printf 'STATE_DIR=%s\nMIN_UID=0\nTRIM=false\n' "$T/state" >"$SENTINEL_CONF"

	cat >"$T/bin/getent" <<'EOF'
#!/bin/sh
[ "$1" = passwd ] || exit 2
case "$2" in
	alice) echo "alice:x:$(id -u):$(id -g):Alice:$FAKE_HOME:/bin/sh" ;;
	*) exit 2 ;;
esac
EOF
	# Stubs bake in absolute paths because the worker runs under `env -i` (no inherited variables).
	cat >"$T/bin/pkill" <<EOF
#!/bin/sh
echo "\$@" >>"$T/pkill.calls"
exit 1
EOF
	cat >"$T/bin/pgrep" <<'EOF'
#!/bin/sh
exit 1
EOF
	cat >"$T/bin/shred" <<EOF
#!/bin/sh
echo "\$@" >>"$T/shred.calls"
case "\$*" in *locked*) exit 1 ;; esac
exec "$REAL_SHRED" "\$@"
EOF
	# Tripwire: the wipe must never call rm.
	cat >"$T/bin/rm" <<EOF
#!/bin/sh
echo "\$@" >>"$T/rm.calls"
exit 99
EOF
	chmod +x "$T/bin/"*
	export PATH="$T/bin:$PATH"
}

common_teardown() {
	PATH=$ORIG_PATH
	chmod -R u+rwx "$T" 2>/dev/null || true
	"$REAL_RM" -rf "$T"
}

# --- counter helpers -------------------------------------------------------

make_fake_wipe() {
	export WIPE_CALLS="$T/wipe.calls"
	cat >"$T/fake-wipe" <<'EOF'
#!/bin/sh
echo "$1" >>"$WIPE_CALLS"
EOF
	chmod +x "$T/fake-wipe"
	export SENTINEL_WIPE_CMD="$T/fake-wipe"
}

calls() {
	if [ -f "$WIPE_CALLS" ]; then wc -l <"$WIPE_CALLS" | tr -d ' '; else echo 0; fi
}

wait_calls() {
	local want=$1 i
	for i in $(seq 1 50); do
		[ "$(calls)" -ge "$want" ] && return 0
		sleep 0.1
	done
	return 1
}

count_of() {
	cat "$T/state/$1.count"
}

do_fail() {
	PAM_USER="${1:-alice}" PAM_SERVICE=login sh "$COUNTER" fail
}

do_reset() {
	PAM_USER="${1:-alice}" PAM_SERVICE=login sh "$COUNTER" reset
}

# --- wipe helpers ----------------------------------------------------------

# Build a fake home with wipe targets, decoys, and symlink traps.
mk_home() {
	local H=$FAKE_HOME f
	mkdir -p "$T/outside/ff/x" "$T/outside/dl"
	echo keep >"$T/outside/decoy.txt"
	echo keep >"$T/outside/dl/important.txt"
	echo keep >"$T/outside/ff/x/places.sqlite"

	# Firefox
	mkdir -p "$H/.mozilla/firefox/abc.default/sessionstore-backups" "$H/.mozilla/firefox/abc.default/bookmarkbackups"
	for f in places.sqlite places.sqlite-wal formhistory.sqlite downloads.json sessionstore-backups/recovery.jsonlz4; do
		echo target >"$H/.mozilla/firefox/abc.default/$f"
	done
	for f in logins.json key4.db cookies.sqlite bookmarkbackups/b.jsonlz4; do
		echo keep >"$H/.mozilla/firefox/abc.default/$f"
	done
	mkdir -p "$H/.cache/mozilla/firefox/abc.default/cache2"
	echo target >"$H/.cache/mozilla/firefox/abc.default/cache2/entry"

	# Chromium and Chrome
	mkdir -p "$H/.config/chromium/Default" "$H/.config/google-chrome/Default"
	for f in History History-journal "Top Sites"; do
		echo target >"$H/.config/chromium/Default/$f"
	done
	echo target >"$H/.config/google-chrome/Default/History"
	for f in Cookies "Login Data" Bookmarks Preferences; do
		echo keep >"$H/.config/chromium/Default/$f"
	done

	# Documents and Downloads
	mkdir -p "$H/Documents" "$H/Downloads/sub/deep"
	echo keep >"$H/Documents/secret.txt"
	echo target >"$H/Downloads/a.pdf"
	echo target >"$H/Downloads/.hidden"
	echo target >"$H/Downloads/sub/deep/b.zip"
	ln -s "$T/outside/decoy.txt" "$H/Downloads/link"
	ln -s "$T/outside/dl" "$H/Downloads/dirlink"
}

TARGET_FILES() {
	local H=$FAKE_HOME
	printf '%s\n' \
		"$H/.mozilla/firefox/abc.default/places.sqlite" \
		"$H/.mozilla/firefox/abc.default/places.sqlite-wal" \
		"$H/.mozilla/firefox/abc.default/formhistory.sqlite" \
		"$H/.mozilla/firefox/abc.default/downloads.json" \
		"$H/.mozilla/firefox/abc.default/sessionstore-backups/recovery.jsonlz4" \
		"$H/.cache/mozilla/firefox/abc.default/cache2/entry" \
		"$H/.config/chromium/Default/History" \
		"$H/.config/chromium/Default/History-journal" \
		"$H/.config/chromium/Default/Top Sites" \
		"$H/.config/google-chrome/Default/History" \
		"$H/Downloads/a.pdf" \
		"$H/Downloads/.hidden" \
		"$H/Downloads/sub/deep/b.zip" \
		"$H/Downloads/link" \
		"$H/Downloads/dirlink"
}

DECOY_FILES() {
	local H=$FAKE_HOME
	printf '%s\n' \
		"$H/.mozilla/firefox/abc.default/logins.json" \
		"$H/.mozilla/firefox/abc.default/key4.db" \
		"$H/.mozilla/firefox/abc.default/cookies.sqlite" \
		"$H/.mozilla/firefox/abc.default/bookmarkbackups/b.jsonlz4" \
		"$H/.config/chromium/Default/Cookies" \
		"$H/.config/chromium/Default/Login Data" \
		"$H/.config/chromium/Default/Bookmarks" \
		"$H/.config/chromium/Default/Preferences" \
		"$H/Documents/secret.txt" \
		"$T/outside/decoy.txt" \
		"$T/outside/dl/important.txt" \
		"$T/outside/ff/x/places.sqlite"
}

assert_all_gone() {
	local p
	while IFS= read -r p; do
		if [ -e "$p" ] || [ -L "$p" ]; then
			echo "still exists: $p" >&2
			return 1
		fi
	done < <(TARGET_FILES)
}

assert_all_kept() {
	local p
	while IFS= read -r p; do
		if [ ! -e "$p" ]; then
			echo "missing decoy: $p" >&2
			return 1
		fi
	done < <(DECOY_FILES)
}
