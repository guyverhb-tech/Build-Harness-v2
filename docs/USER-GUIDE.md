# User guide

## The everyday flow

**Starting something new.** Tell Claude what you want to build, in your own words. The
`start-product` skill takes over:
1. It asks you about the people who'll use it, what they need to get done, what's out of
   scope, and how you'll judge success. It only asks where your answer changes what gets
   built; routine technical choices it makes itself and writes down.
2. It checks every outside data source the idea depends on by calling it for real. If the
   data isn't there, it stops and tells you before writing anything.
3. It writes `docs/BRIEF.md` (what the product commits to), `docs/DECISIONS.md` (the
   architecture and why) and `docs/BACKLOG.md` (small slices, each one something a user
   could see).
4. It builds the first slice end to end on a new branch. That includes CI, a clean-clone
   build check, and a launch recipe that later runs use to start the app. If slice 1 or any
   backlog slice depends on a model's reading or judgement, `design-eval` runs first and its
   `docs/EVAL.md` is committed with the slice.

**Adding to it.** Say "next" to build the next slice in the backlog, or describe a change
("add a dark mode toggle", "fix the empty-list crash"). Claude Code builds it under the
rules in your `CLAUDE.md`: it checks the request against the real data source, writes
failing tests first and reports what it did. For a change that warrants independent review,
say "use ship-feature" with the request. The `ship-feature` skill:
1. Checks the request against the real data source, if it depends on one, and writes one
   line saying what must hold once the change is in: the class of problem, not only the
   case you named. Under it goes a `Scope:` line saying what that claim covers and what it
   leaves out; a case outside the scope is logged to the backlog. Both lines are fixed for
   the run; if either turns out wrong about your request, the run ends with a question for
   you. If the request assumed something that isn't there and the change can add it, that
   is built too and the report says so first. If two earlier runs fixed the same kind of
   fault and a review found another case each time, the run ends with a question and a
   recommendation, not a third fix. For a change to what you'd see or hear,
   it also writes a walkthrough of what the user will meet, and stops with a question if
   that would disappoint. A change to what a model is told, its output schema or its
   scoring goes through `design-eval` first.
2. Makes a new branch and writes tests that fail first.
3. Builds the change until the full test suite, typecheck and lint pass.
4. Has two independent reviewers check the change against your request. Each finding goes
   through a severity gate: it fixes only one that would lose data, break production,
   expose something private, or publish something false, and logs everything else to
   `docs/BACKLOG.md`, or to the report if the project has no backlog. A requirement a
   reviewer marks as missing is built. There is one review cycle by default, and a second
   only when the first found a blocker: the fix is reviewed again and attacked again, and
   that is the last. A light-lane change, one that can't alter what a user sees or hears,
   what a model is told, or what is stored about a person, gets one reviewer instead of two.
   A small change gets one reviewer and no step 6: one module, parser or set of functions
   with its tests, under about 250 added lines outside tests, touching none of sign-in or
   permissions, payments, personal data, what a model is told or how its output is scored,
   a migration that changes existing data, or anything an audience sees for the first time.
5. Launches the app and tries the change the way a user would: `curl` for routes, and a
   headless browser under a hard time limit for what a page renders. It never drives your
   own browser. A light-lane change with nothing a user could exercise skips this step,
   and the verdict says so.
6. Has a third reviewer, given only those two lines and the branch, try to break the
   invariant inside its scope with a reproduction. Each bypass goes through the same gate:
   a blocking one is fixed within the same cycle rule, and the rest go to the backlog. The
   reviews, this pass and the running-app check start together.
7. Stops with a one-line verdict. Nothing is deployed. Nothing is merged or pushed either,
   unless your own standing instructions say it may; the shipped snippet says never.

When you're happy, merge the branch yourself, unless the state line says it was merged.
The next "next" picks up from there.

**Before you show it.** When a product, demo or site is about to go in front of its
audience for the first time, or a release will change its headline claims or how people
get in, say "red team it". The `red-team` skill:
1. Reads the product, its claims and the code behind each one. If the product is deployed
   and the deployment isn't clearly yours to test, it asks once before sending it any
   request.
2. Builds the pages the audience will see in a clean copy of the deployed branch, so your
   working copy is untouched.
3. Sends three attackers in parallel: one recomputes every headline number and looks for
   method problems, one probes security and engineering, and one reads the pages as the
   audience would.
4. Re-runs the evidence for every serious finding itself, and writes a ranked report
   outside the repository.
5. Changes nothing. Ask for the fixes you want, and each one goes through `ship-feature`.

**Before the first prompt.** When a build depends on a model's reading or judgement, the
`design-eval` skill runs before any prompt is written. It produces `docs/EVAL.md`:
1. The question each output answers, with a definition that matches the label it will be
   scored against. It stops here for you to confirm.
2. Which outputs need your own labels, and how long marking them takes.
3. How many labelled items it takes to see the smallest change worth acting on. It stops
   here with the cost.
