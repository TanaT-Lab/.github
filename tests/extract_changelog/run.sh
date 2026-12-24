#!/usr/bin/env bash
# Tests for scripts/extract_changelog.sh. Runs from any directory:
#   bash tests/extract_changelog/run.sh
# Each case prints one "ok" or "FAIL" line; exits non-zero if any case fails.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../../scripts/extract_changelog.sh"
fx="$here/fixtures"
failed=0

# out FIXTURE [VERSION]: the script's stdout and stderr, then "[exit N]" when
# it fails. GITHUB_REF_NAME is unset, so only the arguments pick the version.
out() {
    local text status=0
    text="$(env -u GITHUB_REF_NAME "$script" "$@" 2>&1)" || status=$?
    printf '%s\n' "$text"
    if ((status != 0)); then
        printf '[exit %d]\n' "$status"
    fi
}

# compare NAME EXPECTED ACTUAL: one ok/FAIL line; a FAIL shows the difference.
compare() {
    local name="$1" expected="$2" actual="$3"
    if [[ "$actual" == "$expected" ]]; then
        echo "ok   $name"
    else
        echo "FAIL $name"
        diff <(printf '%s\n' "$expected") <(printf '%s\n' "$actual") | sed 's/^/     /'
        failed=$((failed + 1))
    fi
}

compare "tanat-utils: v0.1.1 stops at the v0.1.0 header" \
    "### Fixed

- Second fix." \
    "$(out "$fx/two-versions.md" v0.1.1)"

compare "v0.10.1 does not match ## [v0.10.10]" \
    "Release v0.10.1" \
    "$(out "$fx/prefix.md" v0.10.1)"

compare "v0.10.10 matches ## [v0.10.10]" \
    "- Ten." \
    "$(out "$fx/prefix.md" v0.10.10)"

compare "headers ## v0.10.1 and ## [0.10.1] match v0.10.1 and 0.10.1" \
    "- Plain header.
- Plain header.
- Bracketed header.
- Bracketed header." \
    "$(out "$fx/header-plain.md" v0.10.1)
$(out "$fx/header-plain.md" 0.10.1)
$(out "$fx/header-bracket.md" v0.10.1)
$(out "$fx/header-bracket.md" 0.10.1)"

compare "[Unreleased] before the version is not printed" \
    "- Release notes." \
    "$(out "$fx/unreleased.md" v0.2.0)"

compare "last section prints to the end of the file" \
    "- Last section, first item.
- Last section, last item." \
    "$(out "$fx/last-section.md" v0.3.0)"

compare "absent version prints Release <version>" \
    "Release v9.9.9" \
    "$(out "$fx/two-versions.md" v9.9.9)"

compare "no VERSION argument uses GITHUB_REF_NAME" \
    "### Added

- First release." \
    "$(env GITHUB_REF_NAME=v0.1.0 "$script" "$fx/two-versions.md" 2>&1)"

compare "leading and trailing blank lines are trimmed" \
    "Body line one.

Body line two." \
    "$(out "$fx/blank-lines.md" v0.4.0)"

if ((failed > 0)); then
    echo "$failed case(s) failed"
    exit 1
fi
echo "all cases passed"
