# Wonderworld: logical views and resident service ownership

This is the first independent design iteration after the imported specification.
It supersedes the imported chapter's compulsory final joined/gated capture as a
general checkpoint model. That mechanism remains a supported bounded profile.
It does not supersede historical evidence or claim the new general algorithm
has been implemented. No public API changes follow from this document alone.

Historical inputs stay intact: legacy `paper/`, imported `spec/PROVENANCE.md`
(Clamsara28651350), copied profile corrections, and the implementation history.
This iteration is grounded in the original Claimore note revision 1.9-1
(`newgc.txt`, SHA256
`57fcc752abd9ac48cc52e44ae92821eb8f64b990c4c75d083b4c08ec72227bcd`), and the user's
clarification: requested local MGC publishes matching repaired context/roots and
nursery, then the actor resumes immediately while GC and storage managers work.
Out-of-order saves need not be unsafe.

The contract and its unresolved algorithm obligations are in `model.md`.
Implemented boundaries and a candidate component paper focus are in
`evidence.md`. The parent-owned paused checkpoint draft remains untouched.

Open design decisions must be resolved by explicit algorithms and adversarial
producers. A driver token or callback with the right name is not evidence that
those algorithms exist. The whole program still targets an ordinary shared
Lisp image, Mezzano supervisor execution and a SICL-shaped portable boundary.
