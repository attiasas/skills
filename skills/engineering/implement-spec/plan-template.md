# Plan: <title>

Spec: <source from spec.md line 1>
HLD: <hld.md, or "none (small change)">
Base branch: <branch>

## Acceptance criteria

One line per acceptance criterion and per validation. There is no fixed count.

- [ ] AC1: <item from Acceptance criteria or Validations in spec.md>
- [ ] AC2: <...>

## Tasks

Each task is one implementer's work. It is small enough to finish and verify on its own.

### T1: <name>

- Covers: AC1
- Ticket: <id, or none>
- Files: <paths to create or change, in the codebase's real names>
- Change: <what changes, including failure and bad-input behaviour>
- Tests: <the failing test to write first, through the public interface>
- Blocked by: <task ids, or none>

### T2: <name>

...

## Manual acceptance tests

Only when `SKILL.md` step 2 found manual acceptance required. Otherwise write "none (not required: <reason>)".

One Gherkin scenario per criterion or validation a person or caller can observe, written as `summary-guide.md` describes.

### M1: <behaviour>

- Covers: AC1
- Scenario: <Given / When / Then, concrete values>
- Setup the agent does: <directory, build, seed data, process>
- Who runs it: agent | human (<why the agent cannot>)

## Out of scope

- <what this plan does not do>
