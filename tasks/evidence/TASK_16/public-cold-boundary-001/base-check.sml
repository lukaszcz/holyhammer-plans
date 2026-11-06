val _ = app (fn s => print ("BASE_EVENT\t" ^ s ^ "\n"))
            (TheoryReader.bootstrap_names ())
val _ = load "PublicMain"
val _ = app (fn s => print ("MODULE_EVENT\t" ^ s ^ "\n"))
            (TheoryReader.bootstrap_names ())
