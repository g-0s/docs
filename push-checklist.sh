#!/usr/bin/env bash
# Audited GitHub organization publish checklist for g-0s (Good-OS).
# SAFE BY DEFAULT: prints every command without touching GitHub unless --execute is passed.
set -euo pipefail

ORG="g-0s"
ROOT="/Users/felg/gh/g-0s"
REPOS=(".github" "docs" "g-0s.github.io" "abi" "kernel" "sim" "forge" "oracles" "base")
EXECUTE=0

if [[ "${1:-}" == "--execute" ]]; then
  EXECUTE=1
fi

echo "=== g-0s Pre-Push Hygiene Audit ==="
for repo in "${REPOS[@]}"; do
  dir="${ROOT}/${repo}"
  if [[ ! -d "${dir}/.git" ]]; then
    echo "ERROR: missing git repo at ${dir}" >&2
    exit 1
  fi
  dirty="$(git -C "${dir}" status --porcelain)"
  if [[ -n "${dirty}" ]]; then
    echo "ERROR: dirty working tree in ${dir}" >&2
    exit 1
  fi
  if git -C "${dir}" log --all --format="%an %ae %cn %ce %B" | grep -Eiq "co-authored-by:.*(claude|openai|anthropic|gemini|copilot|gpt|cursor|antigravity)|generated with"; then
    echo "ERROR: unexpected attribution trailer found in ${dir}" >&2
    exit 1
  fi
  head_sha="$(git -C "${dir}" rev-parse --short HEAD)"
  echo "  [OK] ${ORG}/${repo} (main @ ${head_sha})"
done

echo ""
if [[ "${EXECUTE}" -eq 0 ]]; then
  echo "DRY RUN ONLY (no remote changes made). Re-run with --execute after human review:"
  echo ""
fi

for repo in "${REPOS[@]}"; do
  dir="${ROOT}/${repo}"
  cmd1="gh repo create ${ORG}/${repo} --public --source=${dir} --remote=origin --push"
  if [[ "${EXECUTE}" -eq 1 ]]; then
    echo ">>> ${cmd1}"
    if git -C "${dir}" remote get-url origin >/dev/null 2>&1; then
      git -C "${dir}" push -u origin main
    else
      gh repo create "${ORG}/${repo}" --public --source="${dir}" --remote=origin --push
    fi
  else
    echo "  ${cmd1}"
  fi
done

echo ""
echo "Reminder: smart-boot-menu/sbm-uefi branch 'feat/g-0s-v1' is intentionally NOT pushed by this script."
echo "Inspect it with: git -C ~/gh/smart-boot-menu/sbm-uefi diff main..feat/g-0s-v1"
