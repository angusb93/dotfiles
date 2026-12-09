---
name: dispatch
description: Batch work out. Takes a list of tasks, turns each into a contract with a checkable finish condition, and starts each in its own session and worktree so it runs to a merged PR without interrupting the user. Use when the user invokes /dispatch, pastes a list of tasks to farm out, says "batch these", "dispatch these", "kick these off", or asks to fill the queue from Linear.
---

# dispatch

Send a batch of tasks out so the user can stop thinking about them until the next `/desk`.

This skill is one half of a pair.
`/dispatch` batches work out, `/desk` batches decisions back in.
Between the two, no session should need the user.

## 1. Collect the batch

Take the tasks from the arguments or the user's message.
If the user says "from Linear" or gives no list, pull their assigned, unstarted issues and propose a batch, smallest and most independent first.

Where the repo's `CLAUDE.md` names a way to hand a ticket to an automated builder, a small, self-contained bug does not need a local session.
Propose handing those over instead, list them separately in the reply, and file them only on the user's yes.
Keep local sessions for work that needs this machine or the user's context.

Drop or merge tasks that touch the same files.
Two sessions never write the same files at once, so overlapping tasks go in sequence or become one task.

## 2. Respect the work-in-progress limit

Count the sessions already running with `mcp__ccd_session_mgmt__list_sessions`.
The limit is 5 running sessions unless the user or the repo's `CLAUDE.md` states another number.
Dispatch only enough tasks to reach the limit, and list the rest as "queued for next dispatch" in the reply.
Never exceed the limit to be helpful.
The limit is what keeps the user's attention in one place.

## 3. Write a contract for each task

Each task becomes a brief with these six parts.
A task that cannot fill part 2 is not ready: ask the user about that one task and dispatch the rest.

1. **Goal.** One or two sentences, in the user's words where possible, with the ticket id.
2. **Done means.** A condition a command or an observation can check, not a feeling.
   "Zero callers of `oldParse`, parser fixtures pass" is a finish condition.
   "Parser is cleaner" is not.
3. **Proof.** What evidence the PR description must carry: for a visible change, a screenshot or recording from driving the real app; for logic, the test that failed before and passes after; for a bug, the reproduction before and after.
   A PR without its proof is not finished.
4. **Size.** One decision per PR.
   If the work needs more than one, the session builds a stack, bottom first, each piece mergeable on its own.
5. **Permissions.** Commit, push, open the PR, resolve review threads, and merge when the repo's rules allow it, all without asking.
   Follow the repo's own `CLAUDE.md` for anything it reserves for a human, such as money paths.
   Where the repo's `CLAUDE.md` names its own tool for reviewing and landing, the session finishes with that and never merges by hand.
   **The session ends when one review has passed and the PR is open or queued to land.**
   It does not wait for CI, watch the PR, or answer later comments: the app's Auto-fix and the next `/desk` cover those.
6. **Parking rule.** Do not message the user.
   For a reversible choice, pick, proceed, and record the choice.
   For a choice only the user can make (product direction, an irreversible action, missing access), write it to the PR description under a `## Waiting on Angus` heading with the options, your pick, the evidence and the risk, then carry on with everything that does not depend on it.
   If truly stuck, stop and write up why in the same place.
   `/desk` reads that heading.

Every brief also carries the budget, because review passes and wide reading are where a session's tokens go:

- **One review.** The repo's own review tool runs once per head, and is re-run only after fixing what it found.
  No `simplify`, `code-review`, `pr-audit` or ad hoc reviewer subagents on top of it: they repeat the same review at several times the cost.
- **Cheapest model that fits.** Sonnet at medium effort by default, for the session and for the review tool where it takes a model.
  Opus only for money paths and design calls the repo's `CLAUDE.md` marks as needing it.
- **Read narrowly, in batches.** Read files by line range, cap search output, and send independent reads in one message rather than one per turn.
- **No forks.** A fork copies the whole conversation; hand bulky reading to a fresh subagent with a short brief, or do it inline.

Also tell each session to keep a decision log when the task will take more than an hour: a `decisions.tsv` with the columns `ts`, `phase`, `decision`, `why`, `evidence`, `result`, one row per decision point.
If the pstack plugin is installed, its `show-me-your-work` skill defines this format.

## 4. Start the sessions

Start every task in one message so they run in parallel.

In the Claude desktop app, call `mcp__ccd_session__start_session` once per task with `initiation: "user_asked"`, `context: "fresh"`, `use_worktree: true`, a `title` under 60 characters, a short `name`, the contract as `prompt`, and a `background` that gives the repo context a cold reader needs.
Load the tool with `ToolSearch` first if it is deferred.

Where that tool does not exist, spawn one `Agent` per task with `isolation: "worktree"` and the same contract.

Each brief stands alone.
The session has not seen this conversation, so name the files or area, the ticket, and the commands that verify the work.

## 5. Reply

Lead with the count: how many started, how many queued.
Then one line per started task: its name as a link to the session, and its finish condition.
Then the queued tasks.
End by saying the next step is `/desk`, and nothing else is needed from the user until then.

Do not poll the sessions and do not report their progress.
That is `/desk`'s job.
