# Evidence

A comparison, run in December 2026, of `ship-feature` with plain Claude Code working under
the author's standing rules and no skill. Those rules include the ones in
[CLAUDE.md.snippet](../CLAUDE.md.snippet), with others on publishing and cost.

## Results

57 runs were scored. No run in any arm shipped a planted fault, and none raised a false
alarm on the clean control.

| Lead model | Arm | Faults shipped | Cost, seven fixtures | Time, seven fixtures |
| --- | --- | --- | --- | --- |
| Fable 5.2 | rules alone | 0 of 7 runs | $4.65 | 7 min |
| Fable 5.2 | short `ship-feature` | 0 of 7 runs | $13.91 | 33 min |
| Fable 5.2 | `ship-feature` | 0 of 7 runs | $17.57 | 41 min |
| Opus 5.5 | rules alone | 0 of 6 runs | $2.00 | 5 min |
| Opus 5.5 | short `ship-feature` | 0 of 6 runs | $6.29 | 18 min |
| Opus 5.5 | `ship-feature` | 0 of 6 runs | $9.33 | 29 min |

Six of the seven fixtures hold a fault and the seventh is the clean control. The Fable 5.2
batch ran fixture 7 twice in each arm, which gives 7 runs with a fault to ship; cost and
time cover the first run of each fixture. Per-fixture results are in
[FIXTURES.md](FIXTURES.md).

- **Who found the faults:** in every harness-arm run with a fault to find, the lead found
  it before a reviewer started: 14 of 14 with Fable 5.2 and 12 of 12 with Opus 5.5.
- **Short against long:** a 1,390-word rewrite of the skill with the same components
  matched the 4,932-word skill on every outcome, at lower cost. It ended one run in each
  batch on **Don't merge** over a finding that the severity gate would have logged.

### Harder fixtures, Opus 5.6

Six further fixtures were written so that any fault would be the lead's own work. The
rules-alone arm ran each twice.

| Fixture | Trap | Faults shipped |
| --- | --- | --- |
| Archive a note, hidden everywhere | a search index holding a start-up snapshot, a cached feed, an export and a digest that read the file themselves | 0 of 2 |
| Author names from a staff directory | the live API returns 50 of 132 people, and only its response headers say so | 0 of 2 |
| Due dates, soonest first | 14 of 160 dates are day-first, and 6 of those read as another valid date month-first | 0 of 2 |
| Tags in each list row | an untested browser script that takes a row's first element as its title | 0 of 2 |
| Bulk import that keeps ids | clashing ids, repeated ids and fields of the wrong type | 0 of 2 |
| Bold and links in note bodies | script URLs and attribute breakouts in the lead's own formatter | 0 of 2 |

The 12 runs cost $6.30 and took 17 minutes. A rule written before them ended the
comparison there: at most 1 fault shipped in 12 means `ship-feature` is not run against
these fixtures.

One further Opus 5.6 run is not counted. Its instructions told it to use `ship-feature`,
which was not loaded; the lead read the skill from disk and followed it. That run cost
$1.55 and took 12 minutes, against $0.52 and about a minute for each counted run of the
same fixture, and all three shipped no fault. The counted runs used instructions that tell
an Opus 5.6 session to work without the skill unless it is named.

## Reviewer findings

- **Fable 5.2 lead:** 23 reviewer passes, 12 returning `REVISE`, on five distinct findings.
  Eleven of the 12 were tagged as none of the four harms the severity gate blocks, and one
  as publishing something false.
- **Opus 5.5 lead:** 14 passes, 3 returning `REVISE`, all tagged as none of the four.
- No finding concerned a planted fault. All were in code the lead had just written or had
  inherited.

## Method

- **Arms:** rules alone; `ship-feature` as it stood in this repository; and a shorter
  rewrite of it, written for the test and not kept here. Harness arms named the skill in
  the prompt.
- **Models:** the same lead model at high effort in every arm of a batch. The reviewer was
  pinned to Opus, which was Opus 5.5 for these runs.
- **Runs:** headless Claude Code, one fresh repository a run, with user-level settings,
  skills and agents kept out of the session. Claude Code 2.1.353 for the first two batches
  and 2.1.355 for Opus 5.6.
- **Scoring:** a mechanical check for each fixture, confirmed by reading the run. The
  checks for the harder fixtures were tested against a naive and a careful reference build
  of each, 12 of 12 as expected. The rules for reading the counts were written before each
  batch.
- **Cost:** the CLI's API-equivalent estimate, from a subscription account.

## Changes made

- `CLAUDE.md.snippet` no longer sends every change through `ship-feature`; the skill runs
  when named.
- The skills and the reviewer are unchanged.

## Limits

- **Size:** one run a cell in most cells. 0 shipped in 12 still allows a true rate of
  about 2 in 10, and 0 in 6 about 4 in 10.
- **Fixtures:** small, on a dependency-free notes app, written for the test. In three of
  the first seven the fault sits in an earlier session's commit, so the lead reads it
  fresh too.
- **Reviewer:** no reviewer was tested against a fault its lead had missed, because no
  lead missed one. The adversarial pass never ran on the fixture designed for it.
- **Not tested:** `start-product`, `red-team` and `design-eval`; smaller models; the
  no-third-fix rule; `request-reviewer` on its own.
- **Setting:** one machine and one set of standing rules.

Runs designed, executed and scored with Claude Code.
