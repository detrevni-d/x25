#!/usr/bin/env bash
set -euo pipefail

# Helper functions for running commands with clean output
# Used by Makefile to reduce verbosity while preserving error information

# Color codes
GREEN='\033[0;32m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Check if verbose mode is enabled
VERBOSE=${VERBOSE:-0}

# Run command silently, show output only on failure
run_silent() {
	local description="$1"
	local command="$2"

	if [ "$VERBOSE" = "1" ]; then
		echo "  → Running: $command"
		eval "$command"
		return $?
	fi

	local tmp_file
	tmp_file=$(mktemp)
	if eval "$command" >"$tmp_file" 2>&1; then
		printf "  ${GREEN}✓${NC} %s\n" "$description"
		rm -f "$tmp_file"
		return 0
	else
		local exit_code=$?
		printf "  ${RED}✗${NC} %s\n" "$description"
		printf "${RED}Command failed: %s${NC}\n" "$command"
		cat "$tmp_file"
		rm -f "$tmp_file"
		return $exit_code
	fi
}

# Run command with native quiet flags (output shown on failure)
run_with_quiet() {
	local description="$1"
	local command="$2"

	if [ "$VERBOSE" = "1" ]; then
		echo "  → Running: $command"
		eval "$command"
		return $?
	fi

	local tmp_file
	tmp_file=$(mktemp)
	if eval "$command" >"$tmp_file" 2>&1; then
		printf "  ${GREEN}✓${NC} %s\n" "$description"
		rm -f "$tmp_file"
		return 0
	else
		local exit_code=$?
		printf "  ${RED}✗${NC} %s\n" "$description"
		cat "$tmp_file"
		rm -f "$tmp_file"
		return $exit_code
	fi
}

# Run test command and extract test count for supported stacks (Elixir, JS/TS, Rust)
run_silent_with_test_count() {
	local description="$1"
	local command="$2"
	local test_type="${3:-elixir}" # Default to elixir

	if [ "$VERBOSE" = "1" ]; then
		echo "  → Running: $command"
		eval "$command"
		return $?
	fi

	local tmp_file
	tmp_file=$(mktemp)
	local test_count=""

	if eval "$command" >"$tmp_file" 2>&1; then
		# Extract test count based on test type
		case "$test_type" in
		elixir)
			# Look for ExUnit summary line like "10 tests, 0 failures"
			test_count=$(grep -Eo '[0-9]+ tests?, [0-9]+ failures?' "$tmp_file" | head -1 | awk '{print $1}')
			if [ -n "$test_count" ]; then
				printf "  ${GREEN}✓${NC} %s (%s tests)\n" "$description" "$test_count"
			else
				printf "  ${GREEN}✓${NC} %s\n" "$description"
			fi
			;;
		jest)
			# For jest with --json output
			if command -v jq >/dev/null 2>&1; then
				test_count=$(jq -r '.numTotalTests // empty' "$tmp_file" 2>/dev/null)
			else
				test_count=""
			fi
			if [ -n "$test_count" ]; then
				printf "  ${GREEN}✓${NC} %s (%s tests)\n" "$description" "$test_count"
			else
				printf "  ${GREEN}✓${NC} %s\n" "$description"
			fi
			;;
		vitest)
			# Look for vitest summary
			test_count=$(grep -E "Test Files.*passed" "$tmp_file" | grep -oE "[0-9]+ passed" | awk '{print $1}' | head -1)
			if [ -n "$test_count" ]; then
				printf "  ${GREEN}✓${NC} %s (%s test files)\n" "$description" "$test_count"
			else
				printf "  ${GREEN}✓${NC} %s\n" "$description"
			fi
			;;
		rust | cargo)
			# For cargo test, look for "test result: ok. N passed;"
			test_count=$(grep -Eo 'test result: ok\. [0-9]+ passed' "$tmp_file" | grep -Eo '[0-9]+' | head -1)
			if [ -n "$test_count" ]; then
				printf "  ${GREEN}✓${NC} %s (%s tests)\n" "$description" "$test_count"
			else
				printf "  ${GREEN}✓${NC} %s\n" "$description"
			fi
			;;
		*)
			printf "  ${GREEN}✓${NC} %s\n" "$description"
			;;
		esac
		rm -f "$tmp_file"
		return 0
	else
		local exit_code=$?
		printf "  ${RED}✗${NC} %s\n" "$description"
		printf "${RED}Command failed: %s${NC}\n" "$command"
		cat "$tmp_file"
		rm -f "$tmp_file"
		return $exit_code
	fi
}

# Print section header
print_header() {
	local module="$1"
	local description="$2"
	printf "\n${BLUE}[%s]${NC} %s:\n" "$module" "$description"
}

# Print main section header
print_main_header() {
	local title="$1"
	printf "\n=== %s ===\n\n" "$title"
}

# Check if a command exists
command_exists() {
	command -v "$1" >/dev/null 2>&1
}
