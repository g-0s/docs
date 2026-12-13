# g-0s Documentation

Specifications, living RFCs, verification runbooks, and deployment checklists for g-0s (Good-OS).

## Living RFC Index

- [`rfcs/RFC-0001-v1-mvp.html`](rfcs/RFC-0001-v1-mvp.html) — **RFC-0001:** V1 MVP Implementation Specification (frozen ABI v0.1, capability microkernel, real EL0/Ring-3 isolation, 6 locked oracles, SBM takeover)
- [`rfcs/RFC-0002-v2-platform-driver-host.html`](rfcs/RFC-0002-v2-platform-driver-host.html) — **RFC-0002:** V2 Platform & Foreign Driver Hosting Architecture (mandatory IOMMU/`svc-iommu`, `VmCap` per-device Linux/GKI micro-compartments, Windows UMDF 2.0/Treble/DriverKit shims, DRM Native Context + `GpuBufDesc` zero-copy spine)
- [`rfcs/RFC-0003-v2-app-compat.html`](rfcs/RFC-0003-v2-app-compat.html) — **RFC-0003:** V2 Layered Application Compatibility Architecture (`sys_restricted_enter`, `sys_wait_many`, `compat-linux`, `compat-win10`, `compat-android`, Phase-3 scoped `compat-macos`, optional `compat-isa`)

## Reports & Deployment Scripts

- [`MORNING_REPORT.md`](MORNING_REPORT.md) — Verification telemetry, LOC/unsafe/size audits, and Tier 3b readiness checklist (§5)
- [`push-checklist.sh`](push-checklist.sh) — Reviewed script for publishing repositories (dry-run by default)
- [`run-bare-metal-test.sh`](run-bare-metal-test.sh) — Tier 4 bare-metal `x86_64` USB/SSH trial stager (one-shot `sbm_trial_once.json` + 15 s hardware watchdog rollback)

## V2 Verification Gates

Run the V2 deterministic simulation and IOMMU policy suite (`sim` V2 DST + `svc-iommu` parsers/policy) via `g-0s-forge test --tier 1-v2`, and run real ARM64 HVF hardware verification via `--tier 3a` (which verifies both all 6 V1 EL0 hardware oracles and live EL0 `hw_v2_syscalls`):

```bash
~/gh/g-0s/forge/target/release/g-0s-forge test --tier 1-v2
~/gh/g-0s/forge/target/release/g-0s-forge test --tier 3a
```

## Tier 3b x86_64 KVM Verification Runbook

Before staging any Tier 4 bare-metal `x86_64` hardware test, run the automated Tier 3b remote KVM gate against a LAN Linux KVM host (zero local `x86_64` TCG emulation on Apple Silicon).

1. Configure `~/.config/g-0s/hil.toml` with passwordless SSH access (`BatchMode=yes`):
   ```toml
   host = "user@x86-kvm-host"
   ```
2. Build signed artifacts (`--tier 0`) and run the full Tier 3b KVM parity suite (Q35 + KVM + OVMF + `ramfb` + `isa-debug-exit` + 1 MiB magic-sector NVMe disk):
   ```bash
   ~/gh/g-0s/forge/target/release/g-0s-forge test --tier 0
   ~/gh/g-0s/forge/target/release/g-0s-forge test --tier 3b
   ```
   You can also pass a one-off host override without editing `hil.toml`:
   ```bash
   ~/gh/g-0s/forge/target/release/g-0s-forge test --tier 3b --remote user@x86-kvm-host
   ```
3. **Pass criteria enforced automatically by `g-0s-forge test --tier 3b`:**
   - `"event":"tier3b_kvm","status":"pass"` with `oracles_passed == 6`
   - Real Ring-3 hardware counters: `hw_el0_entries >= 4`, `hw_svc_traps >= 100`, `hw_ttbr0_or_cr3_switches >= 20`, `hw_data_aborts_caught >= 2`
   - Real NVMe DMA verification: `nvme_serial == "G0SNVME01"` with matching pre- and post-crash `nvme_sector0_crc32c` (`0xaaa6ee23`)
   - Non-zero `ui_fb_crc32c` and `boot_to_ui_us <= 50000`
   - When `~/.config/g-0s/hil.toml` is absent or unreachable non-interactively, `--tier 3b` skips cleanly with exit code `0`.
