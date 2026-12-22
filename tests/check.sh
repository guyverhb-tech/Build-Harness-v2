#!/usr/bin/env bash
# Checks for this repository: the installer, the skills' frontmatter, the running-app
# browser recipe in ship-feature, and that published files carry no personal paths.
#
#   ./tests/check.sh
#
# The browser checks need Playwright's headless shell to be installed already. Without it
# they are skipped and say so; they never download a browser.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

pass=0; fail=0; skip=0; n=0
ok()   { n=$((n + 1)); pass=$((pass + 1)); echo "ok $n - $1"; }
bad()  { n=$((n + 1)); fail=$((fail + 1)); echo "not ok $n - $1"; [ -n "${2:-}" ] && echo "  # $2"; }
skipped() { n=$((n + 1)); skip=$((skip + 1)); echo "ok $n - $1 # SKIP $2"; }

SKILL="$ROOT/skills/ship-feature/SKILL.md"
EXPECTED="skills/start-product/SKILL.md skills/ship-feature/SKILL.md skills/red-team/SKILL.md skills/design-eval/SKILL.md agents/request-reviewer.md"

# --- Installer ---------------------------------------------------------------------------

DEST="$WORK/config"
if out="$(CLAUDE_CONFIG_DIR="$DEST" "$ROOT/install.sh" 2>&1)"; then
  missing=""
  for f in $EXPECTED; do
    [ -f "$ROOT/$f" ] && cmp -s "$ROOT/$f" "$DEST/$f" || missing="$missing $f"
  done
  if [ -z "$missing" ]; then ok "install.sh installs every skill and the reviewer into an empty config dir"
  else bad "install.sh installs every skill and the reviewer into an empty config dir" "missing or different:$missing"; fi
else
  bad "install.sh installs every skill and the reviewer into an empty config dir" "install.sh failed: $out"
fi

if out="$(CLAUDE_CONFIG_DIR="$DEST" "$ROOT/install.sh" 2>&1)" \
   && [ "$(printf '%s\n' "$out" | grep -c '^installed ')" -eq 0 ] \
   && [ "$(printf '%s\n' "$out" | grep -c '^unchanged ')" -eq "$(echo $EXPECTED | wc -w)" ]; then
  ok "a second install.sh run changes nothing"
else
  bad "a second install.sh run changes nothing" "$(printf '%s\n' "$out" | grep -E '^(installed|unchanged) ' | tr '\n' ';')"
fi

# The CLAUDE.md the installer finds: an earlier snippet (copied from main before the
# red-team line existed) and the current one.
mkdir -p "$WORK/upgrade" "$WORK/upgrade2" "$WORK/current"
cp "$ROOT/tests/fixtures/CLAUDE.md.snippet-before-red-team" "$WORK/upgrade/CLAUDE.md"
cp "$ROOT/tests/fixtures/CLAUDE.md.snippet-before-design-eval" "$WORK/upgrade2/CLAUDE.md"
cp "$ROOT/CLAUDE.md.snippet" "$WORK/current/CLAUDE.md"
out="$(CLAUDE_CONFIG_DIR="$WORK/upgrade" "$ROOT/install.sh" 2>&1)"
if printf '%s' "$out" | grep -q 'red-team line'; then ok "install.sh tells an upgrading user to add the red-team line"
else bad "install.sh tells an upgrading user to add the red-team line" "$(printf '%s\n' "$out" | grep '^(' )"; fi
out="$(CLAUDE_CONFIG_DIR="$WORK/upgrade2" "$ROOT/install.sh" 2>&1)"
if printf '%s' "$out" | grep -q 'design-eval line' && ! printf '%s' "$out" | grep -q 'red-team line'; then ok "install.sh tells a user with the red-team line to add the design-eval line"
else bad "install.sh tells a user with the red-team line to add the design-eval line" "$(printf '%s\n' "$out" | grep '^(' )"; fi
out="$(CLAUDE_CONFIG_DIR="$WORK/current" "$ROOT/install.sh" 2>&1)"
if printf '%s' "$out" | grep -q 'already seems to have them' && ! printf '%s' "$out" | grep -q -E 'red-team line|design-eval line|severity-gate rule|premise rule'; then
  ok "install.sh says a current CLAUDE.md already has the lines"
else bad "install.sh says a current CLAUDE.md already has the lines" "$(printf '%s\n' "$out" | grep '^(' )"; fi

# --- Link mode ---------------------------------------------------------------------------

# ./install.sh --link makes each installed file a symlink into this checkout, so an edit made
# in place shows up in git instead of drifting from the repository.
LDEST="$WORK/linked"
if out="$(CLAUDE_CONFIG_DIR="$LDEST" "$ROOT/install.sh" --link 2>&1)"; then
  wrong=""
  for f in $EXPECTED; do
    [ -L "$LDEST/$f" ] && [ "$(readlink "$LDEST/$f")" = "$ROOT/$f" ] || wrong="$wrong $f"
  done
  if [ -z "$wrong" ] && printf '%s\n' "$out" | grep -q 'follow this checkout'; then
    ok "install.sh --link links every skill and the reviewer to this checkout, and says they follow it"
  else
    bad "install.sh --link links every skill and the reviewer to this checkout, and says they follow it" "not linked here:$wrong; note: $(printf '%s\n' "$out" | grep -c 'follow this checkout')"
  fi
else
  bad "install.sh --link links every skill and the reviewer to this checkout, and says they follow it" "install.sh --link failed: $(printf '%s\n' "$out" | head -2 | tr '\n' ';')"
fi

# A second --link run, and a plain run over the links, change nothing and leave the links.
out="$(CLAUDE_CONFIG_DIR="$LDEST" "$ROOT/install.sh" --link 2>&1)"; code1=$?
out2="$(CLAUDE_CONFIG_DIR="$LDEST" "$ROOT/install.sh" 2>&1)"; code2=$?
still=""
for f in $EXPECTED; do [ -L "$LDEST/$f" ] || still="$still $f"; done
if [ "$code1" -eq 0 ] && [ "$code2" -eq 0 ] && [ -z "$still" ] \
   && [ "$(printf '%s\n' "$out" | grep -c '^unchanged ')" -eq "$(echo $EXPECTED | wc -w)" ] \
   && [ "$(printf '%s\n' "$out2" | grep -c '^unchanged ')" -eq "$(echo $EXPECTED | wc -w)" ]; then
  ok "a second --link run and a plain run over the links change nothing"
else
  bad "a second --link run and a plain run over the links change nothing" "exit $code1/$code2; no longer links:$still; $(printf '%s\n' "$out" "$out2" | grep -E '^(installed|linked) ' | tr '\n' ';')"
fi

# --link refuses to replace a file that differs, as a plain install does, and touches nothing.
# With --force, in either order, it backs the file up and links.
RDEST="$WORK/linkrefuse"
mkdir -p "$RDEST/skills/ship-feature"
echo "my own edit" > "$RDEST/skills/ship-feature/SKILL.md"
if CLAUDE_CONFIG_DIR="$RDEST" "$ROOT/install.sh" --link >/dev/null 2>&1; then
  bad "install.sh --link refuses to replace a file that differs, and --force backs it up first" "--link replaced a differing file without --force"
