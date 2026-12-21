# shellcheck shell=sh
# Shared helpers for sentinel-counter and sentinel-wipe. Sourced, never executed.
# POSIX sh only.

# Test mode lets the unit tests redirect paths. It is ignored under PAM (pam_exec always sets PAM_TYPE).
sentinel_test_mode() {
	[ "${SENTINEL_TEST:-0}" = 1 ] && [ -z "${PAM_TYPE:-}" ]
}

# Strip anything unexpected from untrusted text before it reaches a log line.
sentinel_clean() {
	printf '%s' "$1" | tr -cd 'A-Za-z0-9_.@-' | cut -c1-64
}

# sentinel_log <priority> <message...>   (never pass passwords or file contents)
sentinel_log() {
	_slprio=$1
	shift
	if sentinel_test_mode && [ -n "${SENTINEL_LOG:-}" ]; then
		printf '%s %s\n' "$_slprio" "$*" >>"$SENTINEL_LOG"
		return 0
	fi
	logger -t sentinel -p "authpriv.$_slprio" -- "$*" 2>/dev/null || true
}

# Parse KEY=value lines. The file is never sourced, so it cannot run code.
sentinel_load_conf() {
	ENABLED=true
	THRESHOLD=3
	MIN_UID=1000
	STATE_DIR=/var/lib/sentinel
	SHRED_PASSES=3
	TRIM=true

	_slconf=/etc/sentinel/sentinel.conf
	if sentinel_test_mode && [ -n "${SENTINEL_CONF:-}" ]; then
		_slconf=$SENTINEL_CONF
	fi
	[ -f "$_slconf" ] || return 0

	if ! sentinel_test_mode; then
		if [ "$(stat -c %u "$_slconf" 2>/dev/null)" != 0 ]; then
			sentinel_log warning "config not owned by root; using defaults"
			return 0
		fi
		case "$(stat -c %A "$_slconf" 2>/dev/null)" in
			?????w???? | ????????w?)
				sentinel_log warning "config is group/world writable; using defaults"
				return 0
				;;
		esac
	fi

	while IFS='=' read -r _slkey _slval || [ -n "$_slkey" ]; do
		case $_slkey in
			ENABLED) ENABLED=$_slval ;;
			THRESHOLD) THRESHOLD=$_slval ;;
			MIN_UID) MIN_UID=$_slval ;;
			STATE_DIR) STATE_DIR=$_slval ;;
			SHRED_PASSES) SHRED_PASSES=$_slval ;;
			TRIM) TRIM=$_slval ;;
		esac
	done <"$_slconf"

	case $THRESHOLD in '' | *[!0-9]* | 0) THRESHOLD=3 ;; esac
	case $MIN_UID in '' | *[!0-9]*) MIN_UID=1000 ;; esac
	case $SHRED_PASSES in '' | *[!0-9]* | 0) SHRED_PASSES=3 ;; esac
	[ "$SHRED_PASSES" -le 10 ] || SHRED_PASSES=10
	case $STATE_DIR in /*) ;; *) STATE_DIR=/var/lib/sentinel ;; esac
	return 0
}

# Returns 0 when $1 is a plausible Debian user name: ^[a-z_][a-z0-9_-]{0,31}$
sentinel_valid_user() {
	case $1 in
		'' | *[!a-z0-9_-]*) return 1 ;;
		[!a-z_]*) return 1 ;;
	esac
	[ "${#1}" -le 32 ]
}

# sentinel_lookup_user <name>: sets SENTINEL_UID, SENTINEL_GID, SENTINEL_HOME from the passwd database.
sentinel_lookup_user() {
	_sluline=$(getent passwd "$1" 2>/dev/null) || return 1
	case $_sluline in
		*'
'*) return 1 ;;
	esac
	[ "${_sluline%%:*}" = "$1" ] || return 1
	_slurest=${_sluline#*:}
	_slurest=${_slurest#*:}
	SENTINEL_UID=${_slurest%%:*}
	_slurest=${_slurest#*:}
	SENTINEL_GID=${_slurest%%:*}
	_slurest=${_slurest#*:}
	_slurest=${_slurest#*:}
	SENTINEL_HOME=${_slurest%%:*}
	case $SENTINEL_UID in '' | *[!0-9]*) return 1 ;; esac
	case $SENTINEL_GID in '' | *[!0-9]*) return 1 ;; esac
	return 0
}
