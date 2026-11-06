# Integration target source binding

The integration selftest target now sets both source variables to the
physical current source directory while retaining `HOLDIR` as the runtime.
The maintained `persistence-test/source-binding-selftest.sh` extracts the
actual target recipe into a small private test directory, supplies stub test
commands and uses the separate matching runtime's Holmake. It verifies both
commands receive the current source directory, not the runtime's source tree.
The corrected recipe passed; replacing only that binding with the previous
`$(HOLDIR)/src/holyhammer` value failed as expected. See
`task17-source-binding-001.log` and `task17-source-binding-negative.log`.
`source.sha256` identifies the checked target and regression. No broad build
or previously passing codec/runtime test was repeated.