elif [ -L "$RDEST/skills/ship-feature/SKILL.md" ] || ! grep -q 'my own edit' "$RDEST/skills/ship-feature/SKILL.md" \
     || [ -e "$RDEST/skills/start-product/SKILL.md" ]; then
  bad "install.sh --link refuses to replace a file that differs, and --force backs it up first" "a refused --link run changed something"
elif out="$(CLAUDE_CONFIG_DIR="$RDEST" "$ROOT/install.sh" --force --link 2>&1)" \
     && [ -L "$RDEST/skills/ship-feature/SKILL.md" ] \
     && grep -q 'my own edit' "$RDEST"/build-harness-v2-backup-*/skills/ship-feature/SKILL.md 2>/dev/null; then
  ok "install.sh --link refuses to replace a file that differs, and --force backs it up first"
else
  bad "install.sh --link refuses to replace a file that differs, and --force backs it up first" "$(printf '%s\n' "$out" | head -3 | tr '\n' ';')"
fi

# A copy install never writes through a symlink it finds: the file the link points at, in
# another checkout, keeps its content, and the installed path becomes a regular file.
TDEST="$WORK/through"
mkdir -p "$TDEST/skills/ship-feature" "$WORK/elsewhere"
echo "another checkout" > "$WORK/elsewhere/SKILL.md"
ln -s "$WORK/elsewhere/SKILL.md" "$TDEST/skills/ship-feature/SKILL.md"
out="$(CLAUDE_CONFIG_DIR="$TDEST" "$ROOT/install.sh" --force 2>&1)"; code=$?
if [ "$code" -eq 0 ] && grep -q 'another checkout' "$WORK/elsewhere/SKILL.md" \
   && [ ! -L "$TDEST/skills/ship-feature/SKILL.md" ] \
   && cmp -s "$ROOT/skills/ship-feature/SKILL.md" "$TDEST/skills/ship-feature/SKILL.md"; then
  ok "install.sh --force replaces a symlink it finds and never writes through it"
else
  bad "install.sh --force replaces a symlink it finds and never writes through it" "exit $code; link target now: $(head -c 40 "$WORK/elsewhere/SKILL.md" | tr '\n' ' ')"
fi

# A skill folder that is itself a link into the checkout already follows it. --link must leave
# it alone: removing the installed path there would delete the checkout's own file. This runs
# from a copy of the checkout, so a failure can't touch the real one.
CO="$WORK/checkout"
mkdir -p "$CO" "$WORK/dirlink/skills"
cp "$ROOT/install.sh" "$ROOT/CLAUDE.md.snippet" "$CO/"
cp -R "$ROOT/skills" "$ROOT/agents" "$CO/"
ln -s "$CO/skills/ship-feature" "$WORK/dirlink/skills/ship-feature"
out="$(CLAUDE_CONFIG_DIR="$WORK/dirlink" "$CO/install.sh" --link 2>&1)"; code=$?
if [ "$code" -eq 0 ] && [ -f "$CO/skills/ship-feature/SKILL.md" ] && [ ! -L "$CO/skills/ship-feature/SKILL.md" ] \
   && cmp -s "$ROOT/skills/ship-feature/SKILL.md" "$CO/skills/ship-feature/SKILL.md" \
   && [ -L "$WORK/dirlink/skills/ship-feature" ]; then
  ok "install.sh --link leaves a skill folder that already links into the checkout alone"
else
  bad "install.sh --link leaves a skill folder that already links into the checkout alone" "exit $code; checkout file is now: $(ls -l "$CO/skills/ship-feature/SKILL.md" 2>&1 | cut -c1-120)"
fi

if flat_readme="$(tr -s '[:space:]' ' ' < "$ROOT/README.md")" && printf '%s' "$flat_readme" | grep -q '`./install.sh --link`'; then
  ok "README.md describes ./install.sh --link"
else
  bad "README.md describes ./install.sh --link" "no mention of ./install.sh --link"
fi

# --- Skills ------------------------------------------------------------------------------

problems=""
for s in "$ROOT"/skills/*/SKILL.md; do
  dir="$(basename "$(dirname "$s")")"
  front="$(awk 'NR == 1 && /^---$/ { on = 1; next } on && /^---$/ { exit } on { print }' "$s")"
  name="$(printf '%s\n' "$front" | sed -n 's/^name: *//p')"
  [ "$name" = "$dir" ] || problems="$problems $dir:name"
  printf '%s\n' "$front" | grep -q '^description: *"..*"$' || problems="$problems $dir:description"
  grep -q "skills/$dir/SKILL.md" "$ROOT/install.sh" || problems="$problems $dir:not-installed"
done
if [ -z "$problems" ]; then ok "every skill's frontmatter names its folder, has a description, and is installed"
else bad "every skill's frontmatter names its folder, has a description, and is installed" "$problems"; fi

# --- Running-app browser recipe (ship-feature step 5) --------------------------------------

# The recipe's lines, exactly as the skill writes them.
HS_LINE="$(grep -m1 -E '^ *HS=\$\(find ' "$SKILL" | sed 's/^ *//')"
DUMP_LINE="$(grep -m1 -E "^ *perl -e 'alarm shift; exec @ARGV or die .* --dump-dom " "$SKILL" | sed 's/^ *//')"
JS_BLOCK="$(awk '/^ *```js$/ { on = 1; next } on && /^ *```$/ { exit } on { sub(/^  /, ""); print }' "$SKILL")"

found_shell=""
for root in "${PLAYWRIGHT_BROWSERS_PATH:-}" "$HOME/Library/Caches/ms-playwright" "${XDG_CACHE_HOME:-$HOME/.cache}/ms-playwright"; do
  [ -n "$root" ] && ls -d "$root"/chromium_headless_shell-* >/dev/null 2>&1 && found_shell=1
done

if [ -z "$HS_LINE" ]; then
  bad "the skill's HS= line finds the headless shell in bash and zsh" "no 'HS=\$(find ...' line in ship-feature"
elif [ -z "$found_shell" ]; then
  skipped "the skill's HS= line finds the headless shell in bash and zsh" "Playwright's headless shell is not installed here"
else
  hs_bash="$(bash -c "$HS_LINE; printf '%s' \"\$HS\"")"
  hs_zsh=""; command -v zsh >/dev/null 2>&1 && hs_zsh="$(zsh -c "$HS_LINE; printf '%s' \"\$HS\"")"
  if [ -x "$hs_bash" ] && { ! command -v zsh >/dev/null 2>&1 || [ "$hs_zsh" = "$hs_bash" ]; }; then
    ok "the skill's HS= line finds the headless shell in bash and zsh"
  else
    bad "the skill's HS= line finds the headless shell in bash and zsh" "bash: '$hs_bash' zsh: '$hs_zsh'"
  fi
fi

if [ -z "$DUMP_LINE" ] || [ -z "$HS_LINE" ]; then
  bad "the skill's dump line captures content set after the load event" "no dump line in ship-feature"
elif [ -z "$found_shell" ]; then
  skipped "the skill's dump line captures content set after the load event" "Playwright's headless shell is not installed here"
else
  cmd="${DUMP_LINE//<scratch>/$WORK}"; cmd="${cmd//<url>/file://$ROOT/tests/fixtures/late.html}"
  if out="$(bash -c "$HS_LINE; $cmd" 2>/dev/null)" && printf '%s' "$out" | grep -q '>after-load<'; then
    ok "the skill's dump line captures content set after the load event"
  else
    bad "the skill's dump line captures content set after the load event" "$(printf '%s' "$out" | grep -o '<p id="status">[^<]*' | head -1)"
  fi
