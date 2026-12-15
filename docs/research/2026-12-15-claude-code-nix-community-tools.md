# Community tools for Claude Code on NixOS, and guards against agent rabbit holes

Research done on 2026-12-15, at the user's request, by a research agent of the Claude Code plugins session. It is a
survey for later decisions, not part of the plugins plan. Part 1 covers Claude Code on NixOS; Part 2, at the end,
covers guards that keep agents from going down rabbit holes.

# Part 1: Claude Code on NixOS

Baseline, not counted as findings: the sadjow/claude-code-nix flake, home-manager's `programs.claude-code` module, the
official Anthropic marketplace (anthropics/claude-plugins-official), superpowers and huggingface/skills.

How it was checked: every project below was opened, its page or its README. Star counts and dates come from the
GitHub API on 2026-12-15. "Last commit" is the newest commit on the default branch; "last push" is the API's
`pushed_at`, used where the commit was not asked. Nothing was installed, cloned or run.

## Four facts that change how to read the findings

- The official Anthropic marketplace has nothing for Nix: its `marketplace.json` on main lists 316 plugins, and none
  mentions "nix", so it has no Nix language-server plugin either. Control: the same file matched "lsp" in 13 plugins.
- khaneliman maintains home-manager's `programs.claude-code` module (its file declares `meta.maintainers =
  khaneliman`), and publishes a Nix plugin (category 1).
- The home-manager module already has an `lspServers` option, and an `enableMcpIntegration` option that reads
  home-manager's `programs.mcp` module. Several community projects build on these two options.
- Both the nixpkgs `claude-code` package and sadjow's `package.nix` put bubblewrap and socat on PATH, which Claude
  Code's built-in sandbox needs. So the sandboxes of category 4 are an extra layer, not a requirement.

## 1. Plugins and skills for Nix work

- **nix-toolkit**, in khaneliman's khanelinix repository: https://github.com/khaneliman/khanelinix (folder
  `modules/common/ai-tools/skills/nix-toolkit`).
  - One skill for writing Nix and NixOS, nix-darwin and home-manager modules, overlays and flakes; also reviewing
    Nix, debugging builds, tracing why an option has its value, closure and dependency analysis, flake input updates,
    nixpkgs maintenance, evaluation performance, and removing import-from-derivation.
  - 346 stars, last push 2026-12-14; the skill last changed 2026-11-20. Marketplace `khanelinix-ai-tools`, from the
    repository's `.claude-plugin/marketplace.json`.
  - A complement; declarable through the home-manager module's `marketplaces` and `plugins` options.
- **nix-skills**: https://github.com/olafkfreund/nix-skills
  - Ten skills drawn from the upstream manuals: the Nix language, home-manager, nix-darwin, NixOS operations, nixpkgs
    packaging, the NixOS wiki, devenv, microvm.nix, Nix workflow, choosing and sandboxing coding agents.
  - Ships a home-manager module (`programs.nix-skills` with `agents = [ "claude" ]`).
  - Announced on NixOS Discourse in September 2026 (https://discourse.nixos.org/t/nixos-and-nix-skill-for-llms/80199),
    where experienced Nix users gave critical feedback.
  - 34 stars, last commit 2026-09-24, last push 2026-12-14. A complement.
- **nixos-ai-skill**: https://github.com/marceloeatworld/nixos-ai-skill
  - A SKILL.md routing table over reference files that a GitHub workflow rebuilds daily from nix.dev, the NixOS
    manual, nix-pills and the release wiki. No home-manager or nix-darwin. Installed by git clone or a curl script;
    no Nix install described.
  - 38 stars, last commit 2026-12-15. A complement.
- **nixos-management-skill**: https://github.com/michalzubkowicz/nixos-management-skill
  - Operations: rebuilds, flakes, modules, remote deployment, disko, impermanence, LUKS remote unlock, monitoring, and
    a list of anti-patterns. Targets NixOS 26.05; installs from a plugin marketplace.
  - 72 stars, last commit 2026-07-18. A complement.
- **claude-code-lsps**, which includes a nixd plugin: https://github.com/boostvolt/claude-code-lsps
  - Gives Claude Code the nixd language server through a plugin. Each plugin tries to auto-install its server on first
    use; on NixOS, provide nixd declaratively instead, or use home-manager's `lspServers` option (not tested whether
    the two behave the same).
  - 196 stars, last commit 2026-10-06. A complement; overlaps home-manager's `lspServers`.

## 2. MCP servers for Nix

- **MCP-NixOS**: https://github.com/utensils/mcp-nixos
  - Two tools, `nix` and `nix_versions`: search and show NixOS packages and options, home-manager, nix-darwin,
    Nixvim, flakes and FlakeHub, Noogle, the wiki and nix.dev, NixHub version history, binary cache status, and local
    flake inputs.
  - Packaged in nixpkgs as `mcp-nixos` (checked on master); listed in awesome-nix.
  - 906 stars, last commit 2026-12-11, PyPI release 3.1.2 on 2026-12-10. A complement, and the community standard.
- **mcp-nix**: https://github.com/felixdorn/mcp-nix
  - Nine tools: nixpkgs search and derivation source; options of NixOS, home-manager, nix-darwin, Nixvim,
    impermanence, microvm.nix, sops-nix, disko and nixos-hardware; Noogle and NixHub. Tools can be excluded.
  - 7 stars, release 0.5.0 on 2026-11-09 (also the last commit). An alternative overlapping MCP-NixOS, deeper into
    source and option sets.
- **nix-agent**: https://github.com/JEFF7712/nix-agent
  - An MCP server plus two skills to operate on one's own NixOS configuration (build, diff, switch, generations, eval,
    locate, check), with a NixOS module.
  - Caution: its guided installer turns on passwordless sudo so the agent can activate a configuration, against the
    user's rule (no sudo by the agent; the user runs the switch). The manual install leaves sudoers alone.
  - 34 stars, last commit 2026-12-04. A complement, to use carefully.
- **devenv's MCP server**: https://devenv.sh/mcp/ (`devenv mcp`, tools `search_packages` and `search_options`). Only
  relevant with devenv. cachix/devenv: 7,893 stars, last push 2026-12-15.
- **rime**: https://github.com/lukasl-dev/rime
  - Rust server: evaluates expressions, fetches build logs, explains why one package depends on another, inspects
    flakes, searches home-manager options.
  - 20 stars, last push 2026-01-03: nearly a year idle, close to unmaintained.

## 3. Nix packaging of MCP servers, plugins and skills

- **mcp-servers-nix**: https://github.com/natsukium/mcp-servers-nix
  - A framework plus about 30 packaged servers (nixos, github, git, filesystem, fetch, playwright, serena, context7,
    memory…). Credentials come from `envFile` or `passwordCommand`, not the Nix store.
  - Plugs into home-manager through `programs.mcp.servers`, which `programs.claude-code` reads with
    `enableMcpIntegration`; also devenv and flake-parts.
  - 322 stars, last commit 2026-12-15. A complement.
- **rigup.nix**: https://github.com/YPares/rigup.nix
  - Packages skills with the tools they need as parametrised Nix modules ("riglets"), and launches Claude Code with a
    generated configuration (`rigup run`).
  - 100 stars, last commit 2026-12-14. An alternative way to assemble skills.
- **mics-skills**: https://github.com/Mic92/mics-skills
  - Ten CLI tools, each with its skill, as flake outputs; a home-manager module (`programs.mics-skills`) links the
    skills into `~/.claude/skills`. Not about Nix; an example of skills packaged as derivations.
  - 29 stars, last commit 2026-12-01.
- **agent-pkgs**: https://github.com/agent-stacks/agent-pkgs
  - Builds each plugin as a derivation (`buildAgentPlugin`) and combines plugins into stacks (`mkAgentStack`); a Hydra
    binary cache.
  - 11 stars, last push 2026-12-15. Young.
- Small home-manager modules for one person's setup, each overlapping `programs.claude-code`:
  - harnix (https://github.com/tienedev/harnix): 4 stars, last push 2026-12-15; plugins pinned in a registry file, MCP
    secrets read at activation.
  - nix-claude-code (https://github.com/jpe-nix/nix-claude-code, formerly dryvist/nix-claude-code): 3 stars, last
    push 2026-12-12; its own `programs.claude` namespace, 17 marketplaces as flake inputs.
- Dead: roman/mcps.nix (archived 2026-11-20); cameronfyfe/nix-mcp-servers (last push 2025-04-09);
  kissgyorgy/coding-agents (archived).

## 4. Sandboxing, permissions and profiles

- **agent-sandbox.nix**: https://github.com/archie-judd/agent-sandbox.nix
  - `mkSandbox` wraps any agent in bubblewrap: only declared packages on PATH, the project folder read-write, `$HOME`
    masked. An optional proxy filters network access by domain and HTTP method. Credentials can be injected so the
    agent never sees them; Nix daemon access off unless allowed.
  - A Claude template; installed with `home.packages`; listed in awesome-nix.
  - 231 stars, release 6.1.5 on 2026-12-14. A complement.
- **jailed-agents**: https://github.com/andersonjoseph/jailed-agents
  - bubblewrap jails built with jail.nix, with a ready-made `jailed-claude-code`.
  - 140 stars, last commit 2026-12-14. A complement.
- **claudebox**: https://github.com/numtide/claudebox
  - A bubblewrap wrapper that hides `$HOME` except `~/.claude` and runs Claude Code with its permission checks
    switched off. Its README says it is "not a security boundary".
  - 62 stars, last commit 2026-10-13.
- **bubblebox**: https://github.com/nix-tools/bubblebox
  - Generalises claudebox to any agent, with named mount profiles declared in Nix.
  - 40 stars, last commit 2026-11-16.
- **agent-vm**: https://github.com/nix-gizmos/agent-vm
  - Disposable NixOS microVMs on QEMU/KVM. Outbound traffic can be sealed through a host proxy that holds the API key
    and enforces a request and token budget. Full credential protection only with an API key, not an OAuth login.
  - 21 stars, v0.16.0, last commit 2026-12-15.
- **nix-agents** (multiple profiles): https://github.com/conao3/nix-agents
  - A home-manager module making wrappers such as `claude.work`, each with its own `CLAUDE_CONFIG_DIR`; MCP servers
    declared once.
  - 0 stars, 22 commits, last push 2026-12-14. Young.
- Young, no stars: nixos-claude (https://github.com/NiklasGollenstede/nixos-claude), a system-wide NixOS module with
  managed settings and a sandbox for every shell call, 2 commits; claude-code-nix-sandbox
  (https://github.com/jhhuh/claude-code-nix-sandbox), bubblewrap, nspawn and VM backends with NixOS modules, 2 stars,
  "unstable" by its README.

## 5. Other flakes that package Claude Code and related tools

- **llm-agents.nix**: https://github.com/numtide/llm-agents.nix (formerly numtide/nix-ai-tools)
  - Dozens of agents. For Claude Code: claude-code, claude-desktop, claude-agent-acp, claude-code-router, ccusage,
    ccstatusline, claudebox; sandboxes such as nono, fence and sandbox-runtime; other agents such as codex,
    gemini-cli and opencode. Updated daily, cache at cache.numtide.com, an overlay.
  - sadjow's README says both ship the same upstream binary, and that sadjow's flake was first in 49 of 55 releases,
    by about 2 hours.
  - 2,403 stars, last push 2026-12-14. Overlaps sadjow for Claude Code; a complement for the other tools.
- **nix-claude-code**: https://github.com/ryoppippi/nix-claude-code
  - Checks hourly for releases: an overlay, a minimal variant, one attribute per version, "latest" and "stable"
    aliases, a Cachix cache.
  - 75 stars, last commit 2026-12-14 ("update claude to 2.1.347"). A direct alternative to sadjow.
- nixpkgs' `claude-code` also exists on master, updated more slowly.

## 6. Other

- **devenv's Claude Code integration**: https://devenv.sh/integrations/claude-code/ — `claude.code.enable` plus
  per-project hooks, commands, agents, skills and `mcpServers` (generates `.mcp.json`); with git-hooks, Claude runs
  pre-commit on each file it edits.
- **nix-agent-wire**: https://github.com/srid/nix-agent-wire — links a folder of agents, commands, skills and MCP
  definitions into home-manager. 13 stars, last push 2026-04-15. Overlaps the home-manager module.
- **plugin-nixos**: https://github.com/soonlysoul/plugin-nixos — a plugin written in French: moves the configuration
  out of `/etc/nixos` into git, proves an option before writing it, stops at the command the user runs; a guard
  refuses activation, imperative installs and deleting generations. 0 stars, created 2026-10-19, last push
  2026-12-15. Unproven.
- NixOS Discourse threads: "Coding Agent workflow for NixOS", April to August 2026
  (https://discourse.nixos.org/t/coding-agent-workflow-for-nixos/76873); "Claude Code and security isolation",
  October to November 2025 (https://discourse.nixos.org/t/claude-code-and-security-isolation/71543). No NixOS wiki
  page for Claude Code (404).

## Top five for this setup, by the research agent

1. MCP-NixOS: in nixpkgs, so declarable in `programs.claude-code.mcpServers` without uvx; exact option and package
   lookups for NixOS and home-manager, fewer invented options.
2. khaneliman's nix-toolkit: by the maintainer of the home-manager module in use, declarable through its
   `marketplaces` and `plugins` options; module authoring, build debugging, option tracing.
3. olafkfreund/nix-skills: skills from the upstream manuals, home-manager and nix-darwin included, installed by a
   home-manager module.
4. mcp-servers-nix: pinned MCP servers, credentials out of the store, through `programs.mcp` and
   `enableMcpIntegration`.
5. agent-sandbox.nix: the most active declarative sandbox, through `home.packages`; a hidden `$HOME` and domain
   filtering on top of the built-in sandbox.

Also worth knowing: home-manager's `lspServers` option with nixd, for a Nix language server without an imperative
plugin install; and llm-agents.nix for ccusage or other agents from one cached flake.

# Part 2: Guards against agents going down rabbit holes

Sources: Anthropic's docs and the Claude Code CHANGELOG, and each project's page, opened on 2026-12-15.

## The baseline: "You should know" (cc-plugin-you-should-know)

Built into Claude Code, and enabled in the user's settings. Sources: https://code.claude.com/docs/en/interactive-mode.md
(section "You should know suggestions"), https://code.claude.com/docs/en/plugins/mods/overview.md, the CHANGELOG.

- What it watches, in the docs' words: it "looks for one thing you should know but might have missed, such as a
  tradeoff Claude chose without calling it out or a result that may be off". A side agent "rereads the conversation
  from time to time as Claude works through a longer task" (no step count in Anthropic's text). It is a separate
  request to the same model, with no tools: it "can't read files, run commands, or change what Claude does".
- Subagents: the docs never mention them. Each check sends "what's already in Claude's context, meaning the
  conversation so far with its tool results", so it sees a subagent only through the report it hands back (an
  inference from the wording, not a statement in the docs).
- Drift, loops, budgets: not built for these; nothing in the docs or changelog mentions loop detection, drift from
  the task, or time or tool-call budgets. Its notes go to the user only: "The main agent doesn't see a note unless
  you send it" (the "Chat in main session" choice).
- History: added in 2.1.287; 2.1.288 notes say "we", "the main agent" or "you"; 2.1.290 follows the language setting;
  2.1.333 lets an earlier session's topic come back in other words; 2.1.340 asks why a note was dismissed one time in
  five; 2.1.341 shows notes less often.
- Practical: off by default; needs a direct connection to the Claude API with feature flags, and `DISABLE_TELEMETRY`
  hides it; each check bills several thousand tokens; `CLAUDE_CODE_YOU_SHOULD_KNOW_DEBUG=1` shows the checks. Its
  source is not public (the public mods folder, https://github.com/anthropics/claude-code/tree/main/mods, holds
  agents-md, diff, easel, hipaa-default, privacy, sec-default and telemetry).
- Accessibility: the note appears above the prompt, and "Dismissed." clears after 20 seconds; whether Orca announces
  either was not tested.

## Built-in controls (Anthropic docs; declarable through settings, agents and hooks)

- `maxTurns` on a subagent (https://code.claude.com/docs/en/sub-agents.md): a hard limit on turns per subagent; past
  it, the output comes back marked partial (v2.1.246 and later) and can be resumed. The most direct guard against a
  subagent's rabbit hole.
- Hooks inside subagents (https://code.claude.com/docs/en/hooks.md):
  - PreToolUse and PostToolUse fire inside subagents, with `agent_id` and `agent_type`: a command hook can count tool
    calls per agent and deny calls past a budget.
  - SubagentStop receives `agent_transcript_path` and `last_assistant_message`: a "prompt" hook (one model turn) or an
    "agent" hook (experimental, reads files) can judge whether the subagent kept to its brief.
  - Stop and SubagentStop hooks can return `additionalContext` as feedback. Hooks can keep a turn going at most 8
    times in a row (`CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` raises it).
  - No ready-made hook does this; it would have to be written.
- `/goal` (https://code.claude.com/docs/en/goal.md): after each turn, the small fast model judges the goal met, not
  yet met, or impossible; a turn or time limit can be added ("or stop after 20 turns"). It stops if Claude answers for
  several turns without tools. While subagents or background commands run, it checks in after 30 minutes, then backs
  off, asking Claude to read their output and fix or stop stuck ones. `/goal` with no argument shows turns, tokens
  and the evaluator's last reason. It mainly keeps work going; these guards are side features.
- Mods (https://code.claude.com/docs/en/plugins/mods/events.md): `turn.start`, `turn.step` and `turn.complete` fire
  for subagents too, with `e.agentId` (v2.1.299 and later); a mod can hold a tool call while it asks the user, and can
  call a model. The official way to build a side agent that watches subagents and tells the user; none ships today.
- Advisor (https://code.claude.com/docs/en/advisor.md), experimental: Claude consults a stronger model, among other
  times "when stuck on a recurring error"; subagents inherit it. Claude decides when; it advises the agent, not the
  user; the calls cannot be capped or forced.
- Headless limits: `--max-turns` and `--max-budget-usd` (since 2.1.217 the budget also halts background subagents);
  subagent nesting is capped at 5 levels (2.1.181).

## Community tools

- **tracon**: https://github.com/phalladar/tracon — 4 stars, release 0.3.0 (last commit) on 2026-10-17.
  - Reads the transcripts of the lead session and of every subagent, without hooks. Flags a call open 45 seconds
    (usually a permission prompt), 5 minutes idle, 20 minutes without a file change, the same call 3 times in a row,
    errors, edits to files the brief never named, and file collisions between agents.
  - An optional Haiku judge (about $0.001 per check, $1 budget per run, at most every 3 minutes per agent) labels each
    agent on track, drifting, stuck or unclear.
  - Notifies with notify-send on Linux; its interfaces (a terminal UI and a web view) are visual; it can send a
    drafted nudge to the lead session, and is otherwise read-only.
  - A Python 3.12 tool installed with uv or pipx: would need packaging as a Nix derivation.
  - The closest match to the request: it covers what "You should know" does not (subagents, drift, stalls).
- **claude-bumper-lanes**: https://github.com/kylesnowschwartz/claude-bumper-lanes — 36 stars, last commit
  2026-08-30. A budget on how much code changes since the last review (default 600 points, roughly lines added);
  warns at 70% and 90%, then a Stop hook blocks Claude until the user reviews and commits, or resets. Plugin
  marketplace install, needs Go. Its README does not say whether it covers subagents.
- **claude-watchdog**: https://github.com/Temikus/claude-watchdog — 13 stars, v0.22.1 on 2026-12-11. When a turn
  ends, a Stop hook runs an analysis subagent comparing the user's requests with the git diff: goals, detours and
  repeated failures, unverified claims, ignored instructions; gives the user 1 to 3 follow-ups. Skips subagents' own
  stops. An after-the-fact complement.
- **loopguard**: https://github.com/ruslanlap/loopguard — 3 stars, last commit 2026-12-03. A dependency-free Python
  watcher of one JSONL transcript: the same tool and arguments 3 times in the last 20 calls, back-and-forth patterns,
  the same failing command, 300 seconds idle. Alerts only through Telegram; cannot stop the agent; no subagents.
- **claudewatch**: https://github.com/blackwell-systems/claudewatch — 10 stars, last commit 2026-03-06 (9 months
  quiet). Hooks warn Claude after 3 or more consecutive failures, or 8 reads in a row with no write; 29 MCP tools.
  Alerts go to Claude, not the user.
- **agent-mission-control**: https://github.com/long-run-labs/agent-mission-control — 0 stars; last commit 2026-10-28
  ("the paid kit is no longer sold"). Hooks cap tool calls, minutes and automatic continues, then refuse every tool
  call and tell the agent to wrap up; risky commands wait for approval. Subagents not mentioned.
- **retro-skill**: https://github.com/nyunyunyunyu/retro-skill — 0 stars, last push 2026-12-10. Hook-driven hourly
  retrospectives and stall reminders, to the agent.
- **rabbit-hole skill**: https://github.com/ROM-Cloudia/rabbit-hole — 0 stars, last push 2026-08-11. Scores each tool
  call against the task's keywords and reports drift after 8 off-task calls in a row; run by hand. Crude.
- **ralph-claude-code**: https://github.com/frankbria/ralph-claude-code — 9,750 stars, last push 2026-12-15. A circuit
  breaker after 3 loops without file changes or 5 with the same error, and 100 calls per hour by default; only for its
  own autonomous loop runner, not ordinary sessions.
- Visual dashboards such as https://github.com/hoangsonww/Claude-Code-Agent-Monitor (1,258 stars) show subagents but
  do not flag drift; visual, probably a poor fit for a screen reader (not tested).

## Top picks for Part 2, by the research agent

1. Subagent `maxTurns` plus a PreToolUse budget hook and a SubagentStop prompt hook: official, declarable through the
   home-manager settings, and the only option covering subagents without third-party code.
2. tracon: the only ready-made watcher judging drift per subagent and telling the user, through notify-send (whether
   Orca announces it is untested). Needs packaging as a Nix derivation.
3. claude-bumper-lanes: a hard, measurable limit on how much a session changes before a review.
4. claude-watchdog: a critique at the end of each turn naming detours and unverified claims.
5. `/goal` with a turn limit, for long runs: progress status, stops when nothing happens, check-ins on stuck
   background subagents.