4. A development set to iterate on, a holdout drawn only after the prompt is pinned, and
   the product's own labels.
5. An error taxonomy fitted to the task, and one change at a time aimed at the largest
   class.
6. The headline sentence, written with blanks before any result returns.
7. Run records: prompt hash, model, sample, and cost estimated before and measured after.
8. Your own disagreement rate with the labels, which is the ceiling.
9. A stopping rule set in advance.

Output that is only shown, with no published figure and no decision resting on it, needs
only steps 1, 5 and 7.

## Verdicts

| Verdict | What it means | What to do |
| --- | --- | --- |
| **Ready to merge** | Tests pass for real, no review left a blocker open (or the blockers were fixed and re-reviewed), a reviewer told to break the change found no blocking bypass, and the live data matched. Anything logged to the backlog is listed in the report. | Look at the branch if you like, then merge it. |
| **Don't merge** | A blocker is still open, the tests don't genuinely pass, a review twice skipped its check against the real system, or the second review cycle wasn't enough. The line says what's wrong. | Read the problem. Ask for a fix in a new request, or drop the branch. |
| **Question** | The request is wrong or unclear about the real system in a way the change can't close itself, it repeats a kind of fix that has already failed twice, the one-line invariant or its scope turned out wrong or was never written, or a reviewer asked a question only you can answer. | Answer it, usually by correcting or narrowing the request, then ask again. |
| **Blocked** | Something the change depends on couldn't be reached, so it can't be checked against the real thing. | Make the service reachable (network, credentials, the service being up) and run it again. |

## What "State:" means

The verdict line ends with the state of the work, for example:

```
State: built and tested; checked in the running app; not merged; not deployed.
```

- **built and tested**: the branch exists and its tests genuinely ran and passed.
  `nothing built` means it stopped before writing code, usually on a Question.
- **small lane, one review, no adversarial pass**: the change went through the small lane.
- **checked in the running app**: the app was launched and the change tried by hand.
  `not checked in the running app: <why>` means it couldn't launch, no headless browser
  was available, or the change writes data and the app wasn't on local or test storage. The verdict can still be Ready to
  merge, but try it yourself before merging.
- **not merged**: the default. It reads `merged into <branch>` only when your own standing
  instructions let it merge without asking and the verdict was Ready to merge.
- **not deployed**: always true. Deploying is yours.

## Small edits skip all this

Edits that can't change behaviour, like typos, comments, docs wording and formatting, are
made directly on a branch without `ship-feature`. If there's any doubt whether an edit
could change behaviour, it goes through `ship-feature`.

## Troubleshooting

**A skill didn't trigger.**
- Run `/skills` in a session and check that `start-product`, `ship-feature`, `red-team` and
  `design-eval` are listed.
- If they aren't, check the files exist at `~/.claude/skills/<name>/SKILL.md`, and start a
  new session; skills load when a session starts.
- Check that the `CLAUDE.md.snippet` lines are in `~/.claude/CLAUDE.md`.
- `ship-feature` starts only when you name it ("use ship-feature to add …") or type
  `/ship-feature`. For the other skills, automatic triggering matches on what you say, and
  it can miss; name the skill or type its slash command.

**The app won't launch.**
The verdict will say `not checked in the running app`.
- Look at the launch recipe `start-product` wrote at `.claude/skills/run-<name>/SKILL.md`.
- Check that every variable in `.env.example` has a real value in your local env file.
- Try the launch command yourself. If the recipe is out of date, Claude Code's built-in
  `/run-skill-generator` can record it again.

**Rendered pages aren't checked.**
The verdict says `not checked in the running app` when the change is in what a page shows
and no headless browser is installed. Install Playwright's headless shell with
`npx playwright install --only-shell chromium` (several hundred megabytes), or add
Playwright to the project. `ship-feature` won't download a browser itself.

**Tests "pass" with zero tests.**
A run that collected no tests is not a pass, and `ship-feature` won't report it as one.
If you see it anyway, the test runner is usually looking in the wrong place or for the
wrong file names. Check its include pattern, and whether a "pass with no tests" option is
switched on. Tell Claude "the suite ran zero tests" and it will treat that as a failure
to fix.

**A session is going in circles.**
`ship-feature` stops after two review cycles. If a session still loops:
- Stop it (Esc) and ask what failure keeps repeating.
- A loop usually means the request is wrong about the real system, or two requirements
  contradict each other. Either way it's a Question, not a bug to keep fixing.
- Restate the request more narrowly in a fresh session.

## Changing the setup

Add something only when a real build fails in a way you can name, for example "the
reviewer passed a branch that reverted an earlier migration". Write the failure down, add
the smallest rule or step that would have caught it, and check the result against
[FIXTURES.md](FIXTURES.md). Don't add checks for failures you haven't seen; every extra
step costs time on every run.