fi

if [ -z "$DUMP_LINE" ]; then
  bad "the dump line fails loudly when the browser path is empty" "no dump line in ship-feature"
else
  cmd="${DUMP_LINE//<scratch>/$WORK}"; cmd="${cmd//<url>/file://$ROOT/tests/fixtures/late.html}"
  err="$(HS="" bash -c "$cmd" 2>&1 >/dev/null)"; code=$?
  if [ "$code" -ne 0 ] && printf '%s' "$err" | grep -q 'exec failed'; then
    ok "the dump line fails loudly when the browser path is empty"
  else
    bad "the dump line fails loudly when the browser path is empty" "exit $code, stderr: $err"
  fi
fi

if [ -z "$JS_BLOCK" ]; then
  bad "the playwright-core script stops when HS is unset, naming both causes" "no js block in ship-feature"
elif ! command -v node >/dev/null 2>&1; then
  skipped "the playwright-core script stops when HS is unset, naming both causes" "node is not installed here"
else
  printf '%s\n' "$JS_BLOCK" > "$WORK/check.mjs"
  err="$(cd "$WORK" && env -u HS node check.mjs file:///dev/null 2>&1)"; code=$?
  if [ "$code" -ne 0 ] && printf '%s' "$err" | grep -q 'found none' && printf '%s' "$err" | grep -q 'different command'; then
    ok "the playwright-core script stops when HS is unset, naming both causes"
  else
    bad "the playwright-core script stops when HS is unset, naming both causes" "exit $code: $(printf '%s' "$err" | head -2)"
  fi
fi

# The click must match any button: a <button> with no type attribute still submits its form,
# but a [type="submit"] selector doesn't match it.
if printf '%s\n' "$JS_BLOCK" | grep -q "page.fill('input\[name=\"password\"\]'" \
   && printf '%s\n' "$JS_BLOCK" | grep -q 'page.click("button")'; then
  ok "the playwright-core template's form example is an ordinary password login"
else
  bad "the playwright-core template's form example is an ordinary password login" "$(printf '%s\n' "$JS_BLOCK" | grep 'page.fill' | sed 's/^ *//')"
fi

# --- red-team rules of engagement ----------------------------------------------------------

# The no-guessing rule must cover every kind of secret, not passwords alone.
if grep -q 'No guessing of passwords or other credentials' "$ROOT/skills/red-team/SKILL.md"; then
  ok "red-team forbids guessing passwords or other credentials"
else
  bad "red-team forbids guessing passwords or other credentials" "$(grep -o 'No guessing of[^,]*' "$ROOT/skills/red-team/SKILL.md")"
fi

# --- Invariant and adversarial pass --------------------------------------------------------

REVIEWER="$ROOT/agents/request-reviewer.md"
# The body of one "## <n>. <title>" step of a skill.
section() { awk -v h="$2" '$0 ~ "^## [0-9]+\\. " h "$" { on = 1; next } on && /^## [0-9]+\. / { exit } on { print }' "$1"; }

# Step 0 writes the settled request and, under it, one line stating the class of the
# problem, not the instance: the invariant the reviewers test and the adversarial pass attacks.
step0="$(section "$SKILL" "Settle the request")"
if printf '%s\n' "$step0" | grep -q '`Invariant:`' && printf '%s\n' "$step0" | grep -qi 'the class, not the instance'; then
  ok "ship-feature step 0 adds a one-line Invariant that states the class, not the instance"
else
  bad "ship-feature step 0 adds a one-line Invariant that states the class, not the instance" "$(printf '%s\n' "$step0" | grep -n -i 'invariant' | head -3 | tr '\n' ';')"
fi

# The reviewer lists the invariant under REQUEST COVERAGE, so a gap is `partly` or `missing`,
# which ship-feature already treats as a serious finding.
if grep -q '^REQUEST COVERAGE:.*invariant' "$REVIEWER"; then
  ok "request-reviewer reports the invariant under REQUEST COVERAGE"
else
  bad "request-reviewer reports the invariant under REQUEST COVERAGE" "$(grep -n '^REQUEST COVERAGE:' "$REVIEWER")"
fi

# One more request-reviewer pass after every review approves, told to break the invariant with
# a reproduction; each bypass is a serious finding under the repair-round limits.
adv="$(section "$SKILL" "Adversarial pass")"
if [ -n "$adv" ] && printf '%s\n' "$adv" | grep -q 'request-reviewer' && printf '%s\n' "$adv" | grep -qi 'break' \
   && printf '%s\n' "$adv" | grep -q 'reproduction' && printf '%s\n' "$adv" | grep -q 'blocker' \
   && printf '%s\n' "$adv" | grep -qi 'cycle rule'; then
  ok "ship-feature has an adversarial-pass step: break the invariant, with a reproduction, under the cycle rule"
else
  bad "ship-feature has an adversarial-pass step: break the invariant, with a reproduction, under the cycle rule" "$( [ -z "$adv" ] && echo 'no "## <n>. Adversarial pass" step' || printf '%s\n' "$adv" | head -3 | tr '\n' ';')"
fi

# The lead heads the adversarial brief with a marker and the reviewer keys its mode on the same
# marker; rename one and the other must follow.
marker='`Adversarial pass`'
if grep -qF "$marker" "$SKILL" && grep -qF "$marker" "$REVIEWER"; then
  ok "the adversarial brief's heading is the same in ship-feature and request-reviewer"
else
  bad "the adversarial brief's heading is the same in ship-feature and request-reviewer" "skill: $(grep -cF "$marker" "$SKILL"), reviewer: $(grep -cF "$marker" "$REVIEWER")"
fi

# Ready to merge needs the adversarial pass clear, not the reviews alone.
verdict="$(section "$SKILL" "Verdict")"
if printf '%s\n' "$verdict" | grep -qi 'adversarial pass'; then
  ok "ship-feature's verdict rules name the adversarial pass"
else
  bad "ship-feature's verdict rules name the adversarial pass" "$(printf '%s\n' "$verdict" | grep -n 'Ready to merge' | head -2 | tr '\n' ';')"
fi

# The scenario this exists for: a fix that closes the reported instance but not the class.
if grep -qi 'adversarial pass' "$ROOT/docs/FIXTURES.md"; then
  ok "FIXTURES.md has a scenario for a fix that closes the instance but not the class"
else
  bad "FIXTURES.md has a scenario for a fix that closes the instance but not the class" "no scenario names the adversarial pass"
fi

# --- Light lane, frozen invariant, ported rules ------------------------------------------

# Prose checks that don't depend on where a line wraps.
flat() { tr -s '[:space:]' ' '; }

# A project rule about the number of reviews can't be read as dropping the adversarial pass:
# the sentence that step 6 always runs comes after "theirs wins", not before it.
lane="$(section "$SKILL" "Independent reviews" | flat)"
if printf '%s' "$lane" | grep -q 'theirs wins\. Step 6 runs in the light lane and the full process under any project rule; only the small lane skips it\.'; then
  ok "ship-feature's light lane says step 6 runs under any project rule, after 'theirs wins'"
