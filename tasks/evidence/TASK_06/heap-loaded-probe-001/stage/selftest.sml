val _ = List.app (fn name => print ("HEAP_LOADED " ^ name ^ "\n")) (Meta.loaded ());
