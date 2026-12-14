# Meatproxy Server room contract

**Name:** `meatproxy-engine-room` · **Current version:** 5 · **Owner:** this repository

The Server room's DevOps agent watches your servers and sites and may work on them
semi-autonomously, as far as each server allows. This document is the contract between the
agent and Meatproxy. Anything that is not in it is not agreed.

| Version | Date | Adds |
| --- | --- | --- |
| 1 | 2026-11-15 | The workspace, alerts, the ops tool with per-server autonomy, decisions, the journal, the heartbeat run. |
| 2 | 2026-11-24 | Requests: a factory's to-do for DevOps, sent by you, arrives as an alert with `kind: request` (D86). |
| 3 | 2026-12-06 | Meatproxy hands a factory's to-do for DevOps to the agent on its own (no Send to DevOps press needed), once per to-do; every decision carries a `you:` line. |
| 4 | 2026-12-06 | `action:` on a decision: your yes lets exactly that fix run once on a server that only allows diagnosing. `pin-image` and `pin-rollback`. |
| 5 | 2026-12-14 | `## Edits` on a decision: your yes makes exactly that change to a factory's own files on this Mac. |

## The workspace

The agent works in a folder that belongs to Meatproxy:
`~/Library/Application Support/Meatproxy/engine-room/`. Nothing in it is in a repository.

```
engine-room/
├── contract.yml          meatproxy-engine-room, version 1            (Meatproxy writes)
├── servers.json          your servers: name, kind, autonomy, sites,
│                         and what the last checks saw                (Meatproxy writes)
├── .claude/settings.json the agent's allowlist: the ops tool only    (Meatproxy writes)
├── alerts/               A-NNNN-<slug>.md, one per alert              (Meatproxy creates; the agent handles)
├── decisions/            D-NNNN-<slug>.md, the agent's yes/no questions (the agent creates; Meatproxy answers)
└── journal/              YYYY-MM-DD.md per run (-2, -3 …), and actions.log (Meatproxy's record of every ops action)
```

## Who writes what

| File | The agent | Meatproxy |
| --- | --- | --- |
| `contract.yml`, `servers.json`, `.claude/settings.json` | reads | writes before every run and after every check |
| `alerts/` | sets `status: handled` and writes `## Agent` | creates one file per alert, never changes it afterwards |
| `decisions/` | creates, withdraws, expires (format of the factory contract) | writes your answer into an `open` decision only |
| `journal/YYYY-MM-DD.md` | writes | reads the latest |
| `journal/actions.log` | reads | appends one line per ops action |

## Alerts: `alerts/A-NNNN-<slug>.md`

```markdown
---
id: A-0003
title: api-01 needs a look
kind: warn            # down | warn | recovered | request (v2)
subject: api-01       # a server's name, or a site's host
status: open          # open | handled
at: 2026-11-15T22:40:00+01:00
---

disk 91% full

## Agent
What the agent found and did.
```

A **request** (v2) is no failed check but work a factory needs on shared infrastructure. Meatproxy files it on
its own as soon as a factory writes a to-do with `for: devops` and the agent is on (v3), or when you press
**Send to DevOps**: its subject is the factory, `from:` names the to-do it came from, and `## Why` and `## How`
say what. The agent does what the ops tool and each server allow; anything beyond that (code in a repository, a
setting it cannot reach) becomes a question or a to-do for you with the exact steps.
Once the agent sets a request to `status: handled`, Meatproxy copies its `## Agent` text into the factory's
to-do under `## From DevOps` (a later update replaces the copy) and wakes that factory's CEO, so the factory
hears what was done.

A bad state is an alert only after two checks in a row; it alerts again only when it gets
worse, and once more when it is fine again (`recovered`).
You hear about it at once. The agent wakes for something that is **down** only when it stays down for five
minutes; one that is back sooner is never filed. When every server is down at once the agent does not wake either:
that is this Mac's connection, and it has no other way to the servers.

When the agent has used up its daily runs (or its cost cap) while a factory's request is still open, **Needs you**
says so, with **Run DevOps now**: one extra run, which the limit does not hold back.

## The ops tool

The agent reaches servers only through the ops tool, `Meatproxy --ops`; never with ssh
itself. `Meatproxy --ops list` prints the servers, what each allows, and the actions.

```
Meatproxy --ops <server> <action> [argument]
```

| Action | Kind | Runs on the server |
| --- | --- | --- |
| `status` | read | `uptime; df -h /; free -m` |
| `disk` | read | `df -h` |
| `memory` | read | `free -m` |
| `services` | read | failed units, and the running services |
| `docker` | read | `docker ps -a` (name, status, image); through the sudo rule below when the account has no Docker access |
| `logs <unit>` | read | the last 200 journal lines of a unit |
| `container-logs <name>` | read | the last 200 lines of a container; through the sudo rule below when needed |
| `restart <unit>` | safe fix | `sudo -n systemctl restart <unit>`, then its state |
| `restart-container <name>` | safe fix | `docker restart <name>` |
| `docker-prune` | safe fix | images and build cache older than 7 days |
| `journal-vacuum` | safe fix | `sudo -n journalctl --vacuum-time=7d` |
| `pin-image <stack> <image@sha256:…>` | fix (v4) | in `/var/www/<stack>/compose.yml`, the one image line pinned by digest gets the new digest; validated (`docker compose config --quiet`, `config --images` lists it) in a temporary file first, the old file kept as `compose.yml.before-<UTC time>`, the new one moved over it as root:root 0640. Restarts and deploys nothing. |
| `pin-rollback <stack>` | fix (v4) | puts the newest `compose.yml.before-…` back (validated first); the replaced file is kept as `compose.yml.rolled-back-…` |

