---
paths:
  - ".bionic/docs/**"
---

# Plan authoring

How to write the run's own documents under `.bionic/docs/`: requirements, spec, plan, and the
record they cite. Landed in epic-23 wave-23 from the triage of the retired auto-memory store;
each line changes an act no hook can check.

## Requirements and spec

- **Provenance is one clause.** State each Step-1 requirement concisely in the source.
  Provenance is one short clause, and citations live in the record.
- **A decision carries its tag.** The Step-2 put refuses a decision bullet with no
  `(D<n>; REQ…)` tag, and an ADR line naming a backticked `adr-` path with no `(D<n>)` group.
- **Verify a source of truth first.** Before you propose something as a design's source of
  truth, check what it actually carries.

## Plan and step advance

- **A tune target never blocks a wave.** A tune row's numeric target is a round number, not a
  gate. A miss lands with its numbers recorded and a carry-over.
- **Prune means bytes.** On a prune wave the named size reduction is the acceptance criterion.
  Report it first and let it set where effort goes.
