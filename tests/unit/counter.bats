#!/usr/bin/env bats
# Unit tests for sentinel-counter (task T5, T6).

load test_helper

setup() {
	common_setup
	make_fake_wipe
}

teardown() {
	common_teardown
}

@test "one and two failures only count, no wipe" {
	run do_fail
	[ "$status" -eq 0 ]
	[ "$(count_of alice)" = 1 ]
	run do_fail
	[ "$status" -eq 0 ]
	[ "$(count_of alice)" = 2 ]
	sleep 0.3
	[ "$(calls)" -eq 0 ]
}

@test "third failure starts exactly one wipe and resets the counter" {
	do_fail
	do_fail
	do_fail
	wait_calls 1
	sleep 0.3
	[ "$(calls)" -eq 1 ]
	[ "$(cat "$WIPE_CALLS")" = alice ]
	[ "$(count_of alice)" = 0 ]
}

@test "failures after a wipe start a new cycle" {
	do_fail
	do_fail
	do_fail
	wait_calls 1
	do_fail
	[ "$(count_of alice)" = 1 ]
	sleep 0.3
	[ "$(calls)" -eq 1 ]
}

@test "success resets the counter" {
	do_fail
	do_fail
	do_reset
	[ "$(count_of alice)" = 0 ]
}

@test "fail, fail, success, fail, fail does not wipe" {
	do_fail
	do_fail
	do_reset
	do_fail
	do_fail
	sleep 0.3
	[ "$(calls)" -eq 0 ]
	[ "$(count_of alice)" = 2 ]
}

@test "unknown user is ignored" {
	run do_fail nobodyhere
	[ "$status" -eq 0 ]
	[ ! -e "$T/state/nobodyhere.count" ]
	sleep 0.3
	[ "$(calls)" -eq 0 ]
}

@test "invalid user name is ignored and logged" {
	run env PAM_USER='../etc/passwd' sh "$COUNTER" fail
	[ "$status" -eq 0 ]
	run env PAM_USER='Alice' sh "$COUNTER" fail
	[ "$status" -eq 0 ]
	run env PAM_USER='' sh "$COUNTER" fail
	[ "$status" -eq 0 ]
	[ -z "$(ls "$T/state")" ]
	grep -q 'invalid user name' "$SENTINEL_LOG"
}

@test "ENABLED=false disables counting" {
	echo 'ENABLED=false' >>"$SENTINEL_CONF"
	do_fail
	[ ! -e "$T/state/alice.count" ]
}

@test "users below MIN_UID are ignored" {
	echo 'MIN_UID=999999' >>"$SENTINEL_CONF"
	do_fail
	[ ! -e "$T/state/alice.count" ]
}

@test "THRESHOLD is configurable" {
	echo 'THRESHOLD=2' >>"$SENTINEL_CONF"
	do_fail
	do_fail
	wait_calls 1
	[ "$(calls)" -eq 1 ]
}

@test "corrupt counter file is treated as zero" {
	echo abc >"$T/state/alice.count"
	do_fail
	[ "$(count_of alice)" = 1 ]
}

@test "unusable state directory never fails the caller" {
	echo "STATE_DIR=/proc/nonexistent/sentinel" >>"$SENTINEL_CONF"
	run do_fail
	[ "$status" -eq 0 ]
}

@test "unknown action is a no-op" {
	run env PAM_USER=alice sh "$COUNTER" bogus
	[ "$status" -eq 0 ]
	[ ! -e "$T/state/alice.count" ]
}

@test "test overrides are ignored when PAM_TYPE is set (cannot be abused under PAM)" {
	[ ! -e /usr/local/lib/sentinel/common.sh ] || skip "Sentinel is installed on this host"
	run env PAM_TYPE=auth PAM_USER=alice sh "$COUNTER" fail
	[ "$status" -eq 0 ]
	[ ! -e "$T/state/alice.count" ]
}

@test "concurrent failures: no lost updates, wipe starts floor(N/3) times" {
	local i
	for i in 1 2 3 4 5 6 7 8 9; do
		do_fail &
	done
	wait
	wait_calls 3
	sleep 0.5
	[ "$(calls)" -eq 3 ]
	[ "$(count_of alice)" = 0 ]
}
