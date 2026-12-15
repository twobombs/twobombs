# ThereminQ Stack -- Inter-Repository Topology & Contracts (v2)

> **Scope:** Machine-readable architecture map of edges, container lineage, volume boundaries, device environment variables, dispatch contracts, and artifact schemas across the ThereminQ stack.
> **Rule:** Never infer cross-repo wiring by scanning sibling directories when a contract is defined here. If an edge is listed under **Explicit Non-Edges**, do not attempt it.
> **Schemas:** Normative JSON Schema definitions live under `.agents/schemas/tq.*.json` (Draft 2020-12). CI and agent orchestrators MUST validate payloads against these schemas before accepting handoffs or promoting artifacts.

---

## 1. Repository Roles & Mutability

| Repository | Layer | Delivery Model | Mutability | Primary Runtime Role |
| :--- | :--- | :--- | :--- | :--- |
| `twobombs` | Meta / CI | Repo + DinD Pipeline | Active | Image builder, stack manifests, `.agents/` contract root & schemas |
| `thereminq-desktop` | Base Runtime | Container Image | Active | Pinned Ubuntu + Mesa Rusticl (OpenCL) + RADV/NVK (Vulkan) base & VDI layers |
| `thereminq-tensors` | Quantum Compute | Container Image | Active | PyQrack, PyQrackIsing, Qiskit, Cirq, Mitiq execution containers (`:base`, `:jupyter`, `:agent`) |
| `thereminq-llama` | Local Inference | Container Image | Active | `llama.cpp` (Vulkan/OpenCL) `llama-server` endpoints and GGUF serving |
| `thereminq-holoqubed` | Sparse / Attention | Container Image | Active | FP32 complex `.holo` sparse dictionaries, OpenCL SpMV kernels, `atlas-engine` (inherits `tensors:base`) |
| `thereminq-examples` | Workloads / Twins | Code-Only Mount Repo | Active | Quantum benchmarks, hardware digital twins, selftests, plots; mounted at `/workspace/thereminq-examples` (builds no image) |
| `thereminq-autoresearch` | Agent Orchestration | Container Image | Active | Single-file multi-tier LLM swarm (`autoresearch-core-onefile.py`), Qdrant intake, CI synthesis |
| `thereminq-pqc` | Security / Enclave | Container Image | Active | Debian 13 + OpenSSL 3.5: offline PKI (`:ca`), network-isolated artifact signer (`:signer`), and PQC TLS/QKD proxy & verifier (`:wallfacer`) |
| `thereminq-hpc` | Legacy Reference | Frozen Archive | Frozen (RO) | Archived HPC scripts; read-only reference only |
| `thereminq-classiq` | Legacy Reference | Frozen Archive | Frozen (RO) | Archived Classiq experiments; read-only reference only |
| `thereminq-bonsai` | Legacy Reference | Frozen Archive | Frozen (RO) | Archived Bonsai utilities; read-only reference only |
| `thereminq` | Legacy Reference | Frozen Archive | Frozen (RO) | Original umbrella archive; read-only reference only |

---

## 2. Container Inheritance & Build Lineage

The stack enforces **two completely separate OS root lineages**: a pinned Ubuntu 26.04 Mesa compute lineage (OpenCL/Vulkan, zero CUDA, zero ROCm) and an isolated Debian 13 cryptographic lineage (OpenSSL 3.5 native PQC). Never merge them into a single image.

### 2.1 Compute Lineage (Ubuntu 26.04 + Mesa Rusticl / Vulkan)

Primary target is pinned by digest to `ubuntu:26.04@sha256:<digest>`. Legacy `ubuntu:24.04@sha256:<digest>` builds live on a separate maintenance branch and MUST NOT be mixed into a 26.04 build matrix.

```text
ubuntu:26.04@sha256:<digest>
  +-- ${THEREMINQ_REGISTRY:-localhost:5000}/thereminq-desktop:base
        |   (Mesa Rusticl OpenCL, mesa-libclc, RADV/NVK Vulkan, clinfo, clpeak, no snapd, no CUDA/ROCm)
        +-- thereminq-desktop:vdi            (XFCE4/LightDM X11 headless/VDI operator image)
        +-- thereminq-tensors:base           (single source of truth for libqrack OpenCL, pyqrack, PyQrackIsing, numpy, scipy, numba)
        |     +-- thereminq-tensors:jupyter  (interactive notebook + matplotlib/pyvista/vedo viz)
        |     +-- thereminq-tensors:agent    (headless worker runtime + scoped dispatch daemon for autoresearch)
        |     +-- thereminq-holoqubed:opencl (custom OpenCL SpMV kernels + pyqrack atlas-engine; zero duplicate libqrack build)
        +-- thereminq-llama:vulkan           (llama.cpp compiled with GGML_VULKAN=ON, llama-server)
        +-- thereminq-autoresearch:core      (Python 3, Qdrant client, git/AST intake, schema validator, dispatch client; no GPU/pyqrack)
```

