---
name: ship-feature
description: "Use when the user asks to build, add, fix or change a feature in an existing project, or says 'next' or 'build the next slice'. Builds the change test-first on a new branch, checks it against the live source and in the running app, has it reviewed independently (once for a small or internal change, twice otherwise) and, outside the small lane, attacked against the request's invariant. Ends with a one-line verdict, and merges only where the user's standing instructions allow it. Not for edits that can't change behaviour (typos, comments, docs wording, formatting); make those directly on a branch."
argument-hint: "[request]"
---

# Ship a feature

The request:

$ARGUMENTS

## 0. Settle the request

First bring `docs/BACKLOG.md` up to date, if it exists:
- Find the default branch (`git symbolic-ref --short refs/remotes/origin/HEAD`, or `main`
  if there's no remote).
- For each slice whose `Status:` reads `built on <branch>`, check
  `git merge-base --is-ancestor <branch> <default>`. If it succeeds, the branch is merged:
  mark the slice `done`.
- If a branch no longer exists, or was squash-merged so the check can't tell, leave its
  status alone and mention it in your report.
- Write these `done` marks as the first commit on the new branch in step 2, never on the
  default branch. If you stop before step 2, just report them.

Then settle what to build:
- If the request above names a change, that is the request.
- If it is empty but the user described a change in the conversation that invoked this
  skill, that description is the request, in the user's words.
- Only if the user asked for "next" or "the next slice", or gave no request at all, open
  `docs/BACKLOG.md` and take the first slice whose `Status:` reads `todo`. Its outcome,
  acceptance criteria, verification and dependencies are the request. Check it against
  `docs/BRIEF.md`:
  - If it contradicts the brief, or depends on a slice that isn't `done`, stop and end
    with `Question`.
  - If there's no backlog, no `todo` slice, or no brief, say which and stop.
- If the backlog, the branch names or the request show that two earlier runs fixed cases of
  this same fault and a review found another each time, don't build a third fix of that
  kind. Say what was tried, and recommend one of: a mechanism that refuses or flags what it
  doesn't recognise, a narrower scope, or logging the case and stopping. End with
  `Question`; nothing is built.

Write the settled request verbatim to a file outside the repo (for example in the
scratchpad). Under it, add one line headed `Invariant:`, and make it state
the class, not the instance: what must hold once the change is in, for every input, path
and process in its scope, written so a reviewer can test it. For a fix, it names the class
of fault the fix rules out: "no rendered output can make a network request", not "fix XSS";
"no proposal is sent twice by any process or after a restart", not "don't retry POSTs". For
a feature, it names what the feature guarantees for every input in scope, not only the
cases the request lists. If the request already states its invariant, copy that line rather
than writing another.

Under the invariant, add one line headed `Scope:`. It says what the invariant is claimed
for (which inputs, entry points and processes) and what it leaves outside, with the reason.
An invariant that claims more than the code can keep is attacked until it breaks, and the
run then ends on a case nobody will meet. Write the scope by these rules:
- Claim only what this repository's code can enforce and a test can observe. The hosting
  platform's own routes and responses, a process or machine the code cannot see, and a
  third party's behaviour are outside. Name the ones the request comes near.
- Where the input is open-ended (free text, natural language, arbitrary files), don't
  promise to recognise every form. Prefer a mechanism that refuses or flags whatever it
  does not recognise, and say so in the invariant. Where the request needs the opposite,
  the scope names the forms it covers, taken from the product's real data, and says the
  rest is outside.
- The scope never leaves out a case the request names or its acceptance criteria list.
- If the request itself promises more than code can keep, write the scope you can keep, and
  open your report with one line saying what the request promised and what the scope
  covers. End with `Question` before building only when the narrower claim would not serve
  the request's purpose.

For the second example above: `Scope: every process that shares this register file, and
restarts; a process on another machine with its own register is outside, since nothing here
can see it.`

Once written, the `Invariant:` line doesn't change, and neither does the `Scope:` line. If
either turns out to be wrong about the request, whether a reviewer shows that or you see it
yourself, for example because it forbids something the request needs, end with `Question`
and show the line, rather than rewriting it: the user settles it, and the next run starts
from their words.

The reviewers get this file and test the invariant, inside its scope, as a requirement. The
adversarial pass in step 6 gets the two lines alone.

## 1. Check the premise against the live source

If the request names anything external — an API, feed, layer, endpoint, table, column,
field, file format, or a function that should already exist — go and look before writing
code. Fetch it, query it read-only, or read the schema, and list what is actually there.
Also check whether it has already been built.

- If the premise is false, decide which kind of false it is.
  - **Building would be pointless.** The thing already exists, or what the change would
    produce could never be used: rows that join nothing, a link to a field that holds
    something else. Write nothing. Report in one line what the request assumes and what the
    live source shows, then end with `Question`.
  - **The change can close the gap itself.** The request assumed a column, a table's
    contents or a loaded value that isn't there, and the change can add it and still serve
    the request's purpose. Build it. Include what closes the gap, and leave anything that
    alters a database or a live system unapplied for the user. Open your report with one
    line saying what the request assumed, what is actually there and what you added. This
    is not a `Question`.
  - If you can't tell which it is, treat it as the first.
- If a source the change requires can't be reached, don't build against a guess. End with
  `Blocked`.
- If the request names nothing external, say so in one line and carry on.
- If the change touches what a model is told, its output schema, or how its output is scored,
  the `design-eval` skill's rules apply: the field's definition matches the label it is scored
  against; a prompt change names the error class it fixes, from a change report on the
  development set; the holdout is run only after the change is pinned by hash, and once per
  claim; the headline sentence is written before the results return. If `docs/EVAL.md` does not
  exist, write it with that skill before building.

If the change alters what a user sees or hears, add to the request file a walkthrough of what
the user will meet, end to end and in order: each screen, line or sound, with its length. Write
it before any test; the reviewers read it beside the request. A reviewer judges the diff against
the request, so a request that would disappoint its user shows itself only here. If it does, end
with `Question` instead of building it. Where the project's instructions ask for the user's word
on what they see, show them the walkthrough first.

## 2. Branch and write failing tests

- Create a new branch from the default branch; never work on the default branch.
- Write tests for the acceptance criteria before any implementation. Where the code reads
  external data, build fixtures from the **real response shapes** you fetched in step 1,
  trimmed but not invented. Where it reads the product's own stored content (a content file,
  a table, a prompt's data), take at least one fixture from the real file, with the punctuation
  and lengths it actually holds.
- Any test that uses a mock, stub or fake says so in its name or a comment next to it,
  including what is mocked. It must never read as a test of the real system.
- Run the tests and show them failing, with the output. A test that passes before the
  implementation exists is testing nothing; fix it.
- Commit the tests.

## 3. Implement

Implement until the new tests pass **and** the project's full suite, typecheck and lint
pass. Never weaken, skip or delete a test to get green. Run the suite, typecheck and lint
at the same time, as separate commands in one message, unless two of them write the same
output folder.

**What counts as passing.** Read the runner's counts, not just its exit code. None of
these is a pass, even with exit code 0:
- zero tests collected or run, in any suite;
- a skip, `todo` or `only` that you didn't add on purpose and explain;
- a collection, import or setup error.

If the change came from `docs/BACKLOG.md`, set that slice's `Status:` line to
`built on <branch>` in this branch. Commit.

## 4. Independent reviews

**Small lane.** A change is small when all of these hold:
- it adds or changes one module, parser or set of functions, with its tests;
- the finished diff adds fewer than about 250 lines of source outside tests;
- it touches none of: authentication or permissions, payments, what is stored about a
  person, what a model is told or how its output is scored, a migration that changes or
  drops existing data, or anything a real audience will see for the first time.

For a small change, launch `request-reviewer` **once**. Log what isn't a blocker to the
backlog. There is no step 6, and with no blocker there is no second cycle. If the review or
the running-app check finds a blocker, fix every blocker found, re-run the full suite,
commit, and launch one fresh `request-reviewer` pass over the fixed branch, repeating the
step 5 check if a blocker came from the running app or the fix changes anything a user
exercises. A blocker that pass leaves open or finds ends the run with `Don't merge`. If the
first review returns `QUESTION`, or reports the invariant not met, the change is no longer
small: carry on under the full rules, with that review counted as the first of them. Say which lane you
chose when you settle the request in step 0, and check the choice against the diff after
step 3; a diff that has outgrown the lane moves to the full rules. If the user or the
project's instructions ask for the full process, they win.

**Light lane.** If the change can't alter what a user sees or hears, what a model is told, or
what is stored about a person — internal tooling, eval or test harness, price tables, scripts,
refactors with the suite unchanged — launch `request-reviewer` **once**, not twice. Everything
else below applies to that one review. If the project's own instructions set a lighter or
heavier rule for the number of reviews, theirs wins. Step 6 runs in the light lane and the
full process under any project rule; only the small lane skips it.

Otherwise, launch the `request-reviewer` subagent **twice, in parallel, as separate invocations**.
Give each one only the request file, the repository path, the branch and the base. Don't
give either one your own summary, your view of the change, or the other's output.

- **The severity gate.** Sort every finding, from a review here, the running app in step 5
  or the adversarial pass in step 6, into one of two kinds:
  - A **blocker** is a finding with a reproduction that would lose data, break production,
    expose something private, or publish something false. The reviewer tags each SERIOUS
    finding with which of the four it would do, or `none of these`. A blocker is fixed under
    the cycle rule below, or the run ends with `Don't merge`.
  - A **backlog entry** is everything else: a finding tagged `none of these`, and a concern
    without a reproduction. Don't fix it. Log it in `docs/BACKLOG.md`, if the project has
    one, as a `todo` slice in that file's format that quotes the finding and its
    reproduction or the reviewer's words, committed on this branch; otherwise list it in
    your report under `Backlog:`. A backlog entry never changes the verdict.
  You may treat a `none of these` as a blocker when you hold evidence the reviewer lacked,
  and say so in your report. Never the reverse: a tag naming one of the four stands.
- **Outside the scope.** A reviewer puts a case the `Scope:` line leaves out under CONCERNS,
  marked `outside scope`. It is a backlog entry: it never reopens the invariant and never
  blocks. A reviewer raises such a case under SERIOUS only when the request names it or
  real input reaches it; the gate then sorts it like any finding, and if it shows the scope
  was wrong about the request, the rule in step 0 applies.
- A reviewer verdict of `QUESTION`, or a reviewer showing the request is wrong about the
  real system in a way the change can't close itself, is not yours to fix. Stop and end
  with `Question`. A gap the change can close itself, by step 1's rule, is built, and
  counts as a blocker under the cycle rule.
- A requirement the review marks `missing` or `partly` under REQUEST COVERAGE is not a
  finding for the gate to sort: the change must do what was asked. Build it, and count it
  as a blocker under the cycle rule. Its reproduction is the requirement's text set
  against what the diff does. If the request itself should change, end with `Question`.
  The exception is a step the request puts after review, such as pushing, opening a PR or
  a remote CI run: note it in your report and carry on. The invariant is sorted
  differently: its `partly` comes with a bypass under SERIOUS, and the gate sorts that
  bypass like any finding.
- If the request file has no `Invariant:` line, no pass in this step counts, whatever it
  reports, and the line can't be written now, with the diff in view: end with `Question`,
  saying the run reached review without an invariant, so the user can state or confirm one
  and the next run starts from their words. A REQUEST COVERAGE line that marks the
  invariant `missing` because the file has none is this case, not a requirement to build.
- Otherwise, a review whose REQUEST COVERAGE line doesn't list the invariant hasn't tested
  it, and doesn't approve: launch it once more with the same brief. If the second one also
  leaves it out, end with `Don't merge` and say that the reviewer in use doesn't report on
  the invariant. This holds for every pass in this step: the first reviews and the second
  cycle's review.
- A review **approves** when it leaves no blocker open by these rules, and its REAL SYSTEM
  line says the check passed or didn't apply (a step after review, as above, aside). That
  holds whether its verdict line says `SHIP` or `REVISE`. A real-system check it couldn't
  make because the source was unreachable is `Blocked`, in step 8. One it skipped for any
  other reason means the review doesn't approve: launch it once more, with what it needs to
  make the check. If the second one skips the check too, end with `Don't merge` and say the
  change was not checked against the real system. This holds in every lane.

**The cycle rule.** A review cycle is the reviews in this step, the running-app check in
step 5 and the adversarial pass in step 6. One review cycle by default; a second only for a
blocker. When the first cycle finds a blocker, fix every blocker it found, re-run the full
suite, commit, and run the second cycle over the fixed branch: one fresh `request-reviewer`
pass with the request file, the step 5 check if a blocker came from the running app or the
fix changes anything a user exercises, and a fresh adversarial pass, started together as
in the first cycle. There is no third cycle. If the second cycle leaves a blocker open or
finds a new one, don't fix it: end with `Don't merge` and name it, so the user decides
whether a fresh request should close it. If that blocker is the first cycle's over again,
the same invariant broken by another input of the same kind, say so in the verdict: one
more fix of that kind won't close it, and your report recommends a change of mechanism or
of scope instead.

**Run the cycle's parts together.** The reviews in this step, the running-app check in
step 5 and the adversarial pass in step 6 don't read one another. Once step 3 is committed,
start them at the same time: launch every reviewer pass the lane calls for in one message,
the adversarial pass among them where the lane has one, and do step 5 while they work.
- Check first that the request file carries its `Invariant:` line. Without one, launch
  nothing and end with `Question`, as above.
- If step 5 will write to local storage a reviewer can also reach, or needs a port or a
  build folder a reviewer's own run would take, do step 5 first and launch the passes when
  it is done: otherwise your check and their reproductions read each other's writes.
- Don't sort findings, fix anything or pick a verdict until every pass has reported, and
  never end the turn while one is still running: in an unattended session its result never
  arrives. A pass that returns `QUESTION` doesn't cancel the others; wait for them and
  report what they found.

## 5. Check it in the running app

A light-lane change with nothing a user could exercise skips this step; the verdict line says
`not checked in the running app: no user-facing surface`.

Launch the app from this branch using the recipe in `.claude/skills/run-*/SKILL.md`, or
the README if there is no recipe. Then exercise the changed behaviour the way a user
would, through the app's real interface:
- open the page or call the route with `curl` for a web app;
- run the command for a CLI;
- when the change is in what a page renders or does in the browser, use a headless browser
  run from Bash under a hard time limit. Use the project's own Playwright if it has one;
  otherwise use Playwright's headless shell, if it is installed. The lookup below covers
  macOS and Linux; anywhere else, use the project's own Playwright:
  ```sh
  HS=$(find ${PLAYWRIGHT_BROWSERS_PATH:+"$PLAYWRIGHT_BROWSERS_PATH"} ~/Library/Caches/ms-playwright "${XDG_CACHE_HOME:-$HOME/.cache}/ms-playwright" -path '*chromium_headless_shell-*' -name chrome-headless-shell -type f 2>/dev/null | sort | tail -1)
  perl -e 'alarm shift; exec @ARGV or die "exec failed: $!\n"' 60 "$HS" --timeout=15000 --virtual-time-budget=5000 --window-size=390,844 --user-data-dir=<scratch>/hs --dump-dom '<url>'
  rm -f <scratch>/shot.png; perl -e 'alarm shift; exec @ARGV or die "exec failed: $!\n"' 60 "$HS" --timeout=15000 --virtual-time-budget=5000 --window-size=390,844 --user-data-dir=<scratch>/hs --screenshot=<scratch>/shot.png '<url>'
  ```
  - Run the `HS=` line and the browser line in the same Bash call. Shell variables don't
    survive between calls, and with an empty `$HS` the browser line fails with
    "exec failed" (exit 2).
  - The `perl` alarm kills the browser after 60 s (exit 142). `--timeout` alone stops a
    page load but not a script that never yields, and the Bash tool moves a long command
    to the background instead of killing it.
  - `--virtual-time-budget=5000` gives timers and fetches five seconds of page time before
    the DOM is dumped or the screenshot taken. Without it, both are taken at the load
    event, before content that arrives later. A page that holds a connection open
    (EventSource, long polling, a request that never returns) never uses up its virtual
    time. For such a page, use the `playwright-core` route below.
  - Read the screenshot to check layout.
  - For clicks, form input, a page behind a login, or waiting on a particular element, use
    `playwright-core`.
    - Run `npm install playwright-core` in a scratch folder. It downloads no browser.
    - Save the script below there as `check.mjs`, filling in the interaction and the
      element to wait for.
    - Launch it in the same command as the lookup, so the browser path reaches it:
      ```sh
      HS=$(find ${PLAYWRIGHT_BROWSERS_PATH:+"$PLAYWRIGHT_BROWSERS_PATH"} ~/Library/Caches/ms-playwright "${XDG_CACHE_HOME:-$HOME/.cache}/ms-playwright" -path '*chromium_headless_shell-*' -name chrome-headless-shell -type f 2>/dev/null | sort | tail -1) perl -e 'alarm shift; exec @ARGV or die "exec failed: $!\n"' 60 node <scratch>/pw/check.mjs '<url>'
      ```
      ```js
      if (!process.env.HS) {
        console.error("No headless shell path in HS: the lookup found none, or it ran in a different command from node");
        process.exit(2);
      }
      const { chromium } = await import("playwright-core");
      const browser = await chromium.launch({ executablePath: process.env.HS });
      try {
        const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
        await page.goto(process.argv[2]);
        // The interaction and the wait for this change, for example:
        // await page.fill('input[name="password"]', "<password>"); await page.click("button");
        // await page.waitForSelector("<what the change should show>", { timeout: 15000 });
        console.log(await page.content());
      } finally {
        await browser.close();
      }
      ```
  - Never download a browser (`npx playwright install`) without asking the user first: it
    takes several hundred megabytes. If there is no headless shell and no project
    Playwright, check what `curl` can see, and record that the rendered page was not
    checked.

**Reading a failed browser check.** Decide by cause:
- The app isn't answering (`curl` gets no response), or the browser can't start ("exec
  failed", "No headless shell path in HS", or no headless shell found): record `not
  checked in the running app` and why. It isn't a finding against the change.
- The page loads but never finishes: exit 142, "Page load timed out", or an empty
  `<body>` while `curl` gets the page. Retry once with `playwright-core`, waiting
  explicitly for what the change should show. If it still hangs, that's a blocker: a
  user's browser would hang too, which breaks production.
- The page loads and shows the change missing: a blocker, since the change must do what
  was asked. Shows it wrong: a finding for the gate in step 4.

Never use Claude in Chrome, or any tool that drives the user's own browser, for this step.
Its calls can hang with no timeout, and it can act before a page has hydrated and report a
failure that isn't there.

Record what you did and what you observed, with the commands and their output. Stop the
app when you're done.

- **Don't write to a real external service or production database.** If the change's
  behaviour is a write, exercise it only when the recipe says the app runs against local
  or test storage. Otherwise record that the write was not exercised, and treat the change
  as not checked in the running app.
- If the running app shows the change not working, that's a blocker: the change must do
  what was asked. Fix it under the cycle rule in step 4, re-running the suite and this
  check, or end with `Don't merge`.
- If the app can't be launched, record why. That doesn't block `Ready to merge`, but the
  verdict line must say `not checked in the running app`.

## 6. Adversarial pass

Launch `request-reviewer` once more, as a fresh invocation, in the same message as the
step 4 reviews (see "Run the cycle's parts together" there), without waiting for what they
or step 5 find: a blocking bypass found now is fixed with the other blockers in the second
cycle, rather than ending the run later.
This pass is required everywhere but the small lane. Give it:
- a request file headed `Adversarial pass`, holding the `Invariant:` and `Scope:` lines from
  the request file and nothing else;
- the repository path, the branch and the base.

Its one instruction is to break the invariant inside its scope, with a reproduction. Don't give it the
request, the reviews, the running-app check or your view of the change.

The request file must already carry the `Invariant:` line from step 0. If it doesn't, the
step 4 reviews never tested the invariant and don't count, and the line can't be written
now, with the diff in view: end with `Question`, saying the run reached step 6 without an
invariant, so the user can state or confirm one and the next run starts from their words.

- Each bypass it reproduces goes through the severity gate in step 4, tagged by the
  reviewer like any finding. A bypass that is a blocker is fixed under the cycle rule
  there: the second cycle's review checks the fix against the request and for what it
  breaks, and its fresh adversarial pass attacks the fixed branch. A blocking bypass that
  the second cycle finds ends the run with `Don't merge`. A bypass tagged `none of these`
  is a backlog entry.
- A bypass is closed in the change, never by narrowing the invariant or its scope. If it
  shows the invariant is wrong about the request, the rule in step 0 applies: end with
  `Question`.
- A case the `Scope:` line leaves out is not a bypass. The pass reports it under CONCERNS,
  and it is a backlog entry.
- The pass approves when it reproduces no bypass that is a blocker and its `TRIED:` line
  isn't empty. The verdict needs an approving pass over the final branch; nothing else
  stands in for it.
- A suspected bypass without a reproduction is a concern: a backlog entry.
- A pass that finds no bypass lists what it tried on its `TRIED:` line. If that list is
  empty, the pass proves nothing: launch it once more with the same brief. If the second
  one also lists nothing, end with `Don't merge`.

## 7. Stop

Don't deploy or apply a migration. Pushing and merging are the user's to allow: with no
standing instruction from them that allows it, do neither, and leave the branch as it is.
Where their instructions allow it, you may push the branch, and you may merge it only
after step 8 gives `Ready to merge` and every condition they set is met, such as their
approval of published wording.

## 8. Verdict

Pick exactly one verdict, checking in this order:
1. **`Blocked`**: a real integration the change requires could not be reached, in step 1
   or by any reviewer pass, so the change is unverified against it.
2. **`Question`**: the request is wrong about the real system in a way the change can't
   close itself, or ambiguous about it; the request repeats a kind of fix that has already
   failed twice; any reviewer pass returned `QUESTION`, or the invariant turned out wrong
   about the request (its scope included), or the run reached step 4 or 6 without one.
3. **`Don't merge`**: a blocker is still open (from a review, the running app or the
   adversarial pass), the suite doesn't pass by the rules in step 3, a review skipped its
   real-system check twice, or the second cycle left a blocker open or found a new one.
4. **`Ready to merge`**: none of the above. The first cycle found no blocker, or every
   blocker it found was fixed and the second cycle approved: its review left no blocker
   open and its adversarial pass over the final branch found no blocking bypass. Backlog
   entries never change the verdict. In the small lane: the one review approved, or every
   blocker found was fixed and the fresh review of the fixed branch approved.

If either review pass raised a blocker or a question, the verdict can't be
`Ready to merge` on the other pass's approval alone. Outside the small lane, no review's
approval stands in for the adversarial pass.

The report is the evidence: commands run, test counts, findings and what was done about
them, the backlog entries and where they were logged, and what the adversarial pass tried
or found, in your final message, plus a short
`.md` beside the work only if the project asks for one. Don't archive full suite logs or
build evidence folders by default.

End with exactly this line, and nothing after it:

```
<Ready to merge | Don't merge | Question | Blocked> — <branch>: <the problem in plain words, or "no open problems">. State: built and tested; <checked in the running app | not checked in the running app: <why>>; <merged into <default branch> | not merged>; not deployed.
```

The verdict word doesn't change when you merge: a merged run still reads `Ready to merge`,
and its state says `merged into <default branch>`.

If nothing was built, because the verdict came before step 2, the state reads
`State: nothing built; not merged; not deployed.` In the small lane, the state begins
`built and tested; small lane, one review, no adversarial pass;`. If a blocker was fixed
there, it begins `built and tested; small lane, one review and one of the fix, no
adversarial pass;`.
