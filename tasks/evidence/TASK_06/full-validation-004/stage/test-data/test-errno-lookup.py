#!/usr/bin/env python3
"""Exercise the actual errno lookup order with a simulated symbol table."""
from pathlib import Path
import subprocess
import unittest


class ErrnoLookup(unittest.TestCase):
    def test_accessor_fallback_and_missing(self):
        source = (Path(__file__).resolve().parent.parent /
                  'hhProver.sml').read_text()
        start = source.index('  fun find_errno []')
        end = source.index('  fun error_code ()', start)
        lookup = source[start:end]
        names = lookup.split('(find_errno ', 1)[1].split(']', 1)[0] + ']'
        program = '''
val available = ref "";
val attempts = ref ([] : string list);
structure Foreign = struct
  val executable = ();
  val cPointer = ();
  fun getSymbol () name =
    (attempts := !attempts @ [name];
     if name = !available then name else raise Fail "missing");
  fun buildCall0 (name, (), ()) = name;
end;
val executable = ();
''' + lookup + '''
fun check (name, expected) =
  (available := name; attempts := [];
   if find_errno @NAMES@ = name
      andalso !attempts = expected then () else raise Fail "fallback");
val _ = check ("__errno_location", ["__errno_location"]);
val _ = check ("__error", ["__errno_location", "__error"]);
val _ = check ("___errno", ["__errno_location", "__error", "___errno"]);
val _ = (available := "___errno"; attempts := []);
val _ = if find_errno @NAMES@ = "___errno"
        then () else raise Fail "Solaris fallback";
val _ = (available := "none";
         (find_errno @NAMES@;
          raise Fail "missing accessor accepted")
         handle Fail "cannot locate C errno accessor" => ());
print "errno lookup OK\\n";
'''
        program = program.replace('@NAMES@', names)
        # Initialization invokes the real frozen list; make Solaris the only
        # available accessor before evaluating that declaration.
        program = program.replace('val available = ref "";',
                                  'val available = ref "___errno";')
        result = subprocess.run(['poly', '--error-exit'], input=program,
                                text=True, capture_output=True, timeout=20)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('errno lookup OK', result.stdout)


if __name__ == '__main__':
    unittest.main()