### 2.2 Cryptographic Enclave Lineage (Debian 13 / OpenSSL 3.5)

```text
debian:13-slim@sha256:<digest>
  +-- ${THEREMINQ_REGISTRY:-localhost:5000}/thereminq-pqc:base
        |   (native OpenSSL 3.5, ML-DSA, SLH-DSA, Classic McEliece; no GPU drivers, no Python ML stack)
        +-- thereminq-pqc:ca                 (pqc-ca / wf-ca air-gapped root and intermediate PKI)
        +-- thereminq-pqc:signer             (network-isolated [--network none] wf-sign enclave; holds artifact signing keys ONLY)
        +-- thereminq-pqc:wallfacer          (pqc-wallfacer PQC TLS/QKD ingress/egress proxy + wf-verify; holds trust anchors + TLS leaf ONLY)
```

### 2.3 External Infrastructure Images & Code-Only Repositories

| Component | Type | Pinning / Mount Rule |
| :--- | :--- | :--- |
| `qdrant/qdrant` | External Image | Pinned explicitly by semver + digest (`qdrant/qdrant:<semver>@sha256:<digest>`) in stack manifests; never `:latest` |
| `thereminq-examples` | Code-Only Mount Repo | Checked out on host under `${TQ_WORK_DIR}/thereminq-examples` and mounted into `/workspace`; produces no container image |

### 2.4 Build Orchestration & Immutable Promotion Rules (`twobombs`)

1. `twobombs` drives builds via Docker-in-Docker (DinD) in strict topological order:
   * Stage 1: `thereminq-desktop:base`
   * Stage 2: `thereminq-tensors:base`, `thereminq-llama:vulkan`, `thereminq-autoresearch:core`, `thereminq-desktop:vdi`
   * Stage 3: `thereminq-tensors:jupyter`, `thereminq-tensors:agent`, `thereminq-holoqubed:opencl`
2. `thereminq-pqc:*` builds independently on its own Debian 13 trigger; it never depends on `thereminq-desktop`.
3. Any update to `thereminq-desktop:base` (Mesa, LLVM, `libclc`) or `thereminq-tensors:base` (`libqrack`, `pyqrack`) invalidates all downstream compute images and requires a full `tq.selftest.v1` toolchain regression pass before promotion.
4. **Immutable Digest Pinning:** Built images are tagged with immutable release identifiers (`:<YYYY.MM>-<git_sha7>`) and promoted into stack manifests strictly by `@sha256:<digest>`. Mutable `:latest` tags are forbidden in provenance (`manifest.json`) and production compose/k3d manifests.

---

## 3. Shared Mounts, Devices, Isolation & Network Boundaries

Use canonical container mount paths so playbooks and `thereminq-autoresearch` workers remain host-agnostic.

### 3.1 Standard Volume Mount Table

