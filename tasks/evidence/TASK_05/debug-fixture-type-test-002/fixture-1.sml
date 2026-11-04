fun required name = case OS.Process.getEnv name of
    SOME value => value | NONE => raise Fail ("missing " ^ name)
val _ = if required "TASK05_PRESENT" = "value" then () else raise Fail "present";
val missing = ((ignore (required "TASK05_ABSENT"); false)
               handle Fail s => s = "missing TASK05_ABSENT");
val _ = if missing then print "PASS: required environment handling\n"
        else raise Fail "missing";
