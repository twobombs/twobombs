🏠 Home of `ThereminQ - QuantumOPS` ⚛️ Cloud ☁️ Native Toolbox ⚒️ Quantum Workloads 👷 Visualisations 🖼️

<img width="1016" height="443" alt="Screenshot from 2026-01-01 15-36-30" src="https://github.com/user-attachments/assets/b5c8d613-5dac-484a-baef-0032dfd8e484" />

# ThereminQ: Horizontally Scaled Quantum Circuit Simulation, Post-Quantum Infrastructure and Local Ai Tooling on Commodity OpenCL Hardware

**Aryan Jacques Blaauw** ([ORCID 0000-0002-5657-7824](https://orcid.org/0000-0002-5657-7824))
Independent researcher, `twobombs`

*Status report, revision of 27 December 2026. Covers repository activity from 1 August 2026 to 27 December 2026, with December SOTA results drawn from [`thereminq-examples`](https://github.com/twobombs/thereminq-examples/tree/main).*

---

## Abstract

ThereminQ is a containerised research stack for exact and approximate quantum circuit simulation built on the OpenCL-accelerated Qrack / PyQrack simulator [[1]](#ref-1), alongside post-quantum cryptography (PQC) infrastructure and fully local agentic Ai tooling. Its working thesis is that quantum workloads scale more practically *horizontally*—as modular patches joined at seams—than *vertically* as one monolithic state vector.

This report summarises the project's state after the August to December 2026 cycle. All GPU acceleration targets OpenCL and Vulkan; CUDA is not required.

### Modular Architectures & Device Digital Twins

- **IBM Nighthawk & Ghost Loom:** A consolidated 20,000+ line simulation tool that reproduces IBM Nighthawk random-circuit-sampling releases bit for bit [[6]](#ref-6), extends them to multi-chip "cloverfield" models of the announced 520-qubit Nighthawk r3 and two-chip 1,040-qubit system [[7]](#ref-7), and formalises the **Ghost Loom** architecture (Replica Ghost Loom, Gauge-Fixed Mean-Field Ghost Loom, and Heavy-Edge `QrackBridge`) with a universal quadratic cut-load law `F ≈ exp(-0.108 x²)`.
- **Infleqtion Sqale Neutral-Atom Twin:** A 100k-shot validated 80-physical / 30-logical-qubit digital twin [[14]](#ref-14), extended via `architecture/squal` to **800 physical / 300 logical qubits** across 1D chains and 2D grids.

### Algorithmic Frontiers & Scaling Benchmarks

- **LR-QAOA & Modular FC Scaling:** Cross-platform 5Q–156Q benchmarking (exact light-cone, ACE, and `PyQrackIsing`), plus **Modular FC LR-QAOA** reaching 93Q `p=5` on a single 40 GiB A100 at `r = 0.9005` (`5.0×` shot-matched `Helios-1`) [[9]](#ref-9), [[10]](#ref-10).
- **Block-Wise AQFT:** Tiled ACE, Ghost Loom, and `QrackBridge` implementations scaling to **8,192 qubits** on a single L4 GPU (`371.77 q/GiB`, `264.3×` dense statevector) [[12]](#ref-12).
- **Scrambling & Oracle Sketching:** Symmetry-sector trapped-ion **U(1) OTOCs** up to 64Q [[13]](#ref-13) and circuit-level **quantum oracle sketching** (Boolean, state sketching, LS-SVM, and PCA) [[11]](#ref-11).

### Lattice-Gauge Emulation, Virtual Devices & Lean 4 Verification

- **Kitaev Z₂ Stellarator:** A 1,080-site lattice-gauge emulation of a W7-X-like stellarator partitioned across 40 × 27-qubit manifolds.
- **Virtual Holographic Devices:** Formalised **ER-GATE** and **CHRONO-FOLD** testbeds; together with the stellarator, all three carry machine-checked **Lean 4** certificates (zero `sorry`).

### Post-Quantum Infrastructure & Local Ai Stack

- **ThereminQ-PQC:** The Wallfacer PQC enclave and a dual-stack ML-DSA web-ingress migration kit verified by 138 automated checks.
- **HoloQubed & Autoresearch:** A geometric sparse-inference engine with a PyQrack execution path, and a local-only recursive self-improvement research pipeline.

**Keywords:** quantum circuit simulation, Automatic Circuit Elision, Ghost Loom, modular quantum architectures, IBM Nighthawk, random circuit sampling, LR-QAOA, AQFT, Sqale neutral atoms, U(1) OTOC, Kitaev model, Lean 4, post-quantum cryptography, ML-DSA, sparse inference, OpenCL

---

## 1. Introduction

Classical simulation of a quantum circuit with *n* qubits costs 2ⁿ amplitudes in the dense case. Qrack's ACE backend (`QrackAceBackend`) instead partitions a register into patches with long-range "seams", trading exactness at the seams for memory that grows with patch size rather than register size [[1]](#ref-1). ThereminQ uses this as a laboratory for the question hardware vendors face as well: how much fidelity is lost, and where, when a device is built from linked modules rather than one die.

| Research question | Where it is studied | Section |
|---|---|---|
| How faithfully can patched (ACE) simulation reproduce published hardware experiments? | `thereminq-examples/devices/released/nighthawk` | 3.1 |
| What does a link between chips cost, and how does it grow with hop count? | `thereminq-examples/devices/announced/nighthawk-r3`, `architecture/ghostloom` | 3.2 |
| Can a physically motivated lattice-gauge model be split into small exact manifolds and repaired at the seams? | `thereminq-examples/devices/announced/stellarator` | 3.3 |
| How do exact light-cone, ACE, gauge-fixed Ghost Loom, and Heavy-Edge `QrackBridge` perform on LR-QAOA and dense complete graphs? | `thereminq-examples/algorithms/lr-qaoa`, `algorithms/lr-qaoa-fc` | 3.4 |
| How wide can approximate QFT scale under tiled ACE, Ghost Loom, and `QrackBridge` before hitting memory ceilings? | `thereminq-examples/algorithms/aqft` | 3.5 |
| How accurately can neutral-atom logical IQP circuits be twinned at 80q and scaled toward 800q? | `thereminq-examples/devices/released/squale80`, `architecture/squal` | 3.6 |
| When do charge-sector solvers and oracle sketching outperform monolithic statevectors or patching? | `thereminq-examples/algorithms/qecho`, `algorithms/qos` | 3.7 |
| Can virtual holographic device specifications and chronology bounds be kernel-checked in Lean 4? | `thereminq-examples/devices/virtual/stargate`, `devices/virtual/timemachine` | 3.8 |
| What does a practical migration to NIST PQC primitives look like for an existing site or enclave? | `thereminq-pqc` | 3.9 |
| Can quantum-inspired geometry reduce the work of dense LLM inference? | `thereminq-holoqubed` | 3.10 |
| Can a research pipeline run entirely on local, metered hardware? | `thereminq-autoresearch` | 3.11 |

---

## 2. System Architecture

### 2.1 Components

Every component lives in its own repository and is built as one or more container images by this repository's Docker-in-Docker build system (Section 6).

| Repository | Role | Last commit | Commits since 2026-08-01 | State |
|---|---|---|---|---|
| [`thereminq-examples`](https://github.com/twobombs/thereminq-examples) | Algorithms, applications, patch architectures and device studies | 2026-12-27 | 505 | Active, primary research output |
| [`thereminq-autoresearch`](https://github.com/twobombs/thereminq-autoresearch) | Local multi-tier agentic research pipeline (RSI variant) | 2026-12-14 | 202 | Active |
| [`thereminq-desktop`](https://github.com/twobombs/thereminq-desktop) | XFCE VDI base image, Mesa Rusticl / Vulkan GPU stack, ARM64 build | 2026-12-17 | 71 | Maintained |
| [`thereminq-tensors`](https://github.com/twobombs/thereminq-tensors) | Quantum VDI images (PyQrack, Qiskit, Cirq, Mitiq), `:jupyter` workspace | 2026-12-17 | 33 | Maintained |
| [`thereminq-llama`](https://github.com/twobombs/thereminq-llama) | `llama.cpp` images with QC data and agent runtimes | 2026-09-21 | 29 | Maintained |
| [`thereminq-pqc`](https://github.com/twobombs/thereminq-pqc) | Wallfacer PQC enclave, paper QR key-roll, PQC web ingress | 2026-12-22 | 33 | Active |
| [`thereminq-holoqubed`](https://github.com/twobombs/thereminq-holoqubed) | Sparse holographic / geometric Ai inference engine | 2026-11-11 | 8 | Active |
| [`twobombs`](https://github.com/twobombs/twobombs) | Build system for all images | 2026-12-15 | 12 | Maintained |
| [`thereminq-hpc`](https://github.com/twobombs/thereminq-hpc) | HPC QC package: OpenCL (pocl), CUDA, Qiskit, AWS Braket backends | 2026-02-24 | 0 | Stable |
| [`thereminq-classiq`](https://github.com/twobombs/thereminq-classiq) | Classiq integration, Sycamore-56 material | 2026-01-10 | 0 | Stable |
| [`thereminq-bonsai`](https://github.com/twobombs/thereminq-bonsai) | Bonsai visualisation for `ThereminQ-Classic` | 2026-01-10 | 0 | Legacy |
| [`thereminq`](https://github.com/twobombs/thereminq) | Original ThereminQ stack | 2026-01-17 | 0 | Legacy |

*This December 2026 revision updates Section 3 results from `thereminq-examples`; Sections 3.9–3.12 retain their November 2026 summaries.*

Models used by the Ai images are pulled at build and run time from the [ThereminQ Hugging Face organisation](https://huggingface.co/Twobombs), in some cases modified or quantised for their purpose.

### 2.2 Hardware and backend policy

| Item | Policy |
|---|---|
| Accelerator API | OpenCL (Mesa Rusticl, pocl, clvk) and Vulkan; no CUDA dependency in current work |
| Reference host | multi-die AMD Radeon Pro V340 (8 GB per die) on a many-core EPYC host; Google Colab L4 and A100 (40 GB / 80 GB) for notebooks |
| Sizing | memory budgets read from detected RAM / VRAM at run time, not hard-coded card footprints |
| Ai workloads | local only, containerised, resource- and egress-metered; no agentic cloud instances |

---

## 3. Results and Status

### 3.1 Exact-reference studies of IBM Nighthawk

[`devices/released/nighthawk/`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/nighthawk) rebuilds the circuits of the 61-qubit `ibm_phoenix` random-circuit-sampling release [[6]](#ref-6) and runs them under exact and ACE backends. Each sub-folder carries `METHODOLOGY.md` and `RESULTS.md` (experiments E1 to E34, results as of 28 October 2026).

| Sub-folder | Focus |
|---|---|
| [`rcs-nighthawk`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/nighthawk/rcs-nighthawk) | mirror, patched, full and forward XEB; first cloverfield and loom |
| [`vqe-nighthawk`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/nighthawk/vqe-nighthawk) | VQE on two-patch ACE ladders, 16 to 28 qubits |
| [`ghz-nighthawk`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/nighthawk/ghz-nighthawk) | chip-wide GHZ fidelity, Walsh-echo (anti-OTOC) crosstalk refocusing for Shor order finding |
| [`shrs-nighthawk`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/nighthawk/shrs-nighthawk) | Shor order finding and Shor's 9-qubit code across seams |
| [`dual-nighthawk`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/nighthawk/dual-nighthawk) | dual-chip maps, QrackBridge benchmark, 3D graphs |
| [`erepr-nighthawk`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/nighthawk/erepr-nighthawk) | traversable-wormhole Hamiltonian on two chips joined by the loom |
| [`bro-nighthawk`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/nighthawk/bro-nighthawk) | Doped Clifford Sampling XEB toolkit for IBM's verifiable-fidelity experiment [[2]](#ref-2), [[3]](#ref-3) |

**Table 1.** Selected measured results (source: `RESULTS.md` of the sub-folders).

| Experiment | Result |
|---|---|
| E1, E2: release reproduction | all released circuits regenerated identically (angles within 10⁻⁹ rad); hardware XEB reproduced within 0.05 σ per (K, d) |
| E3: patch placement, n = 27, d = 8 | XEB 0.008 with device placement, 0.321 with tiled placement |
| E7, E8: 61 qubits, three patches | 2.3 × the device's fidelity at d = 4 to 6, 1/160 at d = 20 |
| E9: seam cost | about 0.025 per replica coupler per cycle; two patches outperform three at 49 qubits |
| E11: two patches, 61 qubits | level with the device at d = 4 to 6 on its own circuits |
| E18: mirror Hamming-weight signal, 16 to 57 qubits | 0.95 to 1.11 × the reference model at d = 4 to 6 from 36 to 57 qubits |
| E19: VQE across a seam, 16 to 28 qubits | optimised angles transfer (88 % to 99.7 % of the correlation energy); the seam acts as local dephasing and never undershoots E₀ |
| E21: GHZ units vs seam distance | F = 1.000 at distance ≥ 1 from a seam qubit; 0.77 with one seam CX, 0.43 with two |
| E24: seam error correction | replica repetition code restores every unit held by one simulator to the exact reference |
| E31: loom as a hard cut | every GHZ unit across a hard cut sits at the separable bound 0.50, confirming no hidden coherence crosses the loom |
| E32: QrackBridge instead of the loom | exact at `max_bonds` = 6; below demand it carries `max_bonds` whole units per circuit |

Shot-based XEB, Quantum Volume and postselection are treated as observables with known limitations [[4]](#ref-4), [[5]](#ref-5); following the analysis in E16, the mirror Hamming-weight signal is the primary observable for the ACE ladder.

### 3.2 Consolidated tool and multi-chip Nighthawk r3 models

[`devices/announced/nighthawk-r3/`](https://github.com/twobombs/thereminq-examples/tree/main/devices/announced/nighthawk-r3) merges all of Section 3.1 (except the DCS toolkit) into one entry point, `nighthawk_qrack.py`, with a Colab notebook ([open in Colab](https://colab.research.google.com/github/twobombs/thereminq-examples/blob/main/devices/announced/nighthawk-r3/nighthawk_qrack_colab.ipynb)).

| Property | Value |
|---|---|
| Size | 20,680 lines; five command groups (`main`, `ghz`, `field`, `erepr`, `lab`) |
| Backends | `QrackSimulator`, `QrackAceBackend`, `QrackBridge`; OpenCL or CPU |
| Self-tests | `selftest` 14/14, `ghz selftest` 20/20, `field selftest` 15/15, `lab --selftest` 10/10 |
| Inter-chip models | ghost loom, mean-field loom, hard cut, QrackBridge |

**Table 2.** Device presets aligned to IBM's stated roadmap (IBM newsroom 11 Nov 2026; [[7]](#ref-7)).

| Preset | Qubits | Represents |
|---|---|---|
| `r2` | 120 | Nighthawk r2, one chip |
| `r1x2` | 240 | IBM's two-chip r1 l-coupler demonstration (4 l-couplers) |
| `r3` | 520 | Nighthawk r3, one chip; lattice inferred as 20 × 26 from IBM's 2,034 physical qubits |
| `r3t` | 520 | r3 as four tiles woven by the loom, same 994 couplers |
| `r3x2` | 1,040 | two r3 chips, 10 l-couplers: the system planned for 2027 |
| `r3x2s` | 240 | `r3x2` scaled to 120-qubit chips for small hosts |
| `clover6`, `clover12` | 720, 1,440 | hypothetical six- and twelve-chiplet fields (not IBM devices) |

**Table 3.** Quantum NUMA: Bell-pair cost between chips on a six-chip field (`lab --bell`).

| Topology | l-couplers | Mean / max hops | CX per pair | Pairs readable in an end chip |
|---|---|---|---|---|
| grid | 7 | 1.67 / 3 | 6.7 | 7 of 15 |
| ring | 6 | 1.80 / 3 | 7.5 | 6 of 15 |
| wheel (all-to-all) | 15 | 1.00 / 1 | 1.0 | 15 of 15 |

With IBM's measured r1 distant-CZ fidelity and an assumed 0.3 % per on-chip CX, estimated pair survival is about 0.95 at one hop, 0.83 at two and 0.73 at three. Single-hop all-to-all chip connectivity removes the multi-hop penalty; the planned two-chip r3 system corresponds to the one-hop row.

**Table 4.** `clover6` measured on CPU (mean loom, Hamming signal 1 - 2h).

| Depth | Woven links | Links cut |
|---|---|---|
| 4 | 0.730 | 0.843 |
| 6 | 0.419 | 0.631 |
| 8 | 0.219 | 0.422 |

**Ghost Loom architecture.** [`architecture/ghostloom/`](https://github.com/twobombs/thereminq-examples/tree/main/architecture/ghostloom) and [`devices/announced/nighthawk-r3/docs/`](https://github.com/twobombs/thereminq-examples/tree/main/devices/announced/nighthawk-r3/docs) (two bundled PDF reports/preprints and a five-example unified selector/test suite) formalise two complementary seam tracks: *Original Replica Ghost Loom* for sparse 2D multi-chip layouts (`r3t` 520Q, `clover6` 720Q, `r3x2t` 1,040Q with ACE) and *Gauge-Fixed Mean-Field Ghost Loom + Heavy-Edge `QrackBridge`* for dense complete graphs (`K_N`, Section 3.4). Across 15 measured L4 and A100 80G GPU runs, Hamming signal obeys a universal quadratic cut-load law, `F ≈ exp(-0.108 x²)` with `x = (seam ebits + loom ebits) / N_q` (RMS log-error `0.14` vs. `0.67` linear); on `r3t`, internal ACE seams carry ~96% of cut load and Ghost Loom links carry ~4%. 3D face-to-face stacking (`--stack`) cuts per-chip VRAM and runtime by ~66% (`1.3–1.8 GiB` down to `~0.6 GiB/chip` on `r3x2s`). Replica Ghost Loom retains a steady `+0.05` cross-link block-fidelity (`F₈`) lift over Mean-Field Loom and hard cuts, and reproduces ER=EPR mutual information `I_PT = 0.24103` vs. `0.24107` exact (mean-field collapses to `0.00172`).

**Status.** Until IBM publishes architectural, topological and performance figures for r3, the r3 presets test circuit mechanics, not device function. A NaN in `QrackAceBackend` with error detection enabled beyond about four cycles is open upstream; runs use `--no-ace-error-detection` meanwhile. Virtual ER=EPR and holographic timefold devices (`ER-GATE` and `CHRONO-FOLD`) are summarised in Section 3.8.

### 3.3 Kitaev Z₂ stellarator on 40 × 27-qubit manifolds

[`devices/announced/stellarator/`](https://github.com/twobombs/thereminq-examples/tree/main/devices/announced/stellarator) maps a five-field-period, W7-X-like helias geometry onto a 3-valent, 3-edge-colourable Kitaev lattice [[8]](#ref-8) and decomposes it into dense 27-qubit PyQrack blocks (1 GiB each in `complex64`), repaired at the seams by Gaussian entanglement-Hamiltonian terms.

| Quantity | Value |
|---|---|
| Sites / bonds | 1,080 / 1,620 over 5 nested flux shells |
| Manifolds | 40 × 27 qubits, 4 canonical block types under D₅ symmetry |
| Ground energy, true minimum flux sector (Candidate H) | E₀ / site = -0.7731725623 |
| Edge Majorana zero modes | 2, bulk gap 0.211, 95.4 % weight on the two outer shells |
| Validation rungs F1 to F4 (16 q to 1,080 q) | pass; full machine kick error 1.4 % vs 109.2 % uncoupled |
| Cat-entangler seams | teleported circuit exact on `complex128` (RMS 2.2 × 10⁻¹⁴) |
| Lean 4 certificate | `Lean v4.37.0-rc1` + Mathlib ([`Main.lean`](https://github.com/twobombs/thereminq-examples/blob/main/devices/announced/stellarator/Main.lean), [`README_Lean.md`](https://github.com/twobombs/thereminq-examples/blob/main/devices/announced/stellarator/README_Lean.md)): lattice, colouring, partition and resource lemmas; headline theorem `Stellarator.modular_kitaev_stellarator`, no `sorry` |

**Status.** Exploratory. The lattice and resource facts are machine-checked; the stellarator-physics interpretation (Shafranov shift, MHD limit and related criteria) is a model mapping, and the directory README marks its text as generated and unreviewed.

### 3.4 LR-QAOA cross-platform QPU benchmarking and modular FC scaling (5Q–156Q)

[`algorithms/lr-qaoa/`](https://github.com/twobombs/thereminq-examples/tree/main/algorithms/lr-qaoa) and [`algorithms/lr-qaoa-fc/`](https://github.com/twobombs/thereminq-examples/tree/main/algorithms/lr-qaoa-fc) benchmark Linear Ramp QAOA [[9]](#ref-9), [[10]](#ref-10) across exact light-cone, ACE, gauge-fixed Mean-Field Ghost Loom, Heavy-Edge `QrackBridge`, and classical `PyQrackIsing` backends, with bundled PDF reports in `Docs/` and `docs/`.

- **Cross-platform suite (`algorithms/lr-qaoa`):** Exact `QrackSimulator` matches `complex128` NumPy and 1,000-shot `qasm_simulator` on `5Q 1D` and `15Q FC`. The per-edge causal light-cone engine agrees with full statevector to `6.31 × 10⁻⁸` (`1D 100Q` exact through `p = 9`, `r = 0.8906` on A100; Heavy-Hex `p = 3` mean `0.7683` vs. Table 2 `0.7668` across `Eagle-r3` 127Q, `Heron-r1` 133Q, and `Heron-r2` 156Q, plus `nighthawk-r1` 120Q). Patched `QrackAceBackend` executes `1D 100Q` through `p = 10` (`r = 0.8083`, `r_eff = 0.6011`, zero timeouts); `region_grow` Heavy-Hex partitioning lowers `Heron-r2` 156Q seam cut fraction to `0.182`, and `FC 35Q` reaches `r_eff = 0.0182` vs. `ibm_boston` `0.004`. Classical `PyQrackIsing` (`spin_glass_solver` + `bls_refine`, CPU path in commit `908bbe3`) solves `FC 56Q` exactly (`669.3 / 669.3`, `r = 1.0000`) in `3.02 ms` (`~99,305×` est. speedup vs. `H2-1`) and `FC 93Q` (`1762.7 / 1775.4`, `r = 0.9928`) in `8.89 ms` (`~67,484×` vs. `Helios-1`).
- **Upstream dataset audit:** `quantinuum_helios_1/93_FC.npy` evaluates to `r = 0.8747, r_eff = 0.0486` (vs. `0.884 / 0.089` in paper text/Table 1); `ibm_boston/156_HEw1.npy` and `ibm_miami/120_NL.npy` ran at `Δ = 0.75` rather than `1.0`.
- **Modular FC track (`algorithms/lr-qaoa-fc`, 40 GiB A100 commit `22269dd`):** Unpinned dense `K_N` states satisfy `⟨Z_j⟩ ≡ 0` under global `X⊗N` symmetry, collapsing naive mean-field to zero. Pinning the highest weighted-degree hub `Z_{q₀} = +1` (exact `ΔC = 0` gauge fix) breaks this annihilation; weight-aware Spectral + Kernighan-Lin partitioning (`max_weight_kl`) captures `1.4×–1.6×` more Hamiltonian weight inside patches than edge count alone, joined to 4-way edge triage, 1-bond CP `R_ZZ` synthesis, and 64-bit wide-shot `QrackBridge` sampling (`0/640` mismatches on 40Q). Unit suite `18/18` PASS, `109` deduplicated rows exported, and anti-cheating Gates A–D all PASS (`15Q FC`, `Δ = 0.63`: sign-flip control `max r_eff = -0.8917`, KL lift `+0.01749`, Ghost Loom lift `+0.02284`).

**Table 5.** Verified `lr-qaoa-fc` Mode 1 (`fc_loom_fwd`, `Δ = 0.20`, 1,000 shots) vs. Quantinuum QPU anchors (`H2-1` 8 shots: `r = 0.8718, r_eff = 0.0793`; `Helios-1` 10 shots: `r = 0.8747, r_eff = 0.0486`).

| Instance | Partition | Backend | `p` | `r_fac` | `r_shots` | `r_eff` (1k) | `r_eff_qpu` (Matched) | Wall Time |
|---|---|---|---:|---:|---:|---:|---|---:|
| `56Q` | `4×14Q` | CPU | 3 | `0.8734` | `0.8738` | `0.2622` | `0.0938` | `3.96 s` |
| `56Q` | `2×28Q` | A100 flat | 3 | `0.8860` | `0.8853` | `0.3294` | `0.1764` (`2.2× H2-1`) | `19.83 s` |
| `56Q` | `2×28Q` | A100 flat | 5 | `0.8982` | `0.8979` | `0.4031` | `0.2669` (`3.4× H2-1`) | `27.18 s` |
| `93Q` | `6×16Q` | CPU | 3 | `0.8833` | `0.8832` | `0.2053` | `0.1130` | `9.17 s` |
| `93Q` | `29-29-29-5Q` | A100 flat | 3 | `0.8908` | `0.8915` | `0.2620` | `0.1764` | `77.80 s` |
| `93Q` | `29-29-29-5Q` | A100 flat | 5 | `0.8991` | `0.8992` | `0.3141` | `0.2345` | `109.92 s` |
| `93Q` | `30-30-30-2Q` | A100 `QPager` | 3 | `0.8915` | `0.8916` | `0.2622` | `0.1766` (`3.6× Helios-1`) | `160.59 s` |
| `93Q` | `30-30-30-2Q` | A100 `QPager` | 5 | `0.8999` | `0.9005` | `0.3229` | `0.2443` (`5.0× Helios-1`) | `229.30 s` |

- **Heavy-Edge `QrackBridge` ROI boundary (Phase 3):** Full bridging converges to exact `K=1` on `6Q` (`|diff| = 1.11 × 10⁻⁴`, zero truncations) and yields `> 3σ` lifts on `15Q 3×5Q` (`+0.0549`) and `20Q 2×10Q` (`+0.0331`). On uniform dense `56Q 3×19Q`, bridging `B ≤ 6` of `1,008` cross-patch edges falls inside 1,000-shot variance while costing `79–176 s` vs. `3.28 s` unbridged — wider KL patches dominate on uniform `K_N`, whereas heavy-edge bridging targets modular/clustered graphs.

### 3.5 Block-wise Approximate QFT and 8,192-qubit density frontier

[`algorithms/aqft/`](https://github.com/twobombs/thereminq-examples/tree/main/algorithms/aqft) implements optimal block-wise AQFT [[12]](#ref-12) across `AQFTAceEngine`, `AQFTGhostLoomEngine`, and `AQFTBridgeEngine` (`31/31` unit tests; `13/13` exact Lemma III.1 validation checks with `virtual_pi=True`; adaptive Choi `|F̃₅,₂⟩` post-selection `+0.0519` fidelity gain).

- **3-way scaling (`n = 20..128, b = 4..12`, 105 tasks, 11 workers):** Completed in `198.7 s` on Colab A100-40GB (`19f883a`) and `104.0 s` on L4 (`24d91e6`, **`7.41×` parallel speedup**).
- **Cross-seam entangled Bell-pair audit (`n = 12, b = 4`, A100, `hierarchy_passed=True`):** `MAE(pZ)` drops monotonically from `7.693 × 10⁻²` (`ace`) → `3.291 × 10⁻³` (`loom_ghost_2b`) → `1.080 × 10⁻⁴` (`loom_ghost_3b`) → `3.013 × 10⁻⁵` (`bridge_b1`) → **`3.594 × 10⁻⁶`** (`bridge_b4`, zero truncations).

**Table 6.** Verified Colab L4 8,192-qubit AQFT density frontier (`commit 24d91e6`, `22.56 GiB` available VRAM, 40 tasks in `60.9 s`, `7.06×` speedup).

| Backend | `max_n` | `acc_n` | `q/GiB` Avail VRAM | `q/GiB` Used VRAM | Gain vs. Dense SV | `ms/q` at `max_n` | Peak VRAM (MiB) |
|---|---:|---:|---:|---:|---:|---:|---:|
| `dense_sv` (theoretical) | 31 | 31 | `1.41` | — | `1.0×` | — | — |
| `ace` (capped at `512`) | 512 | 0 | `23.24` | `2,818.8` | `16.5×` | `10.233` | `186.0` |
| `ghost_loom` | **8,192** | **8,192** | **`371.77`** | **`45,100.0`** | **`264.3×`** | `1.560` | `188.0` |
| `qrack_bridge` | **8,192** | **8,192** | **`371.77`** | **`45,100.0`** | **`264.3×`** | **`1.300`** | `186.0` |

### 3.6 Neutral-atom logical IQP digital twin (`Sqale 80`) and 800-qubit scaling (`Squal`)

[`devices/released/squale80/`](https://github.com/twobombs/thereminq-examples/tree/main/devices/released/squale80) builds a calibrated digital twin of the Infleqtion Sqale 80-physical / 30-logical-qubit neutral-atom processor [[14]](#ref-14), and [`architecture/squal/`](https://github.com/twobombs/thereminq-examples/tree/main/architecture/squal) extends the engine to `B = 10..100` (`800` physical / `300` logical qubits) across 1D chains, ladders, and 2D grids.

**Table 7.** Full-scale Sqale-80 Colab validation (`10k` State-Prep, `10k` Mortgage QUBO, `100,000` HGS shots, `commit fdebc5e`) vs. published hardware targets [[14]](#ref-14).

| Experiment / Metric | PyQrack Digital Twin | Sqale Experimental Target |
|---|---|---|
| State-Prep 80-atom survival | `23.2%` | `23.5(7)%` |
| State-Prep `\|+++⟩_L` / `\|-++⟩_L` | `91.2%` / `4.6%` | `91.8(9)%` / `4.0(5)%` |
| HGS 1-block parity pass (all-80 alive) | `58.5%` | `57.8(1)%` |
| HGS recovered `r=10` NL-XEB | `6.6% [4.5, 9.2]` | `6.8% [4.6, 9.6]` |
| Mortgage QUBO strict NL-XEB | `59.2%` | `64.3% [29.7, 104.2]` |
| Tesseract `[[16,6,4]]` `K_X` gain | `38.1×` | `33×` |

- **Sliding-window sweep (`8–28q`, 10k shots/window, A100-40GB, `0dd3c1b`):** Physics observables stay invariant across `12–28q` (`58.4%–58.8%` 1-block pass), while L1-resident `12q` (`32 KB` fp32) sustains **`317.6 shots/s`** on 12 CPU workers (`2.9×` faster than `16q`, `10.7×` faster than `28q`, and `~30×` faster than pure OpenCL GPU on 80-MCM small windows).
- **Phase 7 extensions (10k HGS shots each):** Correlation deconvolution reproduces Sqale's `1.80×` joint-to-independent pass ratio (`1.74×` calibrated vs. `0.95×` uncoupled); flagged `X̄₀` FT state prep suppresses `|-++⟩_L` **`13.0×`** (`4.62% → 0.36%`) and lifts `|+++⟩_L` to `96.1%`; delayed-erasure filtering lifts NL-XEB from `7.8%` to `17.9%` (`20.6%` MCR-only).
- **80→800q scaling (`architecture/squal`, 4-vCPU VM ablations):** Frozen Sqale-80 telemetry imposes three scaling walls at `B = 100` (`800` physical / `300` logical qubits): vacuum loss (`~2.8 × 10⁻¹¹`), parity (`~1.9 × 10⁻²⁴`), and non-FT prep (`~1.9 × 10⁻⁴`). Removing atom loss lifts clean yield by **`+16.9` orders of magnitude** (`log₁₀ Y: -38.01 → -21.13`); adding FT prep lifts the non-CCZ witness from `0.767 → 0.857` at constant `~3.2–4.3 ms/shot/block`. Exact trajectories hit **`100%` `fp32` underflow** (`< 2⁻¹²⁶`) by `B = 40` (`120` logical qubits) versus `0` underflows in `float64` log-space (deterministic 2-block overlap `0.99999985`). A 2D `10×10` **800-physical / 300-logical-qubit** grid executed under `qrack_bridge` Mode B in `8.28 s` (`10` shots, `0.5 MB` peak worker RAM, witness `0.806`, discarded Schmidt weight `5.625`, legacy NL-XEB disabled).

### 3.7 Symmetry-sector scrambling (`U(1)` OTOCs) and quantum oracle sketching

- **Trapped-ion & Nighthawk `U(1)` OTOCs ([`algorithms/qecho/`](https://github.com/twobombs/thereminq-examples/tree/main/algorithms/qecho), [[13]](#ref-13), `12/12` selftests, `7/7` graph/schema tests):** Sparse `U(1)` charge-sector solver with wire-gauge recovery reproduces BlueQubit Zenodo `N = 34` `complex128` benchmarks to `1.55 × 10⁻⁹` and evaluates 64-qubit Helios (`N64_t14_seed11685`, 3,421 `u3` + 1,683 `rzz`) calibration tails on CPU (`0.05–5.13 s`), confirming hole-sector dynamics have not yet reached the asymptotic plateau at `t = 14`. Causal light-cone pruning removes `41.1%` of `R_ZZ` gates at `N = 64, t = 14` (`< 10⁻⁵` error); `Z₄` phase-mask dephasing + charge postselection + leave-one-out tail calibration cuts leakage MAE **`3.2×`** (`0.1606 → 0.0498`). On `d = 5` expanders (`χ_min ≈ 1.4 × 10⁶`) naive patching truncates coherences, whereas on dual-chip Nighthawk (`N = 12, t = 8`) `Ghost Loom (hops=2)` lowers MAE **`47.3×`** vs. hard cut (`0.8482 → 0.0179`) and 1-bond CP `QrackBridge` achieves `MAE = 0.0294`; on 61q `ibm_phoenix` (`t = 12`, 6 tiles, `w ≤ 14`), `Ghost Loom` and `loom_mean` recover cross-seam scrambling where hard cut locks at `+1.0000`.
- **Quantum oracle sketching ([`algorithms/qos/`](https://github.com/twobombs/thereminq-examples/tree/main/algorithms/qos), [[11]](#ref-11), `11/11` + `10/10` CPU/OpenCL selftests):** Reproduces Boolean oracle sketching (`(π²/2) N/M` expected-unitary error; single-realisation diamond error `~√(N/M)`, confirming fresh samples per query are mandatory) and vector-agnostic state sketching (`≈ 1.3 N/M`, Thm D.25). A 20-qubit circuit-level sparse block-encoding pipeline reproduces ridge LS-SVM (`cos = 0.9997` exact; `0.93–0.97` sketched at `2.3×10⁸–9.4×10⁸` samples over 631 queries) and PCA (`0.99997` exact; `0.94–0.99` sketched at `4.3×10⁷–6.9×10⁸` samples). Across patches, bond demand equals cut Schmidt rank (low-rank `bilinear:r` needs `r` bonds and bond truncation denoises sampling error `0.98` vs. `0.93–0.95` exact; random, Forrelation, and RHT states require full rank); flags over-optimistic `QrackBridge.fidelity_estimate` (`0.94` reported vs. `0.10–0.16` measured) and verifies `QRACK_OCL_SYNC=1` restores `0.999999` fidelity on `pocl`.

### 3.8 Kernel-checked virtual holographic devices (`ER-GATE` and `CHRONO-FOLD`)

- **ER-GATE ([`devices/virtual/stargate/`](https://github.com/twobombs/thereminq-examples/tree/main/devices/virtual/stargate)):** Extends the ER=EPR virtual specification with free-probability resolvent diagnostics (`16` checks), a Tier-2/Tier-3 requirements review (exact finite-parity Page leak floor `I_∞ ≈ (3/ln 2) 2^{-N/2}` and `N ≥ 20` winding threshold for Lykken's `V^b`), and a core-only **Lean 4.36.0** certificate ([`README-stargate-lean.md`](https://github.com/twobombs/thereminq-examples/blob/main/devices/virtual/stargate/README-stargate-lean.md), no Mathlib, no `sorry`, no `native_decide`) verifying the split Jordan-Wigner encoding for all `N`, Model 1 commutation, budget tables, and `tier1_infeasible` (payload `≥ 1` forces TFD CX `> 10,000`).
- **CHRONO-FOLD ([`devices/virtual/timemachine/`](https://github.com/twobombs/thereminq-examples/tree/main/devices/virtual/timemachine)):** Virtual holographic timefold and blueshift apparatus (`18/18` PyQrack selftests in `14.5 s` CPU) covering Susskind's forgotten-measurement lunch protocol (`I = 0.99999 → 0.0274 → 0.99977` timefold recovery), Rindler-blueshifted shockwave rescue (`0.24107` for `μ < 0` vs. `0.10021` for `μ > 0` / `0.0299` unboosted), fast `O(N 2ⁿ)` Walsh-Hadamard size-winding (`r = 0.9677`), `P-CTC` hindsight metrology (`F_cond = 44.40`, net `p_post F_cond ≤ 1`), Yoshida-Kitaev 2-pair Grover retro-decoder (`p_yk = 0.730`, `F_avg = 0.7956`), 288-qubit BB `[[144,12,12]]` QEC (`p_L = 0.000` at `p = 10⁻³`), and `AdS₅ × S⁵` LLM Pauli chronology protection (`0` CTCs for unitary superstar vs. `74` CTC points when overpacked), plus a core-only **Lean 4.36.0** certificate ([`README-timemachine-lean.md`](https://github.com/twobombs/thereminq-examples/blob/main/devices/virtual/timemachine/README-timemachine-lean.md), `10` headline theorems, zero `sorry`).

**Status.** Exploratory theoretical benchmark testbeds. Circuit identities, resource budgets, and chronology bounds are automated or kernel-checked; bulk-gravity interpretations are model mappings.

### 3.9 Post-quantum infrastructure: ThereminQ-PQC

[`thereminq-pqc`](https://github.com/twobombs/thereminq-pqc) targets OpenSSL 3.5 on Debian 13 with ML-DSA, ML-KEM, SLH-DSA and Classic McEliece (via Rosenpass).

| Deliverable | Content | Verification |
|---|---|---|
| [Wallfacer enclave](https://github.com/twobombs/thereminq-pqc/tree/main/pqc-wallfacer) | four layers: WireGuard + Rosenpass dark perimeter, offline ML-DSA-87 PKI, fail-closed artifact and GGUF signature checks, semantic LLM gatekeeper; 8 container images | 29 gatekeeper unit tests |
| [Paper QR key-roll](https://github.com/twobombs/thereminq-pqc/blob/main/pqc-wallfacer/README-paper-keyroll.md) | out-of-band A4 QR relay for PQC keys and PSKs (Base45 frames, CRC32, SHA3-256 manifest), replacing the radio layer | 15 unit and end-to-end tests |
| [PQC web ingress](https://github.com/twobombs/thereminq-pqc/tree/main/pqc-wallfacer/web-ingress) | dual-stack classical + ML-DSA certificates for nginx, Apache, edge containers and Kubernetes; readiness grader `pqc-eval` (L0 to L3), atomic config migration with rollback | 138 checks: 54 host, 33 edge, 18 Chromium 156, 33 Kubernetes |

### 3.10 Sparse and geometric inference: ThereminQ HoloQubed

[`thereminq-holoqubed`](https://github.com/twobombs/thereminq-holoqubed) explores replacing dense MLP evaluation with geometric routing. The [Atlas engine](https://github.com/twobombs/thereminq-holoqubed/tree/main/atlas-engine) builds a low-rank chart of MLP inputs and skips neurons whose pre-activation cannot plausibly become positive for a given token; it serves an OpenAI-compatible API.

| Measurement | Result |
|---|---|
| QrackBridge weight landscape, OPT-125m layer 0, 12 qubits | fidelity 1.000 and top-8 recall 100 % at 6 bonds; 0.934 / 78.1 % at 5 bonds |
| 4-bit scalar tiles, Qwen3-0.6B (`qconvert`) | perplexity 29.61, top-1 agreement 88.0 % with dense; model 1.50 GB to about 0.85 GB |
| Same with qneuron (quantum-format) gating | perplexity 29.53, top-1 agreement 84.1 % |
| One layer executed in PyQrack | 6 greedy tokens identical to emulation, max logit difference 6.1 × 10⁻⁵ |
| Unitary model (`holoqubed_unitary.py`) | natively unitary character-level sequential Born machine, OpenCL gradients; in progress |

**Status.** Prototype. Full-model PyQrack execution is estimated at about 4.7 hours per token on a 2-vCPU VM; the quantum path is a measurement instrument, not a production inference path.

### 3.11 Local agentic research: ThereminQ-Autoresearch

[`thereminq-autoresearch`](https://github.com/twobombs/thereminq-autoresearch) runs a prompt, document or repository through a swarm of local quantised models (`llama.cpp`, Vulkan) and returns a tested, executed project with a grounded write-up.

| Item | State |
|---|---|
| Current pipeline | `autoresearch-rsi-onefile.py`: two tiers (apex + workers), mechanical consolidation, recursive self-improvement of the exploration policy after Dream-RSI |
| Verification layer | grounded runs, negative controls, shortcut detection, routed findings, cross-round iteration; a metric counts only if it responds to a negative control |
| Infrastructure | six-GPU swarm launchers, VRAM-aware tier launcher, OpenAI-to-Gemini gateway for hardening runs, PyQrack MCP server |
| Latest change (Nov 2026) | Qwen 3.8 model downloads and revised `llama-server` launch parameters |

### 3.12 Container platform

| Change (Aug to Oct 2026) | Repository |
|---|---|
| Mesa Rusticl FP16 build script with Vulkan, AMD, Intel (`iris`) and nouveau / NVK support; clvk installer | `thereminq-desktop` |
| ARM64 desktop image (`Dockerfile-arm`, Ubuntu 26.04) built on-device with `proot-distro` in Termux | `thereminq-desktop`, `twobombs` |
| `:jupyter` workspace: PyQrack complex128, OR-Tools, OpenAI client, port 9931, ARM variant | `thereminq-tensors` |
| Qrack and PyQrack sources cloned into the builder | `twobombs` |
| NVIDIA Docker path deprecated | `thereminq-desktop` |

---

## 4. Other Active Lines in `thereminq-examples`

| Path | Content |
|---|---|
| [`algorithms/`](https://github.com/twobombs/thereminq-examples/tree/main/algorithms) | 23 modules (ER=EPR, HHL, Shor variants, QAOA, `lr-qaoa`, `lr-qaoa-fc`, QEC, expanded `qecho` U(1) OTOCs, `aqft`, QFT condensate, QLLM backdoor audit, `qos` oracle sketching, RCS `nn_qab`, SDRP-parameterised ZNE, VQE, VQLS) |
| [`architecture/ghostloom/`](https://github.com/twobombs/thereminq-examples/tree/main/architecture/ghostloom) | unified Ghost Loom architecture guide, bundled PDF reports, 5-example CLI selector, and automated physics invariant tests |
| [`architecture/squal/`](https://github.com/twobombs/thereminq-examples/tree/main/architecture/squal) | Sqale 80→800q scaling harness, noise ablations, `fp32`/`fp64` precision audit, and seam-stitcher calibration across 1D/ladder/2D grids |
| [`architecture/cloverleaf-fences/`](https://github.com/twobombs/thereminq-examples/tree/main/architecture/cloverleaf-fences) | distributed ACE engines, SU(2)/XYZ ground states by topology up to 4,096 qubits, K4 hyperoctagon embeddings via CP-SAT |
| [`architecture/sk-qd-early-cloverfield/`](https://github.com/twobombs/thereminq-examples/tree/main/architecture/sk-qd-early-cloverfield) | SKQD Krylov ground-state refinement for TFIM, ZeroMQ orchestrator and workers |
| [`applications/`](https://github.com/twobombs/thereminq-examples/tree/main/applications) | factoring, HPC runners, Ising / TFIM, peaked circuits, holographic tensor networks |

---

## 5. Limitations and Open Problems

| Area | Limitation |
|---|---|
| ACE seams | fidelity loss concentrates on seam units; no amplifier scales it, so zero-noise extrapolation does not recover it (E23) |
| Inter-chip links | hard-cut looms carry no coherence across chips; Ghost Loom and Heavy-Edge `QrackBridge` remain bounded by cut load `x` and `max_bonds` |
| Quantum NUMA | multi-hop links between chiplets dominate error on far chip pairs; topology, not simulation, is the open problem |
| Dense `K_N` & expanders | `QrackBridge` loses ROI on uniform dense `K_N` (`B ≤ 6` of 1,008 cross-patch edges inside 1k-shot noise) and `d = 5` expanders (`χ_min ≈ 1.4 × 10⁶`); wider KL patches or sparse symmetry-sector solvers are required |
| Bridge diagnostics & `fp32` underflow | `QrackBridge.fidelity_estimate` is over-optimistic under repeated deferred truncations (`0.94` reported vs. `0.10–0.16` measured in `qos`); exact logical trajectories underflow `fp32` (`< 2⁻¹²⁶`) by 120 logical qubits (`B = 40`), requiring `float64` log-space accounting |
| Oracle sketching QSVT cost | end-to-end `LS-SVM` / `PCA` remains dominated by `Q²` sample counts (`10⁷–10⁹` samples on 24×8 data) and column-sparsity subnormalisation |
| Neutral-atom scaling walls | frozen Sqale-80 telemetry imposes vacuum-loss (`2.8 × 10⁻¹¹`), parity (`1.9 × 10⁻²⁴`), and non-FT prep (`1.9 × 10⁻⁴`) walls at 800q; legacy NL-XEB is invalid past 1D or `B > 20` |
| Nighthawk r3 | no public topology or performance data; presets are inferred from IBM's totals |
| Upstream | `QrackAceBackend` NaN with error detection on deep circuits; OpenCL async dispatch handled by the opt-in `QRACK_OCL_SYNC` switch |
| Stellarator, HoloQubed | prototype status; physics and model-quality claims need independent review |

---

## 6. Build System and Usage

The build system is self-contained and uses Docker-in-Docker.

| File | Function |
|---|---|
| `Dockerfile` | builder image from `cruizba/ubuntu-dind` with `docker-buildx` and `git`; clones every component repository plus Qrack and PyQrack into `/build` |
| `buildall.sh` | starts a local registry and web UI, builds the `twobombs/twobombs` image, then runs each component build in its own detached container |
| `runfiles/*.sh` | per-component `docker build` logic (`thereminq-hpc.sh`, `thereminq-llama.sh`, ...) |
| `thereminq-desktop-arm.sh` | Termux / `proot-distro` build of the ARM64 desktop image |
| `publish-*.sh` | retag images from the local registry and push them to Docker Hub |

```bash
git clone https://github.com/twobombs/twobombs.git
cd twobombs
docker build --no-cache -f Dockerfile . -t twobombs/twobombs
docker run -ti --privileged --net=host twobombs/twobombs bash buildall.sh
```

| Step | Command |
|---|---|
| Monitor builds | `docker ps`, then `docker logs -f <container_name>` |
| Browse the local registry | `http://localhost` |
| Publish one component (Docker Hub credentials required) | `./publish-thereminq-tensors.sh` |

`--privileged` is required for Docker-in-Docker; `--net=host` lets the build containers share the host network.

Quick start for the research workspace:

```bash
docker run --gpus all --device=/dev/dri:/dev/dri -d twobombs/thereminq-tensors:jupyter [-m 16g --memory-swap 320g]
```

---

## How to Cite

See [`CITATION.cff`](CITATION.cff). ThereminQ builds on Qrack [[1]](#ref-1); please cite it alongside this software.

---

## References

<a id="ref-1"></a>**[1]** D. Strano, B. Bollay, A. Blaauw, N. Shammah, W. J. Zeng, and A. Mari, "Exact and approximate simulation of large quantum circuits on a single GPU," *Proc. IEEE QCE*, pp. 949-958 (2023), [arXiv:2304.14969](https://arxiv.org/abs/2304.14969).

<a id="ref-2"></a>**[2]** S. Martiel, J.-U. Chung, A. Seif, S. Ghosh, I. Hincks *et al.*, "Sampling hard circuits with verifiably high fidelity," (2026), [arXiv:2607.25941](https://arxiv.org/abs/2607.25941).

<a id="ref-3"></a>**[3]** H. Manabe, H. Gu, and F. Pan, "Classical Simulation and Design Frontiers for IBM's Doped Clifford Sampling Experiment," (2026), [arXiv:2608.13110](https://arxiv.org/abs/2608.13110).

<a id="ref-4"></a>**[4]** B. Barak, C.-N. Chou, and X. Gao, "Spoofing Linear Cross-Entropy Benchmarking in Shallow Quantum Circuits," (2020), [arXiv:2005.02421](https://arxiv.org/abs/2005.02421).

<a id="ref-5"></a>**[5]** B. Ware, A. Deshpande, D. Hangleiter, P. Niroula, B. Fefferman *et al.*, "A sharp phase transition in linear cross-entropy benchmarking," (2023), [arXiv:2305.04954](https://arxiv.org/abs/2305.04954).

<a id="ref-6"></a>**[6]** T. Sedrakyan, Y. Zhang, H. Karapetyan, J. D. Baktay, H. Gharibyan *et al.*, "Quantum computational advantage in random-circuit sampling on IBM superconducting quantum computers," (2026), [arXiv:2609.28657](https://arxiv.org/abs/2609.28657).

<a id="ref-7"></a>**[7]** IBM Quantum, l-couplers between two Nighthawk r1 chips, (2026), [arXiv:2610.29986](https://arxiv.org/abs/2610.29986); IBM newsroom, Nighthawk r3 announcement, 11 November 2026.

<a id="ref-8"></a>**[8]** A. Kitaev, "Anyons in an exactly solved model and beyond," *Annals of Physics* **321**, 2-111 (2006), [arXiv:cond-mat/0506438](https://arxiv.org/abs/cond-mat/0506438).

<a id="ref-9"></a>**[9]** J. A. Montanez-Barrera and K. Michielsen, "Towards a universal QAOA protocol: Evidence of a scaling advantage in solving some combinatorial optimization problems," (2024), [arXiv:2405.09169](https://arxiv.org/abs/2405.09169).

<a id="ref-10"></a>**[10]** J. A. Montanez-Barrera, K. Michielsen, and D. E. Bernal Neira, "Evaluating the performance of quantum processing units at large width and depth," *npj Quantum Information* **12**, 225 (2026), [arXiv:2502.06471](https://arxiv.org/abs/2502.06471).

<a id="ref-11"></a>**[11]** H. Zhao, A. Zlokapa, H. Neven, R. Babbush, J. Preskill, J. R. McClean, and H.-Y. Huang, "Exponential quantum advantage in processing massive classical data," (2026), [arXiv:2604.07639](https://arxiv.org/abs/2604.07639).

<a id="ref-12"></a>**[12]** A. A. Mele, J. Eisert, and L. Bittel, "Optimal Approximate Quantum Fourier Transform," (2026), `2612.05861v1` ([PDF copy in `thereminq-examples`](https://github.com/twobombs/thereminq-examples/blob/main/algorithms/aqft/Docs/2612.05861v1.pdf)).

<a id="ref-13"></a>**[13]** H. Gharibyan, S. Hariprakash, N. E. Sherman, C.-J. Lin, H. Karapetyan, M. Z. Mullath, L. Broers, S. Yunoki, and H. Tepanyan, "Heuristic Quantum Advantage from the Butterfly Effect: OTOCs of Charge-Conserving Circuits on a Trapped-Ion Processor," (2026), [arXiv:2612.10163](https://arxiv.org/abs/2612.10163).

<a id="ref-14"></a>**[14]** D. C. Cole, E. Novakoski, R. Rines, B. Thotakura *et al.*, "Logical IQP circuits with in-place entangling gates on a neutral atom quantum processor," (2026), [arXiv:2612.14493](https://arxiv.org/abs/2612.14493).

---

## Contact

| | |
|---|---|
| Working on | [horizontally scaled circuit simulation](https://github.com/twobombs/thereminq-examples/tree/main/devices/announced/nighthawk-r3), [post-quantum infrastructure](https://github.com/twobombs/thereminq-pqc) and [local Quantum + Ai research](https://github.com/twobombs/thereminq-autoresearch) |
| Ask me about | [Quantum Ai agents](https://github.com/twobombs/thereminq-tensors?tab=readme-ov-file#ollama-open-interpreter-agentops-stack-for-coding-solutions), [quantum chemistry](https://github.com/twobombs/thereminq-llama/tree/main) and [fast scrambling](https://youtu.be/5NhJT8rtrOM?si=T28ePIyrzEnLlbxX) for [Great Benefit of Glorious Iterations](https://youtu.be/6Y08Tt51HDQ?si=bhZs23zwc_Atm5dI) |
| Reach me | [Twitter](https://twitter.com/twobombs), [Discord](https://discord.gg/wG3gV6zP) (modern BBS) |
| Advice on ThereminQ QuantOPS QC/Ai integrations | [book a slot](https://calendar.google.com/calendar/u/0/appointments/AcZssZ0AingtQt8lYRrXClamCE3Qo5V76hKk3oibR9s=) |
| Fun fact | Twobombs is a BBS handle and derives from an [arcane exception on the AtariST](https://en.wikipedia.org/wiki/Bomb_(icon)#Atari_ST_TOS) |

[![Twobombs's GitHub stats](https://github-readme-stats.vercel.app/api?username=twobombs&theme=city_lights&show_icons=true)](https://github.com/anuraghazra/github-readme-stats)

ThereminQ is a software and hardware simulation stack made from a large number of open source projects; any and all rights belong to their respective owners. If your code resides in any of these container images and you do not want it there, please let me know.

[Code of conduct: Contributor Covenant](https://github.com/EthicalSource/contributor_covenant)
