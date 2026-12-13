#!/usr/bin/env bash
# Publish g-0s HTML documentation suite, org web portal, GitHub org profile,
# repository metadata/topics, and GitHub Pages settings.
#
# SAFE BY DEFAULT (DRY RUN): prints every command without touching GitHub
# unless --execute is explicitly passed after human review.
# Licensed under AGPL-3.0.
set -euo pipefail

ORG="g-0s"
ROOT="${G_0S_ROOT:-$HOME/gh/g-0s}"
PUBLISH_REPOS=(".github" "docs" "g-0s.github.io")
EXECUTE=0

if [[ "${1:-}" == "--execute" ]]; then
  EXECUTE=1
elif [[ $# -gt 0 ]]; then
  echo "Usage: $0 [--execute]" >&2
  exit 2
fi

run_cmd() {
  if [[ "${EXECUTE}" -eq 1 ]]; then
    echo ">>> $*"
    "$@"
  else
    echo "  $*"
  fi
}

echo "=== 1. Pre-Publish Attribution, Naming & Hygiene Gate ==="
for repo in "${PUBLISH_REPOS[@]}"; do
  dir="${ROOT}/${repo}"
  if [[ ! -d "${dir}/.git" ]]; then
    echo "ERROR: missing git repo at ${dir}" >&2
    exit 1
  fi
  dirty="$(git -C "${dir}" status --porcelain)"
  if [[ -n "${dirty}" ]]; then
    echo "ERROR: dirty working tree in ${dir}; commit or stash first." >&2
    exit 1
  fi
  if git -C "${dir}" log --all --format="%an %ae %cn %ce %B" | grep -Eiq "co-authored[-]by:|generated[ -]with|assisted[ -]by"; then
    echo "ERROR: disallowed attribution trailer found in ${dir}" >&2
    exit 1
  fi
  head_sha="$(git -C "${dir}" rev-parse --short HEAD)"
  echo "  [OK] ${ORG}/${repo} (main @ ${head_sha})"
done

# Verify zero external CDN stylesheets/scripts and clean naming in HTML/SVG/profile files
HYGIENE_FILES=(
  "${ROOT}/docs/index.html"
  "${ROOT}/docs/comparison.html"
  "${ROOT}/docs/architecture.html"
  "${ROOT}/docs/roadmap.html"
  "${ROOT}/docs/status.html"
  "${ROOT}/docs/assets/style.css"
  "${ROOT}/docs/assets/site.js"
  "${ROOT}/docs/README.md"
  "${ROOT}/g-0s.github.io/index.html"
  "${ROOT}/g-0s.github.io/assets/style.css"
  "${ROOT}/g-0s.github.io/assets/site.js"
  "${ROOT}/.github/profile/README.md"
  "${ROOT}/.github/profile/arch-light.svg"
  "${ROOT}/.github/profile/arch-dark.svg"
)

for f in "${HYGIENE_FILES[@]}"; do
  if [[ ! -f "${f}" ]]; then
    echo "ERROR: expected file missing: ${f}" >&2
    exit 1
  fi
  if grep -Eiq '<(link[^>]+rel="stylesheet"|script[^>]+src=)[^>]+https?://' "${f}"; then
    echo "ERROR: external CDN stylesheet/script detected in ${f}" >&2
    exit 1
  fi
  if grep -Eiq 'g[0]s|[^a-z0-9]g[0][^a-z0-9]|g-0s[/]spec' "${f}"; then
    echo "ERROR: naming discipline violation detected in ${f}" >&2
    exit 1
  fi
done
echo "  [OK] Offline self-containment & naming hygiene verified (${#HYGIENE_FILES[@]} files)"

echo ""
if [[ "${EXECUTE}" -eq 0 ]]; then
  echo "=== DRY RUN ONLY (zero remote GitHub writes performed) ==="
  echo "Review locally first with: open ${ROOT}/docs/index.html"
  echo "Re-run with '--execute' once verified."
  echo ""
fi

echo "=== 2. Push .github, docs, and g-0s.github.io to origin/main ==="
for repo in "${PUBLISH_REPOS[@]}"; do
  dir="${ROOT}/${repo}"
  run_cmd git -C "${dir}" push -u origin main
done

echo ""
echo "=== 3. Update Descriptions & Topics on All 9 Repositories ==="
edit_repo() {
  local repo="$1"
  local desc="$2"
  local homepage="$3"
  shift 3
  local topic_args=()
  for t in "$@"; do
    topic_args+=(--add-topic "$t")
  done
  if [[ -n "${homepage}" ]]; then
    run_cmd gh repo edit "${ORG}/${repo}" --description "${desc}" --homepage "${homepage}" "${topic_args[@]}"
  else
    run_cmd gh repo edit "${ORG}/${repo}" --description "${desc}" "${topic_args[@]}"
  fi
}

edit_repo ".github" \
  "Organization profile, AGPL-3.0 policy, contributor guidelines, and reusable CI workflows for g-0s (Good-OS)" \
  "https://g-0s.github.io" \
  "g-0s" "rust" "microkernel" "agpl-3-0"

edit_repo "docs" \
  "Offline-ready HTML documentation suite, living RFCs (V1 & V2), verification dashboard, and HIL runbooks for g-0s" \
  "https://g-0s.github.io/docs/" \
  "g-0s" "documentation" "microkernel" "rust" "operating-system" "architecture"

edit_repo "g-0s.github.io" \
  "Official g-0s (Good-OS) web portal and Ed25519-signed prebuilt binary component registry (/pkg/)" \
  "https://g-0s.github.io" \
  "g-0s" "binary-registry" "github-pages" "rust" "microkernel"

edit_repo "abi" \
  "Frozen no_std ABI wire contract, 18 syscalls (v0.2), capability types, and compile-time schema hash for g-0s" \
  "https://g-0s.github.io/docs/architecture.html" \
  "g-0s" "abi" "no-std" "rust" "microkernel" "capabilities"

edit_repo "kernel" \
  "Zero-heap capability-based Rust microkernel (aarch64, x86_64, riscv64) with strict hardware W^X and V2 IOMMU leaves" \
  "https://g-0s.github.io/docs/architecture.html" \
  "g-0s" "microkernel" "rust" "no-std" "aarch64" "x86-64" "riscv64" "iommu"

edit_repo "base" \
  "Isolated userspace components for g-0s: init, NVMe/GOP/HID drivers, sbm-gfx UI, and zero-unsafe V2 driver-host & compat crates" \
  "https://g-0s.github.io/docs/roadmap.html" \
  "g-0s" "rust" "no-std" "drivers" "nvme" "microkernel" "iommu"

edit_repo "sim" \
  "Host-native Tier 1 10,000-seed deterministic simulation (V1 + V2 IOMMU/VM/DriverKit) and Tier 2 in-process OS harness" \
  "https://g-0s.github.io/docs/status.html" \
  "g-0s" "deterministic-simulation" "testing" "rust" "microkernel"

edit_repo "forge" \
  "0SFS binary composer, Ed25519 signer, local package server, Tier 0-4 test runner, and UEFI bootloader stub for g-0s" \
  "https://g-0s.github.io/docs/index.html" \
  "g-0s" "uefi" "build-tool" "ed25519" "rust" "microkernel"

edit_repo "oracles" \
  "Human-locked budget ratchets, NASA Power-of-10 Rust static linter, zero-unsafe policy, and ELF verifier for g-0s" \
  "https://g-0s.github.io/docs/status.html" \
  "g-0s" "verification" "static-analysis" "rust" "microkernel"

echo ""
echo "=== 4. Enable GitHub Pages (main / root) on g-0s/g-0s.github.io and g-0s/docs ==="
enable_pages() {
  local repo="$1"
  if [[ "${EXECUTE}" -eq 1 ]]; then
    echo ">>> Enable GitHub Pages on ${ORG}/${repo} (branch=main, path=/)"
    if ! gh api -X POST "repos/${ORG}/${repo}/pages" -f "source[branch]=main" -f "source[path]=/" >/dev/null 2>&1; then
      gh api -X PUT "repos/${ORG}/${repo}/pages" -f "source[branch]=main" -f "source[path]=/" >/dev/null
    fi
  else
    echo "  gh api -X POST repos/${ORG}/${repo}/pages -f 'source[branch]=main' -f 'source[path]=/' (or PUT if already enabled)"
  fi
}

enable_pages "g-0s.github.io"
enable_pages "docs"

echo ""
echo "=== 5. Manual GitHub Org Settings Checklist (https://github.com/organizations/${ORG}/settings/profile) ==="
cat <<'ORG_INFO'
  Bio:
    Memory-safe, capability-based, binary-composed Rust microkernel OS built for sub-second iteration, minimum-joules verification, and universal foreign driver & app compatibility.

  Website URL:
    https://g-0s.github.io

  6 Repositories to Pin on https://github.com/g-0s:
    1. docs
    2. kernel
    3. abi
    4. forge
    5. sim
    6. base
ORG_INFO
