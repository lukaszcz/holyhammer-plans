"""Literal packed-reader oracle through the existing codec fixture only."""
from pathlib import Path
import sys
stage=Path(sys.argv[1])
here=Path(__file__).resolve().parent

def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4]+extra+'\nend\n'

p=stage/'hhLearnDelta.sml'
s=p.read_text()
a='    val packed_native_word_read = case Int.maxInt of'
assert s.count(a)==1
s=s.replace(a,'''    val test_packed_read_old=ref false
    val test_packed_read_narrow=ref false
    val test_packed_array_reads=ref 0
'''+a)
a='''                in if packed_native_word_read then
                    LargeWord.toInt(PackWord32Big.subArr(array,at))'''
b='''                in if not(!test_packed_read_old) andalso
                    not(!test_packed_read_narrow) andalso
                    packed_native_word_read then
                    (test_packed_array_reads:= !test_packed_array_reads+1;
                     LargeWord.toInt(PackWord32Big.subArr(array,at)))'''
assert s.count(a)==1
s=s.replace(a,b)
a='    fun packed_frame_length n = decimal_width n+1+n'
assert s.count(a)==1
s=s.replace(a,'''    val test_packed_vector_product=packed_word
    fun test_old_packed_word (program,at) = let
      val offset=4*at
      fun byte n=Word8.toInt(Word8Vector.sub(program,offset+n))
    in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
    fun packed_word pair=if !test_packed_read_old orelse
        !test_packed_read_narrow then test_old_packed_word pair
      else test_packed_vector_product pair
'''+a)
p.write_text(append(s,(here/'packed-read-fixture.sml').read_text()))
p=stage/'hhLearnDelta.sig'
p.write_text(append(p.read_text(),''.join(
  '  val test_packed_read_'+name+' : unit -> bool\n'
  for name in ['values','fences','ledgers','public','malformed'])+
  '  val test_packed_read_micro : unit -> unit\n'))
p=stage/'selftest.sml'
p.write_text(append(p.read_text(),(here/'packed-read-selftest.sml').read_text()))
