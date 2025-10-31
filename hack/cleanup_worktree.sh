#!/usr/bin/env bash
set -euo pipefail

# cleanup_worktree.sh - Clean up git worktrees
#
# Usage: ./hack/cleanup_worktree.sh [worktree_name|--all]
#
# If no worktree name is provided, lists available worktrees to clean up
# Use --all to clean up all worktrees at once

# Get the repository root and parent directory
REPO_ROOT=$(git rev-parse --show-toplevel)
REPO_PARENT=$(dirname "$REPO_ROOT")

# Get base directory name from repo root (should be 'iv-pro-copilot-v45')
REPO_BASE_NAME=$(basename "$REPO_ROOT")

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to list worktrees
list_worktrees() {
	echo -e "${YELLOW}Available worktrees:${NC}"

	# Check both possible locations
	if [ ! -z "${INVIDEO_WORKTREE_OVERRIDE_BASE:-}" ]; then
		WORKTREES_BASE="${INVIDEO_WORKTREE_OVERRIDE_BASE}/${REPO_BASE_NAME}"
	else
		WORKTREES_BASE="${REPO_PARENT}/wt"
	fi

	git worktree list | grep -E "^${WORKTREES_BASE}" || {
		echo "No worktrees found in $WORKTREES_BASE"
		return 1
	}
}

# Function to clean up a specific worktree
cleanup_worktree() {
	local worktree_name="$1"

	# Determine worktree path based on environment variable
	if [ ! -z "${INVIDEO_WORKTREE_OVERRIDE_BASE:-}" ]; then
		WORKTREE_DIR_NAME="${worktree_name}"
		WORKTREES_BASE="${INVIDEO_WORKTREE_OVERRIDE_BASE}/${REPO_BASE_NAME}"
	else
		WORKTREE_DIR_NAME="${worktree_name}"
		WORKTREES_BASE="${REPO_PARENT}/wt"
	fi

	local worktree_path="${WORKTREES_BASE}/${WORKTREE_DIR_NAME}"

	# Check if worktree exists
	if ! git worktree list | grep -q "$worktree_path"; then
		echo -e "${RED}Error: Worktree not found at $worktree_path${NC}"
		echo ""
		list_worktrees
		exit 1
	fi

	echo -e "${YELLOW}Cleaning up worktree: $worktree_path${NC}"

	# Remove the worktree
	echo "Removing git worktree..."
	if git worktree remove --force "$worktree_path"; then
		echo -e "${GREEN}✓ Worktree removed successfully${NC}"
	else
		echo -e "${RED}Error: Failed to remove worktree${NC}"
		echo "The worktree might be in an inconsistent state."
		echo ""
		echo "Try manually running:"
		echo "  rm -rf $worktree_path"
		echo "  git worktree prune"
		exit 1
	fi

	# Delete the branch (optional, with confirmation)
	echo ""
	read -p "Delete the branch '$worktree_name'? (y/N) " -n 1 -r
	echo ""
	if [[ $REPLY =~ ^[Yy]$ ]]; then
		if git branch -D "$worktree_name" 2>/dev/null; then
			echo -e "${GREEN}✓ Branch deleted${NC}"
		else
			echo -e "${YELLOW}Branch might not exist or already deleted${NC}"
		fi
	else
		echo "Branch kept: $worktree_name"
	fi

	# Prune worktree references
	echo "Pruning worktree references..."
	git worktree prune

	echo ""
	echo -e "${GREEN}✓ Cleanup complete!${NC}"
}

# Function to clean up all worktrees
cleanup_all_worktrees() {
	echo -e "${YELLOW}Finding all worktrees to clean up...${NC}"

	# Determine worktrees base
	if [ ! -z "${INVIDEO_WORKTREE_OVERRIDE_BASE:-}" ]; then
		WORKTREES_BASE="${INVIDEO_WORKTREE_OVERRIDE_BASE}/${REPO_BASE_NAME}"
	else
		WORKTREES_BASE="${REPO_PARENT}/wt"
	fi

	# Get list of worktrees (excluding the main worktree)
	WORKTREES=$(git worktree list --porcelain | grep "^worktree ${WORKTREES_BASE}" | cut -d' ' -f2)

	if [ -z "$WORKTREES" ]; then
		echo -e "${YELLOW}No worktrees found to clean up${NC}"
		exit 0
	fi

	# Count worktrees
	WORKTREE_COUNT=$(echo "$WORKTREES" | wc -l | tr -d ' ')
	echo -e "${YELLOW}Found $WORKTREE_COUNT worktree(s) to clean up:${NC}"
	echo "$WORKTREES" | while read -r wt; do
		echo "  - $(basename "$wt")"
	done
	echo ""

	# Ask about branches once
	read -p "Delete all associated branches? (y/N) " -n 1 -r
	echo ""
	DELETE_BRANCHES=false
	if [[ $REPLY =~ ^[Yy]$ ]]; then
		DELETE_BRANCHES=true
	fi

	# Process each worktree
	echo "$WORKTREES" | while read -r worktree_path; do
		if [ -z "$worktree_path" ]; then
			continue
		fi

		WORKTREE_NAME=$(basename "$worktree_path")
		echo ""
		echo -e "${YELLOW}Cleaning up worktree: $WORKTREE_NAME${NC}"

		# Remove the worktree
		echo "Removing git worktree..."
		if git worktree remove --force "$worktree_path"; then
			echo -e "${GREEN}✓ Worktree removed: $WORKTREE_NAME${NC}"
		else
			echo -e "${RED}Error: Failed to remove worktree $WORKTREE_NAME${NC}"
			echo "Trying to clean up manually..."
			rm -rf "$worktree_path"
			git worktree prune
		fi

		# Delete the branch if requested
		if [ "$DELETE_BRANCHES" = true ]; then
			if git branch -D "$WORKTREE_NAME" 2>/dev/null; then
				echo -e "${GREEN}✓ Branch deleted: $WORKTREE_NAME${NC}"
			else
				echo -e "${YELLOW}Branch might not exist or already deleted: $WORKTREE_NAME${NC}"
			fi
		fi
	done

	# Final prune
	echo ""
	echo "Pruning worktree references..."
	git worktree prune

	echo ""
	echo -e "${GREEN}✓ All worktrees cleaned up!${NC}"
}

# Main logic
if [ $# -eq 0 ]; then
	# No arguments provided, list worktrees
	list_worktrees || exit 1
	echo ""
	echo "Usage: $0 <worktree_name|--all>"
	echo "Examples:"
	echo "  $0 swift_fix_1430    # Clean up specific worktree"
	echo "  $0 --all             # Clean up all worktrees"
	echo ""
	echo "Note: Provide just the worktree name, not the full path"
elif [ "$1" = "--all" ]; then
	# Clean up all worktrees
	cleanup_all_worktrees
else
	# Worktree name provided
	cleanup_worktree "$1"
fi
