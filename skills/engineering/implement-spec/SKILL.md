---
name: implement-spec
description: Implement any spec (issue, file, or conversation). Validates and sizes it, requires an approved HLD for large changes, plans, implements with subagents, then reviews. Before anything lands on the integration branch, shows an HTML summary of the implementation and of each change and validation traced to the spec with evidence, and waits for commit or adjust. Pushes when a check needs it, and opens a pull request when asked. Never merges or closes tickets. Optionally records the plan, changes, and testing on the tracker.
disable-model-invocation: true
---

# Implement spec

Take a spec from validation through review. Task branches hold the work until the human has seen the HTML summary and chosen to commit. That choice updates the integration branch. Open a pull request when the human asks, and only after that commit. Do not merge the pull request, close a ticket, or move a ticket's status in this session.

Everything this skill writes, apart from code, goes under `.agent-docs/implement-spec-<slug>/`, where the slug is 2 to 4 kebab-case words from the spec. Create the directory if it is missing. Before the first write, add `.agent-docs/` to `.git/info/exclude` when no ignore rule already covers it. Do not touch `.gitignore`.

Start every subagent with a fresh context window. Talk to subagents through pointers (`spec.md`, `hld.md`, `plan.md`, research notes, commits) and leave out text those files already hold. Use the model the human named. Otherwise use the default model.

## 1. Gather

The input is anything that holds a spec:

- **Issue** (number, key, or URL). Read the `github-issues` skill or the `jira` skill. Use `jira` when the id is a Jira key or the URL is Jira. Use `github-issues` when the id is a GitHub issue number, the URL is a github.com issue, or `origin` is GitHub and no Jira key was given. Ask when you cannot tell. Follow "fetch the task graph", comments included. Child issues are tickets. A lone issue is its own ticket and its own parent.
- **Path** to a file (spec, `handover.md`, HLD, plan). Read the whole file and every file it links to. Issue ids it names are tickets.
- **Conversation.** Use what the chat settled.

Write the spec, as found, to `spec.md`. Put its source on the first line. When the input already holds an HLD or a plan, copy it to `hld.md` or `plan.md`.

## 2. Validate and size

Check the spec before any design or code. Tell the human the result in a short list.

- **Valid.** It states a goal and acceptance criteria that a test can check. Each item under **Validations** is an acceptance criterion. When there are no acceptance criteria and no validations, stop and tell the human to run `to-spec`. Do not write them yourself.
- **Context.** List what an implementer would need and cannot find: an undecided behaviour, a missing error case, an unknown external API, a referenced doc or ticket that is not reachable. Look up what the code, the tracker, or the `research` skill can answer. Ask the human the rest in one message, with `AskQuestion` when the options are clear. Record the answers in `spec.md` under `## Clarifications`.
- **Undiagnosed bug.** The input is a failure and nothing settles the cause. Call `diagnosing-bugs` first. Do not plan a fix for a cause you have not reproduced.
- **Several features** that ship independently, with no tickets yet. Tell the human to run `to-tickets`. Stop.

Then size it. When the context or the size depends on code you have not read, and that reading is more than a quick look, dispatch an **exploration subagent** with a fresh context. It writes `exploration.md` in the work directory: the modules the spec touches, the existing patterns, and anything the spec leaves out. Size from that file. Skip the subagent when you can already name what changes and where, and say so.

State the size and the fact that decided it:

- **Small.** One module changes, no schema change, no contract change (API, event, file format), and no scale or latency target.
- **Large.** Anything else, including a change that touches two or more modules, services, or top-level areas.

Then decide **manual acceptance** and state the fact that decided it. It is **required** when any of these holds, and **skipped** otherwise (a small, internal, reversible change). Say that it is skipped:

- The change is large.
- It is user-facing: a person or caller sees or runs it (UI, CLI output, API response, file or message format).
- It is risky: a schema or data migration, security or permissions, concurrency, a public contract, a flag or rollout, or anything that cannot be undone.

## 3. HLD (large only)

A large change needs an approved HLD before a plan. Skip this step for a small change.

