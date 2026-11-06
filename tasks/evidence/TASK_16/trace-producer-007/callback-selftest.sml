val original = PolyML.globalNameSpace
val callback_seen = ref false
fun slow_enter pair =
  (OS.Process.sleep (Time.fromMilliseconds 250);
   callback_seen := true; (#enterVal original) pair)
val watched : PolyML.NameSpace.nameSpace = {
  lookupVal = #lookupVal original, enterVal = slow_enter,
  allVal = #allVal original,
  lookupType = #lookupType original, enterType = #enterType original,
  allType = #allType original,
  lookupFix = #lookupFix original, enterFix = #enterFix original,
  allFix = #allFix original,
  lookupStruct = #lookupStruct original, enterStruct = #enterStruct original,
  allStruct = #allStruct original,
  lookupSig = #lookupSig original, enterSig = #enterSig original,
  allSig = #allSig original,
  lookupFunct = #lookupFunct original, enterFunct = #enterFunct original,
  allFunct = #allFunct original }
val _ = QUse.observedNamespace := SOME watched
val _ = QUse.useScript "callback-input.sml"
val _ = QUse.observedNamespace := NONE
val _ = if !callback_seen then () else raise Fail "namespace callback not used"
val stamp = QUse.trace_stop ()
val _ = print ("TRACE_MARKER\t" ^ Int.toString stamp ^ "\n")
val _ = QUse.trace_report ()
val _ = print "NAMESPACE_CALLBACK_PASS\n"