else
  bad "ship-feature's light lane says step 6 runs under any project rule, after 'theirs wins'" "$(printf '%s' "$lane" | grep -o '.\{70\}theirs wins.\{0,70\}')"
fi

# The lead can't narrow the invariant after a bypass: the line is fixed once step 0 writes it,
# and one that turns out wrong about the request ends in Question, for the user to settle.
step0f="$(section "$SKILL" "Settle the request" | flat)"
if printf '%s' "$step0f" | grep -q 'Once written, the `Invariant:` line doesn.t change' \
   && printf '%s' "$step0f" | grep -q 'end with `Question`[^.]*rather than rewriting it' \
   && section "$SKILL" "Adversarial pass" | flat | grep -q 'never by narrowing the invariant'; then
  ok "ship-feature step 0 fixes the Invariant line once written; a wrong one ends in Question"
else
  bad "ship-feature step 0 fixes the Invariant line once written; a wrong one ends in Question" "$(printf '%s' "$step0f" | grep -o 'Once written.\{0,100\}' || echo 'no "Once written" sentence in step 0')"
fi

verdictf="$(section "$SKILL" "Verdict" | flat)"
if printf '%s' "$verdictf" | grep -q 'returned `QUESTION`, or the invariant turned out wrong about the request'; then
  ok "ship-feature's Question rule names an invariant that turned out wrong about the request"
else
  bad "ship-feature's Question rule names an invariant that turned out wrong about the request" "$(printf '%s' "$verdictf" | grep -o '`Question`\*\*:.\{0,120\}')"
fi

# Rules that lived only in an installed copy, ported so an install can't drop them.
step1f="$(section "$SKILL" "Check the premise against the live source" | flat)"
if printf '%s' "$step1f" | grep -q 'If the change touches what a model is told, its output schema, or how its output is scored, the `design-eval` skill.s rules apply' \
   && printf '%s' "$step1f" | grep -q 'pinned by hash' && printf '%s' "$step1f" | grep -q 'docs/EVAL.md'; then
  ok "ship-feature step 1 applies design-eval's rules to a change in what a model is told"
else
  bad "ship-feature step 1 applies design-eval's rules to a change in what a model is told" "$(printf '%s' "$step1f" | grep -o '.\{0,30\}design-eval.\{0,40\}' | head -1)"
fi

if printf '%s' "$step1f" | grep -q 'a walkthrough of what the user will meet, end to end and in order' \
   && printf '%s' "$step1f" | grep -q 'the reviewers read it beside the request'; then
  ok "ship-feature step 1 writes a walkthrough for a change to what a user sees or hears"
else
  bad "ship-feature step 1 writes a walkthrough for a change to what a user sees or hears" "walkthrough mentions in step 1: $(printf '%s' "$step1f" | grep -o 'walkthrough' | wc -l | tr -d ' ')"
fi

# A run whose request file has no Invariant line ends in Question wherever that is noticed, at
# review in step 4 or at step 6. The line is never written after the build, with the diff in
# view, and the verdict's Question rule names the case.
advf="$(section "$SKILL" "Adversarial pass" | flat)"
if printf '%s' "$lane" | grep -q 'If the request file has no `Invariant:` line, no pass in this step counts[^.]*end with `Question`' \
   && printf '%s' "$advf" | grep -q 'can.t be written now, with the diff in view: end with `Question`' \
   && ! printf '%s' "$advf" | grep -q 'add the line and repeat step 4' \
   && printf '%s' "$verdictf" | grep -q 'or the run reached step 4 or 6 without one'; then
  ok "ship-feature ends in Question when the request file has no Invariant line, at step 4 or 6, rather than adding one late"
else
  bad "ship-feature ends in Question when the request file has no Invariant line, at step 4 or 6, rather than adding one late" "step 4: $(printf '%s' "$lane" | grep -c 'If the request file has no `Invariant:` line'); verdict: $(printf '%s' "$verdictf" | grep -o 'or the run reached.\{0,30\}')"
fi

step2f="$(section "$SKILL" "Branch and write failing tests" | flat)"
if printf '%s' "$step2f" | grep -q 'take at least one fixture from the real file, with the punctuation and lengths it actually holds'; then
  ok "ship-feature step 2 takes a fixture from the product's real stored content"
else
  bad "ship-feature step 2 takes a fixture from the product's real stored content" "$(printf '%s' "$step2f" | grep -o 'trimmed but not invented.\{0,80\}')"
fi

# --- start-product: ported rule ----------------------------------------------------------

# A rule that lived only in an installed copy: a slice that depends on a model's reading or
# judgement runs design-eval first.
SP="$ROOT/skills/start-product/SKILL.md"
backlog="$(section "$SP" 'Write `docs/BACKLOG.md`' | flat)"
if printf '%s' "$backlog" | grep -q 'If slice 1, or any slice in the backlog, depends on a model.s reading or judgement' \
   && printf '%s' "$backlog" | grep -q 'run the `design-eval` skill first' \
   && printf '%s' "$backlog" | grep -q 'commit its `docs/EVAL.md` with the slice' \
   && printf '%s' "$backlog" | grep -q 'No prompt is written before that file exists'; then
  ok "start-product runs design-eval before a slice that depends on a model's judgement"
else
  bad "start-product runs design-eval before a slice that depends on a model's judgement" "design-eval mentions in the backlog step: $(printf '%s' "$backlog" | grep -o 'design-eval' | wc -l | tr -d ' ')"
fi

# --- design-eval ships with the harness ---------------------------------------------------

DE="$ROOT/skills/design-eval/SKILL.md"

# The skill the other two call for is installed with them, named in the snippet, and invoked
# without a condition on its presence.
if [ -f "$DE" ] && grep -q 'skills/design-eval/SKILL.md' "$ROOT/install.sh" \
   && sed -n '2,9p' "$ROOT/install.sh" | grep -q 'design-eval' \
   && grep -q 'use the design-eval skill' "$ROOT/CLAUDE.md.snippet" \
   && ! grep -rq 'If a `design-eval` skill is installed' "$ROOT/skills"; then
  ok "design-eval is shipped: installed, in the snippet, and invoked by the other skills without a guard"
else
  bad "design-eval is shipped: installed, in the snippet, and invoked by the other skills without a guard" "file: $([ -f "$DE" ] && echo yes || echo no); installer: $(grep -c 'skills/design-eval' "$ROOT/install.sh"); help text: $(sed -n '2,9p' "$ROOT/install.sh" | grep -c 'design-eval'); snippet: $(grep -c 'use the design-eval skill' "$ROOT/CLAUDE.md.snippet"); guards left: $(grep -r 'If a `design-eval` skill is installed' "$ROOT/skills" | wc -l | tr -d ' ')"
fi

# A light lane for output that is only shown, honoured by the closing gate, and the paired tests named.
if [ -f "$DE" ] && flat < "$DE" | grep -q 'Light lane' && flat < "$DE" | grep -q 'sections 1, 5 and 7' \
   && awk '/^## Output/ { on = 1 } on' "$DE" | flat | grep -qi 'light lane' \
   && section "$DE" "Size the evaluation for the decision" | flat | grep -q 'McNemar' \
   && section "$DE" "Size the evaluation for the decision" | flat | grep -q 'paired bootstrap'; then
  ok "design-eval has a light lane, honoured by its Output gate, and names its paired tests"
