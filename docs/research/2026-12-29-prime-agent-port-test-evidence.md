# Preuves complémentaires — port Claude plugins -> prime-agent 0.10.10

Source exact : /tmp/prime-agent-0.10.10-src (tag v0.10.10).

## Chargement natif validé
- `prime-agent skills --json` avec un symlink projet `.prime/agent/skills -> /nix/store/kdywm9723rbaxg9gwx2zlfvacw1rpk4a-source/skills` charge les 15 skills Superpowers comme actifs.
- `PRIME_AGENT_CODING_AGENT_DIR=/tmp/prime-port-probe/agent prime-agent prompt --json` confirme que `AGENTS.md` global et `APPEND_SYSTEM.md` global sont injectés. Ce dernier produit le segment `appended-prompt`.
- Chemins : `~/.prime/agent/skills`, `~/.prime/agent/prompts`, `~/.prime/agent/AGENTS.md`, `~/.prime/agent/APPEND_SYSTEM.md`.
- Preuves code : `crates/pa-core/src/resources/mod.rs:37-67,324-352`, `crates/pa-core/src/prompts/system_prompt.rs:247-253`, `crates/pa-core/src/skills/prompt_templates.rs`.
- Les capability packages ne gèrent que skills/prompts/themes (`packages/resolve/mod.rs:20-26`). Les packages dans les settings projet sont inertes (`settings/manager.rs:124-134`). Ne pas gérer les settings mutable globaux depuis home-manager.

## Limites
- Pas de hooks Claude SessionStart/PreToolUse/PostToolUse/Stop/UserPromptSubmit, pas d'agents Claude, pas de chargement des extensions Pi, pas de `.mcp.json` de plugin dans les capability packages.
- Prompt templates : `description`, `argument-hint`, `$ARGUMENTS` etc. fonctionne ; `allowed-tools` est ignoré et les `!`.../```!` ne sont pas exécutés par `load_template_from_file`/`expand_prompt_template`.
- Les skills Python globaux avec pyproject sont importés/installés dans le kernel ; les skills projet sont dégradés en markdown (`resources/mod.rs:179-199`). Prime Agent n'est pas un sandbox.

## Superpowers
- Les 15 skills se chargent sans patch, mais le bootstrap n'est pas injecté par le seul symlink.
- Il faut une mapping `prime-agent-tools.md` et l'injecter avec `APPEND_SYSTEM.md`.
- Les corps utilisent des noms `superpowers:foo` (55 occurrences relevées). Le parser Prime `/skill:` n'accepte que alphanumérique, `-`, `_` (`pa-types/src/skill_blocks.rs`, fonction `skill_references`). La mapping doit traduire `superpowers:foo` vers `/skill:foo` ou la lecture de `skills/foo/SKILL.md` ; ne pas supposer que les noms avec deux-points fonctionnent.
- Le guide upstream `docs/porting-to-a-new-harness.md` décrit précisément ce type de port.

## Hugging Face — test naïf
- Symlink de toute la racine HF dans les skills : 28 lignes découvertes, 23 actives et 5 shadowed.
- Surtout, les versions `mcp-skills/review/legacy/*` gagnent et shadowent les versions PTC. Il faut donc curer les répertoires, pas linker toute la racine.
- 18 skills sous `skills/`, 23 noms uniques au total, 28 fichiers avec doublons legacy/PTC/review.
- La connexion MCP Hugging Face actuelle n'expose que 6 outils : `hf_whoami`, `hub_repo_details`, `hf_fs`, `dynamic_space`, `hfnlweb`, `gr1_z_image_turbo_generate`.
- Les skills Jobs/Sandbox/Spaces attendent notamment `hf_job_run`, `hf_sandbox_*`, `hf_repo_create`, `hf_repo_write_files`, absents de la connexion actuelle. Réauthentification/scopes ou réécriture CLI nécessaire.
- `hf` CLI est absent du PATH actuel (`hf: command not found`).
- Le settings Prime actuel a déjà le MCP Hugging Face avec scopes `openid profile read-mcp read-repos`.

## GitHub / code-review
- L'outil Claude `mcp__github_inline_comment__create_inline_comment` n'existe pas dans la connexion Prime GitHub actuelle.
- Outils disponibles utiles : `pull_request_review_write` (create/submit_pending), `add_comment_to_pending_review` (commentaires de ligne), `add_issue_comment`.
- Il faut réécrire le workflow de publication des commentaires et le tester ; pas seulement changer le nom d'un outil.

## Dépôt
- Aucun fichier du dépôt ne mentionne prime-agent actuellement ; home-manager upstream locked ne contient aucun module prime-agent. Il faudra un module local ou des `home.file` explicites, et éventuellement déclarer aussi le paquet prime-agent.
- Ne pas modifier `~/.prime/agent/settings.json` ou `harness/harness_state.json` de façon déclarative : ce sont des états mutés par le runtime.
