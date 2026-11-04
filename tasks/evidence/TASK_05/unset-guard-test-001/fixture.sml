fun test_hhEval root = print ("CALLED:" ^ root ^ "\n");
val _ =
  case (OS.Process.getEnv "HHCONFIG_TEST_ROOT",
        OS.Process.getEnv "HHCONFIG_TEST_UNSET_OS_HOLDIR") of
      (SOME root, flag) =>
        if flag = SOME "1" then () else test_hhEval root
    | _ => ();