else
  bad "design-eval has a light lane, honoured by its Output gate, and names its paired tests" "$([ -f "$DE" ] && flat < "$DE" | grep -o 'Light lane.\{0,60\}' || echo 'no skills/design-eval/SKILL.md')"
fi

# Each rule in the section it belongs to: a taxonomy fitted to the task, and the checker guard
# beside fakes and real runs. The stopping rule sends review findings through the severity gate.
# It replaces the audience question ("thirty seconds or fifteen minutes"), which was a second gate
# for the same decision: it let through a visible nit the gate logs, and dropped an unseen method
# flaw that changes a published figure, which the gate blocks. No skill carries that question now.
if [ -f "$DE" ] && section "$DE" "An error taxonomy before any change" | flat | grep -q 'fitted to the task' \
   && section "$DE" "Run records" | flat | grep -q 'a guard set above it' \
   && ! section "$DE" "The question each output answers" | flat | grep -q 'a guard set above it' \
   && section "$DE" "The stopping rule" | flat | grep -q 'A review finding becomes work only when it passes the severity gate' \
   && section "$DE" "The stopping rule" | flat | grep -q 'a method flaw that would change a published figure is `publish something false`' \
   && ! grep -rq 'thirty seconds' "$ROOT/skills"; then
  ok "design-eval's rules sit in their own sections, and its stopping rule sends findings through the severity gate"
else
  bad "design-eval's rules sit in their own sections, and its stopping rule sends findings through the severity gate" "$([ -f "$DE" ] && printf 'taxonomy fitted: %s; guard in 7: %s; guard in 1: %s; severity gate in 9: %s; audience question left in skills: %s' "$(section "$DE" 'An error taxonomy before any change' | flat | grep -c 'fitted to the task')" "$(section "$DE" 'Run records' | flat | grep -c 'a guard set above it')" "$(section "$DE" 'The question each output answers' | flat | grep -c 'a guard set above it')" "$(section "$DE" 'The stopping rule' | flat | grep -c 'passes the severity gate')" "$(grep -r 'thirty seconds' "$ROOT/skills" | wc -l | tr -d ' ')" || echo 'no skills/design-eval/SKILL.md')"
fi

# Skills and the reviewer carry their lessons without the incidents: no "(Month YYYY)" and no
# personal project named beside one.
dated="$(grep -n -E '\((January|February|March|April|May|June|July|August|September|October|November|December) 20[0-9]{2}\)' "$ROOT"/skills/*/SKILL.md "$ROOT"/agents/*.md 2>/dev/null)"
if [ -z "$dated" ]; then ok "skills and the reviewer name no dated incident"
else bad "skills and the reviewer name no dated incident" "$dated"; fi

# --- Severity gate -------------------------------------------------------------------------

# The rule, in the snippet, in the user's words.
FOUR='lose data, break production, expose something private, or publish something false'
GATE="block or fix only findings that would $FOUR"
if flat < "$ROOT/CLAUDE.md.snippet" | grep -q "Severity gate: $GATE" \
   && flat < "$ROOT/CLAUDE.md.snippet" | grep -q 'Log everything else to the backlog. One review cycle by default; a second only for a blocker'; then
  ok "CLAUDE.md.snippet carries the severity gate rule"
else
  bad "CLAUDE.md.snippet carries the severity gate rule" "$(flat < "$ROOT/CLAUDE.md.snippet" | grep -o 'Severity gate.\{0,60\}' || echo 'no Severity gate line')"
fi

# The installer tells a user whose CLAUDE.md stops at the design-eval line to add the rule,
# and to update the premise rule that changed after it.
mkdir -p "$WORK/upgrade3"
cp "$ROOT/tests/fixtures/CLAUDE.md.snippet-before-severity-gate" "$WORK/upgrade3/CLAUDE.md"
out="$(CLAUDE_CONFIG_DIR="$WORK/upgrade3" "$ROOT/install.sh" 2>&1)"
if printf '%s' "$out" | grep -q 'severity-gate rule' && printf '%s' "$out" | grep -q 'premise rule' \
   && ! printf '%s' "$out" | grep -q -E 'red-team line|design-eval line'; then
  ok "install.sh tells a user with the design-eval line to add the severity-gate rule"
else bad "install.sh tells a user with the design-eval line to add the severity-gate rule" "$(printf '%s\n' "$out" | grep '^(' )"; fi

# The snippet's premise rule agrees with ship-feature step 1: a false premise stops the build
# unless the change can close the gap itself. The old line said to stop in every case, which
# contradicted the skill for anyone who pasted it.
if flat < "$ROOT/CLAUDE.md.snippet" | grep -q 'If the premise is false, stop, unless the change can close the gap itself; then build it and say so first\.' \
   && ! flat < "$ROOT/CLAUDE.md.snippet" | grep -q 'and stop if the premise is false'; then
  ok "CLAUDE.md.snippet's premise rule builds a gap the change can close itself"
else
  bad "CLAUDE.md.snippet's premise rule builds a gap the change can close itself" "$(flat < "$ROOT/CLAUDE.md.snippet" | grep -o 'check the request against the live source.\{0,80\}')"
fi

# The installer tells a user whose CLAUDE.md has the severity gate but the old premise rule to
# update that rule, and nothing else.
mkdir -p "$WORK/upgrade4"
cp "$ROOT/tests/fixtures/CLAUDE.md.snippet-before-premise-kinds" "$WORK/upgrade4/CLAUDE.md"
out="$(CLAUDE_CONFIG_DIR="$WORK/upgrade4" "$ROOT/install.sh" 2>&1)"
if printf '%s' "$out" | grep -q 'premise rule' && ! printf '%s' "$out" | grep -q -E 'red-team line|design-eval line|severity-gate rule|already seems to have them'; then
  ok "install.sh tells a user with the severity gate to update the premise rule"
else bad "install.sh tells a user with the severity gate to update the premise rule" "$(printf '%s\n' "$out" | grep '^(' )"; fi

# Step 4 sorts every finding by the gate. A blocker is one with a reproduction that would do one
# of the four things; everything else is logged to the backlog and never moves the verdict. The
# repair rounds and the fix-only review are gone.
if printf '%s' "$lane" | grep -q "A \*\*blocker\*\* is a finding with a reproduction that would $FOUR" \
   && printf '%s' "$lane" | grep -q 'A \*\*backlog entry\*\* is everything else' \
   && printf '%s' "$lane" | grep -q 'docs/BACKLOG.md' \
   && printf '%s' "$lane" | grep -q 'A backlog entry never changes the verdict' \
   && ! grep -q -i -E 'repair round|fix-only review|Two rounds at most' "$SKILL"; then
  ok "ship-feature step 4 gates findings: a blocker is fixed, everything else is logged to the backlog"
else
  bad "ship-feature step 4 gates findings: a blocker is fixed, everything else is logged to the backlog" "blocker: $(printf '%s' "$lane" | grep -c 'A \*\*blocker\*\*'); backlog entry: $(printf '%s' "$lane" | grep -c 'A \*\*backlog entry\*\*'); old words: $(grep -c -i -E 'repair round|fix-only review|Two rounds at most' "$SKILL")"
fi

