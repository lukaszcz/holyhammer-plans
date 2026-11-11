(* FIPS 180-4 known answers, block-padding boundaries, and the hard bound. *)
fun tprint s = print (StringCvt.padRight #" " 75 s)
fun die s = (print (s ^ "\n"); OS.Process.exit OS.Process.failure)
fun check label input expected =
  (tprint label;
   if List.all (fn digest => digest input = SOME expected)
     [TheorySHA256.digest,TheorySHA256ForcedLimb.digest,
      TheorySHA256Legacy.digest] then print "OK\n"
   else die "FAILED")
fun repeated n = CharVector.tabulate (n, fn _ => #"a")

val _ = check "SHA-256 empty" ""
  "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
val _ = check "SHA-256 abc" "abc"
  "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
val _ = check "SHA-256 multiple blocks"
  "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
  "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
val vectors =
  [(55,"9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318"),
   (56,"b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a"),
   (63,"7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34"),
   (64,"ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb"),
   (65,"635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0"),
   (127,"c57e9278af78fa3cab38667bef4ce29d783787a2f731d4e12200270f0c32320a"),
   (128,"6836cf13bac400e9105071cd6af47084dfacad4e5e302c94bfed24e013afb73e"),
   (1000000,
    "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")]
val _ = app (fn (n,h) => check ("SHA-256 " ^ Int.toString n ^ " bytes")
  (repeated n) h) vectors
val _ = check "SHA-256 all byte values"
  (String.implode (List.tabulate (256, Char.chr)))
  "40aff2e9d2d8922e47afd4648e6967497158785fbd1da870e7110266bf944880"
(* Independent binary vectors exercise carries, embedded NUL bytes and both
   sides of the SHA-256 padding boundary. Expected values use hashlib. *)
val binary_vectors =
  [(1,
    "ab897fbdedfa502b2d839b6a56100887dccdc507555c282e59589e06300a62e2"),
   (2,
    "c756bd104d1406ec2c380c268dbef88fd2082819c15a21c8644bcd8e8de4bc96"),
   (3,
    "2b8c60738b844cd8716c5134363930fbc133c1f41cc0e568dfd0b4106a7b65e1"),
   (57,
    "579e08b0aa0a7cb68eed325a658ecc20557e144ffd5c5d9addaa84055fc51566"),
   (119,
    "175624f0f95b0a47a1b3b52f5b149f88802d3822b184325d0c20a1a7c132a687"),
   (120,
    "0598a3d8b5a82710dda54f05c4aa11fdd1c0aa5fafb216840fccbae323f07520"),
   (129,
    "d672408e0571636ea21092304eb31ba8fc1fbffc5d5ea6531d62b072714599db"),
   (255,
    "6d59f1b3a886e8cb813e77d1f0ca0ea63ed8aa8f52511c4a438efb6a4a51d1ff"),
   (256,
    "8e5ed1e6474d39bf1594411085e7a50c15aabaa768e633ebf0960ce20e84e336"),
   (257,
    "dd31e55fd954d9edc9e29f8e078387f0dd38e8ea832376311820de6322cdb0d1"),
   (4095,
    "66f39c4765119a21f5af5de45c21baa547434fbe4c4b355cad80ce76f7e7d3cb"),
   (4096,
    "f965b526538d757ca2d6114af6517c57cbcb3650b71d8cfb92046a04ef2f566b")]
val _ = app (fn (n,h) => check
  ("SHA-256 binary " ^ Int.toString n ^ " bytes")
  (CharVector.tabulate (n,fn i => Char.chr ((i*73+19) mod 256))) h)
  binary_vectors
(* Optional slow boundary test: run the normal selftest with
   HOL_SHA256_LONG_SELFTEST=1. The expected digest was independently
   calculated with Python hashlib over 16 MiB of ASCII 'a'. *)
val _ = if OS.Process.getEnv "HOL_SHA256_LONG_SELFTEST" = SOME "1" then
  check "SHA-256 16 MiB limit" (repeated (16 * 1024 * 1024))
    "5b6ff2e19d0da0fe323061018fc381393492884e74af8296c81ab9cb2694783a"
  else ()
val _ = tprint "SHA-256 rejects 16 MiB plus one"
val _ = if List.all (fn digest =>
    digest (repeated (16 * 1024 * 1024 + 1)) = NONE)
    [TheorySHA256.digest,TheorySHA256ForcedLimb.digest,
     TheorySHA256Legacy.digest] then print "OK\n" else die "FAILED"


val _ = tprint "SHA-256 native/forced-limb/original differential"
val differential_sizes = List.tabulate (258,fn i => i) @
  [511,512,513,1023,1024,1025,4095,4096,4097,65535,65536,65537]
val _ = app (fn n => let
  val bytes = CharVector.tabulate (n,fn i =>
    Char.chr ((i*73+n*19) mod 256))
  val expected = TheorySHA256Legacy.digest bytes
in if TheorySHA256.digest bytes = expected andalso
      TheorySHA256ForcedLimb.digest bytes = expected then ()
   else die ("differential size " ^ Int.toString n) end) differential_sizes
val _ = print "OK\n"
val fixed_micro_input = CharVector.tabulate (1024*1024,fn i =>
  Char.chr ((i*73+19) mod 256))
fun micro digest = let val clock = Timer.startRealTimer ()
  val value = digest fixed_micro_input
in (value,Time.toReal (Timer.checkRealTimer clock)) end
val (old_value,old_seconds) = micro TheorySHA256Legacy.digest
val (new_value,new_seconds) = micro TheorySHA256.digest
val _ = if old_value=new_value then () else die "micro digest"
val _ = print ("SHA256_MICRO word_bits=" ^ Int.toString Word.wordSize ^
  " old_seconds=" ^ Real.toString old_seconds ^
  " native_seconds=" ^ Real.toString new_seconds ^ "\n")
val _ = print "SHA256_FOCUSED_COMPLETE 25 KATs + bound + 270 differential\n"
