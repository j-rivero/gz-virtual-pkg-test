#!/bin/bash
# Test suite for Debian virtual package conflict mechanism
set -e

PASS_COUNT=0
FAIL_COUNT=0
TOTAL=10

RED='\033[0;31m'
GREEN='\033[0;32m'
BOLD='\033[1m'
NC='\033[0m'

is_installed() {
    dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed"
}

clean_all() {
    # Purge all test packages, ignore errors for packages not installed
    for pkg in libgz-cmake4-dev libgz-cmake5-dev libgz-cmake-dev libgz-cmake6-dev libgz-cmake7-dev; do
        dpkg --purge "$pkg" 2>/dev/null || true
    done
}

report() {
    local test_num=$1
    local test_name=$2
    local result=$3
    if [ "$result" = "PASS" ]; then
        echo -e "  ${GREEN}PASS${NC}  Test ${test_num}: ${test_name}"
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        echo -e "  ${RED}FAIL${NC}  Test ${test_num}: ${test_name}"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

apt_install() {
    DEBIAN_FRONTEND=noninteractive apt-get install -y --allow-downgrades "$@" 2>&1
}

echo -e "${BOLD}========================================${NC}"
echo -e "${BOLD} Gazebo Virtual Package Conflict Tests${NC}"
echo -e "${BOLD}========================================${NC}"
echo ""

# -------------------------------------------------------
# Group 1: Rotary conflicts with legacy packages
# -------------------------------------------------------
echo -e "${BOLD}Group 1: Rotary conflicts with legacy packages${NC}"

# Test 1: Install legacy4, then rotary
clean_all
apt_install libgz-cmake4-dev >/dev/null 2>&1
apt_install libgz-cmake-dev >/dev/null 2>&1
if is_installed libgz-cmake-dev && ! is_installed libgz-cmake4-dev; then
    report 1 "Install legacy4, then rotary → legacy4 removed, rotary installed" "PASS"
else
    report 1 "Install legacy4, then rotary → legacy4 removed, rotary installed" "FAIL"
fi

# Test 2: Install legacy5, then rotary
clean_all
apt_install libgz-cmake5-dev >/dev/null 2>&1
apt_install libgz-cmake-dev >/dev/null 2>&1
if is_installed libgz-cmake-dev && ! is_installed libgz-cmake5-dev; then
    report 2 "Install legacy5, then rotary → legacy5 removed, rotary installed" "PASS"
else
    report 2 "Install legacy5, then rotary → legacy5 removed, rotary installed" "FAIL"
fi

# Test 3: Install rotary, then attempt legacy4
clean_all
apt_install libgz-cmake-dev >/dev/null 2>&1
# Attempting to install legacy4 should fail or remove rotary
if apt_install libgz-cmake4-dev >/dev/null 2>&1; then
    # If it succeeded, rotary must have been removed
    if ! is_installed libgz-cmake-dev && is_installed libgz-cmake4-dev; then
        report 3 "Install rotary, then legacy4 → rotary removed, legacy4 installed" "PASS"
    else
        report 3 "Install rotary, then attempt legacy4 → refused or swap" "FAIL"
    fi
else
    # apt refused — that's also a valid outcome
    if is_installed libgz-cmake-dev; then
        report 3 "Install rotary, then attempt legacy4 → apt refused, rotary kept" "PASS"
    else
        report 3 "Install rotary, then attempt legacy4 → refused or swap" "FAIL"
    fi
fi

# Test 4: Install both legacy4+5, then rotary
clean_all
apt_install libgz-cmake4-dev libgz-cmake5-dev >/dev/null 2>&1
apt_install libgz-cmake-dev >/dev/null 2>&1
if is_installed libgz-cmake-dev && ! is_installed libgz-cmake4-dev && ! is_installed libgz-cmake5-dev; then
    report 4 "Install legacy4+5, then rotary → both removed, rotary installed" "PASS"
else
    report 4 "Install legacy4+5, then rotary → both removed, rotary installed" "FAIL"
fi

echo ""

# -------------------------------------------------------
# Group 2: Future versioned vs rotary
# -------------------------------------------------------
echo -e "${BOLD}Group 2: Future versioned packages conflict with rotary${NC}"

# Test 5: Install rotary, then jetty (cmake6)
clean_all
apt_install libgz-cmake-dev >/dev/null 2>&1
apt_install libgz-cmake6-dev >/dev/null 2>&1
if is_installed libgz-cmake6-dev && ! is_installed libgz-cmake-dev; then
    report 5 "Install rotary, then jetty → rotary removed, jetty installed" "PASS"
else
    report 5 "Install rotary, then jetty → rotary removed, jetty installed" "FAIL"
fi

# Test 6: Install jetty, then rotary
clean_all
apt_install libgz-cmake6-dev >/dev/null 2>&1
apt_install libgz-cmake-dev >/dev/null 2>&1
if is_installed libgz-cmake-dev && ! is_installed libgz-cmake6-dev; then
    report 6 "Install jetty, then rotary → jetty removed, rotary installed" "PASS"
else
    report 6 "Install jetty, then rotary → jetty removed, rotary installed" "FAIL"
fi

echo ""

# -------------------------------------------------------
# Group 3: Future versions conflict with each other
# -------------------------------------------------------
echo -e "${BOLD}Group 3: Future versions conflict with each other (via virtual pkg)${NC}"

# Test 7: Install jetty (cmake6), then K-release (cmake7)
clean_all
apt_install libgz-cmake6-dev >/dev/null 2>&1
apt_install libgz-cmake7-dev >/dev/null 2>&1
if is_installed libgz-cmake7-dev && ! is_installed libgz-cmake6-dev; then
    report 7 "Install jetty, then K-release → jetty removed, K installed" "PASS"
else
    report 7 "Install jetty, then K-release → jetty removed, K installed" "FAIL"
fi

echo ""

# -------------------------------------------------------
# Group 4: Legacy packages remain co-installable
# -------------------------------------------------------
echo -e "${BOLD}Group 4: Legacy packages remain co-installable${NC}"

# Test 8: Install legacy4, then legacy5
clean_all
apt_install libgz-cmake4-dev >/dev/null 2>&1
apt_install libgz-cmake5-dev >/dev/null 2>&1
if is_installed libgz-cmake4-dev && is_installed libgz-cmake5-dev; then
    report 8 "Install legacy4, then legacy5 → both co-exist" "PASS"
else
    report 8 "Install legacy4, then legacy5 → both co-exist" "FAIL"
fi

echo ""

# -------------------------------------------------------
# Group 5: Negative / edge cases
# -------------------------------------------------------
echo -e "${BOLD}Group 5: Negative / edge cases${NC}"

# Test 9: Reinstall rotary
clean_all
apt_install libgz-cmake-dev >/dev/null 2>&1
apt_install libgz-cmake-dev >/dev/null 2>&1
if is_installed libgz-cmake-dev; then
    report 9 "Reinstall rotary → succeeds" "PASS"
else
    report 9 "Reinstall rotary → succeeds" "FAIL"
fi

# Test 10: Install jetty, then legacy4 — should co-exist
clean_all
apt_install libgz-cmake6-dev >/dev/null 2>&1
apt_install libgz-cmake4-dev >/dev/null 2>&1
if is_installed libgz-cmake6-dev && is_installed libgz-cmake4-dev; then
    report 10 "Install jetty, then legacy4 → both co-exist (no virtual pkg link)" "PASS"
else
    report 10 "Install jetty, then legacy4 → both co-exist (no virtual pkg link)" "FAIL"
fi

echo ""

# -------------------------------------------------------
# Summary
# -------------------------------------------------------
echo -e "${BOLD}========================================${NC}"
echo -e "${BOLD} Summary: ${PASS_COUNT}/${TOTAL} passed, ${FAIL_COUNT}/${TOTAL} failed${NC}"
echo -e "${BOLD}========================================${NC}"

if [ "$FAIL_COUNT" -gt 0 ]; then
    exit 1
fi