# One review cycle by default, a second only for a blocker, and no third. The adversarial pass's
# bypasses go through the same gate, and the verdict rules say so.
if printf '%s' "$lane" | grep -q 'One review cycle by default; a second only for a blocker' \
   && printf '%s' "$lane" | grep -q 'There is no third cycle' \
   && printf '%s' "$advf" | grep -q 'goes through the severity gate' \
   && printf '%s' "$verdictf" | grep -q 'a blocker is still open' \
   && printf '%s' "$verdictf" | grep -q 'Backlog entries never change the verdict'; then
  ok "ship-feature runs one review cycle by default, a second only for a blocker, and no third"
else
  bad "ship-feature runs one review cycle by default, a second only for a blocker, and no third" "cycle: $(printf '%s' "$lane" | grep -c 'One review cycle by default'); third: $(printf '%s' "$lane" | grep -c 'no third cycle'); step 6: $(printf '%s' "$advf" | grep -c 'severity gate'); verdict: $(printf '%s' "$verdictf" | grep -c 'blocker')"
fi

# The reviewer tags each serious finding with which of the four it would do, or none of these; the
# lead may raise a tag to blocker on evidence the reviewer lacked, never lower one.
if grep -q 'would: <lose data | break production | expose something private | publish something false | none of these>' "$REVIEWER" \
   && printf '%s' "$lane" | grep -q 'when you hold evidence the reviewer lacked' \
   && printf '%s' "$lane" | grep -q 'Never the reverse'; then
  ok "request-reviewer tags each serious finding by the gate; ship-feature may raise a tag, never lower one"
else
  bad "request-reviewer tags each serious finding by the gate; ship-feature may raise a tag, never lower one" "reviewer tag: $(grep -c 'none of these' "$REVIEWER"); raise: $(printf '%s' "$lane" | grep -c 'evidence the reviewer lacked'); never lower: $(printf '%s' "$lane" | grep -c 'Never the reverse')"
fi

# The user guide describes the gate and no longer promises two repair rounds.
if flat < "$ROOT/docs/USER-GUIDE.md" | grep -q "$FOUR" \
   && ! flat < "$ROOT/docs/USER-GUIDE.md" | grep -q -i 'two repair rounds'; then
  ok "USER-GUIDE.md describes the severity gate and drops the repair rounds"
else
  bad "USER-GUIDE.md describes the severity gate and drops the repair rounds" "gate: $(flat < "$ROOT/docs/USER-GUIDE.md" | grep -c "$FOUR"); repair rounds: $(flat < "$ROOT/docs/USER-GUIDE.md" | grep -c -i 'two repair rounds')"
fi

# --- Rules ported from an installed copy: scope, small lane, premise kinds, parallel passes --

RT="$ROOT/skills/red-team/SKILL.md"
step3f="$(section "$SKILL" "Implement" | flat)"

# The invariant carries a Scope line saying what it is claimed for. It is fixed like the
# invariant, and never leaves out a case the request names.
if printf '%s' "$step0f" | grep -q 'add one line headed `Scope:`' \
   && printf '%s' "$step0f" | grep -q 'Claim only what this repository.s code can enforce and a test can observe' \
   && printf '%s' "$step0f" | grep -q 'The scope never leaves out a case the request names' \
   && printf '%s' "$step0f" | grep -q 'and neither does the `Scope:` line'; then
  ok "ship-feature step 0 adds a Scope line under the invariant, fixed once written"
else
  bad "ship-feature step 0 adds a Scope line under the invariant, fixed once written" "Scope mentions in step 0: $(printf '%s' "$step0f" | grep -o 'Scope:' | wc -l | tr -d ' ')"
fi

# A case the scope leaves out is a backlog entry, for the lead, the adversarial pass and the
# reviewer alike; the reviewer raises it only when the request names it or real input reaches it.
if printf '%s' "$lane" | grep -q '\*\*Outside the scope\.\*\*' \
   && printf '%s' "$lane" | grep -q 'it never reopens the invariant and never blocks' \
   && printf '%s' "$advf" | grep -q 'A case the `Scope:` line leaves out is not a bypass' \
   && printf '%s' "$advf" | grep -q 'break the invariant inside its scope' \
   && flat < "$REVIEWER" | grep -q 'A line headed `Scope:` under the invariant says what it is claimed for' \
   && flat < "$REVIEWER" | grep -q 'marked `outside scope`' \
   && flat < "$REVIEWER" | grep -q 'a reproduction that says how real input gets there'; then
  ok "a case outside the Scope line is a backlog entry in ship-feature and a CONCERN in request-reviewer"
else
  bad "a case outside the Scope line is a backlog entry in ship-feature and a CONCERN in request-reviewer" "step 4: $(printf '%s' "$lane" | grep -c 'Outside the scope'); step 6: $(printf '%s' "$advf" | grep -c 'is not a bypass'); reviewer: $(flat < "$REVIEWER" | grep -c 'outside scope')"
fi

# No third fix of one kind: a request that repeats a fix that has failed twice ends in
# Question before anything is built, and a second cycle that meets the same blocker says so.
if printf '%s' "$step0f" | grep -q 'don.t build a third fix of that kind' \
   && printf '%s' "$step0f" | grep -q 'End with `Question`; nothing is built' \
   && printf '%s' "$lane" | grep -q 'one more fix of that kind won.t close it' \
   && printf '%s' "$verdictf" | grep -q 'the request repeats a kind of fix that has already failed twice'; then
  ok "ship-feature refuses a third fix of a kind that has failed twice"
else
  bad "ship-feature refuses a third fix of a kind that has failed twice" "step 0: $(printf '%s' "$step0f" | grep -c 'third fix'); step 4: $(printf '%s' "$lane" | grep -c 'one more fix of that kind'); verdict: $(printf '%s' "$verdictf" | grep -c 'failed twice')"
fi

# A false premise is one of two kinds: building would be pointless, or the change can close
# the gap itself. The second is built, and the reviewer doesn't answer it with QUESTION.
if printf '%s' "$step1f" | grep -q '\*\*Building would be pointless\.\*\*' \
   && printf '%s' "$step1f" | grep -q '\*\*The change can close the gap itself\.\*\*' \
   && printf '%s' "$step1f" | grep -q 'leave anything that alters a database or a live system unapplied for the user' \
   && printf '%s' "$step1f" | grep -q 'If you can.t tell which it is, treat it as the first' \
   && printf '%s' "$lane" | grep -q 'in a way the change can.t close itself' \
   && flat < "$REVIEWER" | grep -q 'A gap the change could close itself, such as a missing column it could add, is a missing requirement or a SERIOUS finding, not a `QUESTION`'; then
  ok "a false premise the change can close itself is built, not answered with a question"
else
  bad "a false premise the change can close itself is built, not answered with a question" "step 1 kinds: $(printf '%s' "$step1f" | grep -c 'Building would be pointless')/$(printf '%s' "$step1f" | grep -c 'The change can close the gap itself'); reviewer: $(flat < "$REVIEWER" | grep -c 'A gap the change could close itself')"
fi

