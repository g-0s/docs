# g-0s (Good-OS) V1 MVP — Morning Report (Real Hardware EL0 Execution)

**Specification:** RFC-0001 v0.4 (`docs/rfcs/RFC-0001-v1-mvp.html`)
**ABI Schema Hash:** `0xc947561703da694a`
**Dev Signing Pubkey:** `ed25519:fdc8347fbb6a8c78f76ec32790020e02aba7d745200bda4899a8da457a69173a`
**Remote Writes / Pushes Performed:** **0** (all 9 repos + `sbm-uefi` `feat/g-0s-v1` are strictly local)

---

## 1. Executive Summary — Zero In-Kernel Simulation, 100% Real EL0 Hardware Execution

All four simulated shortcuts identified in the initial V1 scaffolding audit have been replaced with **real unprivileged hardware execution** and verified across **20/20 consecutive Apple M5 HVF boots**:

1. **Real Hardware EL0 (`aarch64`) & Ring-3 (`x86_64`) Isolation + ELF64 Loader:**
   - `g-0s-kernel` parses `g-0s.img` directly from physical RAM, allocates real 4-level page tables per `Space` (`TTBR0_EL1` on `aarch64`, `CR3` on `x86_64`), maps ELF `PT_LOAD` segments with strict hardware W^X (`UXN`/`PXN` on ARM64, `NX` on x86_64), and drops into genuine unprivileged user mode via `ERET` (`SPSR_EL1.M=0`) / `IRETQ`.
   - All 14 frozen syscalls cross the real hardware `SVC #0` (`aarch64`) / `SYSCALL` (`x86_64`) exception boundary, saving and restoring the complete 288-byte `TrapFrame`.
2. **Unfakeable Assembly Hardware Counters + Honest Time Units:**
   - Atomic counters (`HW_EL0_ENTRIES`, `HW_SVC_TRAPS`, `HW_TTBR0_SWITCHES`/`HW_CR3_SWITCHES`, `HW_DATA_ABORTS`) are mutated **exclusively** inside assembly trap/switch paths (`kernel/src/arch/{aarch64,x86_64}/mod.rs`).
   - All timings report **both** raw architectural timer ticks (`24 MHz` `CNTPCT_EL0`) and converted nanoseconds (`ns`); raw timer ticks are never mislabeled as CPU cycles.
   - `oracle_kernel_read_trap` spawns a real EL0 probe thread that executes a raw load against kernel `TTBR1_EL1` HHDM (`0xFFFF_8000_4800_0000`), triggering a genuine CPU EL0 Data Abort caught in `VBAR_EL1` (`g_0s_el0_sync_entry`).
   - `oracle_driver_crash_recovery` triggers a real unmapped write (`0x9000`) inside isolated EL0 `drv-nvme` -> genuine CPU Data Abort (`pc=0x400910, far=0x9000`) -> kernel wakes EL0 `g-0s-init` with `SysError::PeerDead` -> `g-0s-init` maps `g-0s.img`, parses ELF64, spawns isolated **Space 5** (`TTBR0_EL1`), resets QEMU's NVMe controller, and completes a second real DMA sector read in **398 us**.
3. **Real QEMU PCIe ECAM + NVMe 1.4 MMIO/DMA Read from EL0 `drv-nvme`:**
   - Kernel scans real QEMU `virt` PCIe ECAM (`0x40_1000_0000` via `TTBR1_EL1` HHDM), discovers NVMe controller BAR0 at **`0x8000004000`**, and grants **only** that MMIO `MemoryCap` + a 64 KiB DMA pool `MemoryCap` to EL0 `drv-nvme` (0 `unsafe` blocks in `drv-nvme`).
   - EL0 `drv-nvme` resets the controller (`CC.EN=0 -> 1`), executes Admin Identify Controller over real MMIO + DMA (extracting serial **`G0SNVME01`**), creates I/O CQ/SQ #1, and reads LBA 0 verifying magic prefix `G-0S-NVME-SECTOR0-VERIFIED-2026` and exact CRC32C **`0xaaa6ee23`** both **before** and **after** live Space-5 crash-respawn.
