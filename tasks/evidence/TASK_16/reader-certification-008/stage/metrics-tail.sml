val metric=AllBindingAuthority.witness_stats ()
val _ = if #unique metric>0 andalso #whole_us metric>0 andalso
           #certification_us metric>0 andalso #snapshot_us metric>0
        then print "AUTHORITY_COUNTERS_OK\n"
        else raise Fail "authority counters unavailable"
val _ = PublicMain.emit_witness ()
