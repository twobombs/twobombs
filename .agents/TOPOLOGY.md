# ThereminQ Stack -- Inter-Repository Topology & Contracts

> **Scope:** Machine-readable architecture map of edges, container lineage, volume boundaries, device environment variables, and artifact schemas across the ThereminQ stack.
> **Rule:** Never infer cross-repo wiring by scanning sibling directories when a contract is defined here. If an edge is listed under **Explicit Non-Edges**, do not attempt it.

---

## 1. Repository Roles & Mutability

| Repository | Layer | Mutability | Primary Runtime Role |
| :--- | :--- | :--- | :--- |
| `twobombs` | Meta / CI | Active | DinD image builder, stack manifests, `.agents/` contract root |
| `thereminq-desktop` | Base Runtime | Active | Ubuntu + Mesa Rusticl (OpenCL) + RADV/NVK (Vulkan) base & VDI layers |
| `thereminq-tensors` | Quantum Compute | Active | PyQrack, PyQrackIsing, Qiskit, Cirq, Mitiq execution containers (`:jupyter`, `:agent`) |
| `thereminq-llama` | Local Inference | Active | `llama.cpp` (Vulkan/OpenCL) `llama-server` endpoints and GGUF serving |
| `thereminq-holoqubed` | Sparse / Attention | Active | FP32 complex `.holo` sparse dictionaries, OpenCL SpMV kernels, `atlas-engine` |
| `thereminq-examples` | Workloads / Twins | Active | Quantum benchmarks, hardware digital twins, selftests, plots, `METHODOLOGY.md`/`RESULTS.md` |
| `thereminq-autoresearch` | Agent Orchestration | Active | Single-file multi-tier LLM swarm (`autoresearch-core-onefile.py`), Qdrant intake, CI synthesis |
| `thereminq-pqc` | Security / Enclave | Active | Wallfacer (`pqc-wallfacer`), Debian 13 + OpenSSL 3.5, dual-family `ML-DSA` + `SLH-DSA` PKI |
| `thereminq-hpc` | Legacy Reference | Frozen (RO) | Archived HPC scripts; read-only reference only |
| `thereminq-classiq` | Legacy Reference | Frozen (RO) | Archived Classiq experiments; read-only reference only |
| `thereminq-bonsai` | Legacy Reference | Frozen (RO) | Archived Bonsai utilities; read-only reference only |
| `thereminq` | Legacy Reference | Frozen (RO) | Original umbrella archive; read-only reference only |

---

## 2. Container Inheritance & Build Lineage

The stack has **two completely separate OS root lineages**: an Ubuntu Mesa compute lineage (OpenCL/Vulkan, zero CUDA, zero ROCm) and an isolated Debian 13 cryptographic lineage (OpenSSL 3.5 native PQC). Never merge them into a single image.

### 2.1 Compute Lineage (Ubuntu + Mesa Rusticl / Vulkan)

```text
ubuntu:26.04 (or ubuntu:24.04 LTS)
  +-- ${THEREMINQ_REGISTRY:-localhost:5000}/thereminq-desktop:base
        |   (Mesa Rusticl OpenCL, mesa-libclc, RADV/NVK Vulkan, clinfo, clpeak, no snapd, no CUDA/ROCm)
        +-- thereminq-desktop:vdi            (XFCE4/LightDM X11 headless/VDI operator image)
        +-- thereminq-tensors:base           (libqrack OpenCL, pyqrack, PyQrackIsing, numpy, scipy, numba)
        |     +-- thereminq-tensors:jupyter  (interactive notebook + matplotlib/pyvista/vedo viz)
        |     +-- thereminq-tensors:agent    (headless worker runtime for autoresearch dispatch)
        +-- thereminq-llama:vulkan           (llama.cpp compiled with GGML_VULKAN=ON, llama-server)
        +-- thereminq-holoqubed:opencl       (custom OpenCL SpMV kernels, pyqrack atlas-engine)
        +-- thereminq-autoresearch:core      (Python 3, Qdrant client, git/AST intake, test runner)
```

### 2.2 Cryptographic Enclave Lineage (Debian 13 / OpenSSL 3.5)

