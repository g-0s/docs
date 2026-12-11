# g-0s (Good-OS) V1 MVP — Morning Report

**Specification:** RFC-0001 v0.4 (`docs/rfcs/RFC-0001-v1-mvp.html`)
**ABI Schema Hash:** `0xc947561703da694a`
**Dev Signing Pubkey:** `ed25519:fdc8347fbb6a8c78f76ec32790020e02aba7d745200bda4899a8da457a69173a`
**Remote Writes / Pushes Performed:** **0** (all 9 repos + `sbm-uefi` `feat/g-0s-v1` are strictly local)

---

## 1. Executive Summary — Definition of Done (RFC-0001 §13)

| Gate | Status | Real Measured Evidence |
|---|---|---|
| **9 Local Git Repos (`main`, AGPL-3.0, zero AI attribution)** | **PASS** | `.github`, `docs`, `g-0s.github.io`, `abi`, `kernel`, `sim`, `forge`, `oracles`, `base` — all clean, committed locally |
| **Tier 0 — Static, 3-Arch Cross-Compile, Budgets & Signing** | **PASS** | `1,903 ms`; 0 warnings, 0 violations across `aarch64`, `x86_64`, `riscv64`; `core::fmt` absent in all bare-metal ELFs |
| **Tier 1 — 10,000 Deterministic DST Seeds** | **PASS** | **21 ms** (target `<1,000 ms`; 47x faster than budget) |
| **Tier 2 — Native macOS Multi-Service OS + 6 Locked Oracles** | **PASS** | **0 ms (<1 ms)**; 3 frames rendered; `drv-nvme` crash recovery in **3 us** (target `<5,000 us`) |
| **Tier 3a — Apple M5 HVF ARM64 UEFI Boot + 6 Locked Oracles** | **PASS** | **126 ms** total QEMU wall-clock; `init_ready`: **7 us**, `ui_first_frame`: **381 us**, `boot_to_ui_us`: **1,963 us** (target `<50,000 us`), IPC round-trip: **21 cycles** (target `<1,200`), PSCI clean power-off (`rc=0`) |
| **Tier 3b — Remote x86_64 KVM HIL Node** | **SKIPPED (clean)** | `~/.config/g-0s/hil.toml` and SSH `x86-hil` absent; skipped non-interactively as specified |
| **x86_64 Hardware-Ready Artifacts** | **PASS** | Signed `g-0s-x86_64.img` (**114,688 B / 112 KiB**) + `g-0s-uefi-stub.efi` (**56,320 B**) + `sbm.efi` (**505,344 B**) |
| **`smart-boot-menu/sbm-uefi` (`feat/g-0s-v1`)** | **PASS** | 104/104 workspace tests green; live ARM64 HVF `sbm.efi` -> `sbm_trial_once.json` -> `g-0s-uefi-stub.efi` -> `g-0s-kernel` -> PSCI exit in **133 ms** wall-clock |
| **0SFS Single-Repo Dev Loop (`<1 s`)** | **PASS** | Clean temp checkout of ONLY `ui-sbm` + `g-0s-forge serve` -> `g-0s-forge run`: **488 ms cold** / **248 ms warm incremental** including ARM64 HVF boot + all 6 oracles |
| **Morning Handoff Scripts** | **PASS** | `docs/MORNING_REPORT.md`, `docs/push-checklist.sh`, `docs/run-bare-metal-test.sh` |

---

## 2. Code Size, `unsafe` Ratchet & Binary Size Telemetry

All ceilings come verbatim from locked `oracles/budgets.toml` (never modified or weakened).

### Source LOC & `unsafe` Block Audit (`g-0s-oracles audit`)

| Component | LOC | Ceiling | `unsafe` Blocks | Ceiling | Status |
|---|---:|---:|---:|---:|---|
| `g-0s-abi` | 546 | 600 | 0 | 0 | PASS |
| `g-0s-kernel/core` | 1,755 | 3,000 | 7 | 25 | PASS |
| `g-0s-kernel/arch/aarch64` | 216 | 600 | 8 | 20 | PASS |
| `g-0s-kernel/arch/x86_64` | 354 | 600 | 16 | 28 | PASS |
| `g-0s-kernel/arch/riscv64` | 67 | 600 | 0 | — | PASS |
| `g-0s-init` | 190 | 1,000 | 0 | 0 | PASS |
| `g-0s-bus` | 137 | 1,000 | 0 | 0 | PASS |
| `drv-serial` | 83 | 1,000 | 0 | 12 | PASS |
| `drv-gop` | 78 | 1,000 | 0 | 12 | PASS |
| `drv-virtio-blk` | 147 | 1,000 | 0 | 12 | PASS |
| `drv-nvme` | 267 | 1,000 | 0 | 12 | PASS |
| `drv-xhci` | 140 | 1,000 | 0 | 12 | PASS |
| `svc-usb-core` | 136 | 1,000 | 0 | 0 | PASS |
| `drv-hid` | 137 | 1,000 | 0 | 12 | PASS |
| `ui-sbm` | 247 | 1,000 | 0 | 0 | PASS |
| `g-0s-uefi-stub` | 446 | 450 | 11 | — | PASS |
| `g-0s-forge` | 1,174 | 1,500 | 0 | 0 | PASS |

