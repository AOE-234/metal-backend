# P1.9 specification for measuring shader compilation

This guide is for maintainers and agents implementing `bench_compile.sh`. Use the same input groups, calculations and output format on each run. A single elapsed time for a directory of files cannot answer the questions below.

## Goals

The P1.1–P1.8b scripts already check correctness. P1.9 measures three things.

- Which groups compile fastest and most consistently?
- Which inputs fail or trigger a fallback?
- Can we compare results across later cache and regression tests?

Group the inputs before calculating results.

## Input groups

Keep at least three groups separate.

| Group | Source | Purpose | What a failure means |
|---|---|---|---|
| `must-pass` | Built-in controls | Baseline speed and reliability | Any failure is a regression. |
| `known-good` | Real or realistic samples that passed in P1.6–P1.8b | Typical compilation costs | Check for a regression or a change in measurement conditions. |
| `known-failure` | Known failures from P1.8b | Track time to failure, stage and error type | Continue the run and flag any change in error type. |

Choose a fixed, representative set for the first version. Running all of `test_output` could let the number of samples and temporary changes in machine load overwhelm the comparison.

## Recommended first sample set

Aim for 20–30 inputs so the results are easy to read, repeat and compare.

- `must-pass` — 6–8 samples
- `known-good` — 10–12 samples
- `known-failure` — 4–6 samples

Keep these inputs stable for later runs.

## Timing

Record at least three times per sample.

- `slang_ms` measures the time spent in `slangc`.
- `msc_ms` measures the time spent in `metal-shaderconverter`.
- `total_ms` measures the full elapsed time.

Reserve `fallback_ms` for the time from a Path A failure to a Path C success when fallback support is added.

Use the same timing method at every stage. Count each sample once per run, without automatic retries. If compilation fails, record the time spent in the stages that ran.

## Required fields for each sample

| Field | Meaning |
|---|---|
| `bucket` | `must-pass` / `known-good` / `known-failure` |
| `name` | Stable sample name |
| `stage` | `vertex` / `fragment` / `compute` |
| `path` | Path actually used, usually `A` in the first version |
| `result` | `pass` / `fail` / `expected-fail` |
| `fail_stage` | `slangc` / `msc` / `fallback` / `none` |
| `error_kind` | Examples include `uninitialized`, `semantic-overlap`, `stage-mismatch` and `none` |
| `src_bytes` | Source file size in bytes |
| `dxil_bytes` | DXIL size in bytes, possibly blank on failure |
| `metallib_bytes` | Library size in bytes, possibly blank on failure |
| `slang_ms` | slangc time |
| `msc_ms` | MSC time |
| `total_ms` | Total elapsed time |

These fields help explain whether a slowdown coincided with different inputs, a different path or a change in error type.

## Four summaries at the end of each run

1. **Overall** — Report the total sample count, passes, failures and expected failures separately.
2. **By group** — Report the pass rate, mean total time and maximum time for each group.
3. **By stage** — Report the sample count and mean total time for VS, FS and CS separately.
4. **By error type** — Count `uninitialized`, `semantic-overlap`, `stage-mismatch` and `other` separately.

Error types help decide whether to address `CommandMapper`, the layout of shader values or stage detection first.

## Keep the first version small

Start with fixed samples, a clear table and repeatable timing. Defer the full `test_output` set, complex parallel execution and exhaustive combinations of paths A, C and B. Choose one output format before adding more formats such as JSON, CSV and Markdown.

## How P4 and P6 use these results

- **P4 cache design** needs to know which groups compile most slowly and which errors justify stopping early or switching paths.
- **P6 regression testing** needs to separate required `must-pass` cases from `known-failure` cases under observation.

Pooling all inputs hides both the cache priorities and the distinctions needed for long-term testing.

## Acceptance criteria for the first version

- The same fixed set can be run repeatedly.
- Every sample produces a structured record.
- The summaries include group, stage and error type.
- `must-pass` and `known-good` remain separate.
- `known-failure` cases are counted separately and do not stop the script.

## Priorities

Use `bench_compile.sh` to turn P1 results into comparable data for caching and regression tests. Get the groups, calculations and output format right first. This makes it easier to add samples, fallback handling and caching later.