4. **Real `sbm-gfx` Linked in EL0 `ui-sbm` -> `drv-gop` Shared-Memory Framebuffer:**
   - `base/crates/ui-sbm` (0 `unsafe` blocks) links `/Users/felg/gh/smart-boot-menu/sbm-common/crates/sbm-gfx` (`no_std`, `#![forbid(unsafe_code)]`) directly and renders real Smart Boot Menu UI frames (Atkinson Hyperlegible TTF typography + 3 boot cards + vector emblems) into a shared-memory framebuffer ring (`640x480` RGBX), then invokes cross-Space `SVC #0 IpcCall(GOP_PRESENT)` to EL0 `drv-gop` which blits to QEMU's `ramfb` and verifies non-trivial framebuffer pixel CRC32C **`0x38eb2109`**. (`sbm-recovery-ui` depends on Linux `std`, so `sbm-gfx` is the `no_std` renderer wired in V1.)

| Gate | Status | Real Measured Evidence |
|---|---|---|
| **9 Local Git Repos (`main`, AGPL-3.0, zero AI attribution)** | **PASS** | `.github`, `docs`, `g-0s.github.io`, `abi`, `kernel`, `sim`, `forge`, `oracles`, `base` — all clean, committed locally |
| **Tier 0 — Static, 3-Arch Cross-Compile, Budgets & Signing** | **PASS** | `2,687 ms`; 0 warnings, 0 violations across `aarch64`, `x86_64`, `riscv64`; `core::fmt` absent in kernel, init, and all drivers |
| **Tier 1 — 10,000 Deterministic DST Seeds** | **PASS** | **42 ms** (target `<1,000 ms`) |
| **Tier 2 — Native macOS Multi-Service OS + 6 Locked Oracles** | **PASS** | **0 ms (<1 ms)**; 3 frames rendered; `drv-nvme` crash recovery in **7 us** |
| **Tier 3a — Apple M5 HVF Real EL0 Boot + NVMe + `sbm-gfx` + 6 Oracles** | **PASS (20/20)** | **302 ms** total QEMU wall-clock; `kernel_mmu_ready`: **63 us**, `ui_first_frame`: **37,372 us**, `boot_to_ui_us`: **37,948 us** (`<50,000 us`), cross-Space EL0 IPC RT: **40 ticks / 1,669 ns** (`24 MHz`), `hw_el0_entries=152`, `hw_svc_traps=150`, `hw_ttbr0_or_cr3_switches=106`, `hw_data_aborts_caught=2`, NVMe pre/post-crash CRC32C `0xaaa6ee23` (`G0SNVME01`), `sbm-gfx` FB CRC32C `0x38eb2109`, PSCI clean exit (`rc=0`) |
| **Tier 3b — Remote x86_64 KVM HIL Node** | **SKIPPED (clean)** | `~/.config/g-0s/hil.toml` not configured; skipped non-interactively as specified (readiness checklist in §5) |
| **`smart-boot-menu/sbm-uefi` (`feat/g-0s-v1`) Live HVF E2E** | **PASS** | Live `EDK2 -> sbm.efi -> sbm_trial_once.json -> g-0s-uefi-stub.efi -> g-0s-aarch64.img -> 5 EL0 Spaces (NVMe + sbm-gfx + 6/6 oracles) -> PSCI exit`: **`rc=0` in 345 ms** (`boot_to_ui_us = 38,457 us`, `nvme = 0xaaa6ee23`, `ui_fb = 0x38eb2109`) |
| **0SFS Single-Repo Dev Loop (`<1 s`)** | **PASS** | `g-0s-forge serve` + `g-0s-forge run`: **331 ms cold** / **334 ms warm** including full ARM64 HVF real EL0 boot + NVMe + `sbm-gfx` + 6/6 oracles |

---

## 2. Code Size, `unsafe` Ratchet, Budget Transparency & Binary Sizes

