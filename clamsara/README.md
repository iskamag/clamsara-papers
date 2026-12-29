# Clamsara v21 Specification

`paper-v21/` is the **authoritative, normative architecture specification** for
Clamsara v21 and its Snowgrave / Mezzano / Threst / Wonderworld runtime contract.
It supersedes `paper-v20/` and `docs/architecture.md` wherever they conflict.

## Documents

1. [`v21-design.md`](v21-design.md) — Core grammar: composable MMTk×10 collector plans in idiomatic CLOS/MOP lowered cleanly by Snowgrave, zero god classes, zero visitor singletons, cold-time capability protocols, pure Strata spatial metadata.
2. [`claimore-v21.md`](claimore-v21.md) — Normative specification of real **Claimore** (strictly source-local write barrier, zero block/MB pointed-by, cheap in-DRAM 3-level bitmatrix tracing, dynamic concurrent worklist "learn the truth" cross-SB reclamation, Map PTE compaction, rare Move compaction, and nursery OVC/MGC + DLG-r).
3. [`protocol-reference.md`](protocol-reference.md) — Exact CLOS/MOP protocol surfaces & laws (Memory Capabilities, Strata, Downward-Closure Traversal, Barriers, Spaces, Collector Plans, Snowgrave Boundary, Wonderworld/Threst Boundaries).
4. [`amop-family-metaclasses.md`](amop-family-metaclasses.md) — AMOP `family-class` / `collector-plan` metaclass admission, role-indexed component composition, and generic builders.
5. [`worked-declarations.md`](worked-declarations.md) — Concrete v21 declarative configurations for Cheney, MarkSweep, GenImmix, G1, Iso+G1, Iso+DLG-r, Claimore, Claimore+DLG-r (ELS27 Mezzano target), C4, and LXR.
6. [`acceptance-gates.md`](acceptance-gates.md) — Hard, testable verification gates (SBCL + CCL 1.13, real Lisp / 14 Gabriel workloads, hostile cross-SB & OS-thread MT stress, Snowgrave poisoned-selector 0-B closed replay, and slot-budget / anti-soup craft gates).
