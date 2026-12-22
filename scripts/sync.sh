#!/usr/bin/env bash
set -euo pipefail
options=(-az --protect-args --itemize-changes)
if [[ ${1:-} == --dry-run ]]; then
    options+=(--dry-run)
    shift
fi
if (( $# != 1 )) || [[ ! $1 =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*@[A-Za-z0-9][A-Za-z0-9_.-]*$ ]]; then
    echo "Usage: $0 [--dry-run] user@hostname" >&2
    exit 2
fi
# Copy ordinary Git history and uncommitted work. Never mirror deletions.
rsync "${options[@]}" --exclude=node_modules/ --exclude=__pycache__/ --exclude=.venv/ \
    --exclude=target/ --exclude=build/ --exclude='.env' --exclude='.env.*' \
    --exclude='.aws/' --exclude='.ssh/' --exclude='*.pem' --exclude='*.key' \
    -- "$HOME/projects/" "$1:projects/"
echo "Transfer command completed."