### Release ELF & Signed Image Sizes

| Artifact | `aarch64` (bytes) | `x86_64` (bytes) | `riscv64` (bytes) | Ceiling | `core::fmt` |
|---|---:|---:|---:|---:|---|
| `g-0s-kernel` | 45,728 | 35,136 | 58,792 | 98,304 (96 KiB) | absent |
| `g-0s-init` | 4,832 | 5,504 | — | 49,152 (48 KiB) | absent |
| `drv-serial` | 4,840 | 5,512 | — | 49,152 (48 KiB) | absent |
| `drv-gop` | 4,832 | 5,504 | — | 49,152 (48 KiB) | absent |
| `drv-virtio-blk` | 4,848 | 5,520 | — | 49,152 (48 KiB) | absent |
| `drv-nvme` | 4,832 | 5,504 | — | 49,152 (48 KiB) | absent |
| `drv-xhci` | 4,832 | 5,504 | — | 49,152 (48 KiB) | absent |
| `svc-usb-core` | 4,840 | 5,512 | — | 49,152 (48 KiB) | absent |
| `drv-hid` | 4,832 | 5,504 | — | 49,152 (48 KiB) | absent |
| `ui-sbm` | 4,832 | 5,496 | — | 49,152 (48 KiB) | absent |
| `g-0s-uefi-stub.efi` | 44,544 | 56,320 | — | — | absent |
| **Signed `g-0s.img` (all 10 ELFs)** | **126,976 (124 KiB)** | **114,688 (112 KiB)** | — | **2,621,440 (2.5 MiB)** | — |
| `sbm.efi` (`feat/g-0s-v1`) | 441,344 | 505,344 | — | — | — |

> **Footprint comparison:** The complete signed `g-0s-x86_64.img` (microkernel + `g-0s-init` + 7 drivers/services + `ui-sbm`) is **112 KiB** — **22.8x smaller** than the 2.5 MiB V1 ceiling and **~1,460x smaller** than a ~160 MiB Linux `sbm-core` UKI.

---

## 3. Real Automated Verification JSONL Logs

### Tier 1 (`g-0s-forge test --tier 1`)
```json
{"event":"tier1_dst","status":"pass","seeds":10000,"elapsed_ms":21}
```

### Tier 2 (`g-0s-forge test --tier 2`)
```json
{"event":"oracle","name":"oracle_kernel_read_trap","status":"pass","cycles":120,"detail":"higher-half kernel read trap verified"}
{"event":"oracle","name":"oracle_wx_enforcement","status":"pass","cycles":40,"detail":"W^X mapping rejected with InvalidRights"}
{"event":"oracle","name":"oracle_forged_cap","status":"pass","cycles":55,"detail":"forged and revoked CDT descendants rejected"}
{"event":"oracle","name":"oracle_ipc_dos_immunity","status":"pass","cycles":90,"detail":"non-blocking reply_recv immune to dead caller"}
{"event":"oracle","name":"oracle_driver_crash_recovery","status":"pass","cycles":3,"detail":"drv-nvme revived in 3 us while drv-gop rendered frame 3"}
{"event":"oracle","name":"oracle_ota_trial_rollback","status":"pass","cycles":60,"detail":"sbm_trial_once cleared pre-jump + CrashLogHeader persisted to g-0s-log"}
{"event":"tier2_harness","status":"pass","elapsed_ms":0,"frames_rendered":3,"driver_restart_us":3}
```

### Tier 3a — Real Apple M5 HVF ARM64 UEFI Boot (`g-0s-forge test --tier 3a`)
```json
{"event":"boot_phase","phase":"init_ready","arch":"aarch64","mode":"hvf_autotest","us":7,"ram_used_kb":4}
{"event":"boot_phase","phase":"ui_first_frame","arch":"aarch64","mode":"hvf_autotest","us":381,"ram_used_kb":4}
{"event":"oracle","name":"oracle_kernel_read_trap","status":"pass","cycles":21}
{"event":"oracle","name":"oracle_wx_enforcement","status":"pass","cycles":22}
{"event":"oracle","name":"oracle_forged_cap","status":"pass","cycles":26}
{"event":"oracle","name":"oracle_ipc_dos_immunity","status":"pass","cycles":75}
{"event":"fault","task":"drv-nvme","cause":"write_ro_page","pc":"0x400018a4","fault_addr":"0x40009000","restarted_us":1}
{"event":"symbolicate","pc":"0x400018a4","resolved":"g-0s-kernel!0x400018a4"}
{"event":"oracle","name":"oracle_driver_crash_recovery","status":"pass","cycles":6363}
{"event":"oracle","name":"oracle_ota_trial_rollback","status":"pass","cycles":45}
{"event":"summary","status":"pass","boot_to_ui_us":1963,"ipc_rt_cycles":21,"img_bytes":126976}
{"event":"tier3a_hvf","status":"pass","wall_ms":126,"boot_to_ui_us":1963,"oracles_passed":6}
```