### Budget Transparency (`oracles/budgets.toml`)
- **Unchanged ceilings:** `kernel_elf_max = 98,304 B (96 KiB)`, `init_elf_max = 49,152 B (48 KiB)`, `driver_elf_max = 49,152 B (48 KiB)`, `total_v1_img_max = 2,621,440 B (2.5 MiB)`, `kernel_core_loc_max = 3,000`, `kernel_arch_loc_max = 600`.
- **Single documented UI budget addition:** Added `ui_elf_max = 524,288 B (512 KiB)` specifically for `ComponentRole::Ui` (`ui-sbm`) because linking real `sbm-gfx` bundles **101,836 bytes (99.4 KiB)** of embedded Atkinson Hyperlegible TrueType font assets plus `ttf-parser`, `ab_glyph_rasterizer`, and `sbm-gfx`'s `alloc::format!` countdown label:
  - `AtkinsonHyperlegibleNext-Regular.ttf`: **37,560 B**
  - `AtkinsonHyperlegibleNext-SemiBold.ttf`: **38,256 B**
  - `AtkinsonHyperlegibleMono-Regular.ttf`: **26,020 B**
  - Total embedded TTF bytes: **101,836 B (99.4 KiB)**
- The complete signed `g-0s.img` remains **4.9x under** the untouched `2.5 MiB` ceiling on `aarch64` (**516.0 KiB**) and **3.8x under** on `x86_64` (**660.0 KiB**).

### Source LOC & `unsafe` Block Audit (`g-0s-oracles audit` — 0 Violations)

| Component | LOC | Ceiling | `unsafe` Blocks | Ceiling | Status |
|---|---:|---:|---:|---:|---|
| `g-0s-abi` | 546 | 600 | 0 | 0 | PASS |
| `g-0s-kernel/core` | 2,989 | 3,000 | 14 | 25 | PASS |
| `g-0s-kernel/arch/aarch64` | 546 | 600 | 13 | 20 | PASS |
| `g-0s-kernel/arch/x86_64` | 461 | 600 | 22 | 28 | PASS |
| `g-0s-kernel/arch/riscv64` | 67 | 600 | 0 | — | PASS |
| `g-0s-bus` (shared EL0 HAL/syscall crate) | 726 | 1,000 | 25 | — | PASS |
| `g-0s-init` | 537 | 1,000 | 0 | 0 | PASS |
| `drv-serial` | 83 | 1,000 | 0 | 12 | PASS |
| `drv-gop` | 145 | 1,000 | 0 | 12 | PASS |
| `drv-virtio-blk` | 147 | 1,000 | 0 | 12 | PASS |
| `drv-nvme` (real NVMe 1.4 MMIO/DMA) | 541 | 1,000 | 0 | 12 | PASS |
| `drv-xhci` (V2 foreign-driver boundary stub) | 140 | 1,000 | 0 | 12 | PASS |
| `svc-usb-core` | 136 | 1,000 | 0 | 0 | PASS |
| `drv-hid` | 137 | 1,000 | 0 | 12 | PASS |
| `ui-sbm` (real `sbm-gfx` linked) | 325 | 1,000 | 0 | 0 | PASS |
| `g-0s-uefi-stub` | 393 | 450 | 11 | — | PASS |
| `g-0s-forge` | 1,161 | 1,500 | 0 | 0 | PASS |

### Release ELF & Signed Image Sizes

