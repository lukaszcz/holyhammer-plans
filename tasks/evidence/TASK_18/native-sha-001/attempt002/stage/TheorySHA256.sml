(* SHA-256 over SML byte strings. Used only for provenance, under the
   collision-resistance assumption; observation identities remain exact. *)
(* A single algorithm serves both word representations. Standard ML
   functors are top-level; the implementation backends remain local. *)
functor TheorySHA256Fn (W : sig
    type word
    val fromPair : Word.word * Word.word -> word
    val fromInt : int -> word
    val toInt : word -> int
    val andb : word * word -> word
    val orb : word * word -> word
    val xorb : word * word -> word
    val notb : word -> word
    val + : word * word -> word
    val >> : word * Word.word -> word
    val << : word * Word.word -> word
  end) =
  struct
    infix 7 ++
    val op ++ = W.+
    fun rotr (x,n) = W.orb (W.>>(x,Word.fromInt n),
                              W.<<(x,Word.fromInt (32-n)))
    fun xor3 (a,b,c) = W.xorb (W.xorb (a,b),c)
    val constants : W.word vector = Vector.fromList (map W.fromPair [
      (0wx428a,0wx2f98),(0wx7137,0wx4491),(0wxb5c0,0wxfbcf),(0wxe9b5,0wxdba5),
      (0wx3956,0wxc25b),(0wx59f1,0wx11f1),(0wx923f,0wx82a4),(0wxab1c,0wx5ed5),
      (0wxd807,0wxaa98),(0wx1283,0wx5b01),(0wx2431,0wx85be),(0wx550c,0wx7dc3),
      (0wx72be,0wx5d74),(0wx80de,0wxb1fe),(0wx9bdc,0wx06a7),(0wxc19b,0wxf174),
      (0wxe49b,0wx69c1),(0wxefbe,0wx4786),(0wx0fc1,0wx9dc6),(0wx240c,0wxa1cc),
      (0wx2de9,0wx2c6f),(0wx4a74,0wx84aa),(0wx5cb0,0wxa9dc),(0wx76f9,0wx88da),
      (0wx983e,0wx5152),(0wxa831,0wxc66d),(0wxb003,0wx27c8),(0wxbf59,0wx7fc7),
      (0wxc6e0,0wx0bf3),(0wxd5a7,0wx9147),(0wx06ca,0wx6351),(0wx1429,0wx2967),
      (0wx27b7,0wx0a85),(0wx2e1b,0wx2138),(0wx4d2c,0wx6dfc),(0wx5338,0wx0d13),
      (0wx650a,0wx7354),(0wx766a,0wx0abb),(0wx81c2,0wxc92e),(0wx9272,0wx2c85),
      (0wxa2bf,0wxe8a1),(0wxa81a,0wx664b),(0wxc24b,0wx8b70),(0wxc76c,0wx51a3),
      (0wxd192,0wxe819),(0wxd699,0wx0624),(0wxf40e,0wx3585),(0wx106a,0wxa070),
      (0wx19a4,0wxc116),(0wx1e37,0wx6c08),(0wx2748,0wx774c),(0wx34b0,0wxbcb5),
      (0wx391c,0wx0cb3),(0wx4ed8,0wxaa4a),(0wx5b9c,0wxca4f),(0wx682e,0wx6ff3),
      (0wx748f,0wx82ee),(0wx78a5,0wx636f),(0wx84c8,0wx7814),(0wx8cc7,0wx0208),
      (0wx90be,0wxfffa),(0wxa450,0wx6ceb),(0wxbef9,0wxa3f7),(0wxc671,0wx78f2)])
    val max_bytes = 16 * 1024 * 1024
    fun digest text =
      if size text > max_bytes then NONE else
      let
        val n = size text
        val total = ((n + 9 + 63) div 64) * 64
        (* The input limit guarantees that its bit length fits in 32 bits. *)
        val bitlen = W.<<(W.fromInt n,0w3)
        fun byte i =
          if i < n then Char.ord (String.sub (text,i))
          else if i = n then 128
          else if i >= total - 4 then
            W.toInt (W.andb
              (W.>>(bitlen, Word.fromInt (8 * (total - 1 - i))),W.fromInt 255))
          else 0
        val state : W.word array = Array.fromList (map W.fromPair
          [(0wx6a09,0wxe667), (0wxbb67,0wxae85),
           (0wx3c6e,0wxf372), (0wxa54f,0wxf53a),
           (0wx510e,0wx527f), (0wx9b05,0wx688c),
           (0wx1f83,0wxd9ab), (0wx5be0,0wxcd19)])
        val schedule : W.word array = Array.array (64,W.fromInt 0)
        fun at i = Array.sub (schedule,i)
        fun s0 x = xor3 (rotr(x,7),rotr(x,18),W.>>(x,0w3))
        fun s1 x = xor3 (rotr(x,17),rotr(x,19),W.>>(x,0w10))
        fun block base =
          let
            fun initial i =
              if i=16 then () else
              let val p = base + 4*i
                  val x = List.foldl
                    (fn (j,a) => W.orb (W.<<(a,0w8),W.fromInt(byte(p+j))))
                    (W.fromInt 0) [0,1,2,3]
              in Array.update(schedule,i,x); initial (i+1) end
            fun expand i =
              if i=64 then () else
                (Array.update(schedule,i,
                   s1 (at (i-2)) ++ at (i-7) ++ s0 (at (i-15)) ++ at (i-16));
                 expand (i+1))
            fun round (64,a,b,c,d,e,f,g,h) = [a,b,c,d,e,f,g,h]
              | round (i,a,b,c,d,e,f,g,h) =
                let
                  val big1 = xor3 (rotr(e,6),rotr(e,11),rotr(e,25))
                  val choice = W.xorb (W.andb(e,f),W.andb(W.notb e,g))
                  val t1 = h ++ big1 ++ choice ++
                    Vector.sub(constants,i) ++ at i
                  val big0 = xor3 (rotr(a,2),rotr(a,13),rotr(a,22))
                  val majority = xor3 (W.andb(a,b),W.andb(a,c),W.andb(b,c))
                  val t2 = big0 ++ majority
                in round (i+1,t1 ++ t2,a,b,c,d ++ t1,e,f,g) end
            val _ = initial 0
            val _ = expand 16
            val result = round (0,Array.sub(state,0),Array.sub(state,1),
              Array.sub(state,2),Array.sub(state,3),Array.sub(state,4),
              Array.sub(state,5),Array.sub(state,6),Array.sub(state,7))
            fun update (_,[]) = ()
              | update (i,x::xs) =
                  (Array.update(state,i,Array.sub(state,i) ++ x);
                   update(i+1,xs))
          in update (0,result) end
        fun blocks i = if i=total then () else (block i; blocks (i+64))
        val _ = blocks 0
        val digits = "0123456789abcdef"
        fun hexword x = String.implode (List.tabulate (8, fn i =>
          String.sub (digits,W.toInt (W.andb
            (W.>>(x,Word.fromInt (28-4*i)),W.fromInt 15)))))
      in SOME (String.concat
        (List.tabulate (8,fn i => hexword (Array.sub (state,i))))) end
  end
