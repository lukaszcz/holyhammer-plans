# Epoch 059 fixed R/M original-state round trip

Run once in the fixed 279-theory TASK10 fixture, one GC thread and 4096 MiB
heap. Reconstruct the original 1024/8192-observation states from frozen input:
the retained snapshot and TSV do not supply an independent exact original
state with provenance. At each prefix save, load into a second fixture context,
save again and rebind back. Compare every original entry field including all
provenance and active/effective status, exact usage, premise counts and document
frequencies. The fixture-only entry accessor does not alter the codec.

At M also byte-compare the newly encoded original to the retained epoch029
snapshot and use the retained snapshot for the first load. Time prototype save
(including write/flush/close, file fsync, read-back, rename and directory
fsync), separate context construction and first load. Keep all results and
failures, no unchanged retry or population adjustment. Freeze sources, inputs
and snapshot hashes before/after. OS cache and outside interference unknown.
The same-process fixture authority does not measure portable witness/bootstrap,
public restart, production publication or integrated startup. Serial slot is
reserved through completion.