```text
debian:13-slim (trixie)
  +-- ${THEREMINQ_REGISTRY:-localhost:5000}/thereminq-pqc:base
        |   (native OpenSSL 3.5, ML-DSA, SLH-DSA, Classic McEliece; no GPU drivers, no Python ML stack)
        +-- thereminq-pqc:ca                 (pqc-ca / wf-ca offline/isolated root and intermediate PKI)
        +-- thereminq-pqc:wallfacer          (pqc-wallfacer ingress/egress proxy, wf-sign, wf-verify, QKD wrappers)
```

### 2.3 Build Orchestration Rules (`twobombs`)

1. `twobombs` drives builds via Docker-in-Docker (DinD) in strict topological order:
   `thereminq-desktop:base` -> (`thereminq-tensors`, `thereminq-llama`, `thereminq-holoqubed`, `thereminq-autoresearch`).
2. `thereminq-pqc:*` builds independently on its own Debian 13 trigger; it never depends on `thereminq-desktop`.
3. Any update to `thereminq-desktop:base` (especially Mesa, LLVM, or `libclc`) invalidates downstream compute images and requires the toolchain regression gate before re-tagging `:latest`.

---

## 3. Shared Mounts, Devices & Network Boundaries

Use canonical container mount paths so playbooks and `thereminq-autoresearch` workers remain host-agnostic.

### 3.1 Standard Volume Mount Table

| Host Path Variable | Container Path | Mode | Attached Services | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `${TQ_WORK_DIR}` | `/workspace` | `rw` | `tensors`, `holoqubed`, `autoresearch` | Active git checkouts (`thereminq-examples`, target repos) |
| `${TQ_ARTIFACT_DIR}` | `/artifacts` | `rw` (producers) / `ro` (verifiers) | `tensors`, `holoqubed`, `autoresearch`, `pqc:wallfacer` | Cross-repo handoff directory for JSON, CSV, plots, bundles |
| `${TQ_MODEL_DIR}` | `/models` | `ro` | `llama`, `holoqubed` | GGUF weights and `.holo` sparse dictionary files |
| `${TQ_QDRANT_DIR}` | `/qdrant/storage` | `rw` | `qdrant` (consumed by `autoresearch`) | Persistent vector embeddings for AST/Git repo intake |
| `${TQ_CACHE_DIR}` | `/cache/mesa` | `rw` | `tensors`, `llama`, `holoqubed` | Shared Mesa shader / OpenCL binary cache (`MESA_SHADER_CACHE_DIR`) |
| `${TQ_PQC_PUBLIC_DIR}` | `/etc/pqc/trust` | `ro` | `autoresearch`, `pqc:wallfacer` | Public trust anchors and CA certificates for `wf-verify` |
| `${TQ_PQC_KEYS_DIR}` | `/etc/pqc/private` | `ro` (enclave only) | `pqc:ca`, `pqc:wallfacer` ONLY | Private `ML-DSA` / `SLH-DSA` signing keys; NEVER mount into compute containers |

### 3.2 GPU & Memory Device Passthrough

* **Compute containers (`tensors`, `llama`, `holoqubed`):**
  * Mount `--device /dev/dri:/dev/dri` (or a single `--device /dev/dri/renderD128` for hard single-die isolation).
  * Add container group memberships matching host `video` and `render` GIDs.
  * Size `--shm-size` dynamically (minimum `8g` on multi-GPU hosts) for NumPy/PyQrack multiprocessing and mmap buffers.
  * Do **not** require `/dev/kfd` or NVIDIA container runtime hooks; Mesa Rusticl and RADV/NVK operate over standard DRM render nodes (`/dev/dri/renderD*`).
* **Enclave containers (`pqc:*`):**
  * Zero GPU devices, zero `/workspace` write access, zero outbound internet unless acting as the designated Wallfacer ingress/egress gateway.

### 3.3 Internal Network Surfaces

| Service | Protocol / Port (Default) | Consumers | Contract |
| :--- | :--- | :--- | :--- |
| `thereminq-llama` (Tier 1: Apex/Architect) | HTTP `http://llama-apex:8080/v1` | `thereminq-autoresearch` | OpenAI-compatible `/v1/chat/completions`, `/v1/models`, `/health` |
| `thereminq-llama` (Tier 2: Orchestrator/Auditor) | HTTP `http://llama-orch:8081/v1` | `thereminq-autoresearch` | OpenAI-compatible; deterministic low-temperature auditing |
| `thereminq-llama` (Tier 3: Worker Swarm) | HTTP `http://llama-worker:8082/v1` | `thereminq-autoresearch` | Parallel worker slots (`--kv-unified`, KV quant, optional MTP) |
| `qdrant` | HTTP `http://qdrant:6333` | `thereminq-autoresearch` | Repo AST/chunk retrieval collections |
| `thereminq-pqc:wallfacer` | Local socket / mTLS / PQC TLS | External ingress, artifact attestation | Fail-closed dual-family verification; no plaintext fallback |

