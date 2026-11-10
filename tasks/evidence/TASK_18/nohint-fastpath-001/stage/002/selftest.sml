open HolKernel boolLib bossLib testutils
val _=tprint "no-hint: queued IRQ explicit poll after exact clean updates"
val _=if hhLearnDelta.test_nohint_queued() then OK()
  else die "no-hint queued IRQ"
