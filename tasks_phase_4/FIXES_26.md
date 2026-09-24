# TASK_26 review fixes

## Paired durability and matched inputs

The v5 record contains two full query cells with provenance plus an opaque
transition certificate. Canonical identity covers both exact outcomes and the
post-query transition. Completion requires distinct conditions, matched shared
inputs, recoverable query states, monotone committed generations, ready status,
and a durable transition. Resume compares both query identities and the exact
transition identity.

## Independent leakage sentinels

C removes target/future facts, D removes their documents and inactive feature
variants, and O separately removes explicitly classified target/future proof
identities. Tests keep a withheld source proof's owner/document visible so the
O guard is the only exclusion, and keep an ambient observation visible in D so
the explicit permission inventory is its only exclusion.

## Strict journals and access capabilities

The v5 reader uses exact file contents to distinguish physical EOF tears from
complete corruption. It closes streams on read and close failures and rejects
all incompatible complete records. Store roots are reachable through opaque
read capabilities; only read-write isolation can create a writer capability.
