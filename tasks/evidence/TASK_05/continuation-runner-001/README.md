# TASK05 incremental integration continuation

This candidate continues the failed integration only after independent review
of the post-failure snapshot, four-file preservation/invalidation, source-bound
runner and candidate authority. The original failed receipts remain under
`current-build-run-002/integration`. The prior stage is not a clean pass.

`runner.py` is derived from the reviewed build owner in
`current-build-runner-002`, binding the new commit/tree, receipt directory,
post-failure input and preserved invalidation receipts. It verifies source,
tools, bootstrap, environment, clock library and the complete generated
inventory twice before launch; output and resource limits are unchanged. It
runs the same full `upto-parallel` sequence, allowing ordinary dependency
handling to reuse valid earlier products while reaching all remaining stages.
The HolyHammer selftest is included; do not duplicate it unless coverage or
failure requires it. Outputs and process ownership require independent review.

After independent review, from the main checkout:

```sh
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/continuation-runner-001/launch.py \
  --runner-sha256 522141295354cdefe3cbcb894113aaa7300a0fb64013312eb72a705bcfdd077d \
  --authority .agent-files/tasks/evidence/TASK_05/continuation-authority-001.json \
  --authority-sha256 904b137a70d981263e42ad017075c74d9df07e20155fd0053a14236f1cb485b7 \
  --stage integration
```

The launcher rejects altered runner bytes before stage reservation; it then
cannot create a stage failure receipt. Once reserved, a preflight error is
recorded as `FAILED.json` without launching a child. The exclusive continuation
receipt directory is `continuation-run-001/integration`; never overwrite it.

Tests: `continuation-runner-tests-003` retains the source-bound owner suite;
`continuation-verifier-tests-001` tests rejection of a tampered preserved
object in a copied receipt fixture. `continuation-preflight-001` verifies the
actual retained inputs. A prior draft test failure is retained in
`continuation-runner-tests-001`.