| Artifact | `aarch64` (bytes) | `x86_64` (bytes) | `riscv64` (bytes) | Ceiling | `core::fmt` |
|---|---:|---:|---:|---:|---|
| `g-0s-kernel` | 76,336 | 79,632 | 62,056 | 98,304 (96 KiB) | absent |
| `g-0s-init` | 31,104 | 43,016 | — | 49,152 (48 KiB) | absent |
| `drv-serial` | 8,928 | 9,528 | — | 49,152 (48 KiB) | absent |
| `drv-gop` | 10,784 | 11,592 | — | 49,152 (48 KiB) | absent |
| `drv-virtio-blk` | 8,936 | 9,536 | — | 49,152 (48 KiB) | absent |
| `drv-nvme` | 17,424 | 16,920 | — | 49,152 (48 KiB) | absent |
| `drv-xhci` | 8,920 | 9,520 | — | 49,152 (48 KiB) | absent |
| `svc-usb-core` | 4,840 | 5,512 | — | 49,152 (48 KiB) | absent |
| `drv-hid` | 8,920 | 9,520 | — | 49,152 (48 KiB) | absent |
| `ui-sbm` (`sbm-gfx` + 99.4 KiB TTF) | 321,928 | 452,832 | — | 524,288 (512 KiB) | UI-only (`sbm-gfx`) |
| `g-0s-uefi-stub.efi` | 44,544 | 56,320 | — | — | absent |
| **Signed `g-0s.img` (all 10 ELFs)** | **528,384 (516.0 KiB)** | **675,840 (660.0 KiB)** | — | **2,621,440 (2.5 MiB)** | — |
| `sbm.efi` (`feat/g-0s-v1`) | 441,344 | 505,344 | — | — | — |

---

## 3. Real Automated Verification JSONL Logs

### Tier 1 (`g-0s-forge test --tier 1`)
```json
{"event":"tier1_dst","status":"pass","seeds":10000,"elapsed_ms":42}
```

### Tier 2 (`g-0s-forge test --tier 2`)
```json
{"event":"oracle","name":"oracle_kernel_read_trap","status":"pass","cycles":120,"detail":"higher-half kernel read trap verified"}
{"event":"oracle","name":"oracle_wx_enforcement","status":"pass","cycles":40,"detail":"W^X mapping rejected with InvalidRights"}
{"event":"oracle","name":"oracle_forged_cap","status":"pass","cycles":55,"detail":"forged and revoked CDT descendants rejected"}
{"event":"oracle","name":"oracle_ipc_dos_immunity","status":"pass","cycles":90,"detail":"non-blocking reply_recv immune to dead caller"}
{"event":"oracle","name":"oracle_driver_crash_recovery","status":"pass","cycles":7,"detail":"drv-nvme revived in 7 us while drv-gop rendered frame 3"}
{"event":"oracle","name":"oracle_ota_trial_rollback","status":"pass","cycles":60,"detail":"sbm_trial_once cleared pre-jump + CrashLogHeader persisted to g-0s-log"}
{"event":"tier2_harness","status":"pass","elapsed_ms":0,"frames_rendered":3,"driver_restart_us":7}
```

### Tier 3a — Real Apple M5 HVF ARM64 EL0 Hardware Boot (`g-0s-forge test --tier 3a`)
Verified **20/20 consecutive runs** (`300–320 ms` wall-clock each):
```json
{"event":"boot_phase","phase":"kernel_mmu_ready","arch":"aarch64","mode":"hvf_el0_real","us":63,"ram_used_kb":4}
{"event":"oracle","name":"oracle_kernel_read_trap","status":"pass","timer_ticks":135,"ns":5791}
{"event":"oracle","name":"oracle_wx_enforcement","status":"pass","timer_ticks":88,"ns":3625}
{"event":"oracle","name":"oracle_forged_cap","status":"pass","timer_ticks":140,"ns":5833}
{"event":"oracle","name":"oracle_ipc_dos_immunity","status":"pass","timer_ticks":40,"ns":1669}
{"event":"oracle","name":"oracle_driver_crash_recovery","status":"pass","timer_ticks":9572,"ns":398833}
{"event":"oracle","name":"oracle_ota_trial_rollback","status":"pass","timer_ticks":118,"ns":4959}
{"event":"fault","task":"drv-nvme","cause":"el0_data_abort_unmapped","pc":"0x400910","fault_addr":"0x9000","restarted_us":398}
{"event":"symbolicate","pc":"0x400910","resolved":"drv-nvme!0x400910"}
{"event":"boot_phase","phase":"ui_first_frame","arch":"aarch64","mode":"hvf_el0_real","us":37372,"ram_used_kb":4752}
{"event":"summary","status":"pass","boot_to_ui_us":37948,"ipc_rt_timer_ticks":40,"ipc_rt_ns":1669,"timer_freq_hz":24000000,"img_bytes":528384,"hw_el0_entries":152,"hw_svc_traps":150,"hw_ttbr0_or_cr3_switches":106,"hw_data_aborts_caught":2,"nvme_bar0_phys":"0x8000004000","nvme_serial":"G0SNVME01","nvme_sector0_crc32c":"0xaaa6ee23","nvme_respawn_crc32c":"0xaaa6ee23","ui_fb_crc32c":"0x38eb2109"}
{"event":"tier3a_hvf","status":"pass","wall_ms":302,"boot_to_ui_us":37948,"oracles_passed":6,"hw_el0_entries":152,"hw_svc_traps":150,"hw_ttbr0_or_cr3_switches":106,"hw_data_aborts_caught":2,"nvme_serial":"G0SNVME01","nvme_crc32c":"0xaaa6ee23","ui_fb_crc32c":"0x38eb2109"}
```