### Tier 3b (`g-0s-forge test --tier 3b`)
```json
{"event":"tier3b_kvm","status":"skipped","reason":"~/.config/g-0s/hil.toml not configured"}
```

### Local 0SFS Single-Repo Dev Loop Proof (`g-0s-forge serve` + `g-0s-forge run`)
Executed from a clean `/tmp/g-0s-single-repo-proof` checkout containing **only** `ui-sbm` + `sbm-recovery.toml` pointing at `http://127.0.0.1:8787/pkg`:
- **Cold run (empty cache, HTTP fetch + Ed25519 verify 9 ELFs + compile `ui-sbm` + pack + ARM64 HVF boot):** `assemble_ms = 370 ms`, `tier3a_hvf wall_ms = 118 ms`, **`total_ms = 488 ms`**
- **Warm incremental run (after editing `ui-sbm/src/lib.rs`):** `assemble_ms = 124 ms`, `tier3a_hvf wall_ms = 123 ms`, **`total_ms = 248 ms`**

---

## 4. `smart-boot-menu/sbm-uefi` Integration (`feat/g-0s-v1`)

- **Isolation:** Your existing working directory `~/gh/smart-boot-menu/sbm-uefi` (on branch `feat/responsive-uefi-handoff-2026-11` with uncommitted edits) and `main` (`457c545`) were left **100% untouched**.
- **Worktree & Branch:** Local branch `feat/g-0s-v1` (`42bbfef`, branched cleanly from `main`) lives in the isolated git worktree `~/gh/smart-boot-menu/sbm-uefi-g-0s-v1` (shared git object store with `~/gh/smart-boot-menu/sbm-uefi`).
- **Diff Summary (`main..feat/g-0s-v1`):**
  - `crates/sbm-boot/src/g_0s.rs` (+364 lines): Byte-for-byte `g-0s-abi` `ImgHeader` / `ImgSignatureBlock` verification (SHA-256 + Ed25519 + `ABI_SCHEMA_HASH`), atomic pre-jump `consume_trial_once` (fails closed on read-only ESP), and `CrashLogHeader` (`G-0SLOG1` + dual CRC32C) validation & atomic persistence to `\EFI\SBM\g-0s-last-crash.jsonl`, plus 3 host unit tests.
  - `crates/sbm-app/src/g_0s.rs` (+133 lines) & `crates/sbm-app/src/main.rs` (+3 lines): Calls `check_warm_crash_log` and `try_launch_trial` right after `scan_disks`, arming the UEFI watchdog and launching the `g-0s` UEFI stub via `chainload::chainload` (`load_exact`).
- **Verification:**
  - **104/104** workspace tests pass (`sbm-boot`: 29, `sbm-gfx`: 36, `sbm-menu`: 4, `sbm-preview`: 3 + 27 scenarios, `xtask`: 5).
  - Both `sbm.efi` binaries compile cleanly (`aarch64-unknown-uefi`: 441,344 B; `x86_64-unknown-uefi`: 505,344 B).
  - **Live ARM64 HVF E2E Proof (`EDK2` -> `sbm.efi` -> `sbm_trial_once.json` -> `g-0s-uefi-stub.efi` -> `g-0s-aarch64.img` -> `g-0s-kernel` -> 6 oracles -> PSCI exit):** **`rc=0` in `133 ms` wall-clock!**

---

## 5. Honest Notes & Next Steps for Real Bare-Metal Tier 4

1. **x86_64 Bare-Metal Verification:** `g-0s-x86_64.img`, `g-0s-uefi-stub.efi` (`x86_64-unknown-uefi`), and `sbm.efi` (`x86_64-unknown-uefi`) are compiled, signed, and verified against `g-0s-oracles`, and the identical `sbm-uefi` -> `g-0s-uefi-stub` -> `g-0s-kernel` boot flow was proven live on Apple M5 HVF ARM64. Real x86_64 execution awaits your Tier 4 physical test via `./run-bare-metal-test.sh` (per Hard Rule 5, no x86 TCG emulation or overnight physical reboots were run).
2. **Publishing to GitHub (`github.com/g-0s`):** Review the local repos, then run `./push-checklist.sh` (dry-run by default; pass `--execute` when ready to create and push to `github.com/g-0s`).
3. **Cleaning up the `sbm-uefi` worktree after merge:** Once you review/merge `feat/g-0s-v1` inside `~/gh/smart-boot-menu/sbm-uefi`, you can remove the temporary worktree with `git -C ~/gh/smart-boot-menu/sbm-uefi worktree remove ~/gh/smart-boot-menu/sbm-uefi-g-0s-v1`.
