#!/usr/bin/env nix
#! nix shell nixpkgs#nushell --command nu

# The server comes from the link itself, so the API key is looked up per server
# in the Keychain: a link to a server without a registered key never receives
# one. Redirects are refused for the same reason.

def target [url: string]: nothing -> record {
    let found = $url | parse --regex '^(?<base>https?://[^?#]+?)/(?<kind>issues|attachments/download)/(?<id>\d+)'
    if ($found | is-empty) {
        error make {msg: $"Not a Redmine issue or attachment URL: ($url)"}
    }
    let found = $found | first
    let service = $"redmine:($found.base | str replace --regex '^https?://' '')"
    let key = ^security find-generic-password -s $service -w | complete
    if $key.exit_code != 0 {
        error make {
            msg: $"No API key in the Keychain for ($service). Register it with: security add-generic-password -s ($service) -a redmine -w"
        }
    }
    {
        base: $found.base
        id: ($found.id | into int)
        headers: {
            X-Redmine-API-Key: ($key.stdout | str trim)
        }
    }
}

def check [response: record, what: string]: nothing -> any {
    if $response.status >= 300 {
        let detail = if ($response.body | describe | str starts-with record) {
            $response.body | get --optional errors | default [] | str join '; '
        } else {
            $response.body | into string | str substring 0..200
        }
        let hint = if $response.status == 401 { ' (check the API key)' } else { '' }
        error make {msg: $"($what) failed with HTTP ($response.status)($hint): ($detail)"}
    }
    $response.body
}

def api-get [t: record, path: string]: nothing -> record {
    http get --full --allow-errors --redirect-mode error --headers $t.headers $"($t.base)($path)"
    | check $in $"GET ($path)"
}

def api-send [
    t: record
    method: string
    path: string
    body: record
]: nothing -> any {
    let url = $"($t.base)($path)"
    let response = match $method {
        post => (
            http post --full --allow-errors --redirect-mode error --headers $t.headers --content-type application/json $url $body
        )
        put => (
            http put --full --allow-errors --redirect-mode error --headers $t.headers --content-type application/json $url $body
        )
    }
    check $response $"($method | str uppercase) ($path)"
}

def fetch-issue [t: record, id: int]: nothing -> record {
    api-get $t $"/issues/($id).json?include=journals,children,relations,attachments,allowed_statuses"
    | get issue
}

def name-of []: any -> any { if $in == null { null } else { $in.name } }

# Show an issue with its comments, subtasks, relations and attachments.
def "main issue" [url: string] {
    let t = target $url
    let issue = fetch-issue $t $t.id
    {
        url: $"($t.base)/issues/($issue.id)"
        project: ($issue.project | name-of)
        tracker: ($issue.tracker | name-of)
        status: ($issue.status | name-of)
        priority: ($issue.priority | name-of)
        author: ($issue.author | name-of)
        assigned_to: ($issue.assigned_to? | name-of)
        start_date: $issue.start_date?
        due_date: $issue.due_date?
        done_ratio: $issue.done_ratio?
        parent: ($issue.parent?.id?)
        subject: $issue.subject
        description: ($issue.description? | default "" | str replace --all "\r\n" "\n")
        children: (
            $issue.children?
            | default []
            | each {|c| {id: $c.id subject: $c.subject} }
        )
        relations: (
            $issue.relations?
            | default []
            | select relation_type issue_id issue_to_id
        )
        attachments: (
            $issue.attachments?
            | default []
            | select filename content_type filesize description content_url
        )
        allowed_statuses: ($issue.allowed_statuses? | default [] | get name)
        journals: (
            $issue.journals? | default []
            | where {|j| ($j.notes? | default '') != '' or ($j.details? | default [] | is-not-empty) }
            | each {|j|
                {
                    user: ($j.user | name-of)
                    created_on: $j.created_on
                    notes: ($j.notes? | default "" | str replace --all "\r\n" "\n")
                    changes: ($j.details? | default [] | each {|d| $"($d.name): ($d.old_value?) -> ($d.new_value?)" })
                }
            }
        )
    }
    | to yaml
}

# Download an attachment (its content_url) into a directory and print the path.
def "main attachment" [url: string, dir: path] {
    let t = target $url
    # Decode before taking the basename so an encoded "/" cannot leave $dir;
    # the ID prefix keeps same-named attachments apart.
    let name = $url | url parse | get path | url decode | path basename
    mkdir $dir
    let dest = $dir | path join $"($t.id)-($name)"
    http get --raw --redirect-mode error --headers $t.headers $url | save --force $dest
    $dest
}

# Create a subtask of the issue at the URL, in the same project and tracker,
# assigned to the current user. Redmine records it in the parent's history.
def "main create" [
    parent_url: string
    --subject: string
    --description: string = ''
    --tracker: string # tracker name, when the subtask needs a different one
] {
    let t = target $parent_url
    if ($subject | is-empty) { error make {msg: '--subject is required'} }
    let parent = fetch-issue $t $t.id
    let tracker_id = if $tracker == null {
        $parent.tracker.id
    } else {
        api-get $t '/trackers.json'
        | get trackers
        | where {|r| ($r.name | str lowercase) == ($tracker | str lowercase) }
        | if ($in | is-empty) {
            error make {msg: $"Unknown tracker: ($tracker)"}
        } else {
            first | get id
        }
    }
    let me = api-get $t '/users/current.json' | get user.id
    let created = api-send $t post '/issues.json' {
        issue: {
            project_id: $parent.project.id
            tracker_id: $tracker_id
            parent_issue_id: $parent.id
            assigned_to_id: $me
            subject: $subject
            description: $description
        }
    } | get issue
    let url = $"($t.base)/issues/($created.id)"
    # Without permission to manage subtasks, Redmine drops the parent and still
    # creates the issue.
    if $created.parent?.id? != $parent.id {
        error make {
            msg: $"Created ($url), but Redmine did not link it under #($parent.id)"
        }
    }
    $url
}

# Add a comment to an issue.
def "main comment" [url: string, text: string] {
    let t = target $url
    api-send $t put $"/issues/($t.id).json" {
        issue: {notes: $text}
    }
    $"Commented on ($t.base)/issues/($t.id)"
}

# Change an issue's status by name, optionally with a comment.
def "main status" [url: string, name: string, --notes: string = ''] {
    let t = target $url
    let issue = fetch-issue $t $t.id
    # allowed_statuses needs Redmine 5.0; older servers list every status.
    let candidates = if ($issue.allowed_statuses? | is-empty) {
        api-get $t '/issue_statuses.json' | get issue_statuses
    } else {
        $issue.allowed_statuses
    }
    let status = $candidates | where {|s| ($s.name | str lowercase) == ($name | str lowercase) }
    if ($status | is-empty) {
        error make {
            msg: $"Status '($name)' is not available for #($t.id). Available: ($candidates | get name | str join ', ')"
        }
    }
    api-send $t put $"/issues/($t.id).json" {
        issue: {
            status_id: ($status | first | get id)
            notes: $notes
        }
    }
    let now = fetch-issue $t $t.id | get status.name
    if ($now | str lowercase) != ($name | str lowercase) {
        error make {
            msg: $"Redmine accepted the update but #($t.id) is still '($now)'; the workflow may not allow this transition"
        }
    }
    $"#($t.id) is now ($now)"
}

def main [] {
    help main
}
