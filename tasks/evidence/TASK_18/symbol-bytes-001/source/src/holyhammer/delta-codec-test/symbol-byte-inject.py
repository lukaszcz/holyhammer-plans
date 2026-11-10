"""Private byte/certificate branch, ownership and original-fault regressions."""
from pathlib import Path
import sys

stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent


def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


p = stage / 'hhLearnDelta.sml'
s = p.read_text()
anchor = ('      val byte_symbols=Option.isSome world andalso '
          'standard_arity_hooks()')
assert s.count(anchor) == 1
s = s.replace(anchor, '''      val byte_symbols=not(!test_symbol_byte_disabled)
        andalso not(!test_symbol_no_fill) andalso
        Option.isSome world andalso standard_arity_hooks()''')
anchor = 'val test_symbol_no_fill = ref false\n'
assert s.count(anchor) == 1
s = s.replace(anchor, anchor + '''val test_symbol_byte_disabled=ref false
val test_symbol_byte_admitted=ref 0
val test_symbol_byte_probe=ref(fn(_ : string * int)=>())
''')
anchor = ('          val generation= !symbol_generation\n'
          '          val _=check_current()')
assert s.count(anchor) == 1
s = s.replace(anchor, '''          val generation= !symbol_generation
          val _=(!test_symbol_byte_probe)("before",i)
          val _=check_current()''')
anchor = 'Word8Array.update(values,i,0w1)'
assert s.count(anchor) == 2
s = s.replace(anchor, '(' + anchor +
              ';(!test_symbol_byte_probe)("after",i))')
anchor = '            val _ = symbol_registration := SOME cell'
assert s.count(anchor) == 1
s = s.replace(anchor, '''            val _=if byte_symbols then
              test_symbol_byte_admitted:= !test_symbol_byte_admitted+1 else()
''' + anchor)
anchor = 'test_cached=fn i => Option.isSome (cached_symbol i),'
assert s.count(anchor) == 1
s = s.replace(anchor, '''test_cached=fn i => cached_byte i orelse
          Option.isSome(cached_symbol i),
        test_byte_live=fn()=>case !symbols of ByteSymbols _=>true
          | SharedSymbols(ByteSymbols _,_)=>true | _=>false,
        test_mark_count=fn()=>let
          fun count values=Word8Array.foldl
            (fn(w,n)=>if w=0w1 then n+1 else n)0 values
        in case !symbols of ByteSymbols values=>count values
          | SharedSymbols(ByteSymbols values,_)=>count values | _=>0 end,''')
p.write_text(append(s, (here / 'symbol-byte-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(append(p.read_text(), '''
  val test_symbol_bytes_parity : context -> string -> bool
  val test_symbol_bytes_fallback : context -> string -> bool
  val test_symbol_bytes_lifecycle : context -> string -> bool
  val test_symbol_bytes_interrupts : context -> string -> bool
  val test_symbol_byte_mode : bool -> (unit -> 'a) -> 'a * int
'''))
p = stage / 'selftest.sml'
extra = (here / 'symbol-byte-selftest.sml').read_text()
p.write_text(append(p.read_text(), extra))
