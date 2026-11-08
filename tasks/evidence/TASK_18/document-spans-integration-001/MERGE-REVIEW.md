Independent merge review: approved, with no finding in the prepared union
of premise-proof reuse and document spans. A was not edited by this review.

All base, left, right, and merged hashes in [MERGE.json](MERGE.json) match.
Independent read-only three-way merges of A519, A973, and approved span002
reproduce the staged decoder and driver byte-for-byte without conflicts.
The fixture is exactly the original 158-check prefix, the six approved
premise-proof checks, the nine approved span checks, and one final end.
No additional product logic, test change, or signature change is introduced.

The merged driver's Python-only source transformation passes all injection
anchor assertions against isolated copies of the merged inputs. No shell
driver, compiler, or HOL runtime was invoked. The temporary preparation
directory was removed after this static check.

Merged product SHA-256:
`91b1bdb3be176d1698d06226e097252d38d779e6a2ba84dd6d4ef8caa897d9bf`.
Merged driver SHA-256:
`d2703f2a421eb448c3fdbf8b4f5349929817d9f0e7363ae8573a993e14a05dd2`.
Merged fixture SHA-256:
`d3abcba241bca33f5d57e7687748f69b814ee19bb7dbc8f1406dff78b8477e4b`.

The component source approvals and focused 164/167-check execution evidence
remain applicable to their recorded components. The combined 173 checks
have not been executed by this review. No semantic proof, profile, runtime
qualification, or broad inventory was repeated. Integrated execution and
TASK18 performance/numerical acceptance remain separate work.
