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

A small, self-contained bug in a repository the Somnia Factory builds does not need a local session.
Propose handing it over with `factory implement "<description>" --yes` instead, list those separately in the reply, and file them only on the user's yes.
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
   In a repository with `.factory/config.yml`, the session finishes with the `ship-merge` skill's "Factory repositories" steps: `factory review --local` until it passes, then `factory land`, or `factory land --no-merge` and a `## Waiting on Angus` section when the diff touches `paths.merge.deny`.
   It never merges with `gh pr merge` there.
6. **Parking rule.** Do not message the user.
   For a reversible choice, pick, proceed, and record the choice.
   For a choice only the user can make (product direction, an irreversible action, missing access), write it to the PR description under a `## Waiting on Angus` heading with the options, your pick, the evidence and the risk, then carry on with everything that does not depend on it.
   If truly stuck, stop and write up why in the same place.
   `/desk` reads that heading.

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