---

## 4. OpenCL, Vulkan & PyQrack Device Environment Variables

Hardware hosts are heterogeneous (multi-socket NUMA, mixed 8 GB Vega 10 dies, 16 GB Vega 20 GPUs, APUs, and secondary Vulkan/OpenCL cards). Always configure backend visibility via environment variables before process launch and probe actual free VRAM/RAM at runtime.

### 4.1 Mesa Rusticl (OpenCL) & Vulkan Variables

| Variable | Applies To | Required / Recommended Value | Notes |
| :--- | :--- | :--- | :--- |
| `RUSTICL_ENABLE` | `tensors`, `holoqubed` | `radeonsi` (AMD) or comma-separated Mesa driver list | Mandatory for Mesa Rusticl to expose OpenCL devices; verify with `clinfo -l` |
| `MESA_SHADER_CACHE_DIR` | `tensors`, `llama`, `holoqubed` | `/cache/mesa` | Prevents redundant NIR/ACO shader recompilation across runs |
| `MESA_SHADER_CACHE_MAX_SIZE` | `tensors`, `llama`, `holoqubed` | `4G` | Keeps multi-kernel OpenCL/Vulkan caches warm |
| `GGML_VK_VISIBLE_DEVICES` | `llama` | Comma-separated Vulkan indices (e.g., `0` or `0,1,2`) | Pins `llama-server` to specific GPU dies without starving OpenCL workers |
| `VK_DRIVER_FILES` | `llama`, `desktop` | Path to Mesa RADV/NVK ICD JSON (optional override) | Use when isolating Vulkan drivers on mixed-vendor hosts |
| `MESA_VK_DEVICE_SELECT` | `llama`, `desktop` | `vendor:device` (from `vulkaninfo`) | Deterministic default Vulkan device selection |

### 4.2 PyQrack OpenCL Isolation & Memory Variables

To pin `QrackSimulator` to a single OpenCL device or specific subset without cross-device leakage, **all three device variables must be set in the environment before importing `pyqrack`**:

| Variable | Value Format | Behavior |
| :--- | :--- | :--- |
| `QRACK_OCL_DEFAULT_DEVICE` | Integer index (e.g., `0`) | Default OpenCL device index for single-device `QrackSimulator` |
| `QRACK_QPAGER_DEVICES` | Comma-separated indices (e.g., `0` or `0,1`) | Restricts `QPager` page allocation to these OpenCL device indices |
| `QRACK_QUNITMULTI_DEVICES` | Comma-separated indices (e.g., `0` or `0,1`) | Restricts `QUnitMulti` multi-device distribution to these indices |
| `QRACK_MAX_ALLOC_MB` | Integer MB (computed dynamically) | Optional per-device allocation cap derived from runtime probe; never hard-code globally |

### 4.3 Multi-Socket NUMA Pinning

On multi-socket hosts (e.g., dual-socket EPYC / quad-socket Opteron), CPU-heavy sector solvers (Numba / NumPy / `PyQrackIsing`) and PCIe-local GPU workers should be launched with `numactl --cpunodebind=<node> --membind=<node>` matching the target GPU's `/sys/bus/pci/devices/<bdf>/numa_node`.

### 4.4 Mandatory API & Env-Var Anti-Hallucination Blocklist

Agents frequently hallucinate non-existent PyQrack and GPU flags. Reject any generated script or command containing the left column:

| Invalid / Forbidden (NEVER USE) | Correct Replacement (ALWAYS USE) |
| :--- | :--- |
| `QRACK_DEFAULT_DEVICE` | `QRACK_OCL_DEFAULT_DEVICE` (plus `QRACK_QPAGER_DEVICES` and `QRACK_QUNITMULTI_DEVICES`) |
| `QrackSimulator(device_id=0)` | Env-var isolation above; `QrackSimulator` has no `device_id` parameter |
| `QrackSimulator(qubit_count=..., clone_sid=...)` | CamelCase kwargs: `QrackSimulator(qubitCount=..., cloneSid=...)` |
| `sim.set_ket(...)` | `sim.in_ket(...)` |
| `sim.mctrlexp(...)` | `sim.mcmtrx([c], [1, 0, 0, np.exp(1j * theta)], t)` |
| `CUDA_VISIBLE_DEVICES` / `HIP_VISIBLE_DEVICES` / `ROCR_VISIBLE_DEVICES` | `RUSTICL_ENABLE`, `QRACK_*_DEVICES`, `GGML_VK_VISIBLE_DEVICES` |

