from pathlib import Path
p=Path('src/holyhammer/hhLearnDelta.sml');s=p.read_text().replace('''            if same (text,expected) then saved goal_for active compatibility text
            else raise Fail "saved subject"''','''            if same (text,expected) then
              saved goal_for active compatibility text
            else raise Fail "saved subject"''');p.write_text(s)
p=Path('src/holyhammer/delta-codec-test/run.sh');s=p.read_text()
baseline=Path('.agent-files/document-spans-001/baseline/src/holyhammer/hhLearnDelta.sml').read_text()
a=baseline.index('  fun document goal_for ');b=baseline.index('  fun canonical_int ',a)
oracle=baseline[a:b].replace('fun document goal_for','fun oracle_document goal_for',1)
anchor="anchor = '  fun goal_with_live live arities fuel descriptors active s = let'\nreplace_once(anchor, oracle + legacy"
addition='''# The frozen owned document path is an independent allocation/debit oracle.
owned_document = '''+'"""'+oracle+'"""'+'''
replace_once('  fun document goal_for ', owned_document +
  '  fun document goal_for ')
'''
assert s.count(anchor)==1;s=s.replace(anchor,addition+anchor)
anchor='''  val test_span_bounds : unit -> bool'''
extra='''
  type span_document_input =
    {key:string,compatibility:string,schema:string,subject:string option,
     features:int list}
  datatype span_document_result = SpanDocumentValue of int
    | SpanDocumentError of codec_error | SpanDocumentInterrupt
  val test_span_document : bool -> int -> int -> int -> int ->
    span_document_input -> span_document_result * int * int * int list *
      (string * bool * string) list
  val test_span_hash : string -> int -> int -> int'''
assert s.count(anchor)==1;s=s.replace(anchor,anchor+extra)
anchor='''fun test_span_bounds () = let'''
extra='''type span_document_input =
  {key:string,compatibility:string,schema:string,subject:string option,
   features:int list}
datatype span_document_result = SpanDocumentValue of int
  | SpanDocumentError of codec_error | SpanDocumentInterrupt
fun test_span_document old initial step_limit scan_limit interrupt_at
    ({key,compatibility,schema,subject,features}:span_document_input) = let
  val used = ref initial and steps = ref 0 and scan = ref 0
  val events = ref [] and goals = ref []
  fun goal context active text = goals := (context,active,text) :: !goals
  val result = Exn.capture (codec_guard 1000000 (fn () => let
    val _ = Codec.byte_budget := SOME used
    val _ = codec_compare_steps := (fn () =>
      (steps := !steps+1;
       if !steps>step_limit then
         raise CodecFailure (Resource "comparison work") else ()))
    val _ = codec_compare_bytes := (fn n =>
      (events := n :: !events;
       if length (!events)=interrupt_at then raise Interrupt else ();
       if n>scan_limit - !scan then
         raise CodecFailure (Resource "comparison scan") else ();
       scan := !scan+n))
  in (if old then Codec.oracle_document else Codec.document)
       goal true key compatibility schema subject features end)) ()
  val outcome = case result of Exn.Res n => SpanDocumentValue n
    | Exn.Exn (CodecFailure error) => SpanDocumentError error
    | Exn.Exn Interrupt => SpanDocumentInterrupt
    | Exn.Exn error => raise error
in (outcome,!used,!steps,rev (!events),rev (!goals)) end
fun test_span_hash owner start len =
  Codec.span_hash {owner=owner,start=start,len=len}
'''
assert s.count(anchor)==1;s=s.replace(anchor,extra+anchor)
p.write_text(s)