local
  (* Two 16-bit limbs work even on implementations with 31-bit words. *)
  structure SHA256Limbs =
  struct
    type word = Word.word * Word.word
    val mask = 0wxFFFF : Word.word
    fun fromPair pair = pair
    fun fromInt n = (Word.fromInt (n div 65536), Word.fromInt (n mod 65536))
    fun toInt (hi,lo) = Word.toInt hi * 65536 + Word.toInt lo
    fun andb ((a,b),(c,d)) = (Word.andb(a,c),Word.andb(b,d))
    fun orb ((a,b),(c,d)) = (Word.orb(a,c),Word.orb(b,d))
    fun xorb ((a,b),(c,d)) = (Word.xorb(a,c),Word.xorb(b,d))
    fun notb (a,b) = (Word.xorb(a,mask),Word.xorb(b,mask))
    fun op + ((a,b),(c,d)) =
      let val low = Word.+(b,d)
          val high = Word.+(Word.+(a,c),Word.>>(low,0w16))
      in (Word.andb(high,mask),Word.andb(low,mask)) end
    fun op >> ((hi,lo),shift) =
      let val n = Word.toInt shift in
        if n >= 32 then (0w0,0w0)
        else if n >= 16 then (0w0,Word.>>(hi,Word.fromInt (n-16)))
        else if n = 0 then (hi,lo)
        else (Word.>>(hi,shift), Word.andb(mask,
          Word.orb(Word.>>(lo,shift),Word.<<(hi,Word.fromInt (16-n)))))
      end
    fun op << ((hi,lo),shift) =
      let val n = Word.toInt shift in
        if n >= 32 then (0w0,0w0)
        else if n >= 16 then (Word.andb(mask,
          Word.<<(lo,Word.fromInt (n-16))),0w0)
        else if n = 0 then (hi,lo)
        else (Word.andb(mask,Word.orb(Word.<<(hi,shift),
          Word.>>(lo,Word.fromInt (16-n)))),Word.andb(mask,Word.<<(lo,shift)))
      end
  end
  (* All operands remain unsigned 32-bit values. The constants are built
     from 16-bit limbs so this structure also initializes on 31-bit hosts;
     its digest is selected only when a native word can hold all 32 bits. *)
  structure SHA256Native =
  struct
    type word = Word.word
    val mask = Word.orb(Word.<<(0wxFFFF,0w16),0wxFFFF)
    fun fromPair (hi,lo) = Word.orb(Word.<<(hi,0w16),lo)
    val fromInt = Word.fromInt
    val toInt = Word.toInt
    val andb = Word.andb
    val orb = Word.orb
    val xorb = Word.xorb
    fun notb x = Word.xorb(x,mask)
    fun op + (a,b) = Word.andb(Word.+(a,b),mask)
    val op >> = Word.>>
    fun op << (x,n) = Word.andb(Word.<<(x,n),mask)
  end
  structure LimbDigest = TheorySHA256Fn(SHA256Limbs)
  structure NativeDigest = TheorySHA256Fn(SHA256Native)
in
  structure TheorySHA256 :> TheorySHA256 =
  struct
    val digest = if Word.wordSize >= 32 then NativeDigest.digest
                 else LimbDigest.digest
  end
end