| Host Path Variable | Container Path | Mode | Attached Services | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `${TQ_WORK_DIR}` | `/workspace` | `rw` | `tensors`, `holoqubed`, `autoresearch` | Active git checkouts (`thereminq-examples`, target repos) |
| `${TQ_ARTIFACT_DIR}` | `/artifacts` | `rw` (compute producers) / `ro` (`pqc:signer`, `pqc:wallfacer`, `autoresearch`) | `tensors`, `holoqubed`, `autoresearch`, `pqc:signer`, `pqc:wallfacer` | Cross-repo handoff directory for immutable run outputs |
| `${TQ_ARTIFACT_DIR}/<run_id>/pqc` | `/artifacts/<run_id>/pqc` | `rw` (`pqc:signer` ONLY) / `ro` (all others) | `pqc:signer` (write), `pqc:wallfacer` & `autoresearch` (read) | Isolated PQC attestation sub-directory written strictly by `wf-sign` |
| `${TQ_MODEL_DIR}` | `/models` | `ro` | `llama`, `holoqubed` | GGUF weights and `.holo` sparse dictionary files |
| `${TQ_QDRANT_DIR}` | `/qdrant/storage` | `rw` | `qdrant` (consumed by `autoresearch`) | Persistent vector embeddings for AST/Git repo intake |
| `${TQ_CACHE_DIR}` | `/cache/mesa` | `rw` | `tensors`, `llama`, `holoqubed` | Shared Mesa shader / OpenCL binary cache (`MESA_SHADER_CACHE_DIR`) |
| `${TQ_PQC_PUBLIC_DIR}` | `/etc/pqc/trust` | `ro` | `autoresearch`, `pqc:signer`, `pqc:wallfacer` | Public trust anchors and CA certificates for `wf-verify` |
| `${TQ_PQC_SIGNING_KEYS_DIR}` | `/etc/pqc/signing` | `ro` (`pqc:signer`, `pqc:ca` ONLY) | `pqc:ca`, `pqc:signer` ONLY | Private `ML-DSA` / `SLH-DSA` artifact signing keys; NEVER mount into `wallfacer` or compute containers |
| `${TQ_PQC_TLS_KEYS_DIR}` | `/etc/pqc/tls` | `ro` (`pqc:wallfacer` ONLY) | `pqc:wallfacer` ONLY | Leaf transport keys for PQC TLS / QKD proxy; strictly separated from artifact signing keys |

### 3.2 GPU, Network & Privilege Isolation

* **Compute containers (`tensors`, `llama`, `holoqubed`):**
  * Mount `--device /dev/dri:/dev/dri` (or a single `--device /dev/dri/renderD<N>` resolved via PCI-BDF for hard single-die isolation).
  * Add container group memberships matching host `video` and `render` GIDs.
  * Size `--shm-size` dynamically (minimum `8g` on multi-GPU hosts) for NumPy/PyQrack multiprocessing and mmap buffers.
  * Do **not** require `/dev/kfd` or NVIDIA container runtime hooks; Mesa Rusticl and RADV/NVK operate over standard DRM render nodes (`/dev/dri/renderD*`).
* **Orchestrator container (`autoresearch:core`):**
  * Zero GPU devices, zero `/var/run/docker.sock`, zero private PQC keys. Communicates with compute workers exclusively over the scoped Worker Dispatch API (Section 3.4).
* **Signing enclave (`pqc:signer`):**
  * Mandatory `--network none`, zero GPU devices, zero `/workspace` mount, read-only root filesystem, read-only `/artifacts`, write-only scope limited to `/artifacts/<run_id>/pqc`.
* **Transport gateway (`pqc:wallfacer`):**
  * Zero GPU devices, zero `/workspace` mount, zero access to `${TQ_PQC_SIGNING_KEYS_DIR}`. Performs ingress/egress PQC TLS/QKD wrapping and read-only `wf-verify` checks.

### 3.3 Internal Network Surfaces

| Service | Protocol / Port (Default) | Consumers | Contract |
| :--- | :--- | :--- | :--- |
| `thereminq-llama` (Tier 1: Apex/Architect) | HTTP `http://llama-apex:8080/v1` | `thereminq-autoresearch` | OpenAI-compatible `/v1/chat/completions`, `/v1/models`, `/health` |
| `thereminq-llama` (Tier 2: Orchestrator/Auditor) | HTTP `http://llama-orch:8081/v1` | `thereminq-autoresearch` | OpenAI-compatible; deterministic low-temperature auditing |
| `thereminq-llama` (Tier 3: Worker Swarm) | HTTP `http://llama-worker:8082/v1` | `thereminq-autoresearch` | Parallel worker slots (`--kv-unified`, KV quant, optional MTP) |
| `thereminq-tensors:agent` (Worker Dispatch) | HTTP `http://tensors-agent:8090/v1/dispatch` | `thereminq-autoresearch` | Accepts schema-valid `tq.handoff.v2`; runs `execve` argv inside container; returns run manifest + selftest |
| `thereminq-holoqubed:opencl` (Worker Dispatch) | HTTP `http://holoqubed-agent:8091/v1/dispatch` | `thereminq-autoresearch` | Accepts schema-valid `tq.handoff.v2` for `.holo` SpMV and `atlas-engine` workloads |
| `qdrant` | HTTP `http://qdrant:6333` | `thereminq-autoresearch` | Repo AST/chunk retrieval collections |
| `thereminq-pqc:wallfacer` | Local socket / mTLS / PQC TLS | External ingress, artifact verification | Fail-closed dual-family `wf-verify`; no plaintext fallback |

