#!/usr/bin/env bash
# One-command Tier 4 bare-metal test stager for real x86_64 hardware.
# Stages sbm.efi (feat/g-0s-v1), g-0s-uefi-stub.efi, signed g-0s-x86_64.img,
# and a one-shot sbm_trial_once.json (cleared BEFORE jump by sbm-uefi so any
# 15 s watchdog reset automatically rolls back to Linux sbm-core).
set -euo pipefail

ROOT="/Users/felg/gh/g-0s"
SBM_WT="/Users/felg/gh/smart-boot-menu/sbm-uefi-g-0s-v1"
FORGE="${ROOT}/forge/target/release/g-0s-forge"
IMG="${ROOT}/forge/target/g-0s-x86_64.img"
STUB="${ROOT}/forge/target/x86_64-unknown-uefi/release/g-0s-uefi-stub.efi"
SBM="${SBM_WT}/target/x86_64-unknown-uefi/release/sbm.efi"

usage() {
  cat <<USAGE
Usage:
  $0 --usb <mounted_fat32_esp_dir>
      Stage BOOTX64.EFI (sbm.efi), G-0S-STUB-X64.EFI, signed G-0S.IMG,
      and one-shot sbm_trial_once.json onto a FAT32 USB stick.

  $0 --ssh <user@host> [--esp /boot/efi] [--reboot]
      Stage G-0S-STUB-X64.EFI, signed G-0S.IMG, and one-shot sbm_trial_once.json
      onto a remote x86_64 HIL machine's ESP. Does NOT reboot unless --reboot is passed.
USAGE
  exit 2
}

[[ $# -ge 2 ]] || usage

for f in "${FORGE}" "${IMG}" "${STUB}"; do
  if [[ ! -f "${f}" ]]; then
    echo "Missing artifact ${f}; run '${FORGE} test --tier 0' first." >&2
    exit 1
  fi
done

PUBKEY="$("${FORGE}" pubkey)"
TRIAL_JSON="$(cat <<JSON
{"schema_version":"g-0s.trial.v1","img_path":"\\\\EFI\\\\G-0S\\\\G-0S.IMG","stub_path":"\\\\EFI\\\\G-0S\\\\G-0S-STUB-X64.EFI","pinned_pubkey_hex":"${PUBKEY}","watchdog_timeout_s":15}
JSON
)"

case "$1" in
  --usb)
    ESP="$2"
    [[ -d "${ESP}" ]] || { echo "ERROR: ${ESP} is not a mounted directory" >&2; exit 1; }
    [[ -f "${SBM}" ]] || { echo "ERROR: missing ${SBM}" >&2; exit 1; }
    mkdir -p "${ESP}/EFI/BOOT" "${ESP}/EFI/SBM" "${ESP}/EFI/G-0S"
    cp "${SBM}" "${ESP}/EFI/BOOT/BOOTX64.EFI"
    cp "${STUB}" "${ESP}/EFI/G-0S/G-0S-STUB-X64.EFI"
    cp "${IMG}" "${ESP}/EFI/G-0S/G-0S.IMG"
    printf '%s\n' "${TRIAL_JSON}" > "${ESP}/EFI/SBM/sbm_trial_once.json"
    sync
    echo "Staged x86_64 Tier 4 USB ESP at ${ESP}:"
    ls -lh "${ESP}/EFI/BOOT/BOOTX64.EFI" "${ESP}/EFI/G-0S/G-0S-STUB-X64.EFI" "${ESP}/EFI/G-0S/G-0S.IMG" "${ESP}/EFI/SBM/sbm_trial_once.json"
    echo "Boot the x86_64 laptop from this USB. sbm-uefi will clear sbm_trial_once.json BEFORE jumping to g-0s."
    ;;
  --ssh)
    HOST="$2"
    shift 2
    ESP="/boot/efi"
    DO_REBOOT=0
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --esp) ESP="$2"; shift 2 ;;
        --reboot) DO_REBOOT=1; shift ;;
        *) usage ;;
      esac
    done
    TMP_TRIAL="$(mktemp)"
    printf '%s\n' "${TRIAL_JSON}" > "${TMP_TRIAL}"
    scp "${STUB}" "${IMG}" "${TMP_TRIAL}" "${HOST}:/tmp/"
    rm -f "${TMP_TRIAL}"
    TMP_BASE="$(basename "${TMP_TRIAL}")"
    ssh "${HOST}" "sudo mkdir -p ${ESP}/EFI/G-0S ${ESP}/EFI/SBM && sudo cp /tmp/g-0s-uefi-stub.efi ${ESP}/EFI/G-0S/G-0S-STUB-X64.EFI && sudo cp /tmp/g-0s-x86_64.img ${ESP}/EFI/G-0S/G-0S.IMG && sudo cp /tmp/${TMP_BASE} ${ESP}/EFI/SBM/sbm_trial_once.json && sudo sync"
    echo "Staged signed g-0s-x86_64.img + one-shot sbm_trial_once.json on ${HOST}:${ESP}."
    if [[ "${DO_REBOOT}" -eq 1 ]]; then
      echo "Triggering reboot on ${HOST} (hardware WDT 15s + pre-jump trial clear active)..."
      ssh "${HOST}" "sudo systemctl reboot"
    else
      echo "Not rebooting automatically. When ready, run: ssh ${HOST} 'sudo systemctl reboot'"
    fi
    ;;
  *)
    usage
    ;;
esac
