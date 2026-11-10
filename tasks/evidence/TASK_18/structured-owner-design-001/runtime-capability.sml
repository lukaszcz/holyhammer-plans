val _ = print ("Word32Vector=" ^ Bool.toString
  (Option.isSome (#lookupStruct PolyML.globalNameSpace "Word32Vector")) ^ "\n");
val _ = print ("Word32Array=" ^ Bool.toString
  (Option.isSome (#lookupStruct PolyML.globalNameSpace "Word32Array")) ^ "\n");
val _ = print ("Word8Vector=" ^ Bool.toString
  (Option.isSome (#lookupStruct PolyML.globalNameSpace "Word8Vector")) ^ "\n");
