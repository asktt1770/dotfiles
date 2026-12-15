---
name: redmine
description: Keeps a Redmine issue in step with the work — finds or files the issue, then records progress, subtasks, the PR and status as the work moves, without asking. Use when the user pastes a Redmine issue link (…/issues/<number>), when implementation work starts without one, or when asked to file a task, comment, or update status in Redmine.
---

# Redmine

The user does not keep tickets in mind while working; keeping Redmine current so the team sees progress is this skill's job. `scripts/redmine.nu` (in this skill's directory) talks to the server named in the URL it is given; `scripts/redmine.nu --help` lists its commands. Never browse or WebFetch Redmine.

## Find the issue

- **Link given:** read it with `issue <url>`. Download the attachments that matter with `attachment <content_url> <scratchpad dir>` and read them.
- **Branch already linked:** use the issue in `git config branch.<branch>.redmine`; when it is `none`, or `git config redmine.project` is `none`, leave Redmine alone.
- **Otherwise,** once the work turns into implementation (not consultation, research, or a trivial fix): `servers` lists the servers used before (ask the user for their Redmine URL when it lists none); `search <server> <words>` finds existing issues, closed ones included. Use a single clear match. Otherwise ask the user in one question screen, offering:
  - each plausible existing issue;
  - a new issue, drafted with its project, subject and description, filed with `create <project url>` only once the user picks it. The project is `git config redmine.project` when set; otherwise offer the likely ones from `projects <server>` and save the user's pick there. Never file a top-level issue without this confirmation;
  - no issue for this work, recorded as `none` for the branch;
  - no issues for this repository, recorded as `none` for `redmine.project`.
- Record the issue with `git config branch.<branch>.redmine <issue url>` so later sessions and the PR step find it, and tell the user its link.

## Keep it current without asking

Post in the issue's language, short and factual, as the work moves:

- Starting: the in-progress status, with what comes first.
- A milestone such as finishing an investigation or settling an approach: a comment, and `progress` when the share done is clear.
- A separate task found along the way: `create <issue url>` with a description that stands alone; when it is done, the resolved status with its result.
- Waiting on someone or something: the feedback status, naming what is awaited; back to in progress when it resumes.
- PR opened: a comment with its link.
- Work complete (merged, when it goes through a PR): the resolved status with a summary.

An issue set to the resolved status also gets `progress` 100.

Never set a closed or rejected status (a person confirms those), change assignee, dates or priority, delete anything, or touch issues other than the linked one and subtasks filed here. Keep secrets and anything that must not leave the repository out of Redmine.

If the script reports a missing Keychain item, give the user the registration command it printed and stop; the key is theirs to enter. Never read or print the key.