- **Provided.** Use `hld.md`. Ask the human to confirm it is the approved version, unless the input already records that approval.
- **Not provided.** When the design is still foggy (several viable approaches, open product questions), tell the human to run `hld-planner` and come back with its HLD. Stop. Otherwise call `to-hld` with the output path `.agent-docs/implement-spec-<slug>/hld.md`.

Show the HLD path and a short summary. Apply the human's edits. Continue only after they approve it. "Looks fine, go" counts. Silence does not.

## 4. Plan

When `plan.md` was provided, check that every acceptance criterion and every validation maps to a task and that it agrees with `hld.md`. Fix the gaps and say what you changed.

Otherwise write `plan.md` from [plan-template.md](plan-template.md), built from `spec.md` and `hld.md`. When manual acceptance is required, add a **Manual acceptance tests** section with one Gherkin scenario per acceptance criterion or validation that a person or caller can observe, in the form [summary-guide.md](summary-guide.md) gives. When the plan was provided, add the section when it is missing. Show the path and a one-line summary per task, then continue. Do not wait.

The plan's tasks and their `Blocked by` lines are the **task graph**. The **frontier** is the set of tasks whose blockers are all done. When the input has tickets, each ticket maps to one or more tasks.

## 5. Progress question

Ask once whether to record progress on the tracker. Ask only when at least one issue id is in hand. With no ids, skip the question and write nothing to a tracker. A yes covers the whole run, and you post each note without showing it first. A no means no notes. See [Progress](#progress).

## 6. Implement

1. Create the **integration branch** from the base branch. When progress is on, post the **Plan** note.
2. For each frontier task, dispatch an **implementer subagent** in its own worktree on its own branch, in the background where possible. When the plan is one task, dispatch one. Each implementer:
   - confirms its worktree is based on the integration branch tip, and resets onto it when it is not;
   - calls the `tdd` skill to build its task;
   - merges the integration branch tip into its branch before reporting;
   - reports commits, the tests it added and ran with their results, and every **deviation**: a place where it did something other than the plan says, or hit something the plan missed. It gives what changed and why.
3. Leave each finished branch unmerged. The integration branch stays at the base tip until step 8. When a blocker has reported done, dispatch the tasks it unblocks. Each of those implementers merges the blocker task branches into its own branch, in task order, before building. It does not merge into the integration branch.
4. Add every deviation to `changes.md` with its source (implementation, review, QA), what changed, and why. Update `plan.md` to match. When progress is on, post a **Change** note. When a deviation changes the approved HLD's decisions, stop and ask the human before continuing.

Push a task branch when a check needs the remote, such as CI or a test suite that runs only there. Say why you are pushing. Do not push the integration branch in this step. A draft pull request of a task branch is allowed for the same reason, and not required. Do not mark a draft ready in this step, and do not open a pull request for any other reason.

## 7. Review and QA

When every task has reported done, review the combined diff against the base branch. Do that in a review worktree whose HEAD is the finished task branches merged together. It is not the integration branch. Run code review, expert review, and QA there, so `HEAD` is that combined diff. After a fix, rebuild the worktree from the task branches before the next pass. Delete it when step 7 is finished. Do not update the integration branch:

- **Code review.** Always. Call the `code-review` skill with the base branch as the fixed point and `spec.md` as the spec.
- **Expert review.** When the diff touches a lens that a generalist reviewer would miss, such as security, data migration, concurrency, performance, or a public contract. Dispatch one reviewer subagent per lens with the diff range, `spec.md`, and `hld.md`.
- **QA.** When the spec has behaviour a user or caller can observe, and always when manual acceptance is required. Dispatch a QA subagent that checks each acceptance criterion and each validation end to end, beyond the unit tests: run the app, the CLI, or the integration suite. When manual acceptance is required, it also runs every planned manual scenario itself and reports pass or fail per scenario, with the command and the output. A scenario it cannot run (a real device, a third-party console, a production-like environment) is a `gap` handed to the human, with the reason. A required scenario that was neither run nor handed over is an Important finding. It reports pass or fail per criterion and per validation, with the command and the output.

Every review answers four **definition-of-done** questions, and each reviewer reports a verdict and its evidence per question:

1. **Built as designed.** The code matches `hld.md` (flows, schema, API, budgets) and meets every acceptance criterion.
2. **Built as planned.** The diff matches `plan.md`: nothing added, nothing dropped. A change in the diff that maps to no task and no row in `changes.md` is an unlogged deviation. It is an Important finding. Log it or revert it.
3. **Safe to run.** Where the change adds a dependency call, a queue, a flag, or a metric: failure of the dependency is handled, retries are idempotent, in-flight work is safe, the failure stays inside this feature behind its flag, rollback works, and the metrics and alerts the design names exist. Dispatch an expert reviewer for this lens when the diff touches any of those.
4. **Proven by tests.** Every acceptance criterion and validation has a test that ran, and covers the edge and non-functional cases the plan names. A change to what the tests cover is a recorded deviation, not a silent one.

Wait for every reviewer you dispatched. Fix Critical and Important findings and QA failures in a fresh **implementer subagent** on the task branch the finding belongs to. Do not merge into the integration branch. Each fix that changes behaviour or the plan is a deviation (step 6.4). Re-run the reviews that raised findings until none is Critical or Important. Write Minor findings you did not fix into `testing.md`.

Write `testing.md`: tests added, suites run and their results, the QA result per acceptance criterion and per validation, the review verdicts, and any known gaps. Write the full output of every command you run to `.agent-docs/implement-spec-<slug>/evidence/<id>.log`; the summary links it. A check outside the automated suite is a manual test, and every planned manual scenario is one. Record each one as a Gherkin scenario (see step 8), then: the spec item it validates, the directory, the command or the steps, what pass looks like, who ran it, the result, and the output.

## 8. Summary, then commit

Only after step 7 has no open Critical or Important finding.

Read [summary-guide.md](summary-guide.md), then write `summary.src.html` from [summary-template.html](summary-template.html) and build it with `build-summary.py` as the guide says. The page is the record, not a digest: carry `spec.md`, `plan.md`, `changes.md`, and `testing.md`. The build fails on a placeholder left in or a broken link. Fix the source and build again.

Sections, in order. Overview and Validations are open. Spec and Implementation are collapsed.

- **Overview.** Status cards (spec to implementation, tests, manual tests, reviews), the four-row definition of done, "Needs your attention" with each open item linked, and two collapsed sub-sections: spec source, size and HLD; Git context (branches, commits, worktrees, pull request, `.agent-docs` files, diff counts).
- **Spec.** The goal and spec link, then one row per acceptance criterion and validation: status, test coverage (`Existing test` or `New`), evidence links, and the change that built it. Then out of scope.
- **Validations.** Manual acceptance tests first, each a Gherkin scenario with prepared setup and the fewest steps. Then, collapsed, automated validations, test suites, and reviews.
- **Implementation.** Tasks and the Changes triage (`planned`, `deviation`, `review fix`). A row with spec `none` stays.

There is no Metrics section: each count sits in its section and is measured by a command or counted from rows. Every path, branch, commit, ticket, and test is a link. A fail or a gap anywhere means step 7 is not finished, except a manual scenario handed to the human with its reason, which stays on the page as a gap in "Needs your attention". Go back and fix it before asking.

Open the built `summary.html` with `open` and give the path in chat. There is no server.

Ask once, with `AskQuestion`:

- **Commit.** Merge the finished task branches into the integration branch with a **merger subagent**, then go to step 9.
- **Adjust.** They say what to change. Do not merge. Do the adjustment in a fresh implementer on the task branch it belongs to, re-run the validations it touches, rewrite `summary.html`, open it, and ask again.

Silence is not a commit. "Looks fine, commit" is a commit. Apply an adjustment they already named without asking them to repeat it. When they choose Adjust and do not say what to change, ask what to change. Do not commit.

## 9. Finish

Only after they chose Commit in step 8:

1. Open a pull request only when the human asks, from the integration branch. Push that branch first if it is not on the remote. A draft from step 6 is of a task branch. Leave it as a draft. The body has a summary, the plan's tasks, the deviations from `changes.md`, and the testing summary from `testing.md`. Add one line per ticket id (`Closes #N` on GitHub, the issue key on Jira). With no ticket ids, name the spec's source.
2. When they do not ask, do not open one. Leave a draft from step 6 as a draft.
3. When progress is on, post the **Testing summary** note.
4. Remove every implementer worktree.
5. Report the branch, the pull request URL when one exists, and the files under `.agent-docs/implement-spec-<slug>/`.

Stop there. Do not merge the pull request, close a ticket, or run the tracker's close command.

## Progress

Follow "record progress" in the tracker skill, formatted the way its Body section says. Read that skill first when this run has not already. Leave the description, the status, and the labels as they are. Only this session posts. Implementer, merger, reviewer, and QA subagents do not.

Post on the parent: the source issue, or the parent the input names. With several tickets and no parent, post each note on every ticket it concerns.

`.agent-docs/` is not in the repo, so inline the content. Do not link to local paths.

1. **Plan.** After the integration branch exists. The branch name, the base branch, the size and why, the HLD summary (large only), and the task list from `plan.md` with the acceptance criterion or validation each task covers.
2. **Change.** After each deviation is recorded, from implementation, review, or QA. The source, what changed against the plan, why, and the task it affects. A blocker that needs the human's answer is also a Change note.
3. **Testing summary.** After they chose Commit and step 9 has run. The branch, the pull request URL when one exists, tests added, suites run with results, the QA result per acceptance criterion and per validation, review verdicts, unfixed Minor findings, and known gaps.

## Rationalizations

| Excuse | Reality |
| --- | --- |
| "The spec is clear enough, skip validation." | Step 2 runs every time. It is what finds missing context. |
| "It is large, but the design is obvious." | Large needs an approved HLD. Write it with `to-hld` and get the approval. |
| "Push now so people can watch." | Push when a check needs the remote, such as CI. A draft is optional. A ready pull request waits until the human asks, after review. |
| "The pull request is approved, so merge it." | This skill never merges the pull request. The only merge it does is task branches into the integration branch, after they choose Commit. |
| "The work is done, close the ticket." | Never close or transition a ticket here. |
| "The deviation was small, skip the note." | Every deviation goes to `changes.md`, and to the tracker when progress is on. |
| "The task branches already committed, so merge them." | Those commits save the work. The integration branch changes only after they choose Commit. |
| "Show the summary after the merge." | The page is how they choose commit or adjust. The merge follows Commit. |
| "QA passed, skip the page." | Step 8 runs every time. Open the page and wait. |
| "The diff is small, so skip the counts." | Measure every count on the page. |
| "QA tried it, so there is no manual test to write down." | A check outside the suite is a manual test. Record the spec item, the steps, and the output. |
| "It is user-facing (or large, or risky), but the suite passes." | Manual acceptance is required. Plan the scenarios, run them in QA, and put them on the page. |
| "Mark manual acceptance required, just to be safe." | Required only for large, user-facing, or risky. A small, internal, reversible change skips it, and you say so. |

## Red flags

Stop if you are about to:

- Write acceptance criteria or validations yourself
- Plan or implement a large change before the human approved the HLD
- Open a ready pull request before review and QA findings are fixed
- Open a ready pull request the human did not ask for
- Merge the pull request, close a ticket, or change a ticket's status, labels, or description
- Post progress with no yes, or after a no
- Post a link to a local `.agent-docs/` path instead of the content
- Let a subagent post to the tracker
- Continue after a deviation that changes an approved HLD decision without asking the human
- Merge into the integration branch, or commit the change onto the branch the human is on, before they choose Commit
- Open the summary with an acceptance criterion or validation missing, or with evidence that is only a claim
- Put a number on the page that you did not count from a command or from the rows
- Print a path, branch, commit, or ticket on the page without a link to it
- Skip manual acceptance on a large, user-facing, or risky change
- Require manual acceptance on a small, internal, reversible change
- Leave a manual test from `testing.md` off the page, or leave manual tests up when there are none
- Treat a task-branch commit as the commit they accepted
- Commit when they chose Adjust, or when they have not answered
