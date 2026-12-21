#!/usr/bin/env bats
# Unit tests for sentinel-wipe and sentinel-wipe-worker (tasks T7 to T10).
# All operations run against a fake home under a temp dir.

load test_helper

setup() {
	common_setup
}

teardown() {
	common_teardown
}

run_wipe() {
	run sh "$WIPE" "${1:-alice}"
}

@test "removes every target and keeps every decoy" {
	mk_home
	run_wipe
	[ "$status" -eq 0 ]
	assert_all_gone
	assert_all_kept
}

@test "~/Downloads stays as an empty directory owned by the user" {
	mk_home
	run_wipe
	[ "$status" -eq 0 ]
	[ -d "$FAKE_HOME/Downloads" ]
	[ -z "$(ls -A "$FAKE_HOME/Downloads")" ]
	[ "$(stat -c %u "$FAKE_HOME/Downloads")" = "$(id -u)" ]
}

@test "files are overwritten with shred and rm is never called" {
	mk_home
	run_wipe
	[ "$status" -eq 0 ]
	grep -q 'a.pdf' "$SHRED_CALLS"
	grep -q 'b.zip' "$SHRED_CALLS"
	grep -q -- '-u' "$SHRED_CALLS"
	[ ! -e "$RM_CALLS" ]
}

@test "symlinks are unlinked, never followed" {
	mk_home
	run_wipe
	[ "$status" -eq 0 ]
	[ ! -L "$FAKE_HOME/Downloads/link" ]
	[ ! -L "$FAKE_HOME/Downloads/dirlink" ]
	[ "$(cat "$T/outside/decoy.txt")" = keep ]
	[ "$(cat "$T/outside/dl/important.txt")" = keep ]
}

@test "a symlinked ~/Downloads is skipped" {
	mk_home
	"$REAL_RM" -rf "$FAKE_HOME/Downloads"
	ln -s "$T/outside/dl" "$FAKE_HOME/Downloads"
	run_wipe
	[ "$(cat "$T/outside/dl/important.txt")" = keep ]
	[ -L "$FAKE_HOME/Downloads" ]
}

@test "a browser directory that is a symlink out of home is skipped" {
	mk_home
	"$REAL_RM" -rf "$FAKE_HOME/.mozilla"
	ln -s "$T/outside/ff" "$FAKE_HOME/.mozilla"
	mkdir -p "$T/outside/ff/firefox/p"
	echo keep >"$T/outside/ff/firefox/p/places.sqlite"
	run_wipe
	[ "$(cat "$T/outside/ff/firefox/p/places.sqlite")" = keep ]
	[ "$(cat "$T/outside/ff/x/places.sqlite")" = keep ]
}

@test "documents are never touched" {
	mk_home
	mkdir -p "$FAKE_HOME/Documents/Downloads" "$FAKE_HOME/Pictures"
	echo keep >"$FAKE_HOME/Documents/Downloads/x.txt"
	echo keep >"$FAKE_HOME/Pictures/p.png"
	run_wipe
	[ "$(cat "$FAKE_HOME/Documents/Downloads/x.txt")" = keep ]
	[ "$(cat "$FAKE_HOME/Pictures/p.png")" = keep ]
}

@test "browsers are terminated for the target uid" {
	mk_home
	run_wipe
	grep -q -- "-TERM -u $(id -u)" "$PKILL_CALLS"
}

@test "unknown user aborts and deletes nothing" {
	mk_home
	run_wipe nobodyhere
	[ "$status" -eq 2 ]
	assert_all_kept
	[ -f "$FAKE_HOME/Downloads/a.pdf" ]
}

@test "invalid user name aborts" {
	mk_home
	run sh "$WIPE" '../alice'
	[ "$status" -eq 2 ]
	[ -f "$FAKE_HOME/Downloads/a.pdf" ]
}

@test "empty home directory aborts and deletes nothing" {
	mk_home
	FAKE_HOME_SAVED=$FAKE_HOME
	export FAKE_HOME=""
	run_wipe
	[ "$status" -eq 2 ]
	export FAKE_HOME=$FAKE_HOME_SAVED
	[ -f "$FAKE_HOME/Downloads/a.pdf" ]
	assert_all_kept
}

@test "ENABLED=false does nothing" {
	mk_home
	echo 'ENABLED=false' >>"$SENTINEL_CONF"
	run_wipe
	[ "$status" -eq 0 ]
	[ -f "$FAKE_HOME/Downloads/a.pdf" ]
}

@test "a shred failure is reported, the rest of the files are still wiped" {
	mk_home
	echo target >"$FAKE_HOME/Downloads/locked.bin"
	run_wipe
	[ "$status" -eq 1 ]
	[ ! -e "$FAKE_HOME/Downloads/a.pdf" ]
	[ ! -e "$FAKE_HOME/Downloads/sub/deep/b.zip" ]
	[ -e "$FAKE_HOME/Downloads/locked.bin" ]
	grep -q 'shred failed' "$SENTINEL_LOG"
	assert_all_kept
}

@test "wipe writes a summary to the log without file contents" {
	mk_home
	run_wipe
	grep -q 'wipe finished user=alice' "$SENTINEL_LOG"
	! grep -q 'target' "$SENTINEL_LOG"
}

@test "worker refuses empty, relative, non-canonical and root paths" {
	mk_home
	run "$WORKER" ""
	[ "$status" -eq 2 ]
	run "$WORKER" "relative/path"
	[ "$status" -eq 2 ]
	run "$WORKER" "$T/home/../home/alice"
	[ "$status" -eq 2 ]
	run "$WORKER" "/"
	[ "$status" -eq 2 ]
	[ -f "$FAKE_HOME/Downloads/a.pdf" ]
}

@test "worker refuses a symlinked home" {
	mk_home
	ln -s "$FAKE_HOME" "$T/home/link"
	run "$WORKER" "$T/home/link"
	[ "$status" -eq 2 ]
	[ -f "$FAKE_HOME/Downloads/a.pdf" ]
}