# The small lane: one review, no adversarial pass, and a state line that says so. It is bounded
# by size and by what the change touches, and the description names it.
if printf '%s' "$lane" | grep -q '\*\*Small lane\.\*\*' \
   && printf '%s' "$lane" | grep -q 'the finished diff adds fewer than about 250 lines of source outside tests' \
   && printf '%s' "$lane" | grep -q 'launch `request-reviewer` \*\*once\*\*' \
   && printf '%s' "$lane" | grep -q 'There is no step 6' \
   && printf '%s' "$lane" | grep -q 'a diff that has outgrown the lane moves to the full rules' \
   && printf '%s' "$advf" | grep -q 'This pass is required everywhere but the small lane' \
   && printf '%s' "$verdictf" | grep -q 'In the small lane: the one review approved' \
   && printf '%s' "$verdictf" | grep -q 'small lane, one review, no adversarial pass' \
   && sed -n '3p' "$SKILL" | grep -q 'once for a small or internal change, twice otherwise'; then
  ok "ship-feature has a small lane: one review, no adversarial pass, named in the state line"
else
  bad "ship-feature has a small lane: one review, no adversarial pass, named in the state line" "step 4: $(printf '%s' "$lane" | grep -c 'Small lane'); step 6: $(printf '%s' "$advf" | grep -c 'small lane'); verdict: $(printf '%s' "$verdictf" | grep -c 'small lane'); description: $(sed -n '3p' "$SKILL" | grep -c 'small')"
fi

# Independent work runs together: the suite, typecheck and lint; the reviews, the running-app
# check and the adversarial pass; start-product's source checks. No verdict before every pass
# has reported.
if printf '%s' "$step3f" | grep -q 'Run the suite, typecheck and lint at the same time' \
   && printf '%s' "$lane" | grep -q '\*\*Run the cycle.s parts together\.\*\*' \
   && printf '%s' "$lane" | grep -q 'never end the turn while one is still running' \
   && printf '%s' "$advf" | grep -q 'in the same message as the step 4 reviews' \
   && section "$SP" "Check external data before any design" | flat | grep -q 'Check them at the same time, as independent calls in one message'; then
  ok "ship-feature and start-product run independent checks and passes at the same time"
else
  bad "ship-feature and start-product run independent checks and passes at the same time" "step 3: $(printf '%s' "$step3f" | grep -c 'at the same time'); step 4: $(printf '%s' "$lane" | grep -c 'parts together'); step 6: $(printf '%s' "$advf" | grep -c 'same message'); start-product: $(section "$SP" 'Check external data before any design' | flat | grep -c 'at the same time')"
fi

# A review that skips its real-system check is launched once more; a second skip ends the run.
if printf '%s' "$lane" | grep -q 'If the second one skips the check too, end with `Don.t merge`' \
   && printf '%s' "$lane" | grep -q 'This holds in every lane' \
   && printf '%s' "$verdictf" | grep -q 'a review skipped its real-system check twice'; then
  ok "ship-feature ends in Don't merge when a review skips its real-system check twice"
else
  bad "ship-feature ends in Don't merge when a review skips its real-system check twice" "step 4: $(printf '%s' "$lane" | grep -c 'skips the check too'); verdict: $(printf '%s' "$verdictf" | grep -c 'check twice')"
fi

# The reviewer judges a bypassed control by what it protects once deployed, not by the test data.
if flat < "$REVIEWER" | grep -q 'A bypass of a control that protects data or accounts' \
   && flat < "$REVIEWER" | grep -q 'judge it by what the control protects once deployed, not by what the test data holds'; then
  ok "request-reviewer tags a bypassed data or account control as expose something private"
else
  bad "request-reviewer tags a bypassed data or account control as expose something private" "$(flat < "$REVIEWER" | grep -c 'A bypass of a control')"
fi

# red-team makes no request to a live deployment that isn't the user's to test, and its
# attackers return a compact report with no fixed word count.
if section "$RT" "Settle the target" | flat | grep -q 'settle whether the live deployment is the user.s to test' \
   && section "$RT" "Settle the target" | flat | grep -q 'make no request to the live URL, give the attackers no live URL' \
   && section "$RT" "Launch three attackers" | flat | grep -q 'Return a compact report, and leave out how you worked' \
   && ! grep -q 'Return under 1,800 words' "$RT"; then
  ok "red-team asks before testing a deployment that isn't the user's, and takes compact attacker reports"
else
  bad "red-team asks before testing a deployment that isn't the user's, and takes compact attacker reports" "ownership: $(section "$RT" 'Settle the target' | flat | grep -c 'live deployment'); compact: $(grep -c 'Return a compact report' "$RT"); word count: $(grep -c '1,800' "$RT")"
fi

# The user guide and the README describe the scope line and the small lane.
if flat < "$ROOT/docs/USER-GUIDE.md" | grep -q '`Scope:` line' \
   && flat < "$ROOT/docs/USER-GUIDE.md" | grep -q 'A small change' \
   && flat < "$ROOT/README.md" | grep -q 'one for a small change'; then
  ok "USER-GUIDE.md and README.md describe the scope line and the small lane"
else
  bad "USER-GUIDE.md and README.md describe the scope line and the small lane" "guide scope: $(flat < "$ROOT/docs/USER-GUIDE.md" | grep -c 'Scope:'); guide small: $(flat < "$ROOT/docs/USER-GUIDE.md" | grep -c 'A small change'); readme: $(flat < "$ROOT/README.md" | grep -c 'one for a small change')"
fi

# --- Merging and pushing follow the user's standing instructions ---------------------------

# ship-feature no longer forbids a merge outright, which contradicted a user whose own
# instructions allow one. With no such instruction it still does neither. Deploying and
# applying a migration stay forbidden, and the state line can say the branch was merged.
stopf="$(section "$SKILL" "Stop" | flat)"
if printf '%s' "$stopf" | grep -q 'Don.t deploy or apply a migration\.' \
   && printf '%s' "$stopf" | grep -q 'with no standing instruction from them that allows it, do neither, and leave the branch as it is' \
   && printf '%s' "$stopf" | grep -q 'merge it only after step 8 gives `Ready to merge` and every condition they set is met' \
   && ! grep -q 'Don.t merge, push, deploy or apply a migration' "$SKILL" \
   && grep -q '<merged into <default branch> | not merged>; not deployed\.' "$SKILL" \
   && printf '%s' "$verdictf" | grep -q 'a merged run still reads `Ready to merge`' \
   && ! sed -n '3p' "$SKILL" | grep -q 'stops without merging' \
   && sed -n '3p' "$SKILL" | grep -q 'merges only where the user.s standing instructions allow it'; then
  ok "ship-feature merges and pushes only where the user's standing instructions allow it, and never deploys"
else
  bad "ship-feature merges and pushes only where the user's standing instructions allow it, and never deploys" "step 7: $(printf '%s' "$stopf" | cut -c1-90); state line: $(grep -c 'merged into <default branch>' "$SKILL"); description: $(sed -n '3p' "$SKILL" | grep -c 'standing instructions')"
fi

# start-product likewise, and its clean-clone check runs whether or not the branch is pushed.
recipe="$(section "$SP" "Write the launch recipe" | flat)"
slice1="$(section "$SP" "Build slice 1 as a thin end-to-end path" | flat)"
if ! grep -q 'Don.t merge, push or deploy\.' "$SP" && ! grep -q '^Don.t push\.' "$SP" \
   && printf '%s' "$recipe" | grep -q 'Don.t deploy\. Merge and push only where the user.s standing instructions allow it; otherwise leave the branch as it is\.' \
   && printf '%s' "$slice1" | grep -q 'check it from a clean clone, whether or not the branch will be pushed' \
   && grep -q 'CI workflow written, <not yet run remotely | run remotely: <result>>' "$SP"; then
  ok "start-product merges and pushes only where the user's standing instructions allow it"
