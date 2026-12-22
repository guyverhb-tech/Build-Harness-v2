# Changelog

## Unreleased

- `ship-feature` runs when named. `CLAUDE.md.snippet` no longer sends every feature, fix or
  change through it: a change is built directly under the Rules, and the skill starts when
  the user names it or another skill's steps call for it. `install.sh` tells a user whose
  `CLAUDE.md` has the old line to change it. The reason is the December 2026 comparison in
  the README's Evidence section and `docs/EVIDENCE.md`: plain Claude Code under the rules
  shipped no planted fault in 25 runs with a fault to ship, across three lead models, and
  `ship-feature` cost about four times as much for the same outcome. `docs/FIXTURES.md` has
  its Result column filled in and gains a seventh scenario, a request that is wrong about
  the real source. The skills and the reviewer are unchanged.

- `./install.sh --link` links each installed file to the checkout instead of copying it, so
  an edit to an installed file lands in the checkout and shows up in git instead of drifting
  from the repository. It refuses to replace a file that differs unless `--force` is added,
  which backs the file up first. A copy install never writes through a file link it finds:
  it leaves a link whose content matches, and with `--force` replaces one whose content
  differs, after a backup. A skill folder that is itself a link is not supported.

- `CLAUDE.md.snippet`'s premise rule matches `ship-feature` step 1: a false premise stops
  the build unless the change can close the gap itself. The old line said to stop in every
  case. `install.sh` tells a user whose `CLAUDE.md` has the old line to update it.

- `design-eval`'s stopping rule sends review findings through the severity gate. It replaces
  the audience question ("thirty seconds or fifteen minutes"), a second gate for the same
  decision: it let through a visible nit the gate logs, and dropped an unseen method flaw
  that changes a published figure, which the gate blocks.

- Merging and pushing follow the user's standing instructions. `ship-feature` and
  `start-product` no longer forbid them outright. With no instruction that allows it they
  do neither, as before, and `CLAUDE.md.snippet` still says never. Where a user's own
  instructions allow it, `ship-feature` may push, and merges only on `Ready to merge` once
  every condition the user set is met; the state line then reads
  `merged into <default branch>`. Deploying and applying a migration stay forbidden.
  `start-product` runs its clean-clone check whether or not the branch is pushed, and names
  only the bundled `/run` as the reader of the launch recipe.

- Rules that had lived only in an installed copy are in the repo, so an install can't drop
  them:
  - `ship-feature` step 0 adds a `Scope:` line under the invariant: what the claim covers
    and what it leaves out. The reviewers and the adversarial pass test the invariant inside
    it. A case outside it is a backlog entry unless the request names it or real input
    reaches it. A request that repeats a kind of fix that has failed twice ends in
    `Question` before anything is built.
  - Step 1 sorts a false premise into two kinds. Where building would be pointless, the run
    ends in `Question`. Where the change can close the gap itself, it is built and the
    report says so first.
  - A small lane: one module, parser or set of functions with its tests, under about 250
    added lines, touching nothing sensitive or newly public. It gets one review and no
    adversarial pass, and the state line says so.
  - The reviews, the running-app check and the adversarial pass start together. So do the
    suite, typecheck and lint, and `start-product`'s source checks. A review that skips its
    real-system check twice ends the run with `Don't merge`.
  - `request-reviewer` reads the `Scope:` line, tags a bypassed data or account control
    `expose something private`, and reports a gap the change could close as a missing
    requirement, not a `QUESTION`.
  - `red-team` asks once before any request to a deployment that isn't clearly the user's
    to test, and its attackers return a compact report with no fixed word count.
  - `tests/check.sh` checks each of these.

- Severity gate, as a rule in `CLAUDE.md.snippet` and in `ship-feature`: block or fix only a
  finding that would lose data, break production, expose something private, or publish
  something false. Everything else, including a reproduced finding outside those four, is
  logged to `docs/BACKLOG.md`, or to the report if the project has no backlog, and never
  changes the verdict. One review cycle by default; a second only for a blocker, and no
  third: the repair rounds and the fix-only review are gone. `request-reviewer` tags each
  serious finding with which of the four it would do, or `none of these`; the lead may raise
  a tag to blocker on evidence the reviewer lacked, never lower one. `install.sh` tells an
  upgrading user to add the rule, and `tests/check.sh` checks all of it.

- `design-eval` joins the harness as its fourth skill. Before the first prompt of a build
  that depends on a model's reading or judgement, it writes `docs/EVAL.md`: the question
  each output answers, the product's own labels, the sample size the decision needs, a
  development set and a pinned holdout, an error taxonomy, a pre-registered headline, run
  records and a stopping rule. Compared with the copy it came from: a light lane for output
  that is only shown; a taxonomy fitted to the task; the checker-guard rule sits with the
  run records; the paired tests are named. `install.sh` installs it, `CLAUDE.md.snippet` carries its workflow line, and the
  installer tells an upgrading user to add that line. The guards "if a `design-eval` skill is
  installed" in `ship-feature` and `start-product` are gone, since the harness ships it.

