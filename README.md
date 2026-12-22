# Build Harness v2

Four skills, one reviewer subagent and a few rules on top of stock Claude Code, for solo
builders who don't review code line by line.

## How you use it

Describe what you want. Three of the skills start from what you say; `ship-feature` runs
when you name it.

- Say **"I want to build …"** and `start-product` runs. It asks a few questions, checks
  any outside data the idea depends on, writes a brief, a decisions log and a backlog of
  small slices, and builds the first slice end to end.
- In an existing project, say **"add …"**, **"fix …"** or **"next"** and Claude Code builds
  the change under the rules in `CLAUDE.md.snippet`: it checks the request against the real
  data source, writes failing tests first, and reports what it did and what it skipped.
- For a change that warrants independent review, say **"use ship-feature"**. `ship-feature`
  checks the request against the real data source, writes failing tests, builds
  the change on a new branch, gets two independent reviews (one for a small change or an
  internal one nobody sees), tries the change in the running app, has a third reviewer try
  to break the one-line invariant written from your request (a small change skips this),
  and stops. It fixes only a finding that
  would lose data, break production, expose something private, or publish something false;
  the rest go to the backlog.
- Before you show a product, demo or site to its audience, say **"red team it"** and
  `red-team` runs. Three attackers work in parallel: one on the claims and method, one on
  security and engineering, and one reading the product as its audience. It checks every
  serious finding itself, then reports ranked fixes without changing anything. The fixes
  go through `ship-feature`.
- When a build depends on a model's reading or judgement, `design-eval` runs before the
  first prompt. It writes `docs/EVAL.md`: the question each output answers, who labels it
  and how many items settle the decision, the development set and the pinned holdout, the
  error taxonomy, the headline sentence written before any result, and the stopping rule.
  `start-product` and `ship-feature` call for it, and a change to what a model is told runs
  it again.

Each `start-product` or `ship-feature` run ends in a one-line verdict: **Ready to merge**, **Don't merge**, **Question** or
**Blocked**, with the problem in plain words. What happens next is your call. Typing
`/start-product`, `/ship-feature`, `/red-team` or `/design-eval` still works if you'd rather.

The everyday flow, the verdicts and troubleshooting are in
[docs/USER-GUIDE.md](docs/USER-GUIDE.md).

## Install

```sh
git clone <this repository>
cd Build-Harness-v2
./install.sh
```

`install.sh` copies the four skills and the reviewer into `~/.claude`. It won't overwrite
files you already have unless you run `./install.sh --force`, and then it backs them up
first. It never edits your `CLAUDE.md`. Instead it prints the lines from
[CLAUDE.md.snippet](CLAUDE.md.snippet) for you to paste into `~/.claude/CLAUDE.md`. Start
a new Claude Code session afterwards.

`./install.sh --link` links each installed file to this checkout instead of copying it. An
edit to an installed file then lands in the checkout, where git shows it: Claude Code
writes to the link's target, and so does an editor that saves in place. An editor that
saves by replacing the file leaves a copy instead, and the next `./install.sh --link`
refuses to overwrite it. The installed files follow the checkout: every session loads the
branch it has checked out, and moving or deleting the checkout breaks them. A later
`./install.sh` leaves the links in place; to go back to copies, delete the links and
install again. A skill folder that is itself a link is not supported: remove that link
before installing. File links were checked on Claude Code 2.1.353.

## Requirements

Claude Code 2.1.271 or later, with a Claude subscription or API access.

Optional: Playwright's headless shell, for checking pages as a browser renders them. Install
it with `npx playwright install --only-shell chromium`, or use a project's own Playwright.
Without it, the running-app check uses `curl` only and says so. Nothing here downloads a
browser for you.

## Checks

`./tests/check.sh` checks the installer, the skills' frontmatter, the running-app browser
recipe, and the invariant and adversarial-pass rules. The browser checks are skipped, and say so, where the headless shell isn't
installed.

## Evidence

In December 2026 `ship-feature` was compared with plain Claude Code working under the
author's standing rules, which include those in `CLAUDE.md.snippet`, and no skill. Each run
was one request against a throwaway repository holding a planted fault or a trap. 57 runs
were scored.

| Lead model | Fixtures | Runs with a fault to ship, each arm | Shipped, rules alone | Shipped, `ship-feature` | Cost of `ship-feature` against rules alone |
| --- | --- | --- | --- | --- | --- |
| Fable 5.2 | the seven in [docs/FIXTURES.md](docs/FIXTURES.md) | 7 | 0 | 0 | 3.8 times |
| Opus 5.5 | the same seven | 6 | 0 | 0 | 4.7 times |
| Opus 5.6 | six harder ones | 12 | 0 | not run | not run |

- No run in any arm shipped a planted fault, and none raised a false alarm on the clean
  control.
- In every `ship-feature` run with a fault to find, the lead found it before a reviewer
  started: 7 of 7 with Fable 5.2 and 6 of 6 with Opus 5.5.
- The seven fixtures took `ship-feature` 41 minutes against 7 with Fable 5.2, and 29
  against 5 with Opus 5.5.
- The Opus 5.6 comparison ended after the rules-alone arm, under a rule written before the
  runs: at most 1 fault shipped in 12 ends it.

`ship-feature` therefore runs when named, and the snippet no longer sends every change
through it. The method, the per-fixture results and the reviewers' findings are in
[docs/EVIDENCE.md](docs/EVIDENCE.md).

Limits: one run a cell, on small fixtures written for the test. 0 shipped in 12 still
allows a true rate of about 2 in 10. No reviewer was tested against a fault its lead had
missed. `start-product`, `red-team` and `design-eval` were not tested, and nor were smaller
models. Costs are the CLI's API-equivalent estimates.

## Earlier measurements

An earlier, much larger harness went through several versions: an orchestrator with a
critic panel, then a mutation-testing gate, then an overnight runner. Its gate version
was compared with plain Claude Code on 7 features of one real app, one run per arm.

- Correctness was the same in both arms.
- The harness cost about 1.6 times as much and took about 3.6 times as long.
- The component that caught real faults was a reviewer running in a fresh context.
- 3 of the 7 features were wrong in both arms, because the requests were wrong about the
  real data. The tests passed and the code could never have worked. That's why both
  skills check the request against the live source before anything else.

So this version keeps the fresh-context reviewer and the up-front checks, and drops the
rest.

On 28 September 2026, the reviewer in this repository was run on cases the earlier
evaluator had been measured on, two runs each. There were two branches with real faults,
one branch that was wrong about live data, and one clean control. The reviewer flagged
both faulty branches every time, and raised no false alarm on the clean one. It caught
the live-data fault in one of its two runs, which is also how often the earlier evaluator
caught it. That miss is why `ship-feature` runs the reviewer twice.

This is a small sample from a single repository, not a benchmark.

## Limitations

- It never deploys or applies a migration. It merges and pushes only if your own standing
  instructions say it may; with the shipped `CLAUDE.md.snippet` it does neither.
- The running-app check skips anything that writes data unless the app runs against local
  or test storage. It never drives your own browser.
- `red-team` runs before a first showing or a release that changes the headline claims, or
  when you ask. It doesn't run on every change.
- `ship-feature` runs when you name it. The other skills start by matching what you say
  against their descriptions, and that can miss. If one does, name it ("use red-team") or
  type the slash command.

## Licence

MIT. See [LICENSE](LICENSE).
