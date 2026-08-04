# Type encodings and lambda-handling: verified literature survey

Phase 2 (translation portfolio) literature research, 2026-08-04.

All quotes below are verbatim from the plain-text extractions
(`pdftotext -layout`) archived in `../papers/`, with three
mechanical allowances: (a) runs of whitespace/line breaks are
collapsed, (b) words hyphenated across line breaks are rejoined,
and (c) pdftotext mangles the paper's decorated letters — the LMCS
paper's monomorphic-encoding names t-tilde / g-tilde / n-tilde
(Isabelle's `mono_*` family) come out as `et`, `e g`, `e n`; where a
quote contains such an artifact I add a bracketed gloss `[= …]`.
Bracketed ellipses `[...]` mark elisions.  Claims I could not check
against an archived source are explicitly marked UNVERIFIED (there
is exactly one, in §8).

Notation used throughout (following the LMCS paper and the
Sledgehammer manual): `e` = full type erasure; `a` = type
arguments; `t` = type tags; `g` = type guards; `?` = lightweight
(monotonicity-based) variant; `??` = featherweight variant; `@` =
cover-based variant; `n` = native types.  Polymorphic encodings are
plain (`poly_*` in Isabelle); monomorphic ones are the tilde'd
(`mono_*` / `raw_mono_*`) versions.

---

## 1. Blanchette, Böhme, Popescu, Smallbone — "Encoding Monomorphic and Polymorphic Types"

- Citation: J. C. Blanchette, S. Böhme, A. Popescu, N. Smallbone,
  *Encoding Monomorphic and Polymorphic Types*, Logical Methods in
  Computer Science 12(4:13), 2016.  Earlier version in TACAS 2013.
- URL: https://www.cs.vu.nl/~jbe248/enc_types_article.pdf
  (author copy; also arXiv:1609.08916)
- Archived: `../papers/blanchette-encoding-types-lmcs2016.{pdf,txt}`
  (51 pp.)
- Verified: the complete encoding taxonomy with formal definitions
  (Defs. 20–69), the monotonicity inference calculus (Defs. 57–59),
  the implementation notes (monomorphisation parameters, hAPP/hBOOL,
  Inf(Φ) via introspection), and the full evaluation (Figs. 2–4).

### 1.1 Taxonomy and formal definitions (reimplementation level)

Four traditional encodings, plus the improvements:

> "There are four main traditional approaches to encoding
> polymorphic types: full type erasure, type arguments, type tags,
> and type guards [18,22,29,36]."

Distinguished symbols (Convention 18): a nullary type constructor
`ϑ` (types-as-terms), a function `t : ∀α. α → α` (tag), a predicate
`g : ∀α. α → o` (guard).

**Full erasure `e`** — erase all type arguments, type quantifiers,
and types on term quantifiers; adds no axioms.  Complete but
unsound:

> "full type erasure is generally unsound in the presence of
> equality because equality can be used to encode cardinality
> constraints on domains.  For example, the axiom ∀U : unit. U ≈
> unity forces the domain of unit to have only one element."

> "An additional issue with full type erasure is that it confuses
> distinct monomorphic instances of polymorphic symbols."

**Type arguments `a`** — encode types as terms (each n-ary type
constructor becomes an n-ary function symbol, type variables become
term variables) and pass one extra term argument per type argument
of each polymorphic symbol.  Still unsound (same equality issue),
but resolves overloading.  Generalised to `a_x` by a *type argument
filter* x selecting which type-argument positions to keep
(Defs. 26–27); `e` and `a` are the none/all special cases.

**Type tags `t`** (traditional) — wrap every term and subterm:

> "this scheme relies on a distinguished binary function
> t(⟨⟨σ⟩⟩, t) that 'annotates' each term t with its type σ encoded
> as a term ⟨⟨σ⟩⟩.  The tags make most type arguments superfluous."

Definition 30: tag every function-application result and every
variable occurrence; then keep only *phantom* type arguments
(type variables not occurring in the symbol's argument/result
types, Def. 29 — these encode type-class predicates), then erase.

**Type guards `g`** (traditional) — Definition 35: relativise
quantifiers,

> "⟨⟨∀X : σ. ϕ⟩⟩g = ∀X : σ. g⟨σ⟩(X) → ⟨⟨ϕ⟩⟩g   ⟨⟨∃X : σ. ϕ⟩⟩g =
> ∃X : σ. g⟨σ⟩(X) ∧ ⟨⟨ϕ⟩⟩g"

and add typing axioms for every function symbol plus inhabitation:

> "∀ᾱ. X̄ : σ̄. (⋀j g⟨σj⟩(Xj)) → g⟨σ⟩(f⟨ᾱ⟩(X̄)) for f : ∀ᾱ. σ̄ → σ ∈ F
> ; ∀α. ∃X : α. g⟨α⟩(X)"

Guards keep only *noninferable* type arguments (Def. 34: those not
occurring in any term argument's type).

> "The last typing axiom in the above definition witnesses
> inhabitation of every type.  It is necessary for completeness."

**Cover-based `t@`, `g@`** (§4) — supply protectors only for a
minimal "cover" of term-argument positions from which the type
arguments can be inferred:

> "The cover-based encodings capitalise on this, by supplying only
> a minimum of protectors and adding typing axioms that effectively
> compute the type of function symbols from a selection of their
> term arguments' types—the 'cover'."

**Monotonicity-based, monomorphic case (§5)** — the two-stage
scheme:

> "1. Selectively introduce protectors (tags or guards) without
> erasing any types: 1.1. Infer monotonicity to identify the
> possibly nonmonotonic types in the problem.  1.2. Introduce
> protectors for the universal variables of possibly nonmonotonic
> types.  1.3. If necessary (depending on the encoding), generate
> typing axioms for any function symbol whose result type is
> possibly nonmonotonic [...] 2. Erase all the types."

Soundness pivot (Theorem 54): "Full type erasure is sound for
monotonic monomorphic problems."

*Lightweight tags* `t̃?` (Def. 62): tag exactly the terms whose type
is not inferred monotonic (no axioms).  *Featherweight tags* `t̃??`
(Def. 64): tag only naked universal variables of possibly
nonmonotonic types plus existentials (as `t(X) ≈ X` conjuncts), and
add round-trip axioms

> "∀X̄ : σ̄. t_σ(f(X̄)) ≈ f(X̄)  for f : σ̄ → σ ∈ F such that σ ⋫ Φ ;
> ∃X : σ. t_σ(X) ≈ X  for σ ⋫ Φ that is not the result type of a
> symbol in F"

*Lightweight guards* `g̃?` (Def. 67): guard quantified variables of
possibly nonmonotonic types only; typing axioms `g_σ(f(X̄))` for
symbols with possibly nonmonotonic result type, plus inhabitation.
*Featherweight guards* `g̃??` (Def. 69):

> "identical to the lightweight encoding [g̃?] except that the
> condition 'if σ ⊳ Φ' in the ∀ case is weakened to 'if σ ⊳ Φ or
> X ∉ NV(ϕ)'."

i.e. guard only variables that actually occur naked.  Section 6
lifts all four to full rank-1 polymorphism (correct, via "complete
monomorphisation" `∞` as proof device); §6's encodings are
Isabelle's `poly_tags?/poly_guards?/...` family.

**Native**: `ñ` = monomorphic native types (TFF0-style sorts),
`n` = polymorphic native (Alt-Ergo).  Remark 39 notes untyped `e`
can be replaced by a two-sorted variant for provers with sorts.

### 1.2 Monotonicity inference calculus

Definition 52 (monotonicity): a set S of types is monotonic in Φ if
every model can be turned into a model where the S-domains are
infinite and all other domains keep their size.  Inference is
syntactic, via *naked variables* (Def. 57):

> "The calculus is based on the observation that a type σ must be
> monotonic if the problem expressed in NNF contains no positive
> literal of the form X^σ ≈ t or t ≈ X^σ, where X is universal.  We
> call such an occurrence of X a naked occurrence."

NV is computed structurally (equations contribute their variable
sides; ∃ binds its variable away; ¬p, ≉ contribute nothing).
Calculus ⊳ (Def. 59) — two rules:

> "σ ∈ Inf(Φ) ⟹ σ ⊳ Φ        NV(Φ) ∩ {X^σ | X ∈ V} = ∅ ⟹ σ ⊳ Φ"

where Inf(Φ) is any set of types guaranteed infinite.  Crucially,
they tested Claessen et al.'s stronger (SAT-based) calculus and
rejected it for hammer use:

> "Whilst the calculus proved successful on a subset of the TPTP
> benchmarks [30], we assessed its suitability on about 1000
> problems generated by Sledgehammer and found no improvement on
> the simple calculus.  For this reason, we restrict our attention
> to the first calculus."

Implementation of Inf via proof-assistant introspection rather than
Infinox-style inference (§7.3):

> "Isabelle's datatypes are registered with their constructors; if
> some of them are recursive, or take an argument of an infinite
> type, the datatype must be infinite and hence monotonic."

with the polymorphic membership test maintained over two sets J
(surely infinite) and N (possibly nonmonotonic):

> "σ ⊳ Φ ⟺ (∃τ ∈ J. ∃ρ. σ = τρ) ∨ (∀τ ∈ N. ∄ρ. σρ = τρ)"

Caveat for reconstruction (§7.4): the implementation trusts
background-theory infinity, so erased-type proofs can occasionally
be spurious w.r.t. the problem alone ("the implementation is less
rigorous; it will happily treat types that are known to be infinite
in the Isabelle background theories even if Φ itself does not imply
infinity of the types").

### 1.3 Monomorphisation and higher-order elimination (§7.1–7.2)

Monomorphisation is a 3-stage fixpoint of matching mono-symbols
against polymorphic axioms, with bounds:

> "To ensure termination, the iterations performed in stage 2 are
> limited to a configurable number K.  To curb the exponential
> growth, the algorithm also enforce an upper bound ∆ on the number
> of new formulae.  Sledgehammer operates with K = 3 and ∆ = 200 by
> default, so that a problem with 500 formulae comprises at most
> 700 formulae after monomorphisation."

Higher-order elimination (the pipeline a HOL4 hammer must mirror):

> "2. Eliminate the higher-order constructs [22, §2.1].
> λ-abstractions are rewritten to SK combinators or to
> supercombinators (λ-lifting).  Functions are passed varying
> numbers of arguments via an apply operator hAPP : ∀α, β.
> fun(α, β) × α → β (where fun is uninterpreted).  Boolean terms
> are converted to formulae using a unary predicate hBOOL : bool →
> o (where bool is uninterpreted)."

> "Sledgehammer computes the minimum arity n needed for each symbol
> and passes the first n arguments directly, falling back on hAPP
> for additional arguments.  In general, more arguments can be
> passed directly if monomorphisation is performed before hAPP is
> introduced, because each monomorphic instance of a polymorphic
> symbol is considered individually."

Type classes: "they are encoded as polymorphic predicates ∀α. o
(where α is a phantom type variable [...]).  The type class
hierarchy is expressible as Horn clauses."

### 1.4 Evaluation conclusions (Figs. 2–3: E 1.8, SPASS 3.8ds, Vampire 3.0, Alt-Ergo 0.95.2, Z3 4.3.2; 2×1000 problems, 50 and 500 facts, 15 s)

Headline (abstract): "Our evaluation finds the new encodings vastly
superior to previous schemes."

The paper's own reading of the tables:

> "• Among the encodings to untyped first-order logic, the
> monomorphic monotonicity-based encodings (especially e g ??
> [= g̃??, i.e. mono_guards??] but also et?? [= t̃??], e g ? [= g̃?],
> and et? [= t̃?]) performed best overall.  Their performance is
> close to that of the provers' native support for simple types
> (e n [= ñ, i.e. mono_native]).  Polymorphic encodings lag behind;
> this is likely due in part to the synergy between the
> monomorphiser and the translation of higher-order constructs."

> "• Among the polymorphic encodings, our novel cover-based and
> monotonicity-based encodings (t@, t?, t??, g@, g?, and g??), with
> the exception of t@, constitute a substantial improvement over
> the traditional sound schemes (t and g)."

> "• As suggested in the literature, there is no clear winner
> between tags and guards."

> "• Despite the proof reconstruction phase, the unsound encoding a
> achieved similar results to the sound polymorphic encodings.  In
> contrast, its monomorphic cousin e e [= ẽ] is generally no match
> for the sound monomorphic schemes."

Representative numbers from Figure 3 (500 facts, solved/1000;
monomorphic rows marked ẽ): Vampire: native ñ 440, g̃? 406, ẽ 406,
t̃?? 406, g̃?? 405 vs polymorphic g?? 349, t 164; E: t̃?? 393, g̃?/g̃??
388/390 vs poly t?? 353, g 205; Z3-TPTP: t̃?? 369, g̃?? 369, ñ 370.
At 50 facts (Fig. 2) the gaps are smaller but the ordering is the
same.  Scale matters: with 500 facts the traditional polymorphic
tags/guards collapse (E: g 205 vs g̃?? 388).  Problem-size stats
(Fig. 4) explain it:

> "The strong correlation between the success rates in Figure 3
> and the average number of symbols in Figure 4 confirms the
> expectation that clutter (whether type arguments, tags, or
> guards) slows down automatic provers."

Portfolio advice (conclusion):

> "using strategy scheduling or parallelism, it is advantageous to
> have each prover employ a combination of encodings with
> complementary strengths."

---

## 2. Meng & Paulson — "Translating Higher-Order Clauses to First-Order Clauses" (JAR 2008)

- Citation: J. Meng, L. C. Paulson, *Translating Higher-Order
  Clauses to First-Order Clauses*, J. Automated Reasoning 40(1),
  35–60, 2008.
- URL: https://www.cl.cam.ac.uk/~lp15/papers/Automation/translations-jar.pdf
- Archived: `../papers/meng-paulson-ho-to-fo-jar2008.{pdf,txt}` (34 pp.)
- Verified: the apply-operator/first-orderization machinery, the
  three type translations and their empirical ranking, the
  soundness numbers, and the λ-translation comparison (§4).

### 2.1 The app operator, Boolean predicate, and minimum-arity optimization

Currying is flattened by a single application operator:

> "the function map can appear sometimes with one argument and
> sometimes with two, due to currying.  We obtain a single arity
> for map by introducing a function application operator, @."

Boolean terms vs formulas: "Our translations address this
distinction by providing a predicate, called B below, to convert a
Boolean term to a formula.  Logically, B(x) means x=True."
Equality inside terms gets a proxy constant `fequal` with the two
bridging clauses "-B(@(@(fequal,X),Y)) | X = Y" and
"B(@(@(fequal,X),X))"; extensionality is provided through a
reserved Skolem function `ext`.

The first-order (minimum-arity) optimization, §2.7:

> "We examine the set of clauses to find the minimum arity of each
> function.  If some function f always appears with at least n
> arguments, then we use @ only for arguments in excess of this
> minimum.  For example, if map always appears with at least one
> argument, then (ignoring types) we translate map F L as
> @(map(F),L)."

> "A related optimization is to eliminate the predicate B for
> boolean-valued functions that are used exclusively as predicates
> and never as arguments of functions."

This is computed per problem, which is why per-formula caching of
translations is impossible (see §6, HOL(y)Hammer, which inherited
exactly this).

### 2.2 Type translations and empirical ranking

Three translations — fully-typed (tag every term with its type),
partially-typed (types on predicates/constants only), constant-typed
(type arguments on constants only) — each optionally with the FO
optimization.  Result:

> "The graphs show that the constant-typed translation does indeed
> yield the highest success rate, while the fully-typed translation
> yields the lowest.  The first-order optimization is beneficial to
> both translations.  The optimized, constant-typed translation is
> clearly best for all three ATPs."

> "The difference between best and worst was up to 20 percentage
> points."

Soundness cost, small axiom sets: "As expected, the fully-typed
translation produced no unsound proofs.  With the partially-typed
translation, one proof was unsound.  With the constant-typed
translation, two proofs were unsound, but with the first-order
optimization, no proofs were unsound.  The additional freedom
offered by the apply operator seems to lend itself mainly to
unsound proofs."  Large axiom sets are far worse: "In a typical
test, all 153 problems were 'proved', but only 53 (or 35 percent)
of these proofs used any conjecture clauses"; in the conclusions,
the unsound-proof proportion "ranged from zero (for our standard
configuration) to 65 percent (for huge problems containing
thousands of irrelevant axioms)."

### 2.3 λ-translations: Curry vs Turner vs λ-lifting (§4)

Setup: Curry combinators I,K,S,B,C with the standard rewrite rules
("this translation is quadratic in the nesting depth of
λ-abstractions"); Turner's S′/B*/C′ as post-optimization; λ-lifting
with four practical refinements (η-contract `λx. f x`; translate
top-level equations `h = λx.…` directly; lift multi-abstraction
clusters as a unit; and:

> "Re-use of existing functions is essential because equal
> abstractions should have identical translations.")

Missed reuse forces extensionality steps: "Proofs take much longer,
and often fail, if they are forced to perform such a step."
(Footnote: experiments showed merely *including* the extensionality
axiom "had no effect on the success rate.")

Findings:

> "For E, λ-lifting delivers a clear benefit.  For SPASS,
> λ-lifting delivers worse results, to a similar degree.  For
> Vampire, λ-lifting is slightly inferior."

With relevance filtering off (fully-typed translation): "Now
λ-lifting delivers a small benefit for both E and SPASS, but a
deficit for Vampire."  Overall:

> "Thus, λ-lifting is beneficial with two automatic provers, but is
> harmful with a third."

and, in the conclusions: "We also compared three approaches to
eliminating λ-abstractions: the five Curry combinators, the eight
Turner combinators (modified), and λ-lifting.  We obtained evidence
in favour of λ-lifting, but it was inconclusive and we expect
further gains to be made here."  Turner combinators "yielded no
convincing improvement."

The paper explicitly claims HOL4 applicability: "The higher-order
logic we have investigated is Isabelle/HOL.  However, our
translations should be equally applicable to the similar logic
implemented in the HOL4 system."

---

## 3. The lam_trans evaluation — Blanchette thesis (2012) and Blanchette–Böhme–Paulson JAR 2013

### 3.1 Blanchette's thesis, §6.4.2/§6.7.3

- Citation: J. C. Blanchette, *Automatic Proofs and Refutations for
  Higher-Order Logic*, PhD thesis, Technische Universität München,
  2012.
- URL: http://mediatum.ub.tum.de/doc/1097834/1097834.pdf
- Archived: `../papers/blanchette-thesis-2012.{pdf,txt}` (183 pp.)
- Verified: definition of the hybrid scheme and the five-way
  empirical comparison (Figure 6.7), plus the resulting defaults.

The hybrid scheme (§6.4.2):

> "we introduced a hybrid scheme that characterizes each λ-lifted
> constant both using a lifted equation c x1 . . . xn = t and via
> Curry combinators."

Evaluation setup (§6.7.3): E/SPASS/Vampire with type encoding g̃??,
Z3 in TPTP mode with ñ, LEO-II and Satallax on THF0; 30 s, 1000
problems per combination, 300 axioms (100 for the HO provers).
Figure 6.7 (solved/1000):

| prover | hidden | combs | lifting | hybrid | lambdas |
|---|---|---|---|---|---|
| E | 373 | 393 | 390 | 394 | – |
| SPASS | 338 | 345 | 347 | 325 | – |
| Vampire | 391 | 403 | 411 | 415 | – |
| Z3 | 342 | 367 | 357 | 360 | – |
| LEO-II | 209 | 196 | 221 | 207 | 205 |
| Satallax | 137 | 138 | 137 | 133 | 139 |
| all provers | 446 | 482 | 478 | 489 | – |

The thesis's reading:

> "These results show that it is appropriate to try to encode
> λ-abstractions—just hiding them does not help.  On the
> benchmarks, E and Z3 preferred combinators, whereas SPASS and
> Vampire preferred lifting.  The hybrid scheme worked well for E
> and Vampire but had a terrible impact on SPASS, for which it
> performed even worse than simply hiding the λs."

> "Based on these results, we have now made the hybrid scheme the
> default for Vampire and λ-lifting for SPASS and LEO-II."

Sober closing assessment (§7.2.2): "Sledgehammer's
combinator-based translation of λ-abstractions performs poorly in
practice; λ-lifting is slightly superior for some provers, but it
is hopelessly incomplete."

### 3.2 "Extending Sledgehammer with SMT Solvers" (JAR 2013)

- Citation: J. C. Blanchette, S. Böhme, L. C. Paulson, *Extending
  Sledgehammer with SMT Solvers*, J. Automated Reasoning 51(1),
  109–128, 2013.
- URL: https://www.cs.vu.nl/~jbe248/jar-smt.pdf
- Archived: `../papers/blanchette-sledgehammer-smt-jar2013.{pdf,txt}` (19 pp.)
- Verified: the λ-scheme comparison verdict and the effect of sound
  encodings on reconstruction.

On lambdas (§6.4, revisiting why Z3 beat the ATPs):

> "SMT solvers seemed to perform better on higher-order problems,
> suggesting that the smt method's λ-lifting approach might be
> superior to the combinator approach used with the ATPs.  However,
> new experiments reveal that the two λ translation schemes are
> comparable [10, § 6.7.3], corroborating earlier results [38, § 4]."

On type-encoding soundness and reconstruction:

> "Until recently, Sledgehammer's encoding of types in unsorted
> first-order logic was unsound.  About 5% of the proofs found by
> ATPs were type-unsound in HOL and could not be replayed [17,
> § 4.1].  In contrast, the many-sorted SMT translation was designed
> to be sound.  The passage to sound encodings and use of SPASS's
> and Vampire's newly introduced sorts improved the ATP success
> rate by a few percentage points [13, § 7]."

> "Now that we have adopted type-sound encodings and added smt as a
> fallback if metis times out, 97.7% of the proofs found by ATPs
> are successfully reconstructed (which is comparable to 98.6% for
> SMT solvers)."

---

## 4. Claessen, Lillieström, Smallbone — "Sort It Out with Monotonicity" (CADE 2011)

- Citation: K. Claessen, A. Lillieström, N. Smallbone, *Sort It Out
  with Monotonicity: Translating between Many-Sorted and Unsorted
  First-Order Logic*, CADE-23, LNCS 6803, 207–221, 2011.
- URL: https://smallbone.se/papers/sort-it-out-with-monotonicity.pdf
- Archived: `../papers/claessen-sort-it-out-monotonicity-cade2011.{pdf,txt}` (15 pp.)
- Verified: both calculi, the erasure theorem, the translation
  algorithm, complexity, and the TPTP measurements.

Core theorem (Theorem 1): "If ϕ is a many-sorted monotone formula,
then ϕ and its sort-erasure are equisatisfiable."

**Simple calculus** (linear time; this is what LMCS §5.2
generalises and what Sledgehammer uses):

> "1. ϕ1 ∨ ϕ2 is monotone in α iff ϕ1 and ϕ2 are monotone in α.
> 2. ϕ1 ∧ ϕ2 is monotone in α iff ϕ1 and ϕ2 are monotone in α.
> 3. Any non-equality literal is monotone in any sort α.
> 4. t1 ≠ t2 is monotone in any sort α.
> 5. t1 = t2 is monotone in α if t1 and t2 are safe in α, i.e., are
> not variables or are not of sort α."

Rationale: "the only problematic literal for monotonicity in the
sort α is positive equality over α where either side of the
equality is a variable."

**Improved calculus**: nominate each predicate true-/false-/
copy-extended; a variable occurrence is problematic if it occurs in
"X = t or t = X; P(. . . , X, . . .) where P is false-extended;
¬P(. . . , X, . . .) where P is true-extended"; guarded occurrences
excuse naked ones; "The improved calculus infers monotonicity of a
formula in α iff there is a consistent extension of predicates that
guards all such variable occurrences."  Complexity: "inferring
monotonicity with it is NP-complete", implemented by SAT (MiniSat).

**Sorted→unsorted translation**: infer monotonicity; for
non-monotone sorts add sort predicates or sort functions ("It makes
no difference which method we use to encode the non-monotone
sorts—predicates, functions or something else."); then "3. Erase
all the sorts at once."

**Results** on TPTP (sort-unerased): 3782 full first-order problems
with >1 sort, 91843 sorts total; the simple calculus proves 85025
sorts monotone, the improved one 88645; monotone *problems* 1034 vs
1532.  Cost: "None of the tests above took more than a few seconds.
Monotonicity inference was not more expensive than the sort
unerasure algorithm."  Future-work note anticipating the
LMCS/Isabelle Inf(Φ) refinement: "any sort which must have an
infinite domain is monotone.  We expect this method to improve
monotonicity detection for typical problems that have been
translated from higher-order logics with recursive datatypes, such
as lists."

---

## 5. Blanchette, Popescu, Wand, Weidenbach — "More SPASS with Isabelle" (ITP 2012)

- Citation: J. C. Blanchette, A. Popescu, D. Wand, C. Weidenbach,
  *More SPASS with Isabelle: Superposition with Hard Sorts and
  Configurable Simplification*, ITP 2012, LNCS 7406.
- URL: https://www.cs.vu.nl/~jbe248/itp2012-spass.pdf
- Archived: `../papers/blanchette-more-spass-itp2012.{pdf,txt}` (16 pp.)
- Verified: why guard predicates ("soft sorts") lose to native
  ("hard") sorts, the monomorphization verdict, and Figure 1.

Why monomorphize despite incompleteness:

> "Monomorphization is necessarily incomplete [9, §2] and often
> dismissed because it quickly leads to an explosion in the number
> of formulas.  Nonetheless, with suitable bounds on the number of
> monomorphic instances generated, our experience is that it vastly
> outperforms complete encodings of polymorphism [6].  It also
> relieves SPASS of having to reason about type classes—only the
> monomorphizer needs to consider them."

Why guards are intrinsically slower than native sorts (typed
rewriting becomes conditional rewriting):

> "Sorted rewriting transforms f(a) into a in one step.  In
> contrast, the soft typing version of the example is a conditional
> equation pσ(X) −→ f(X) = X and the typing axiom pσ(a).  Rewriting
> f(a) requires showing pσ(a) to discharge the condition."

Empirical verdict (Figure 1, success % over Judgment Day + two
other suites; SPASS 3.8ds, 60 s): polymorphic guards 25.6, tags
33.5, type args (unsound) 42.6; monomorphic guards 37.9, light
guards 45.6, hard sorts 46.7.

> "The results are fairly consistent across benchmark sets and
> confirm that hard sorts are superior to any encoding.  The better
> translation schemes are also noticeably faster: Proofs with hard
> sorts require 3.0 seconds on average, compared with 5.0 for
> monomorphic guards."

---

## 6. Kaliszyk & Urban — HOL(y)Hammer for HOL Light (arXiv:1309.4962)

- Citation: C. Kaliszyk, J. Urban, *HOL(y)Hammer: Online ATP
  Service for HOL Light*, arXiv:1309.4962.
- URL: https://arxiv.org/abs/1309.4962
- Archived: `../papers/arxiv-1309.4962-flyspeck-hh.{pdf,txt}`
  (pre-existing in this directory).
- Verified: §2.2, the translation description.

What HOL(y)Hammer for HOL Light actually did: a **polymorphic
tagged** encoding to plain FOF (not monomorphization, not native
types), with Meng–Paulson minimum-arity first-orderization:

> "The particular method chosen by us in [15] and used currently
> also for the service is the polymorphic tagged encoding [3].  To
> summarize, the higher-order features (such as lambda abstraction,
> application) of the HOL formulas are first encoded (in a
> potentially incomplete way) in first-order logic (still using
> polymorphic types), and then type tags are added in a way that
> usually guarantees type safety during the first-order proof
> search."

(The "[3]" they cite is precisely the Blanchette et al. encoding
paper of §1.)  And the arity optimization, with its whole-problem
consequence:

> "This translation method is in general not stable on the level of
> single formulas, i.e., it is not possible to just keep in a
> global hashtable the translated FOF version for each original HOL
> formula [...] This is because a particular optimization (by Meng
> and Paulson [19]) is used for translating higher-order constants,
> creating for each such constant c a first-order function that has
> the minimum arity with which c is used in the particular set of
> HOL formulas that is used to create the ATP (FOF) problem."

Decodability was a design constraint: the encoding "still has the
property that both the FOF formula names and the FOF formulas (also
those inferred during the ATP proof search) can typically be
decoded back into the original HOL names and formulas, allowing
later HOL proof reconstruction."

---

## 7. Higher-order provers (for TH0/TH1 targets)

### 7.1 Vukmirović, Blanchette, Cruanes, Schulz — Ehoh

- Citation: P. Vukmirović, J. Blanchette, S. Cruanes, S. Schulz,
  *Extending a Brainiac Prover to Lambda-Free Higher-Order Logic*,
  journal version (earlier TACAS 2019).
- URL: https://matryoshka-project.github.io/pubs/ehoh_article.pdf
- Archived: `../papers/vukmirovic-ehoh-lambda-free.{pdf,txt}`
- Verified: abstract + the applicative-encoding cost claim.

The relevant datum for us: even *lambda-free* HO syntax handled
natively beats feeding the same prover an @-encoded (applicative)
first-order problem:

> "A well-known technique to support λfHOL is to use the
> applicative encoding [...] By doubling the size and depth of
> terms, the encoding clutters data structures and slows down term
> traversals.  In our empirical evaluation, we find that the
> applicative encoding can decrease the success rate by up to 15%
> (Sect. 9)."

> "Our extension outperforms the traditional encoding and appears
> promising as a stepping stone toward full higher-order logic."

### 7.2 Bentkamp, Blanchette, Tourret, Vukmirović — λ-superposition

- Citation: A. Bentkamp, J. Blanchette, S. Tourret, P. Vukmirović,
  *Superposition for Higher-Order Logic*, J. Automated Reasoning
  67(1), 2023.
- URL: https://matryoshka-project.github.io/pubs/hosup_article.pdf
- Archived: `../papers/bentkamp-ho-superposition.{pdf,txt}`
- Verified: abstract claims only (calculus details not needed for
  Phase 2).

> "we finally reach a sound and refutationally complete calculus
> for higher-order logic with polymorphism, extensionality, Hilbert
> choice, and Henkin semantics.  [...] Our implementation in
> Zipperposition outperforms all other higher-order theorem provers
> and is on a par with an earlier, pragmatic prototype of Booleans
> in Zipperposition."

They evaluate on "TPTP and Sledgehammer benchmarks", i.e. hammer
problems in native HO form — supporting emitting TH0/TH1 with
lambdas kept (`keep_lams`) for Zipperposition/E-HO class provers.
(Note: the originally sought Vukmirović et al. CADE 2021 paper
"Making Higher-Order Superposition Work" was not archived; this JAR
article by the same group supersedes much of it for our purposes.)

### 7.3 Current Sledgehammer practice (corroboration)

From the archived Isabelle2025 manual
(`../papers/sledgehammer-manual-isabelle2025.txt`,
https://isabelle.in.tum.de/website-Isabelle2025/dist/Isabelle2025/doc/sledgehammer.pdf):
`type_enc` and `lam_trans` both default to `smart` ("The actual
encoding used depends on the ATP and should be the most efficient
sound encoding for that ATP"); the `?`/`??`/`@` suffixes are
exactly the lightweight/featherweight/cover variants of §1; `mono_*`
means types "are mangled in constant names instead of being
supplied as ground term arguments"; `mono_native` "Exploits native
first-order types if the prover supports the TF0, TF1, TH0, or TH1
syntax; otherwise, falls back on mono_guards"; and hard-wired SMT
choices: "For SMT solvers, the λ translation scheme is always
lifting" and "For SMT solvers, the type encoding is always
mono_native".

---

## 8. Synthesis: implications for a HOL4 implementation

**E1. Monomorphize by default; use native sorts whenever the
target syntax has them.**  Every study that compared them agrees:
"hard sorts are superior to any encoding" and 40 % faster on
average (§5); "our experience is that it vastly outperforms
complete encodings of polymorphism" (§5, on bounded
monomorphization); the LMCS evaluation puts ñ (= `mono_native`)
top or tied-top for every prover that supports it, e.g. Vampire
440/1000 vs 405 for the best untyped encoding at 500 facts (§1.4).
So: TF0 (or TH0) with monomorphization is the primary route for
E/Vampire/Zipperposition/cvc5/veriT-class provers, exactly
mirroring Sledgehammer's hard-wired `mono_native` for SMT (§7.3).
Reuse the tested bounds K = 3 iterations, ∆ = 200 new formulas
(§1.3), and monomorphize *before* introducing the app operator
("more arguments can be passed directly if monomorphisation is
performed before hAPP is introduced", §1.3).

**E2. For FOF-only provers (Metis included), implement
featherweight monomorphic guards (`mono_guards??`-style) with the
simple monotonicity calculus.**  "the monomorphic
monotonicity-based encodings (especially [g̃??] but also [t̃??, g̃?,
t̃?]) performed best overall.  Their performance is close to that of
the provers' native support for simple types" (§1.4).  The needed
monotonicity inference is the *linear* naked-variable calculus with
an infinity oracle — the SAT-based improved calculus gave "no
improvement on the simple calculus" on hammer problems (§1.2) —
and HOL4 can supply Inf(Φ) by datatype introspection exactly as
Isabelle does (recursive datatype or infinite argument type ⇒
infinite, §1.2), which is also what Claessen et al. predicted would
help for "problems that have been translated from higher-order
logics with recursive datatypes" (§4).  Tags vs guards is a wash
("no clear winner", §1.4), so one of each in the portfolio
suffices; guards are the better-explored default in Isabelle.

**E3. Keep one sound polymorphic encoding as a portfolio member,
not as the default.**  Polymorphic encodings "lag behind" (§1.4),
but they are modular (no conjecture-dependent instantiation) and
complete; HOL(y)Hammer ran its whole service on the polymorphic
tagged encoding to FOF (§6), so this is a proven-viable fallback,
and the lightweight `poly_guards??`/`poly_tags??` variants beat the
traditional ones substantially at scale (E: 388 vs 205 solved,
§1.4).  Avoid the unsound bare type-arguments encoding as anything
but a Metis-internal device: unsound-proof rates reached "65
percent" on large problems (§2.2), and ~5 % of ATP proofs failed
replay in Sledgehammer before sound encodings (§3.2).

**E4. Lambda handling: offer combinators AND lifting AND the
hybrid, selected per prover; don't agonize over a single winner.**
The evidence is consistently mixed across three independent
evaluations: Meng–Paulson ("λ-lifting is beneficial with two
automatic provers, but is harmful with a third", §2.3), the thesis
(Fig. 6.7: E/Z3 prefer combs 393/367, SPASS/Vampire prefer lifting
347/411, hybrid best for E/Vampire 394/415 but "terrible" for SPASS
325, §3.1), and JAR 2013 ("the two λ translation schemes are
comparable", §3.2).  What *is* settled: translating lambdas beats
hiding them ("just hiding them does not help", §3.1); combinator
reuse-free lifting must reuse definitions or proofs die on
extensionality (§2.3); and per-prover defaults are the right
mechanism (Sledgehammer: hybrid for Vampire, lifting for SPASS,
§3.1; `smart` per-ATP dispatch today, §7.3).

**E5. For HO-capable provers, emit native TH0/TH1 and keep the
lambdas.**  The applicative encoding "can decrease the success rate
by up to 15%" even for lambda-free problems (§7.1), and
λ-superposition Zipperposition "outperforms all other higher-order
theorem provers" on TPTP + Sledgehammer benchmarks (§7.2).  With
E-HO/Zipperposition/Vampire-HO/cvc5 all accepting TH0, a
`mono_native_higher`-style mode (monomorphize, keep λs, native HO
types) should be in the first wave of the portfolio, with TF0 modes
as the cross-check.

**E6. First-orderization machinery to build once and share across
all encodings:** the `@`/hAPP operator with per-problem
minimum-arity computation (§2.1, §1.3), the hBOOL/`B` predicate
with the elimination optimization for predicates never used as
arguments (§2.1), `fequal` proxy + bridging clauses (§2.1), and the
extensionality axiom injected whenever hAPP occurs (thesis §6.4.3:
"The axiom is now included in problems that use hAPP").  Accept the
consequence HOL(y)Hammer documents: translation is whole-problem,
so no per-formula FOF caching (§6).  HOL4 has no type classes, so
the phantom-argument/Horn-clause class machinery (§1.3) can be
dropped — a genuine simplification relative to both Isabelle and
the LMCS formalism.

**E7. Run encodings as a portfolio.**  "it is advantageous to have
each prover employ a combination of encodings with complementary
strengths" (§1.4) — which is exactly the slice-schedule structure
Phase 1 already established.

UNVERIFIED (flagged, not relied upon): the common folklore claim
that Isabelle's current `smart` mode concretely resolves to
`mono_native`-family encodings for each of E/Vampire/Zipperposition
— the archived manual defines `smart` only as "the most efficient
sound encoding for that ATP" without listing the per-prover table;
the actual resolution lives in Sledgehammer's source
(`atp_problem_generate.ML` / prover configs), which the Phase 1
source audit, not this literature pass, is the authority for.