What a server allows is set in Meatproxy per server and checked by the tool, not by the
agent:

| Autonomy | Read actions | Safe fixes |
| --- | --- | --- |
| Leave alone (`off`) | refused | refused |
| Diagnose, ask (`observe`) | yes | refused: file a decision |
| Safe fixes (`safeFixes`) | yes | yes |

**Your yes, once (v4).** A fix the tool refuses becomes a decision with `action: <server> <action> [args]`. When you
say yes, Meatproxy records exactly that action in `~/Library/Application Support/Meatproxy/ops-grants.json`, outside
the agent's workspace (its allowlist denies writing it). The ops tool then runs it once on that server, within a day,
and logs `→ exit 0 (yes on D-NNNN)`. A different argument, a second run or a server left alone (`off`) is refused.

**Your yes on a file change (v5).** The agent cannot write in a factory's project, and you never have to edit its
permissions by hand. A missing allow entry or an approved charter text becomes a yes/no question with `## Edits`: for
each change `### <full path>`, a fenced block marked `old` and one marked `new`. The card shows it as + and − lines. On
yes **Meatproxy** writes exactly that (the agent gets no write access), and the agent checks it on its next run.

- Only `.claude/settings.json`, `factory/CHARTER.md`, `factory/contract.yml`, `AGENTS.md` and `CLAUDE.md` in the folder
  of a factory in Settings; no links that lead elsewhere. Code goes through a branch and a PR.
- The old text must be there exactly once. When the file has changed since, nothing is answered or written, and the
  card says so.
- In `settings.json` only `permissions.allow` can grow, never with an entry that allows every command; `deny`, hooks
  and the rest must stay the same, and the result must be valid JSON.
- Either every file is written or none. The old files are kept in
  `~/Library/Application Support/Meatproxy/file-edits/<time>-<D-id>/`, and each file is a line in `journal/actions.log`.

The agent's own to-dos have no **Let DevOps do it**: that would only send them back to the agent.

An argument is a unit or container name (letters, digits, `@ . _ : -`, at most 80); a stack is its folder name
under `/var/www` (`a-z 0-9 - _`), and an image is `registry/path@sha256:<64 hex>`, never a tag. Anything else is
refused. The tool connects with ssh in batch mode with your own keys and agent;
it asks for no password and stores none. Every action, allowed or refused, is a line in
`journal/actions.log`.

## On the servers

The ops tool reads Docker directly when the login account may. Otherwise it uses `sudo -n` with a rule that allows
these two read commands and nothing else of Docker. The account is never put in the `docker` group: that is root
in all but name. On each server the rule is one file, `/etc/sudoers.d/meatproxy-docker-read` (mode 0440, checked
with `visudo -cf`), for the account the ops tool logs in as:

```
deploy ALL=(root) NOPASSWD: /usr/bin/docker ps -a --format *, /usr/bin/docker logs --tail 200 *
```

Check afterwards with `Meatproxy --ops <server> docker`. Installing or changing the rule is server work: it goes
through the devops repository, not through the ops tool. An account that already has passwordless sudo for
everything needs no rule (the reads work as they are); the narrow rule is for a login without it, such as a
dedicated ops account. What the agent may run stays limited by the ops tool's fixed actions either way.
`pin-image` and `pin-rollback` need passwordless sudo for `test`, `grep`, `sed`, `tee`, `mktemp`, `chown`, `chmod`,
`cp`, `mv`, `find` and `docker compose`: an account with passwordless sudo for everything has it.

## Decisions

Same format as the factory contract (`docs/contracts/factory.md`), in `decisions/`, with a `you:` line (v3): one
plain sentence that says exactly what you do ("Approve: let DevOps restart nginx on web-01", "Give DevOps a sudo
rule for …"), shown first on the card. They
appear in Needs you as the Server room's, and Meatproxy writes your answer into them. A
repair the tool refuses becomes a decision: what is wrong, the evidence, and the exact
action the agent wants to take on yes.

## Journal: `journal/YYYY-MM-DD.md`

Three sections, like a factory briefing: `## Briefing` (at most 5 items: health, what it
found, what it fixed), `## Needs you`, `## Done`.

## The run

Meatproxy starts the agent in the workspace on its heartbeat (a daily look round), when an
alert is raised, a few minutes after your answers, and on Run now. Runtime per Meatproxy's
setting: `claude -p` with the workspace's `.claude/settings.json` passed with `--settings`,
or `codex exec -s workspace-write` with network access for the ops tool. The prompt names
this contract and why it woke. The run ends with the journal written and each alert it
looked at handled.
