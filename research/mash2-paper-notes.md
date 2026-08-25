# MaSh/MeSh as published — verified notes

Source: Blanchette, Greenaway, Kaliszyk, Kühlwein, Urban,
"A Learning-Based Fact Selector for Isabelle/HOL", JAR 2016
(manuscript text: `.agent-files/papers/mash2-jar2016.txt`).
Page numbers are the manuscript's own. Secondary source:
Paulson–Blanchette, IWIL 2010 (`iwil2010-sledgehammer.txt`).

Important correction to the task premise: this JAR paper describes
the *Standard ML* MaSh, not the Python one. Sect. 1 (p. 3): since
ITP 2013, "the naive Bayes algorithm has been ported from Python to
Standard ML", kNN was "added as an alternative", and "both algorithms
are now combined with inverse document frequency (IDF)". Footnote 1
(p. 4): source is `src/HOL/Tools/Sledgehammer/sledgehammer_mash.ML`.
The Python engine (NB only, "with its bugs", Sect. 7 p. 21) is the
ITP 2013 system and is what the seL4 spy data measured.

## 1. Sparse naive Bayes (Sect. 3.3, pp. 5–7)

Setup. Fact phi's relevance for goal gamma is
P[phi is used in gamma's proof], estimated via features. For
efficiency ("sparse") the computation is restricted to the feature
set F(gamma) ∪ Fbar(phi); features in neither set are ignored.

Extended features (p. 6): Fbar(phi) = F(phi) ∪ union of F(chi) over
all chi with phi ∈ Pi(chi) — i.e. a fact inherits the features of
the facts proved *using* it. Footnote 2: this could be iterated
recursively along the dependency graph, "but here we perform only
one iteration."

Tables maintained incrementally (p. 6):
  - s(phi, f): number of times phi occurs as a dependency of a fact
    described by feature f;
  - t(phi):   number of times phi occurs as a dependency (at all).
K = total number of known proofs; P[phi used] = t(phi)/K, but K is
shared by all facts and omitted. Estimates:
  P[psi has f | phi used in psi's proof]    = s(phi,f)/t(phi)
  P[psi lacks f | phi used in psi's proof]  ~ 1 - (s(phi,f)-1)/t(phi)
(1 is subtracted from s(phi,f) "to avoid a probability of 0, which
would make the whole formula collapse"; the result stays > 0 since
the feature is only considered if associated with the fact).

Unseen features: P[psi has f | phi NOT used] — the case of a goal
feature not associated with phi — "corresponds to an unlikely event
and is estimated by a low, fixed probability (e^sigma4 ...)" (p. 6).

Final log-scale score (p. 7), with w(f) the feature weight:

  sigma1 * ln t(phi)
  + sum_{f in F(gamma) ∩ Fbar(phi)} w(f) * ln(sigma2*s(phi,f)/t(phi))
  + sigma3 * sum_{f in Fbar(phi) - F(gamma)}
        w(f) * ln(1 - (s(phi,f)-1)/t(phi))
  + sigma4 * sum_{f in F(gamma) - Fbar(phi)} w(f)

Published constants (p. 7, top): sigma1 = 30, sigma2 = 5,
sigma3 = 0.2, sigma4 = -18 — "experimentally determined to produce
good results." Logarithms are used "to avoid multiplying small
numbers, which may lead to numerical instability" (p. 6).

Why not plain NB: the paper calls this "an approximation of naive
Bayes adapted to fact selection" (Sect. 3, p. 4). It never runs a
plain-NB ablation; the deviations it states are (a) sparsity —
restrict to F(gamma) ∪ Fbar(phi) "for efficiency reasons" (p. 6);
(b) extended features via dependencies; (c) the four fudge factors
weighting the terms independently (a probabilistically pure NB would
force sigma1 = sigma2(coeff) = sigma3 = 1); (d) the fixed e^sigma4
prior for goal features unseen on the fact. Do NOT cite this paper
for a "sparse NB beats vanilla NB" claim — it contains none.

## 2. k nearest neighbors (Sect. 3.4, p. 7)

Nearness of two facts (higher = nearer):

  n(phi, chi) = sum_{f in F(phi) ∩ F(chi)} w(f)^tau1

Relevance of visible fact phi for goal gamma, where N = the k
nearest neighbors of the goal:

  tau2 * sum_{chi in N with phi in Pi(chi)} n(chi,gamma)/|Pi(chi)|
  + (n(phi,gamma) if phi in N else 0)

Published constants (p. 7): tau1 = 6, tau2 = 2.7 ("fudge factors").

Rationale for the two summands ("slight extension of the standard
formula", p. 7): a neighbor boosts (i) all its dependencies — the
left summand, divided by |Pi(chi)| because a neighbor typically has
many dependencies — and (ii) itself (a fact is useful for proving
itself).

Candidate gathering: iterate over the goal's features and, per
feature, gather the facts with s(phi,f) > 0; suitable indexes let
facts sharing no feature with the goal be ignored entirely (p. 7).

Adaptive k: start with k = 0 and, "if too few facts have nonzero
relevance", gradually increase k "until enough facts emerge" (p. 7).
Relevance for all facts is computed in one pass over the neighbors.

IDF, not TF-IDF: the weighting is pure inverse document frequency
(no term-frequency factor) — see Sect. 3 below. Sect. 1 (p. 3)
credits IDF as "a technique that increases precision"; no separate
with/without-IDF numbers appear in the paper.

## 3. Feature weights and feature engineering

Weights (Sect. 3.5, p. 8). Rare features should count more (the
"new function f vs nil" example; MePo uses the same observation).
Published scheme:

  w(f, Phi) = ln( |Phi| / |{phi in Phi | f in F(phi)}| )

so ln|Phi| if f occurs in one proof, ln 2 in half, 0 in all.
"This scheme is implemented in MaSh."

Feature extraction (Sect. 4.1 "Features", pp. 8–9). Informed by
MePo experience (types/type classes/theory help) and by earlier
MML/Flyspeck evaluations showing subterm structure helps (refs
[3, 26, 53]). Scheme:
  - For each term (excluding outer quantifiers, connectives, and
    equality), generate nontrivial first-order patterns up to a
    fixed depth; with max depth 2, g (h x a) with x : tau yields
    patterns x, a, g_, g(h _ _), h _ _, h x _, h _ a, h x a,
    encoded as features
    tau, a, g, g(h), h, h(tau), h(a), h(tau, a).
    "Variables are replaced by their types, since variable names
    have no fixed meaning."
  - Types occurring in the formula are features too (excluding
    propositions and function types), encoded analogously; Example 3
    (p. 9) shows `fun` appearing as a feature nonetheless (from the
    lemma's polymorphic map type instance).
  - Type variables constrained by classes yield features for the
    classes *and their superclasses*.
  - Two metainformation features: the theory the fact belongs to,
    and whether the fact is local.
  - Example 3 (p. 9): transpose/map lemma -> 13 features incl.
    map(map, transpose), list_list, and theory feature List.

Goal-side feature enrichment (p. 9):
  - chained facts' features are added to the goal's features at
    HALF weight (0.5) — chained facts are premises, "not quite as
    important as the goal itself";
  - features of up to 10 preceding facts in the proof text are
    added at weight 0.1 — exploits humans grouping related lemmas;
    helps mostly when the goal has very few features.

Learning material (Sect. 4.1 "Proofs", pp. 9–10) — filtering:
  - facts auto-derived by definitional packages are poor material;
    the interesting ones are human ("Isar") lemmas;
  - dependencies that are pure-logic tautologies (only equality,
    connectives, quantifiers) are dropped;
  - proofs with over 20 dependencies "are considered unsuitable and
    simply ignored" (decision-procedure pollution; Presburger can
    pull in 200+);
  - learn_prover mode re-proves facts with ATPs (given the Isar
    facts + a few dozen MePo facts) and, on success, DISCARDS the
    Isar proof and learns the minimized machine proof instead;
    provers "work better if the proofs used for learning were
    produced by similar provers" [33, 35]; facts with large Isar
    proofs are processed first.

Tried-and-limited notes (no formal rejection list in the paper):
recursive feature extension is deliberately cut to one iteration
(footnote 2, p. 6); "Ideally, the curves and parameters that
control the combination of selectors would be learned mechanically
rather than hard-coded" (p. 11); seL4 scalability work (Sect. 7,
pp. 20–21) capped, rather than removed, several mechanisms:
duplicate-formula check skipped >= 50k facts, complex-formula
(deep nesting / many lambdas) filter skipped >= 25k facts,
simp-rule metainfo skipped >= 10k simp rules, size threshold on
proof terms mined for dependencies, MePo drops very-low-score
facts after 5 iterations.

## 4. MeSh and the auxiliary channels (Sect. 4.2, pp. 10–11)

Proximity channel (part of "enriched MaSh", not of MeSh proper):
raw MaSh output is enriched with a proximity selector that sorts
available facts by decreasing proximity in the proof text. Ranks
are transformed into probabilities (the hand-drawn curves of
Fig. 1, p. 11 — no closed form is published; calibrated on large
Sledgehammer-proof benchmarks; MaSh's 1st suggestion is "about 15
times more likely" to be used than its 50th), then combined as a
weighted average of probabilities, NOT a linear combination of
ranks: weight 0.8 for MaSh, 0.2 for proximity. Steep curves ensure
a fact ranked very high by either channel ranks very high overall.

MeSh: same construction over MePo and MaSh, "Both selectors are
weighted 0.5, and both use the probability curve of Figure 1(a)"
(p. 11). (Motivating combination experiments: [35], learning +
SInE.)

Chained facts: in MePo they "take absolute priority" (Sect. 2,
p. 3); in MaSh they act via the half-weight goal features above.
Reason MaSh alone is risky (p. 10): it is oblivious to facts newer
than the last invocation, and even freshly learned facts appear in
few proofs "regardless of how useful they may be" — hence the
proximity channel and MeSh.

Update policy (Sect. 4.3, pp. 11–12): on invocation, < 100 unknown
facts are learned synchronously, otherwise in a background thread
(first-ever learning of ~10 000 background facts takes ~30 s); a
successful ATP proof is learned immediately, under an invented name
stored as an invisible fact if the goal is anonymous. Manual
commands: unlearn, learn_isar, learn_prover. Query cost: "a few
hundred milliseconds" (Sect. 4.2, p. 10).

## 5. Evaluation methodology and headline numbers

### 5.1 Large formalizations (Sect. 5, pp. 12–17)

Corpus: 6 formalizations, 4896 goals total (Fig. 2, p. 13): Auth
739, IsaFoR 571, Jinja 749, List 863, Nominal2 432, Probability
1542; avg 5.6 dependencies/goal, 31 features/fact; 80k facts, 166k
features. Unofficial Isabelle slightly older than the 2014 release;
data public (footnote 3). Harness processes lemmas sequentially in
a linearization of the theory order; each lemma is a goal; earlier
lemmas + learning on their proofs may be used — simulates a user
running Sledgehammer on every lemma of a growing development
(pp. 13, incl. footnote 4: lemmas, not subgoals, are the unit).

Part 1 — ML metrics against known Isar proofs (Sect. 5.1,
pp. 14–15), selector cap n = 1024:
  - Full recall = least k with Pi ⊆ {phi_1..phi_k}, else n+1;
  - AUC = P[random proof fact ranked before random selected
    non-proof fact];
  - k-coverage = |{phi_1..phi_k} ∩ Pi| / min{k, |Pi|}.
NB vs kNN isolated (Figs. 3–5, p. 15), avg full recall / AUC% /
avg rank of necessary deps, MePo vs MaSh-NB vs MaSh-kNN:
  Auth   647/104/143   86.8/98.1/97.3   267/41/58
  IsaFoR 1332/513/604  64.0/93.7/92.1   735/132/164
  Jinja  839/244/306   77.6/96.9/95.7   439/66/90
  List   1083/234/263  71.6/96.8/96.5   578/67/75
  Nom2   1045/220/276  72.1/97.0/96.2   571/63/80
  Prob   1324/434/422  65.4/94.1/94.8   708/123/109
NB beats kNN on these metrics everywhere except Probability (kNN
better full recall 422 vs 434 and AUC 94.8 vs 94.1). MeSh is
"sometimes hampered by its MePo component and sometimes helped"
(p. 14). Caveat stated by the authors: MaSh learns from Isar
proofs, so excelling at re-finding them is expected; only real
prover runs are fair (p. 15).

Part 2 — actual provers (Sect. 5.2, pp. 15–17): 15 provers
screened on 1200 random problems (Fig. 7, p. 16); four kept:
CVC4 1.4, Epar 1.8b (E + BliStr strategies), Vampire 2.6,
Z3 4.3.2. Per goal, 15 problems with 16, 23, 32, ..., 1024, 1448,
2048 facts. Uniform translation: polymorphic "featherweight"
guard-based type encoding, lambda-lifting. 10 s, one thread,
solved = any of the four provers.
  - MaSh-NB peak 48.2% at 181 facts vs MePo peak 38.9% at 724
    facts (p. 16); MaSh > MePo especially in the 32–512-fact
    range; at 64 facts the gap exceeds 12 percentage points.
  - MeSh "slightly stronger than MaSh", especially at low fact
    counts (p. 16).
  - Any-number-of-facts union, per selector, any prover (Fig. 11,
    p. 18): MaSh-NB 60.3%, MaSh-kNN 60.0%, MeSh-NB 60.2%,
    MeSh-kNN 59.6%, MePo 48.5%. NB vs kNN is thus ~0.3–0.6 pts in
    NB's favor here, and NB leads kNN in every per-prover column of
    Fig. 11, for both MaSh and MeSh (e.g. Vampire: MaSh-NB 52.0 vs
    MaSh-kNN 51.4).
  - "With MePo alone, 48.5% of the goals are solved; adding MaSh
    and MeSh increases this number to 66.1%" (p. 17) — union over
    all 300 selector/prover/size combinations.
  - Greedy schedule (Fig. 14, p. 19): best 12 combinations reach
    58.9% (12 cores x 10 s or 4 cores x 30 s); the 12-slice list
    mixes MeSh-kNN, MaSh-NB, MeSh-NB, MaSh-kNN, and one MePo slice.

### 5.2 Judgment Day (Sect. 6, pp. 17–20)

1230 goals from seven theories; full Sledgehammer invocations, 30 s
search + minimization + reconstruction; Core2 Duo 2.40 GHz; MaSh
pre-trained on ~14 000 Isar proofs of imported libraries; six
provers (CVC4 1.5pre, E 1.8, SPASS 3.8ds, Vampire 3.0, veriT
2014post, Z3 4.3.2pre), each with own options and time slicing;
"For MeSh, some of the slices use MePo or MaSh directly to promote
complementarity" (p. 18). Results (Fig. 15, p. 19), goals solved,
MePo/MaSh/MeSh/any: any prover 801/885/919/943; e.g. CVC4
679/749/783, E 622/601/665, Vampire 703/698/740. MeSh vs MePo
= +14.7% relative = 9.6 percentage points (919 vs 801, p. 18).
Union over everything: 76.7% (p. 19). Note: MeSh here is the
per-goal aggregation unit; NB and kNN are not separated in Sect. 6.

### 5.3 seL4 spy data (Sect. 7, pp. 20–23)

23 NICTA users, Sept 2013–Jun 2014, old Python MaSh (NB only).
MeSh users 38% success, MePo users 33%, collectively 36% (Fig. 16,
p. 22) — "encouraging but inconclusive" (small sample, selector
choice bias). Pre-optimization selection latency with all ~59 000
seL4 facts loaded: MePo 50 s, MaSh 120 s, MeSh 130 s; after the
Sect. 7 optimizations MaSh took 12.5 s.

## 6. When MePo wins vs when learners win

  - MePo "tends to perform best on goals that contain some rare
    symbols; if all the symbols are common, it discriminates
    poorly"; its iterative known-symbol expansion is a best-first
    search that can starve facts near the root (Sect. 2, p. 3).
    Same characterization in IWIL 2010, Sect. 2.2 (pp. 3–4): score
    ~ shared constants, iterated with a decay factor, unusual
    constants weighted up, "memoryless: ... it cannot learn."
  - Example 2 (Sect. 2, p. 4): MePo ranks a needed lemma 3742nd
    (many goal-absent symbols); MaSh has all four needed lemmas in
    its top 35, MeSh in its top 77.
  - Learners dominate on the sequential-development benchmark
    (Sect. 5): every MaSh/MeSh variant beats MePo by ~12 pts union
    and on every formalization (Fig. 12, p. 19).
  - MaSh's blind spot is the newest facts (not yet learned or in
    few proofs) — exactly the fresh-symbol regime where MePo's
    rare-symbol matching shines; this motivates proximity and MeSh
    (Sect. 4.2, p. 10).
  - Judgment Day (Sect. 6, pp. 19–20): "MaSh somewhat
    underperforms" — beaten by MePo for E (601 vs 622) and Vampire
    (698 vs 703). Offered hypotheses: MaSh may select "harmful"
    superfluous facts that explode superposition search; years of
    Sledgehammer/MePo tuning on Judgment Day; and "the goal-based
    nature of the benchmarks: Individual goals in a detailed proof
    tend to rely more heavily on local facts and symbols, about
    which little has been learned" (p. 20).
  - Sect. 1 (p. 3), on seL4: "even with little learning MeSh
    emerges as a leader." MeSh >= max(MePo, MaSh) per prover on
    all of Fig. 15.
Shape for our exit criterion: learner >> MePo on mature, learned
theory (sequential re-proving); MePo competitive-to-better on
goal-level benchmarks dense in fresh/local symbols; MeSh best or
tied everywhere.

## 7. Paper algorithms vs implementations

  - The JAR paper's algorithms (Sects. 3–4) ARE the SML
    implementation; footnote 1 (p. 4) points at
    sledgehammer_mash.ML. Python-era divergences the paper names:
    Python had NB as its sole algorithm, no kNN, no IDF, ran as an
    external process whose server mode caused "race conditions and
    data corruptions"; the port to SML "solved" this (Sect. 7,
    p. 21; Sect. 1, p. 3). It also had bugs (p. 21).
  - Default algorithm: "By default, MaSh simply combines the
    results of naive Bayes and k nearest neighbors" (Sect. 3,
    p. 4). The combination operator is not specified in the paper.
    External learners (e.g. HOLYHammer's) can be interfaced.
  - Visibility: Isabelle MaSh keeps a partial-order visibility
    graph built from theory extension order, with extra edges for
    same-theory-object facts (p_def before pI/pE); HOLYHammer
    instead linearizes to a total order, which can suggest lemmas
    not currently imported (Sect. 4.1 "Visibility", p. 10).
  - Numbers tied to implementations: Sect. 5/6 numbers are the SML
    engine (pre-Isabelle-2014 snapshot); Sect. 7 spy numbers are
    the Python engine. Don't mix them.
  - Current Isabelle (verified 2026-07 in literature-findings.md,
    Finding 0): mash_algorithm defaults nb_knn; mepo_weight = 0.5,
    mash_weight = 0.5 — matching the paper's MeSh weights.

## IWIL 2010 addenda relevant to premise selection

  - Sect. 2.2 (pp. 3–4): scaling the symbol-based filter from
    hundreds of library lemmas to ~10 000 theorems worked; scoring
    = shared constants, iterative expansion with decay, unusual
    constants weighted more; memoryless; a learner over UNSOUNDLY
    translated fact sets is dangerous — Urban's MaLARea "easily
    proved the full Sledgehammer test suite by identifying an
    inconsistency in the translated lemma library"; Sledgehammer
    survives "only because its relevance filter generally selects
    too few lemmas to produce an inconsistent axiom set." Sound
    translation is a prerequisite for aggressive learned selection.
  - Sect. 2.3.2 (p. 4): ATPs used "merely as relevance filters" —
    the found proof's axioms feed a one-line Metis call; suggests
    learning which lemmas are harmful.
  - Sect. 5 (p. 10): "The relevance filter is primitive, but an
    improved one will have to be part of Sledgehammer itself as
    long as unsound translations are used."