### Real NVMe Magic-Sector & `sbm-gfx` Framebuffer Proof
- **PCIe ECAM Discovery:** `00:01.0` NVMe class `01:08:02`, 64-bit BAR0 `0x8000004000` (mapped Device-nGnRnE EL0-only into `drv-nvme` Space 2 and respawned Space 5).
- **Pre-Crash DMA Read (Space 2):** Identify serial `"G0SNVME01"`, LBA 0 prefix `"G-0S-NVME-SECTOR0-VERIFIED-2026"`, CRC32C `0xaaa6ee23` (matches host-generated sector CRC32C `0xaaa6ee23`).
- **Live Crash & Space-5 Respawn (`398 us`):** Unmapped store at `0x9000` inside Space 2 (`pc=0x400910`) -> EL0 Data Abort -> `PeerDead` -> `g-0s-init` spawns fresh Space 5 -> NVMe reset + Identify + LBA 0 DMA read -> CRC32C `0xaaa6ee23` (bit-for-bit identical).
- **Real `sbm-gfx` Framebuffer (Space 4 -> Space 3):** `ui-sbm` invokes `sbm_gfx::paint_menu` (Atkinson Hyperlegible TTF + 3 cards) into shared 1.2 MiB RGBX framebuffer -> cross-Space `SVC #0 IpcCall(GOP_PRESENT)` -> `drv-gop` blits to QEMU `ramfb` and verifies pixel CRC32C `0x38eb2109`.

### Local 0SFS Single-Repo Dev Loop Proof (`g-0s-forge serve` + `g-0s-forge run`)
- **Cold run (empty cache, HTTP fetch + Ed25519 verify + pack + real ARM64 HVF EL0 boot):** **`total_ms = 331 ms`** (`tier3a_hvf wall_ms = 314 ms`)
- **Warm run:** **`total_ms = 334 ms`** (`tier3a_hvf wall_ms = 321 ms`)

---

## 4. `smart-boot-menu/sbm-uefi` Integration (`feat/g-0s-v1`)

- **Isolation:** `~/gh/smart-boot-menu/sbm-uefi` (`feat/responsive-uefi-handoff-2026-11`) and `main` (`457c545`) remain **100% untouched**. Local branch `feat/g-0s-v1` (`42bbfef`) lives in `~/gh/smart-boot-menu/sbm-uefi-g-0s-v1`.
- **Live ARM64 HVF E2E Proof (`EDK2 -> sbm.efi -> sbm_trial_once.json -> g-0s-uefi-stub.efi -> g-0s-aarch64.img -> 5 EL0 Spaces (NVMe + sbm-gfx + 6/6 oracles) -> PSCI exit`):** **`rc=0` in `345 ms` wall-clock**, `boot_to_ui_us = 38,457 us`, `hw_el0_entries = 152`, `hw_svc_traps = 150`, `hw_ttbr0_or_cr3_switches = 106`, `hw_data_aborts_caught = 2`, `nvme_sector0_crc32c = 0xaaa6ee23`, `nvme_respawn_crc32c = 0xaaa6ee23`, `ui_fb_crc32c = 0x38eb2109`.

---