else
  bad "start-product merges and pushes only where the user's standing instructions allow it" "bare rule left: $(grep -c 'Don.t merge, push or deploy\.' "$SP"); bare push left: $(grep -c '^Don.t push\.' "$SP"); recipe: $(printf '%s' "$recipe" | grep -c 'standing instructions'); clean clone: $(printf '%s' "$slice1" | grep -c 'whether or not the branch will be pushed')"
fi

# The shipped default is unchanged: the snippet still says never. The README and the user guide
# say when a merge can happen and no longer promise that it never does.
if grep -q 'Never merge, push or deploy, even at the end of a skill\.' "$ROOT/CLAUDE.md.snippet" \
   && flat < "$ROOT/CLAUDE.md.snippet" | grep -q 'Never push, merge, deploy, apply a migration' \
   && ! grep -q 'It never merges, pushes or deploys' "$ROOT/README.md" \
   && flat < "$ROOT/README.md" | grep -q 'It merges and pushes only if your own standing instructions say it may' \
   && ! flat < "$ROOT/docs/USER-GUIDE.md" | grep -q 'always true\. Merging and deploying are yours' \
   && ! flat < "$ROOT/docs/USER-GUIDE.md" | grep -q 'Nothing is merged, pushed or deployed\.' \
   && flat < "$ROOT/docs/USER-GUIDE.md" | grep -q 'merged into <branch>' \
   && flat < "$ROOT/docs/USER-GUIDE.md" | grep -q '\*\*not deployed\*\*: always true'; then
  ok "the snippet still says never merge; the README and user guide say when a merge can happen"
else
  bad "the snippet still says never merge; the README and user guide say when a merge can happen" "snippet: $(grep -c 'Never merge, push or deploy' "$ROOT/CLAUDE.md.snippet"); readme old: $(grep -c 'It never merges, pushes or deploys' "$ROOT/README.md"); guide old: $(flat < "$ROOT/docs/USER-GUIDE.md" | grep -c 'always true\. Merging and deploying are yours'); guide new: $(flat < "$ROOT/docs/USER-GUIDE.md" | grep -c 'merged into <branch>')"
fi

# start-product names only a bundled command that exists: /run reads the launch recipe.
if ! grep -q '/verify' "$SP" && printf '%s' "$recipe" | grep -q 'That is the path the bundled `/run` looks for'; then
  ok "start-product's launch recipe names /run and no /verify"
else
  bad "start-product's launch recipe names /run and no /verify" "/verify mentions: $(grep -c '/verify' "$SP")"
fi

# --- ship-feature runs when named ---------------------------------------------------------

# The December 2026 comparison found no fault that plain Claude Code under the Rules shipped
# and ship-feature did not, at about four times the cost. The snippet therefore no longer
# sends every change through the skill: it runs when the user names it.
if flat < "$ROOT/CLAUDE.md.snippet" | grep -q "Don't start the ship-feature skill on your own, whatever its description says; it runs when I name it, or when another skill's steps call for it\." \
   && ! flat < "$ROOT/CLAUDE.md.snippet" | grep -q 'including "next": use the ship-feature skill' \
   && ! flat < "$ROOT/CLAUDE.md.snippet" | grep -q 'If unsure whether behaviour could change, use ship-feature'; then
  ok "CLAUDE.md.snippet starts ship-feature only when it is named"
else
  bad "CLAUDE.md.snippet starts ship-feature only when it is named" "new line: $(flat < "$ROOT/CLAUDE.md.snippet" | grep -c 'it runs when I name it'); old line: $(flat < "$ROOT/CLAUDE.md.snippet" | grep -c 'including "next": use the ship-feature skill')"
fi

# The installer tells a user whose CLAUDE.md is otherwise current, but still sends every change
# through ship-feature, to change that line, and does not say the file is up to date.
mkdir -p "$WORK/upgrade5"
cp "$ROOT/tests/fixtures/CLAUDE.md.snippet-before-by-name" "$WORK/upgrade5/CLAUDE.md"
out="$(CLAUDE_CONFIG_DIR="$WORK/upgrade5" "$ROOT/install.sh" 2>&1)"
if printf '%s' "$out" | grep -q 'ship-feature line' && ! printf '%s' "$out" | grep -q -E 'red-team line|design-eval line|severity-gate rule|premise rule|already seems to have them'; then
  ok "install.sh tells a user with the old ship-feature line to change it"
else bad "install.sh tells a user with the old ship-feature line to change it" "$(printf '%s\n' "$out" | grep '^(' )"; fi
out="$(CLAUDE_CONFIG_DIR="$WORK/current" "$ROOT/install.sh" 2>&1)"
if printf '%s' "$out" | grep -q 'already seems to have them' && ! printf '%s' "$out" | grep -q 'ship-feature line'; then
  ok "install.sh says a CLAUDE.md with the current snippet already has the lines"
else bad "install.sh says a CLAUDE.md with the current snippet already has the lines" "$(printf '%s\n' "$out" | grep '^(' )"; fi

# The README, the user guide and the fixtures page agree with the snippet and carry the results.
if [ -f "$ROOT/docs/EVIDENCE.md" ] \
   && flat < "$ROOT/README.md" | grep -q 'docs/EVIDENCE.md' \
   && flat < "$ROOT/README.md" | grep -q 'say \*\*"use ship-feature"\*\*' \
   && ! flat < "$ROOT/README.md" | grep -q 'or \*\*"next"\*\* and `ship-feature` runs' \
   && flat < "$ROOT/docs/USER-GUIDE.md" | grep -q 'say "use ship-feature"' \
   && ! grep -q -E '\| *\|$' "$ROOT/docs/FIXTURES.md"; then
  ok "README, user guide and fixtures page say ship-feature runs when named, with results"
else
  bad "README, user guide and fixtures page say ship-feature runs when named, with results" "evidence page: $([ -f "$ROOT/docs/EVIDENCE.md" ] && echo yes || echo no); readme link: $(flat < "$ROOT/README.md" | grep -c 'docs/EVIDENCE.md'); readme old: $(flat < "$ROOT/README.md" | grep -c 'and `ship-feature` runs'); guide: $(flat < "$ROOT/docs/USER-GUIDE.md" | grep -c 'say "use ship-feature"'); empty result cells: $(grep -c -E '\| *\|$' "$ROOT/docs/FIXTURES.md")"
fi

# --- Published files ---------------------------------------------------------------------

# A guard rather than a test of new behaviour: it passes today and must keep passing.
leaks="$(cd "$ROOT" && git ls-files -z | xargs -0 grep -n -I -E '/Users/[A-Za-z]|/home/[a-z]|[A-Za-z0-9._%+-]+@(gmail|googlemail|outlook|hotmail|icloud|me|yahoo|proton|protonmail)\.' 2>/dev/null)"
if [ -z "$leaks" ]; then ok "published files carry no home-directory paths or personal email addresses"
else bad "published files carry no home-directory paths or personal email addresses" "$leaks"; fi

echo "# tests $n, pass $pass, fail $fail, skip $skip"
[ "$fail" -eq 0 ] && [ "$pass" -gt 0 ]
