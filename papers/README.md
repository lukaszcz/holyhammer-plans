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
