set default-list

# Repo-scoped rather than the bare /tmp/swiftformat-base every repo in the family
# shares: two checkouts on different config revisions otherwise fight over one
# file, and each overwrites the other's config mid-commit.
swiftformat_base := "/tmp/swiftformat-base-FlagEmojis"
swiftformat_url := "https://raw.githubusercontent.com/brzzdev/Configs/main/Swift/swiftformat"

# Fetched every run, so format always reads the Configs revision lint does.
[private]
fetch-swiftformat-config:
	#!/usr/bin/env bash
	set -euo pipefail

	# Per-invocation, so concurrent hooks never hand each other a half-written
	# config, and the rename below is atomic on the same filesystem.
	tmp="$(mktemp {{ swiftformat_base }}.XXXXXX)"
	trap 'rm -f "$tmp"' EXIT

	if curl -fsSL --retry 1 --max-time 5 -o "$tmp" {{ swiftformat_url }}; then
		mv "$tmp" {{ swiftformat_base }}
		exit 0
	else
		status=$?
	fi

	# curl's exit statuses for a network failure: an unresolved proxy or host; a
	# refused, timed-out, or dropped connection or transfer; and a failed TLS
	# handshake or certificate check, as a captive portal gives.
	case "$status" in
	5 | 6 | 7 | 16 | 18 | 28 | 35 | 52 | 55 | 56 | 60 | 92) ;;
	*)
		echo "error: fetching {{ swiftformat_url }} failed with curl exit $status." >&2
		exit 1
		;;
	esac

	if [ ! -f {{ swiftformat_base }} ]; then
		echo "error: cannot reach {{ swiftformat_url }} and no cached config at {{ swiftformat_base }}." >&2
		exit 1
	fi

	echo "warning: cannot reach {{ swiftformat_url }}; formatting with the cached config at {{ swiftformat_base }}, which may be stale." >&2

# Format code with SwiftFormat
format: fetch-swiftformat-config
	swiftformat . --base-config {{ swiftformat_base }}

[private]
format-staged: fetch-swiftformat-config
	git-format-staged \
		--formatter "swiftformat stdin --stdinpath '{}' --base-config {{ swiftformat_base }}" \
		"*.swift"

# Place pre-commit hook locally
pre-commit:
	cp .scripts/pre-commit .git/hooks/pre-commit
	chmod +x .git/hooks/pre-commit

# Run tests
test:
	swift test

# Install developer tools
tools:
	mise install
	just pre-commit
