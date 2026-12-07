---
name: focus
description: Marks the main task of the current T3 Code thread with an Eisenhower quadrant colour, pin and goal, chosen by the user in one question screen, then watches the thread for drift from it. Use for `/focus [goal]` or priority declarations such as "マスト", "今日中", "これに集中したい", "最優先".
---

# Focus

The marker lives on the caller's T3 Code thread: its pin and its title,
`<emoji> <goal>`. Once set, the goal is what the rest of the thread is checked
against (see "Watch for drift").

Outside T3 Code (`$T3CODE_THREAD_ID` unset), say that focus needs T3 Code and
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
   and one space — `unfocus` and the Focus markers theme
   (`nix/modules/darwin/programs/t3code/themes/`) match it exactly.
2. `t3_thread_organize` with `pin` for DO and `unpin` otherwise, so a quadrant
   change drops an old pin.

Check that the rename result echoes the new title. If either call fails, report
which part did not apply rather than retrying by hand.

## Step 4: Report

One line, for example:

```text
🔴 DO で設定しました（ピン留め）: PR #55 をマージ可能にする
```

Then carry on with whatever else the user asked for in the same message.

To change the goal, the user runs `/focus` again. To finish, `/unfocus`.

## Watch for drift

For the rest of the thread, keep it on the goal without nagging. Work that
advances the goal, including its own next step (fixing a failing check on the
PR it is about), stays here. For a message that would pull the thread off the
goal:

- Answerable in a line or two: answer briefly and return to the goal. Ask
  nothing.
- Would take several turns: use the `anchor` skill, which offers the user ways
  to set it aside. If the user chooses to stay on it, do not ask again for that
  topic.

The watch ends with `/unfocus`, or moves to the new goal when the user runs
`/focus` again.