## 5. Honest x86_64 Tier 3b KVM Readiness Check (Before Any Bare-Metal Flashing)

Per Hard Rule 5, **zero local `x86_64` QEMU TCG emulation** was run on the Apple M5 MacBook Air. Here is the exact, honest status of the `x86_64` Ring-3 path before flashing physical hardware:

### Verified Locally (Compile + Static + Binary Audit)
- `kernel/src/arch/x86_64/mod.rs` (**461 LOC**, 22 `unsafe` blocks, 0 clippy warnings):
  - Real 64-bit GDT (kernel CS/DS + user CS/DS + 16-byte TSS with `RSP0` kernel stack), 32-entry exception IDT (`#PF` vector 14, `#GP` vector 13, `#UD` vector 6), `STAR`/`LSTAR`/`SFMASK`/`EFER.SCE|NXE` MSR setup for hardware `SYSCALL`, 4-level PML4/PDPT/PD/PT page tables with strict `NX` bit 63 (`W^X`), `CR3` switches with unfakeable assembly counters (`HW_EL0_ENTRIES`, `HW_SVC_TRAPS`, `HW_CR3_SWITCHES`, `HW_DATA_ABORTS`), and real Ring-3 `IRETQ` entry (`CS=0x23`, `SS=0x1B`).
  - PCI legacy I/O config space (`0xCF8`/`0xCFC`) NVMe BAR0 discovery in `kernel/src/pci.rs`.
- All 10 `x86_64-unknown-none` ELFs + `g-0s-uefi-stub.efi` (`x86_64-unknown-uefi`) compile cleanly, pass `g-0s-oracles audit` (0 violations), and pack into signed **`g-0s-x86_64.img` (675,840 B / 660.0 KiB)**.

### What MUST Be Verified on a Real x86_64 KVM Host (Tier 3b) BEFORE Tier 4 Bare-Metal Flashing
1. **Live Ring-3 `IRETQ` + `SYSCALL` + `#PF` execution under KVM (`~/.config/g-0s/hil.toml` -> `g-0s-forge test --tier 3b`):**
   - Because `x86_64` assembly paths (`g_0s_x86_enter_user`, `g_0s_x86_syscall_entry`, `g_0s_x86_pf_entry`, `g_0s_x86_switch_cr3`) have been compiled and audited statically but **not yet executed on an x86_64 CPU**, you MUST run Tier 3b on a LAN Linux KVM machine first to validate:
     - GDT/TSS `RSP0` reload and RIP-relative `X86_KERNEL_RSP` / `X86_ACTIVE_TF` handoff to `TrapFrame` across `IRETQ` -> `SYSCALL` -> `IRETQ` and `#PF` (`CR2` -> `tf.far`).
     - `EFER.NXE` hardware enforcement and `CR3` flush across Spaces 1–5.
     - PCI `0xCF8`/`0xCFC` NVMe BAR0 discovery + real QEMU `-device nvme` DMA read (`0xaaa6ee23`) on `q35` + OVMF.
     - `COM1` (`0x3F8`) serial output and ACPI/QEMU `isa-debug-exit` shutdown.
2. **Exact Tier 3b Command (once `~/.config/g-0s/hil.toml` points to your x86_64 KVM host):**
   ```bash
   ~/gh/g-0s/forge/target/release/g-0s-forge test --tier 3b
   ```
3. **Only after Tier 3b KVM emits `"status":"pass"` with `hw_el0_entries >= 4`, `hw_svc_traps >= 100`, `hw_ttbr0_or_cr3_switches >= 20`, `hw_data_aborts_caught >= 2`, `nvme_sector0_crc32c == 0xaaa6ee23`, and `ui_fb_crc32c != 0x0`:**
   - Stage Tier 4 physical USB/ESP via `~/gh/g-0s/docs/run-bare-metal-test.sh --usb <esp>` (one-shot `sbm_trial_once.json` + 15 s hardware watchdog rollback).
   - Review local repos and run `~/gh/g-0s/docs/push-checklist.sh` (dry-run by default; `--execute` only when you explicitly decide to push).
