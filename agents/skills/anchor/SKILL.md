---
name: anchor
description: Sets a detour aside so the main discussion does not drift — a side thread, a child task, or a GitHub issue for later — chosen by the user in one question screen. Use for `/anchor [topic]`, when the `focus` skill spots drift, or when the user wants to set a side topic aside ("これは別スレで", "これは後でやる").
---

# Anchor

The main thread keeps its course while the detour is dealt with elsewhere. The
agent proposes and the user picks; nothing is created before the answer.

## Step 1: Name the detour

Say in one line what the detour is and which of these it is:

- Unrelated: a separate matter. The main thread neither waits for it nor needs
  its result.
- Parallel: a sub-question of the goal that can be worked on alongside it. The
  main thread keeps going; the result joins it when it arrives.
- Blocking: the goal cannot move until it is settled. The main thread stops and
  waits.

Draft a short self-contained brief: the question, what is already known from
this thread, and the answer shape wanted.

## Step 2: Ask once

One question screen (AskUserQuestion in Claude Code; the harness's own
question tool elsewhere), single-select, recommended option first. State in the
question which of the three kinds it is. Offer only the options that fit:

| Label            | Description                       | Offer for          |
| ---------------- | --------------------------------- | ------------------ |
| 別スレで議論     | 新しいスレッドで自分で議論する    | any kind           |
| 子タスクに任せる | エージェントに任せる              | parallel, blocking |
| issue にして後で | GitHub issue に残し、本流を続ける | unrelated          |
| ここで続ける     | 脱線せずこのスレッドで扱う        | any kind           |

Side threads and child tasks need T3 Code (`$T3CODE_THREAD_ID` set); outside
it, drop them. Recommend: unrelated → issue にして後で; parallel or blocking →
別スレで議論 when it needs the user's thinking, 子タスクに任せる when it is
delegable with a clear brief. When ここで続ける is the only option left, skip the
question and handle the detour here.

## Step 3: Apply

- 別スレで議論: `t3_thread_launch` with the brief as `message`. For a parallel
  or blocking detour, end the brief with: when the question is settled, ask
  the user, then send only the conclusion to thread `<id>` with
  `t3_thread_send` — the literal value of this thread's `$T3CODE_THREAD_ID`,
  since the variable names the side thread there. An unrelated one stands on
  its own and sends nothing back. When the brief depends on this checkout and
  it is a linked worktree, bind the side thread to it with
  `workspaceStrategy: { type: "existing_worktree", worktreePath: "<its absolute path>" }`.
  Give the user the new thread's link.
- 子タスクに任せる: hand the brief to a child task as in the `t3-delegate`
  skill, `mode: "async"`. Its completion wakes this thread.
- issue にして後で: file the issue with the brief as its body, report its link,
  and return to the goal.
- ここで続ける: carry on here and do not ask again about this topic. The rest
  of this skill does not apply.

Then, for a detour moved elsewhere, by kind:

- Unrelated: treat it as gone from this thread and return to the goal.
- Parallel: keep working on the goal.
- Blocking: say in one line that this thread is at anchor waiting for it, and
  stop the work it blocks.

## Step 4: Bring the result in

When a parallel or blocking conclusion arrives, restate it in a line or two and
fold it into the goal; for a blocking one, say the anchor is up and continue
from where it stopped. Until then, ask for the conclusion only when the user
requests a step that needs it, rather than guessing it.