### 3.4 Agent-to-Worker Execution Dispatch Contract

1. `thereminq-autoresearch:core` NEVER executes GPU workloads locally and NEVER talks to the host Docker daemon.
2. Every remote execution request MUST be serialized as a valid `tq.handoff.v2` JSON envelope sent to `tensors-agent:8090` or `holoqubed-agent:8091`.
3. The worker daemon enforces:
   * **`deny-overrides-allow` path policy:** Any target file matching `forbidden_write_paths` (or resolving outside `/workspace/<target_repo>` via symlinks/`..`) is rejected with `POLICY_VIOLATION` even if also matched by `allowed_write_paths`.
   * **No shell interpolation:** `verification_cmd` is an `argv` string array invoked directly via `execve` (never `sh -c`).
   * **Hard execution bounds:** Processes exceeding `timeout_sec` are killed (`SIGTERM` -> `SIGKILL`) and return `TIMEOUT`. Retries stop hard at `attempt > max_attempts`.

---

## 4. OpenCL, Vulkan & PyQrack Device Environment Variables

Hardware hosts are heterogeneous (multi-socket NUMA, mixed 8 GB Vega 10 dies, 16 GB Vega 20 GPUs, APUs, and secondary Vulkan/OpenCL cards). Always bind hardware deterministically by PCI-BDF at launch and probe actual free VRAM/RAM at runtime.

### 4.1 Mesa Rusticl (OpenCL) & Vulkan Variables

| Variable | Applies To | Required / Recommended Value | Notes |
| :--- | :--- | :--- | :--- |
| `RUSTICL_ENABLE` | `tensors`, `holoqubed` | `radeonsi` (AMD) or comma-separated Mesa driver list | Mandatory for Mesa Rusticl to expose OpenCL devices; verify with `clinfo -l` |
| `MESA_SHADER_CACHE_DIR` | `tensors`, `llama`, `holoqubed` | `/cache/mesa` | Prevents redundant NIR/ACO shader recompilation across runs |
| `MESA_SHADER_CACHE_MAX_SIZE` | `tensors`, `llama`, `holoqubed` | `4G` | Keeps multi-kernel OpenCL/Vulkan caches warm |
| `GGML_VK_VISIBLE_DEVICES` | `llama` | Comma-separated Vulkan indices resolved from PCI-BDF | Pins `llama-server` to specific GPU dies without starving OpenCL workers |
| `VK_DRIVER_FILES` | `llama`, `desktop` | Path to Mesa RADV/NVK ICD JSON (optional override) | Use when isolating Vulkan drivers on mixed-vendor hosts |
| `MESA_VK_DEVICE_SELECT` | `llama`, `desktop` | `vendor:device` (from `vulkaninfo`) | Deterministic default Vulkan device selection |

### 4.2 PyQrack OpenCL Isolation & Memory Variables

To pin `QrackSimulator` to a single OpenCL device or specific subset without cross-device leakage, **all three device variables must be set in the environment before importing `pyqrack`**:

| Variable | Value Format | Behavior |
| :--- | :--- | :--- |
| `QRACK_OCL_DEFAULT_DEVICE` | Integer index (resolved from PCI-BDF) | Default OpenCL device index for single-device `QrackSimulator` |
| `QRACK_QPAGER_DEVICES` | Comma-separated indices (resolved from PCI-BDF) | Restricts `QPager` page allocation to these OpenCL device indices |
| `QRACK_QUNITMULTI_DEVICES` | Comma-separated indices (resolved from PCI-BDF) | Restricts `QUnitMulti` multi-device distribution to these indices |
| `QRACK_MAX_ALLOC_MB` | Integer MB (computed dynamically) | Optional per-device allocation cap derived from runtime probe; never hard-code globally |

### 4.3 Deterministic PCI-BDF Mapping, NUMA Pinning & Fail-Closed GPU Probe

