---
name: anchor
description: Sets a detour aside so the main discussion does not drift — a side thread or child task that reports back, or a GitHub issue for later — chosen by the user in one question screen. Use for `/anchor [topic]`, when the `focus` skill spots drift, or when the user wants to set a side topic aside ("これは別スレで", "これは後でやる").
---

# Anchor

The main thread stays where it is, like a ship at anchor, while the detour is
dealt with elsewhere; only its conclusion comes back. The agent proposes and
the user picks; nothing is created before the answer.

A side thread or child task needs T3 Code (`$T3CODE_THREAD_ID` set). Outside it,
offer only the issue and staying here.

## Step 1: Name the detour

Say in one line what the detour is and how it relates to the goal: blocking it,
or separate from it. Draft a short self-contained brief: the question, what is
already known from this thread, and the answer shape wanted.

## Step 2: Ask once

One question screen (AskUserQuestion in Claude Code; the harness's own
question tool elsewhere), single-select, recommended option first:

| Label            | Description                                        |
| ---------------- | -------------------------------------------------- |
| 別スレで議論     | 新しいスレッドで自分で議論し、結論を本流に持ち帰る |
| 子タスクに任せる | エージェントに任せ、完了したら結果が本流に返る     |
| issue にして後で | GitHub issue に残し、本流を続ける                  |
| ここで続ける     | 脱線せずこのスレッドで扱う                         |

Recommend by the detour: blocking and needing the user's thinking → 別スレで
議論; blocking and delegable with a clear brief → 子タスクに任せる; not blocking
→ issue にして後で.

## Step 3: Apply

- 別スレで議論: `t3_thread_launch` with the brief as `message`, ending with:
  when the question is settled, ask the user, then send only the conclusion to
  thread `<id>` with `t3_thread_send` — the literal value of this thread's
  `$T3CODE_THREAD_ID`, since the variable names the side thread there. When the
  brief depends on this checkout and it is a linked worktree, bind the side
  thread to it with
  `workspaceStrategy: { type: "existing_worktree", worktreePath: "<its absolute path>" }`. Give the user the new thread's link.
- 子タスクに任せる: hand the brief to a child task as in the `t3-delegate`
  skill, `mode: "async"`. Its completion wakes this thread.
- issue にして後で: file the issue with the brief as its body, report its link,
  and return to the goal.
- ここで続ける: carry on here and do not ask again about this topic.

For a side thread or child task, say in one line that this thread is at anchor
waiting for it, then continue with any part of the goal it does not block.

## Step 4: Weigh anchor

When the conclusion arrives, restate it in a line or two, say the anchor is up,
and continue the goal from where it stopped. Until then, ask for the
conclusion only when the user requests a step that needs it, rather than
guessing it.