---

## 5. Cross-Repo Artifact Schemas

All cross-repo handoffs land under `/artifacts/<run_id>/` using strict ASCII UTF-8 JSON and CSV. Every producer writes an immutable `manifest.json` alongside its outputs.

### 5.1 Canonical Run Directory Layout

```text
/artifacts/<run_id>/
  +-- manifest.json          (universal provenance header; required for every run)
  +-- selftest.json          (structured pass/fail benchmark & numerical verification)
  +-- metrics.csv            (tabular sweep rows for plotting and regression diffing)
  +-- METHODOLOGY.md         (reproducible setup, hardware telemetry, parameters)
  +-- RESULTS.md             (concise numerical findings, exact vs. approximate deltas)
  +-- graphs/                (generated PNG/MP4/SVG visualizations)
  +-- pqc/                   (populated ONLY by thereminq-pqc wf-sign)
        +-- bundle.sha256
        +-- bundle.mldsa.sig
        +-- bundle.slhdsa.sig
        +-- attestation.json
```

### 5.2 Schema A -- Universal Provenance Header (`manifest.json`)

Produced by: `thereminq-examples`, `thereminq-holoqubed`, `thereminq-autoresearch`.
Consumed by: `thereminq-autoresearch` (auditor tier), `thereminq-pqc` (`wf-sign`).

```json
{
  "schema_version": "tq.manifest.v1",
  "run_id": "20261215T001500Z_nighthawk_ace_sweep",
  "producer_repo": "thereminq-examples",
  "producer_commit": "0123456789abcdef",
  "entrypoint": "devices/nighthawk/nighthawk_qrack.py",
  "container_image": "thereminq-tensors:agent@sha256:...",
  "runtime_probe": {
    "backend": "opencl-rusticl",
    "mesa_version": "26.x",
    "opencl_devices": ["AMD Radeon Pro VII (16384 MB)"],
    "host_ram_mb": 327680,
    "numa_node": 0
  },
  "artifacts": {
    "selftest": "selftest.json",
    "metrics": "metrics.csv",
    "methodology": "METHODOLOGY.md",
    "results": "RESULTS.md",
    "graphs_dir": "graphs/"
  },
  "pqc_attested": false
}
```

### 5.3 Schema B -- Deterministic Selftest Result (`selftest.json`)

Produced by: `thereminq-examples` (e.g., `u1_otoc_qrack.py`, `h2_anchor.py`, `fp16-validation.py`), `thereminq-holoqubed`.
Consumed by: `thereminq-autoresearch` (worker/auditor gate), `twobombs` (toolchain regression gate).

```json
{
  "schema_version": "tq.selftest.v1",
  "run_id": "20261215T001500Z_u1_otoc_gate",
  "status": "PASS",
  "elapsed_sec": 21.69,
  "checks_total": 12,
  "checks_passed": 12,
  "checks_failed": 0,
  "precision": "fp32",
  "checks": [
    {
      "name": "exact_vs_sector_otoc_q16",
      "status": "PASS",
      "metric": "max_abs_err",
      "observed": 1.2e-6,
      "tolerance": 1.0e-4
    }
  ]
}
```

**Gate Rule:** Any `status != "PASS"` or `checks_failed > 0` MUST halt downstream synthesis, image promotion, and PQC signing.

### 5.4 Schema C -- Sparse / Geometric Inference Record (`holo_eval.json`)

Produced by: `thereminq-holoqubed` (`.holo` OpenCL SpMV or `atlas-engine` PyQrack attention) and `thereminq-llama` comparison harness.
Consumed by: `thereminq-autoresearch` (auditor tier for sparse-vs-dense comparisons).

