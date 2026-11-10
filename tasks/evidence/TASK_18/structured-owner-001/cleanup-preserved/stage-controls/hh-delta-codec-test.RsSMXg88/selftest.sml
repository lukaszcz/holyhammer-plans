structure selftest = struct
open testutils
val _=tprint "focused controller boundary and cleanup"
val _=if hhLearnDelta.test_packed_controller() then OK() else die "controller"
end
