---
name: redmine
description: Works on a Redmine issue from its link, filing work found along the way as subtasks and commenting or changing status through the REST API. Use when the user pastes a Redmine issue link (…/issues/<number>) and asks to do it, or asks to file a task, comment, or update status in Redmine.
---

# Redmine

`scripts/redmine.nu` (in this skill's directory) talks to the server named in the link; `scripts/redmine.nu --help` lists its commands. Never browse or WebFetch Redmine.

1. Read the issue with `scripts/redmine.nu issue <url>`. Download the attachments that matter to the task with `attachment <content_url> <scratchpad dir>` and read them.
2. Do the work as the issue asks, under the repository's own rules.
3. When the work turns up a separate task that falls outside this issue, file it without asking: `create <parent url> --subject … --description …`. Write the description so it stands alone, in the issue's language and text format. Tell the user the new link.
4. Comments and status changes are visible to everyone on the issue: show the text or target status and wait for the user's yes before `comment` or `status`. When the work is done, propose a summary comment (with the PR link) and the status to set.

If the script reports a missing Keychain item, give the user the registration command it printed and stop; the key is theirs to enter. Never read or print the key.
