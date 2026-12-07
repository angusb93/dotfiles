---
name: desk
description: Batch decisions in. Sweeps every running session and every open pull request, finishes whatever needs no decision, and hands the user one numbered list of the calls only they can make, each with a pick, the evidence and the risk, to answer in a single message. Use when the user invokes /desk, asks "what's waiting on me", "what needs me", "catch me up on everything", "clear my desk", or returns after time away.
---

# desk

Give the user one place to look, a few times a day, instead of fifty.

This skill is one half of a pair.
`/dispatch` batches work out, `/desk` batches decisions back in.
The user should be able to run `/desk`, answer one message, and walk away again.

## 1. Sweep

Gather all of this before writing anything.
Run the reads in parallel.

- **Sessions.** `mcp__ccd_session_mgmt__list_sessions` for every running session, not only linked ones.
  Note each one's state: working, idle, waiting on a prompt, failed.
- **Pull requests.** `gh pr list --author @me --state open` with CI state, review state, unresolved thread count and mergeability.
  Read each description for a `## Waiting on Angus` heading: that is where dispatched sessions park decisions.
- **Merged since last desk.** `gh pr list --author @me --state merged` for the last day, so the reply can say what landed.
- **Reverts.** Any revert of the user's PRs in that window.
  A revert is the signal that a class of PR is merging with too little proof.

A session's report is a claim, not proof.
Check the PR, the CI run or the diff before repeating that something is done.

## 2. Clear what needs no decision

Do these without asking, following the repo's own `CLAUDE.md` and the user's standing rules:

- A PR that is green, has zero unresolved threads and is not on a path the repo reserves for a human: merge it.
  In a repository with `.factory/config.yml`, "merge it" means `factory land` run on its branch in its worktree, which reuses the saved review and merges only an approved head; never `gh pr merge`.
  A PR there with no Factory approval at its head is not ready: run `factory review <pr>` and treat a result that asks for changes like review comments.
  A PR whose diff touches `paths.merge.deny` in that file is a decision for the list, grouped under one merge-approval question, and on the user's yes it is landed the same way.
- A PR with review comments: have its session address and resolve them, or do it here if the session is gone.
- A failed or stalled session: restart it with its contract and what went wrong.
- A session whose PR merged: offer it for archive in the reply, and archive only on the user's yes.

Report what was done in the reply.
Never list work you could still do yourself as a decision for the user.

## 3. Build the decision list

A decision is a call only the user can make: product direction, an irreversible action, an approval the repo reserves for a human, a choice between real options, or access you lack.

For each one collect: the PR or session link, what it changes for users, your pick, the evidence behind the pick (the screenshot, recording or test from the PR's proof), and the risk.
Write "unknown" for a fact the call needs that you do not have.
A PR with no proof attached is not ready for a decision: send it back to its session for the proof instead of asking the user to trust it.

Group items that share a call, such as six PRs awaiting a merge approval, under one question.

## 4. Reply

Follow the user's communication rules: lead with the answer, shortest form that carries it.

1. **First line.** How many decisions wait, or that none do.
2. **Landed.** One short line per PR merged since the last desk, in plain words about what changed for users.
   Name any revert here, with what it suggests should become a check.
3. **Decisions.** A numbered list.
   Each item: the call, your pick first, then what it changes, the evidence, the risk, in about 30 words.
   Options get letters.
   Embed the screenshot or recording when the change is visible.
4. **Still running.** One line per session still working, with its finish condition.
   No progress narration.
5. **Capacity.** How many session slots are free under the work-in-progress limit, so the user knows whether to `/dispatch`.

End by telling the user they can answer in one message, such as `1 yes, 2 b, 3 hold`.

## 5. Act on the answer

When the user answers, carry out every item in that one turn.
Merge what was approved.
Forward each choice to its session with `SendMessage`, quoting the user's words.
Remove the `## Waiting on Angus` section from a PR once its question is answered.
Then confirm in one line per item, and stop.

## Counting

At the end of each desk, append one line to `~/.claude/desk-log.tsv`: date, PRs merged since the last desk, reverts, decisions asked, sessions running.
This is how the user tells whether throughput is rising and the revert rate is holding.
Create the file with a header row if it does not exist.
