# Papers referenced by PLAN_sledgehammer_parity.md

Each entry has the original PDF and an agent-readable `.txt`
(pdftotext -layout).  Downloaded and content-verified 2026-07-15.

- `mash2-jar2016.{pdf,txt}` — Blanchette, Greenaway, Kaliszyk,
  Kühlwein, Urban, *A Learning-Based Fact Selector for
  Isabelle/HOL*, J. Automated Reasoning 2016.
  Source: https://www.cs.vu.nl/~jbe248/mash2.pdf
  Cited in plan §3.3 for: MePo 48.5 % vs 66.1 % with MaSh+MeSh;
  MeSh vs MePo +14.7 % (919 vs 801) on Judgment Day; 76.7 %
  overall; SML MaSh design (NB + kNN, persistence, "four zeros").

- `iwil2010-sledgehammer.{pdf,txt}` — Paulson, Blanchette, *Three
  Years of Experience with Sledgehammer, a Practical Link between
  Automatic and Interactive Theorem Provers*, IWIL 2010.
  Source:
  https://www.cl.cam.ac.uk/~lp15/papers/Automation/iwil2010-sledgehammer.pdf
  Cited in plan §3.2/§3.3 for: one-click as "the single most
  important design goal"; 3 provers × 5 s ≈ 1 prover × 120 s;
  one-shot Metis loses ~10 % of ATP proofs; minimization cuts
  facts by ~1/3 and recovers 20 % of failed reconstructions.

- `arxiv-1309.4962-flyspeck-hh.{pdf,txt}` — Kaliszyk, Urban,
  *HOL(y)Hammer: Online ATP Service for HOL Light*,
  arXiv:1309.4962.
  Cited in plan §3.3 and the follow-up plan §4 for: 39 % → 47 %
  of 14 185 Flyspeck theorems; HH_RECON fine-grained replay never
  enabled by default (term-reconstruction risk precedent).

- `sledgehammer-manual-isabelle2025.{pdf,txt}` — Blanchette,
  *Hammering Away: A User's Guide to Sledgehammer for
  Isabelle/HOL*, as released with Isabelle2025.
  Source:
  https://isabelle.in.tum.de/website-Isabelle2025/dist/Isabelle2025/doc/sledgehammer.pdf
  The "manual" referenced throughout plan §3.2 (defaults, options,
  type encodings, fact filters).

- `sledgehammer-manual-devel-root.tex` — the development-line
  LaTeX source of the same manual (mirror-isabelle `master`,
  `src/Doc/Sledgehammer/document/root.tex`), which is the exact
  text the §3.2 source audit read (post-Isabelle2025 features:
  tactic provers, instantiate, abduce/falsify).

- `gauthier-holyhammer-page.{html,txt}` — Thibault Gauthier's
  HolyHammer results page (not a paper), the source of the plan
  §1 baseline: table dated 27/05/19, 12 069 stdlib theorems,
  3 675 (30.4 %) proved, 28.4 % reconstructed in 1 s.
  Source: https://thibaultgauthier.fr/holyhammer.html

The following were downloaded and content-verified 2026-08-04 for
the Phase 2 (translation portfolio) literature research; findings in
`../research/type-encodings-literature.md`.

- `blanchette-encoding-types-lmcs2016.{pdf,txt}` — Blanchette,
  Böhme, Popescu, Smallbone, *Encoding Monomorphic and Polymorphic
  Types*, Log. Methods Comput. Sci. 12(4:13), 2016 (earlier TACAS
  2013).  The key type-encoding reference: guards/tags/native
  taxonomy, monotonicity-based erasure, cover-based encodings,
  soundness proofs, Sledgehammer evaluation.
  Source: https://www.cs.vu.nl/~jbe248/enc_types_article.pdf
  (also arXiv:1609.08916)

- `meng-paulson-ho-to-fo-jar2008.{pdf,txt}` — Meng, Paulson,
  *Translating Higher-Order Clauses to First-Order Clauses*,
  J. Automated Reasoning 40(1), 2008.  Combinator translation,
  @ apply operator + minimum-arity optimization, B/hBOOL
  predicate, λ-lifting vs Curry vs Turner combinators experiments.
  Source:
  https://www.cl.cam.ac.uk/~lp15/papers/Automation/translations-jar.pdf

- `claessen-sort-it-out-monotonicity-cade2011.{pdf,txt}` —
  Claessen, Lillieström, Smallbone, *Sort It Out with Monotonicity:
  Translating between Many-Sorted and Unsorted First-Order Logic*,
  CADE-23, 2011.  The monotonicity calculi (simple linear + SAT-based
  NP-complete) underlying sound type erasure; Monotonox.
  Source: https://smallbone.se/papers/sort-it-out-with-monotonicity.pdf

- `blanchette-sledgehammer-smt-jar2013.{pdf,txt}` — Blanchette,
  Böhme, Paulson, *Extending Sledgehammer with SMT Solvers*,
  J. Automated Reasoning 51(1), 2013.  SMT integration; λ-lifting
  vs combinators found comparable; reconstruction rates 97.7 %/98.6 %.
  Source: https://www.cs.vu.nl/~jbe248/jar-smt.pdf

- `blanchette-more-spass-itp2012.{pdf,txt}` — Blanchette, Popescu,
  Wand, Weidenbach, *More SPASS with Isabelle*, ITP 2012.
  Hard sorts (TFF0) beat every encoding; monomorphization
  "vastly outperforms complete encodings of polymorphism".
  Source: https://www.cs.vu.nl/~jbe248/itp2012-spass.pdf

- `blanchette-thesis-2012.{pdf,txt}` — Blanchette, *Automatic
  Proofs and Refutations for Higher-Order Logic*, PhD thesis, TU
  München, 2012.  §6.4.2/§6.7.3: the lam_trans evaluation (hidden/
  combs/lifting/hybrid, Figure 6.7) and per-prover defaults.
  Source: http://mediatum.ub.tum.de/doc/1097834/1097834.pdf

- `vukmirovic-ehoh-lambda-free.{pdf,txt}` — Vukmirović, Blanchette,
  Cruanes, Schulz, *Extending a Brainiac Prover to Lambda-Free
  Higher-Order Logic*, journal version (earlier TACAS 2019).
  Ehoh; applicative encoding can cost up to 15 % success rate.
  Source: https://matryoshka-project.github.io/pubs/ehoh_article.pdf

- `bentkamp-ho-superposition.{pdf,txt}` — Bentkamp, Blanchette,
  Tourret, Vukmirović, *Superposition for Higher-Order Logic*,
  J. Automated Reasoning 67(1), 2023.  λ-superposition in
  Zipperposition, evaluated on TPTP THF + Sledgehammer benchmarks.
  Source: https://matryoshka-project.github.io/pubs/hosup_article.pdf
