---
name: unanchor
description: Lifts the anchor the `anchor` skill set on the current T3 Code thread (pin, colour, goal) and ends its side-quest guard. Use for `/unanchor` or when the user says the goal is done or dropped.
---

# Unanchor

Undo what the `anchor` skill applied and stop guarding its goal: from here the
thread may drift freely. Outside T3 Code (`$T3CODE_THREAD_ID` unset), say there
is nothing to lift and stop.

With the `t3-code` MCP tools on this thread (omit `threadId`):

1. Read the current title with `t3_thread_read` on `$T3CODE_THREAD_ID`, since
   the user may have renamed the thread. If it starts with a quadrant prefix
   (`🔴 `, `🟢 `, `🟡 ` or `⚪ `), `t3_thread_update` with `action: "rename"`
   and the title without it. Otherwise leave the title alone — there is no
   marker.
2. `t3_thread_organize` with `unpin`, then `settle`. Settling this thread takes
   effect when the turn ends, and any new message reactivates it.

If a call fails, report which part did not apply rather than retrying by hand.

Reply with one line naming the lifted goal, for example:

```text
ゴール「PR #55 をマージ可能にする」の錨を上げ、ターン終了時の Settled 移動を依頼しました
```