1. **Canonical Hardware Identity:** Never persist numeric OpenCL or Vulkan indices in config files across reboots. Address GPUs by PCI Bus-Device-Function (`BDF`, e.g., `0000:41:00.0`) and resolve at container startup:
   `PCI-BDF` -> `/sys/bus/pci/devices/<bdf>/drm/renderD*` + `/sys/bus/pci/devices/<bdf>/numa_node` -> runtime `clinfo` / `vulkaninfo` index.
2. **Multi-Socket NUMA Pinning:** On multi-socket hosts (e.g., dual-socket EPYC / quad-socket Opteron), launch CPU-heavy sector solvers (Numba / NumPy / `PyQrackIsing`) and PCIe-local GPU workers with `numactl --cpunodebind=<node> --membind=<node>` matching the resolved GPU `numa_node`.
3. **Fail-Closed Rusticl / Vulkan Probe:** Every GPU workload MUST run a pre-flight probe before execution. If zero hardware GPU devices are enumerated OR the active driver resolves to a software rasterizer (`llvmpipe`, `lavapipe`, `softpipe`), abort immediately with `OPENCL_PROBE_FAIL` or `VULKAN_PROBE_FAIL`. Silent CPU fallback is forbidden unless the caller explicitly invokes a CPU-only backend (`backend: "cpu-only"`, `allow_cpu_fallback: true`).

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

All cross-repo handoffs land under `/artifacts/<run_id>/` using strict ASCII UTF-8 JSON and CSV. Every producer writes an **immutable** `manifest.json` containing SHA-256 digests of every artifact file in the run directory.

### 5.1 Canonical Run Directory Layout

```text
/artifacts/<run_id>/
  +-- manifest.json          (immutable provenance header + per-file SHA-256 inventory; Schema A)
  +-- selftest.json          (structured pass/fail benchmark & numerical verification; Schema B)
  +-- metrics.csv            (tabular sweep rows for plotting and regression diffing)
  +-- METHODOLOGY.md         (reproducible setup, hardware telemetry, parameters)
  +-- RESULTS.md             (concise numerical findings, exact vs. approximate deltas)
  +-- graphs/                (generated PNG/MP4/SVG visualizations)
  +-- pqc/                   (populated ONLY by network-isolated thereminq-pqc:signer wf-sign)
        +-- bundle.sha256    (canonical sorted SHA-256 list of manifest.json + all manifest files)
        +-- bundle.mldsa.sig (detached ML-DSA signature over pqc/bundle.sha256)
        +-- bundle.slhdsa.sig(detached SLH-DSA signature over pqc/bundle.sha256)
        +-- attestation.json (dual-family attestation envelope; Schema E)
```

### 5.2 Schema A -- Universal Provenance Header (`tq.manifest.v2`)

Schema file: `.agents/schemas/tq.manifest.v2.json`.
Produced by: `thereminq-examples`, `thereminq-holoqubed`, `thereminq-autoresearch`.
Consumed by: `thereminq-autoresearch` (auditor tier), `thereminq-pqc:signer` (`wf-sign`), `thereminq-pqc:wallfacer` (`wf-verify`).

* `manifest.json` MUST NOT contain mutable attestation booleans (such as `pqc_attested`). Attestation validity is always derived by running `wf-verify` over `pqc/attestation.json`.
* `files` MUST list every produced artifact in `/artifacts/<run_id>/` (excluding `manifest.json` and `pqc/`) with its exact lowercase hex SHA-256 digest and byte size.

### 5.3 Schema B -- Deterministic Selftest Result (`tq.selftest.v1`)

Schema file: `.agents/schemas/tq.selftest.v1.json`.
Produced by: `thereminq-examples` (e.g., `u1_otoc_qrack.py`, `h2_anchor.py`, `fp16-validation.py`), `thereminq-holoqubed`.
Consumed by: `thereminq-autoresearch` (worker/auditor gate), `twobombs` (toolchain regression gate).

* **Gate Rule:** `status == "PASS"` is schema-invalid unless `checks_failed == 0` AND every entry in `checks[]` has `status == "PASS"`. Any non-`PASS` selftest MUST halt downstream synthesis, image promotion, and PQC signing.

### 5.4 Schema C -- Sparse / Geometric Inference Record (`tq.inference_eval.v1`)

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

### 5.5 Schema D -- Multi-Agent Handoff Envelope (`tq.handoff.v2`)

Schema file: `.agents/schemas/tq.handoff.v2.json`.
Produced/Consumed by: `thereminq-autoresearch` tiers (Architect -> Orchestrator -> Worker -> Auditor) dispatching to `tensors-agent` or `holoqubed-agent`.

