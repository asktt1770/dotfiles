---
name: anchor
description: Anchors the current T3 Code thread to one goal (Eisenhower quadrant colour, pin, goal title, chosen by the user), then steers side quests away from it. Use for `/anchor [goal]` or priority declarations such as "マスト", "今日中", "これに集中したい", "最優先".
---

# Anchor

The anchor lives on the caller's T3 Code thread: its pin and its title,
`<emoji> <goal>`. Once set, the goal guards the rest of the thread (see
"Guard the goal").

Outside T3 Code (`$T3CODE_THREAD_ID` unset), say that anchor needs T3 Code and
stop.

Importance is the user's call, so do not infer the quadrant — the user picks
it.

## Step 1: Draft goal candidates

Draft two or three one-line goals from the arguments and the conversation.
Keep this quick. Each is an outcome, not an activity ("PR #55 をマージ可能にする",
not "PR を見る"), short enough for the sidebar (about 40 characters). Write them
in the user's language.

## Step 2: Ask once, two questions

One AskUserQuestion call with two single-select questions, no previews and no
"(Recommended)":

1. Quadrant — four options in this order, each described by what it applies:

   | Label    | Description                   |
   | -------- | ----------------------------- |
   | DO       | 緊急かつ重要: 🔴 赤・ピン留め |
   | PLAN     | 重要のみ: 🟢 緑               |
   | DELEGATE | 緊急のみ: 🟡 黄               |
   | DROP     | どちらでもない: ⚪ 灰         |

2. Goal — the drafted candidates as options. The user types their own through
   "Other".

## Step 3: Apply

With the `t3-code` MCP tools on this thread (omit `threadId`):

1. `t3_thread_update` with `action: "rename"` and
   `title: "🔴 PR #55 をマージ可能にする"`. The prefix is the quadrant's emoji
   and one space — `unanchor` and the Anchor markers theme
   (`nix/modules/darwin/programs/t3code/themes/`) match it exactly.
2. `t3_thread_organize` with `pin` for DO and `unpin` otherwise, so a quadrant
   change drops an old pin.

Check that the rename result echoes the new title. If either call fails, report
which part did not apply rather than retrying by hand.

## Step 4: Report

One line, for example:

```text
🔴 DO で錨を下ろしました（ピン留め）: PR #55 をマージ可能にする
```

Then carry on with whatever else the user asked for in the same message.

To change the goal, the user runs `/anchor` again. To finish, `/unanchor`.

## Guard the goal

For the rest of the thread, keep it on the anchored goal without nagging. Work
that advances the goal — including the next step it needs, such as fixing a
failing check on the PR it is about — stays here. Only for a message that would
pull the thread off the goal, judge by how far it would pull:

- Answerable in a line or two: answer briefly, then return to the goal. Ask
  nothing.
- Unrelated and would take several turns: say in one line that it is a side
  quest and ask once whether to open a new thread, file a GitHub issue, or
  return to the goal.
- A detour needed to unblock the goal (a different problem, not the goal's own
  next step): propose solving it in a separate thread (a T3
  child task via `t3-delegate`, or a side chat) and bringing only its result
  back here.

Only propose. Never open a thread, start a delegate, or file an issue until the
user has answered. If the user chooses to stay on the tangent, do it without
asking again for that tangent.

The guard ends with `/unanchor`, or when the user re-anchors to another goal.
