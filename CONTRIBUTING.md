# Contributing to Rune Migration

Thank you for helping keep **Rune Migration** accurate, concise, and useful across AI coding agents.

## Guiding Principles

1. **Official Rune is the sole technical authority:** Verify every Rune API, crate name, Cargo feature, `[patch.crates-io]` entry, and CLI flag directly against [`https://github.com/anomalyco/rune`](https://github.com/anomalyco/rune) before documenting it.
2. **General-purpose only:** Never introduce dependencies on, or architectural assumptions from, single-application forks or OpenCode-specific templates. The skill must work for arbitrary codebases.
3. **Distinguish built vs. planned:** Separate what Rune implements today (`ARCHITECTURE.md`) from items marked **Target** in `PLAN.md`.
4. **Preserve progressive disclosure:** Keep [`SKILL.md`](SKILL.md) concise and operational (under 300 lines). Put deep technical references in [`references/`](references/) and deliverable formats in [`templates/`](templates/).
5. **Single source of truth:** Avoid duplicating rules across multiple files. Link to the owning reference instead.
6. **Be transparent in claims:** Never add unverified benchmark numbers, compatibility guarantees, or claims of completed real-world migrations unless backed by verifiable evidence.

## Updating Technical References When Rune Evolves

When upstream `anomalyco/rune` changes crate layering, `[patch.crates-io]`, headless flags, or platform status:

1. Record the upstream `dev` commit SHA and date you inspected in [`references/rune-architecture.md`](references/rune-architecture.md) and [`references/verification.md`](references/verification.md).
2. Update the `[patch.crates-io]` example block and the Built Today vs. Target matrix only from verified upstream manifests and code.
3. Confirm all example commands and script JSON fields match `crates/rune/src/tooling/flags.rs` and `crates/rune/src/tooling/script.rs`.

## Before Opening a Pull Request

Run the repository validation script and confirm zero failures:

```sh
bash tests/validate-skill.sh
```

Verify that your diff contains:
- No broken relative Markdown links.
- No secrets, tokens, personal machine paths, or temporary build artifacts.
- Valid `SKILL.md` YAML frontmatter adhering to the [Agent Skills specification](https://agentskills.io).
- Clear, focused commit messages explaining *what* changed and *why*.