* Requires explicit `target_service`, `path_policy: "deny-overrides-allow"`, `execve`-style `verification_cmd` array, `timeout_sec`, `max_attempts`, and `attempt`.
* Rejects path traversal (`..`, leading `/`) and frozen legacy repositories at schema-validation time.

### 5.6 Schema E -- Dual-Family PQC Attestation (`tq.pqc_attestation.v2`)

Schema file: `.agents/schemas/tq.pqc_attestation.v2.json`.
Produced by: `thereminq-pqc:signer` (`wf-sign`, running with `--network none`).
Verified by: `thereminq-pqc:wallfacer` (`wf-verify`) using fail-closed verification.

* **Cryptographic Binding Chain:**
  1. `wf-sign` validates `manifest.json` against `tq.manifest.v2.json` and recomputes SHA-256 for `manifest.json` and every file in `manifest.files[]` (rejecting any mismatch or unlisted artifact).
  2. `wf-sign` writes canonical path-sorted `pqc/bundle.sha256` covering `manifest.json` + all `manifest.files[]`.
  3. `wf-sign` produces detached `ML-DSA` (`pqc/bundle.mldsa.sig`) and `SLH-DSA` (`pqc/bundle.slhdsa.sig`) signatures over `pqc/bundle.sha256`.
  4. `wf-sign` writes `pqc/attestation.json` recording `manifest_sha256`, `bundle_sha256`, `signer_image` (digest-pinned), and both signature descriptors.
* **Fail-Closed Rule:** `wf-verify` returns exit code `0` ONLY if `pqc/attestation.json` validates against `tq.pqc_attestation.v2.json`, BOTH `ML-DSA` and `SLH-DSA` signatures verify over `pqc/bundle.sha256` against `/etc/pqc/trust`, AND every digest in `pqc/bundle.sha256` and `manifest.json` matches disk with zero tampering.

---

## 6. Explicit Non-Edges (Forbidden Wiring)

Agents must NEVER attempt to build or assume the following connections:

1. **`thereminq-holoqubed` -X-> `thereminq-llama` (`llama.cpp`):** Direct `.holo` loading inside `llama.cpp` was explicitly abandoned due to lack of native sparse tensor support. Compare them side-by-side via Schema C (`holo_eval.json`) instead of patching `llama.cpp`.
2. **`thereminq-pqc` artifact signing keys -X-> Compute Containers OR `pqc:wallfacer`:** Never mount `${TQ_PQC_SIGNING_KEYS_DIR}` into `thereminq-tensors`, `thereminq-llama`, `thereminq-holoqubed`, `thereminq-autoresearch`, OR the network-facing `thereminq-pqc:wallfacer` proxy. Only `pqc:ca` and `--network none` `pqc:signer` may mount signing keys.
3. **`thereminq-autoresearch:core` -X-> `/var/run/docker.sock`:** Never mount the host Docker socket into agent orchestration containers. Dispatch GPU/compute work exclusively through the scoped Worker Dispatch API (`tensors-agent:8090` / `holoqubed-agent:8091`) using `tq.handoff.v2`.
4. **Ubuntu Compute Lineage -X-> Debian 13 PQC Enclave:** Never install Mesa/OpenCL/Python ML packages into `thereminq-pqc`, and never install `pqc-ca` / `wf-sign` signing tools into `thereminq-desktop` or `thereminq-tensors`.
5. **Active Playbooks -X-> Frozen Legacy Repos:** Never write new workflows or `tq.handoff.v2` envelopes targeting `thereminq-hpc`, `thereminq-classiq`, `thereminq-bonsai`, or `thereminq`.
6. **Runtime Quantum Gate Updates -X-> Static KV-Cache Quantizers (e.g., TurboQuant):** TurboQuant / KV-cache compression belongs strictly to `thereminq-llama` LLM inference and static tensor storage, not runtime quantum gate state updates in `thereminq-tensors`.
7. **Local Agent Swarms -X-> External Cloud APIs:** `thereminq-autoresearch` must only target local `thereminq-llama` OpenAI-compatible endpoints; never inject cloud fallback endpoints.
8. **GPU Workloads -X-> Silent Software Rasterizer Fallback:** Never allow `llvmpipe`, `lavapipe`, or `softpipe` to satisfy an OpenCL/Vulkan GPU run silently.