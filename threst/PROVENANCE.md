# Specification provenance

The standalone specification derives from `Clamsara/paper-threst` at commit
`28651350da243796cef054872ef0157924659514`, copied on 2026-10-02. Its original
`threst.tex` SHA-256 is
`c384ff972d80f36466973a9f1d7f52e0766221eebff10293212aadb1feeaeac6`.

The current text includes executable refinements for stop/root lifetimes,
checked inactive restart activation, claim and event admission, exact lock
receipts, original-exit preservation, and unpublished initial-provider
preparation. `implementation-contract.md` describes the supported core and
remaining adapter obligations. These standalone refinements do not modify
archived Clamsara v15 paper text.

The source snapshot preserves the implementation from
`25491e8b190dfe631bedf8ad3c9c844a24851ae1`. Hosted conformance and isolated native
primitive evidence remain separate from complete machine scheduler admission.