```json
{
  "schema_version": "tq.inference_eval.v1",
  "run_id": "20261215T003000Z_holo_vs_gguf",
  "engine": "thereminq-holoqubed:spmv-opencl",
  "model_artifact": "/models/nanochat-d34.holo",
  "weight_format": "fp32-complex-hilbert-sparse",
  "density_ratio": 0.125,
  "vram_peak_mb": 4120,
  "latency_ms_p50": 18.4,
  "throughput_tok_s": 54.3,
  "accuracy_delta_vs_dense": -0.0041
}
```

### 5.5 Schema D -- Multi-Agent Handoff Envelope (`handoff.json`)

Produced/Consumed by: `thereminq-autoresearch` tiers (Architect -> Worker -> Auditor) talking to `thereminq-llama`.

```json
{
  "schema_version": "tq.handoff.v1",
  "task_id": "task_0042",
  "from_role": "architect",
  "to_role": "worker",
  "target_repo": "thereminq-examples",
  "allowed_write_paths": ["devices/nighthawk/nighthawk_qrack.py"],
  "forbidden_write_paths": ["tests/", "selftest_reference.json"],
  "verification_cmd": "python3 devices/nighthawk/nighthawk_qrack.py --selftest --out /artifacts/run_0042/selftest.json",
  "done_condition": "selftest.json status == PASS and checks_failed == 0",
  "escalation_triggers": ["OOM", "OPENCL_PROBE_FAIL", "NUMERICAL_DRIFT", "PQC_VERIFY_FAIL"]
}
```

### 5.6 Schema E -- Dual-Family PQC Attestation (`pqc/attestation.json`)

Produced by: `thereminq-pqc` (`wf-sign`).
Verified by: `thereminq-pqc` (`wf-verify`) using fail-closed verification (BOTH families must pass).

```json
{
  "schema_version": "tq.pqc_attestation.v1",
  "run_id": "20261215T001500Z_nighthawk_ace_sweep",
  "digest_algorithm": "SHA-256",
  "manifest_sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  "policy": "dual-family-fail-closed",
  "signatures": [
    {
      "family": "ML-DSA",
      "algorithm": "ML-DSA-87",
      "key_id": "wf-ca-mldsa-2026",
      "sig_file": "pqc/bundle.mldsa.sig"
    },
    {
      "family": "SLH-DSA",
      "algorithm": "SLH-DSA-SHA2-256s",
      "key_id": "wf-ca-slhdsa-2026",
      "sig_file": "pqc/bundle.slhdsa.sig"
    }
  ],
  "openssl_version": "3.5.x"
}
```

**Fail-Closed Rule:** `wf-verify` returns exit code `0` ONLY if the SHA-256 manifest matches AND both the lattice-based (`ML-DSA`) and hash-based (`SLH-DSA`) signatures verify against `/etc/pqc/trust`. Any partial pass is a hard failure.

---

## 6. Explicit Non-Edges (Forbidden Wiring)

Agents must NEVER attempt to build or assume the following connections:

1. **`thereminq-holoqubed` -X-> `thereminq-llama` (`llama.cpp`):** Direct `.holo` loading inside `llama.cpp` was explicitly abandoned due to lack of native sparse tensor support. Compare them side-by-side via Schema C (`holo_eval.json`) instead of patching `llama.cpp`.
2. **`thereminq-pqc` private keys -X-> Compute Containers:** Never mount `/etc/pqc/private` into `thereminq-tensors`, `thereminq-llama`, `thereminq-holoqubed`, or `thereminq-autoresearch`. Compute containers write unsigned artifacts to `/artifacts/<run_id>/`; the isolated Wallfacer enclave signs them.
3. **Ubuntu Compute Lineage -X-> Debian 13 PQC Enclave:** Never install Mesa/OpenCL/Python ML packages into `thereminq-pqc`, and never install `pqc-ca` signing tools into `thereminq-desktop` or `thereminq-tensors`.
4. **Active Playbooks -X-> Frozen Legacy Repos:** Never write new workflows targeting `thereminq-hpc`, `thereminq-classiq`, `thereminq-bonsai`, or `thereminq`.
5. **Runtime Quantum Gate Updates -X-> Static KV-Cache Quantizers (e.g., TurboQuant):** TurboQuant / KV-cache compression belongs strictly to `thereminq-llama` LLM inference and static tensor storage, not runtime quantum gate state updates in `thereminq-tensors`.
6. **Local Agent Swarms -X-> External Cloud APIs:** `thereminq-autoresearch` must only target local `thereminq-llama` OpenAI-compatible endpoints; never inject cloud fallback endpoints.