- `ship-feature`, the class, not the instance:
  - Step 0 adds one line headed `Invariant:` to the request file, stating what must hold
    for every input, path and process once the change is in, for example "no rendered
    output can make a network request" rather than "fix XSS". The reviewers test it under
    REQUEST COVERAGE, so a gap is `partly` or `missing`, which was already a serious
    finding.
  - A new step 6, the adversarial pass. After every review approves and the running-app
    check is done, a third `request-reviewer` invocation gets the invariant and the branch
    alone and is told to break it, with a reproduction. Each bypass is a serious finding
    under the existing repair-round limits. `Ready to merge` needs this pass clear. It runs
    in both lanes.

- `ship-feature`, after the first review of the above:
  - The `Invariant:` line doesn't change once step 0 writes it. One that turns out wrong
    about the request ends in `Question`, for the user to settle, never in a rewrite. A run
    that reaches review or step 6 without the line also ends in `Question`; it is never
    written after the build.
  - The light-lane rule says a project's own rule covers the number of reviews, and that
    step 6 runs in both lanes and under any project rule.
  - Three rules that had lived only in an installed copy are in the repo, so an install
    can't drop them: a change to what a model is told, its output schema or its scoring
    follows `design-eval`'s rules and writes `docs/EVAL.md` first; a change to what a user
    sees or hears gets an end-to-end
    walkthrough in the request file, and ends in `Question` if it would disappoint; tests
    that read the product's own stored content take a fixture from the real file.
  - `tests/check.sh` checks each of these.

- `start-product`: a slice that depends on a model's reading or judgement runs `design-eval`
  first and commits its `docs/EVAL.md` with the slice.
  Ported from an installed copy so an install can't drop it; `tests/check.sh` checks it.

- `request-reviewer` tests the `Invariant:` line as a requirement, and has an adversarial
  mode, keyed on a request file headed `Adversarial pass`, that lists each attack it made
  on a `TRIED:` line.

- `docs/FIXTURES.md` gains scenario 6, a fix that closes the reported instance but not the
  class. `tests/check.sh` checks the invariant line, the adversarial step, and that the
  skill and the reviewer use the same heading for the adversarial brief.

- `red-team` skill. Runs before a product is shown to its audience for the first time, or
  before a release that changes its headline claims or how it is accessed. The lead reads
  the product, then builds the audience's pages in a clean clone of the deployed branch.
  Three attackers work in parallel: claims and method, security and engineering, and the
  audience. The lead re-runs the evidence for every high finding, and writes a ranked
  report outside the repository. It changes nothing; fixes go through `ship-feature`. It
  exists because the per-change reviewer judges a diff against its request, and can't see
  a flaw in the request itself.

- `ship-feature`, review loop:
  - A review approves when no serious finding is left open and its real-system check
    passed, whatever its verdict word.
  - A requirement the reviewer marks missing or partly done counts as a serious finding.
    Steps that only happen after review, such as pushing, are the exception.
  - When the second repair round finds something new, one review of just the final fix
    is allowed.
  - A repeat of an earlier failure still stops the loop.

- `ship-feature`, running-app check:
  - Rendered pages are checked with Playwright's headless shell under a hard 60-second
    limit. The shell is found in Playwright's default browser folder on macOS or Linux, or
    in `PLAYWRIGHT_BROWSERS_PATH`. Elsewhere, a project's own Playwright is used.
  - A virtual time budget lets content that arrives after load appear before the page is
    read.
  - A `playwright-core` route handles clicks, forms and pages behind a login.
  - A failed browser check is read by cause: a browser or app that can't start means
    "not checked", and a page that hangs or shows the change wrong is a serious finding.
  - Tools that drive the user's own browser are not used: they have no timeout, and they
    can act before a page has hydrated.
  - No browser is downloaded without asking.

- `install.sh` installs `red-team`. `CLAUDE.md.snippet` gains the line that triggers it.
  When upgrading, `install.sh` says to add that line to a CLAUDE.md that has the earlier
  lines but not this one.

- `tests/check.sh`: checks for the installer, skill frontmatter, the browser recipe, and
  home-directory paths or personal email addresses in published files.

- `ship-feature`: a light lane. A change that can't alter what a user sees or hears, what
  a model is told, or what is stored about a person gets one review instead of two, and
  skips the running-app check when there is nothing a user could exercise. A project's
  own instructions can set a lighter or heavier rule. The report in the final message is
  now the evidence; full suite logs and evidence folders are no longer archived by
  default.

- `CLAUDE.md.snippet`: the rule against reading `.env*` files now excludes
  `.env.example`, which holds placeholders only and which `start-product` copies for its
  clean-clone check.

## 0.1.0 — 28 September 2026

First release.

- `start-product` skill: interview, live data check, brief, decisions, sliced backlog,
  first slice with CI, a clean-clone build check and a verified launch recipe.
- `ship-feature` skill: premise check, failing tests first, two independent reviews,
  running-app check, one-line verdict. It never merges, pushes or deploys.
- `request-reviewer` subagent: reviews a diff against the original request and the real
  system.
- `CLAUDE.md.snippet`, `install.sh`, the user guide and five fixtures.
