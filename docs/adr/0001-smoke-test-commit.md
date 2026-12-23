# ADR 0001: Smoke test commit (Hello World page + README)

- Status: accepted
- Date: 2026-12-23

## Context

Before the architecture blueprint and transcripts are dropped, the repository
needs one small end-to-end check that write access works: create a test folder
with a simple HTML file and update README.md.

## Decision

- Add `test/index.html` with a minimal "Hello World" page.
- Set `README.md` to `Wallahi We Are Sucesss`.
- Push directly to `main`.

## Alternatives considered

- Put `index.html` at the repo root instead of `test/`: simpler URL, but mixes
  a throwaway test with the real project entry point.
- Push to a feature branch / PR instead of `main`: safer review trail, but the
  goal here is only to prove that `main` accepts writes.

## Consequences

- The test artifacts live in `test/` and can be removed or replaced once the
  real project structure exists.
- Pushing worked only with the `GITHUB_TOKEN_3` credential (scope `repo,
  workflow`); the default `GITHUB_TOKEN` was rejected with HTTP 403.
