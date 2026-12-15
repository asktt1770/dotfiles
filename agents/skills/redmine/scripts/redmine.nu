#!/usr/bin/env nix
#! nix shell nixpkgs#nushell --command nu

# The server comes from the link itself, so the API key is looked up per server
# in the Keychain: a link to a server without a registered key never receives
# one. Redirects are refused for the same reason.

def target [url: string]: nothing -> record {
    let found = $url | parse --regex '^(?<base>https?://[^?#]+?)(?:/(?<kind>issues|attachments/download|projects)/(?<id>[^/?#]+)(?:[/?#].*)?|/?)$'
    if ($found | is-empty) {
        error make {msg: $"Not a Redmine URL: ($url)"}
    }
    let found = $found | first
    let service = $"redmine:($found.base | str replace --regex '^https?://' '')"
    let key = ^security find-generic-password -s $service -w | complete
    if $key.exit_code != 0 {
        error make {
            msg: $"No API key in the Keychain for ($service). Register it with: security add-generic-password -s ($service) -a redmine -w"
        }
    }
    remember $found.base
    {
        base: $found.base
        kind: $found.kind
        id: $found.id
        headers: {
            X-Redmine-API-Key: ($key.stdout | str trim)
        }
    }
}

# Servers are remembered from the URLs they were reached by, so `servers` never
# has to guess whether one speaks HTTPS.
def known-servers-file []: nothing -> string {
    $env.XDG_STATE_HOME? | default ($env.HOME | path join .local state) | path join redmine servers
}

def remember [base: string] {
    let file = known-servers-file
    let known = if ($file | path exists) {
        open --raw $file | lines
    } else {
        []
    }
    if $base not-in $known {
        # A sandbox may forbid writing state; the URL given still works.
        try {
            mkdir ($file | path dirname)
            $"($base)\n" | save --append $file
        }
    }
}

def issue-target [url: string]: nothing -> record {
    let t = target $url
    if $t.kind != issues or $t.id !~ '^\d+$' {
        error make {msg: $"Not a Redmine issue URL: ($url)"}
    }
    $t | update id { into int }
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
    let t = issue-target $url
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
    if $t.kind != 'attachments/download' {
        error make {msg: $"Not a Redmine attachment URL: ($url)"}
    }
    # Decode before taking the basename so an encoded "/" cannot leave $dir;
    # the ID prefix keeps same-named attachments apart.
    let name = $url | url parse | get path | url decode | path basename
    mkdir $dir
    let dest = $dir | path join $"($t.id)-($name)"
    http get --raw --redirect-mode error --headers $t.headers $url | save --force $dest
    $dest
}

# Create an issue assigned to the current user. Given an issue URL, it becomes
# a subtask in the same project and tracker, and Redmine records it in the
# parent's history; given a project URL (…/projects/<identifier>), a top-level
# issue in that project's default tracker.
def "main create" [
    url: string
    --subject: string
    --description: string = ''
    --tracker: string # tracker name, to override the default
] {
    let t = target $url
    if ($subject | is-empty) { error make {msg: '--subject is required'} }
    let parent = match $t.kind {
        issues => (fetch-issue $t (issue-target $url).id)
        projects => null
        _ => (error make {msg: $"Not a Redmine issue or project URL: ($url)"})
    }
    let tracker_id = if $tracker != null {
        api-get $t '/trackers.json'
        | get trackers
        | where {|r| ($r.name | str lowercase) == ($tracker | str lowercase) }
        | if ($in | is-empty) {
            error make {msg: $"Unknown tracker: ($tracker)"}
        } else {
            first | get id
        }
    } else if $parent != null {
        $parent.tracker.id
    }
    let me = api-get $t '/users/current.json' | get user.id
    let fields = if $parent == null {
        {
            project_id: (api-get $t $"/projects/($t.id).json" | get project.id)
        }
    } else {
        {project_id: $parent.project.id, parent_issue_id: $parent.id}
    }
    let fields = if $tracker_id == null {
        $fields
    } else {
        $fields | insert tracker_id $tracker_id
    }
    let created = api-send $t post '/issues.json' {
        issue: ($fields | merge {
            assigned_to_id: $me
            subject: $subject
            description: $description
        })
    } | get issue
    let new_url = $"($t.base)/issues/($created.id)"
    # Without permission to manage subtasks, Redmine drops the parent and still
    # creates the issue.
    if $parent != null and $created.parent?.id? != $parent.id {
        error make {
            msg: $"Created ($new_url), but Redmine did not link it under #($parent.id)"
        }
    }
    $new_url
}

# List the Redmine servers used before, as the base URLs other commands take.
def "main servers" [] {
    let file = known-servers-file
    if ($file | path exists) {
        open --raw $file | lines | where $it != ''
    } else {
        []
    }
    | to yaml
}

# List the projects visible on a server, with the URL `create` takes.
def "main projects" [server: string] {
    let t = target $server
    api-get $t '/projects.json?limit=100'
    | get projects
    | each {|p|
        {
            name: $p.name
            parent: ($p.parent? | name-of)
            url: $"($t.base)/projects/($p.identifier)"
            description: ($p.description? | default '' | str replace --all "\r\n" "\n" | str substring --grapheme-clusters 0..199)
        }
    }
    | to yaml
}

# Search issue titles, descriptions and comments on a server, closed issues
# included.
def "main search" [server: string, ...words: string] {
    let t = target $server
    if ($words | is-empty) { error make {msg: 'Give words to search for'} }
    let q = {
        q: ($words | str join ' ')
        issues: 1
        all_words: 1
        limit: 25
    } | url build-query
    api-get $t $"/search.json?($q)"
    | get results
    | each {|r| {title: $r.title url: $r.url updated: $r.datetime} }
    | to yaml
}

# Set an issue's done ratio, in percent.
def "main progress" [url: string, percent: int, --notes: string = ''] {
    let t = issue-target $url
    if $percent < 0 or $percent > 100 { error make {msg: 'Percent must be 0 to 100'} }
    api-send $t put $"/issues/($t.id).json" {
        issue: {done_ratio: $percent, notes: $notes}
    }
    let now = fetch-issue $t $t.id | get done_ratio
    if $now != $percent {
        error make {
            msg: $"Redmine accepted the update but #($t.id) is at ($now)%; the server may derive progress from status or subtasks"
        }
    }
    $"#($t.id) is now ($now)%"
}

# Add a comment to an issue.
def "main comment" [url: string, text: string] {
    let t = issue-target $url
    api-send $t put $"/issues/($t.id).json" {
        issue: {notes: $text}
    }
    $"Commented on ($t.base)/issues/($t.id)"
}

# Change an issue's status by name, optionally with a comment.
def "main status" [url: string, name: string, --notes: string = ''] {
    let t = issue-target $url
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
