# Revue des mécanismes d’extension de prime-agent 0.10.10

Date : 2026-12-29  
Mission : lecture seule, réutilisation de plugins Claude Code  
Rapport écrit uniquement dans `/tmp/prime-agent-extension-review.md` ; aucun fichier du projet n’a été modifié.

## 1. Périmètre et méthode

Racines absolues utilisées dans les citations :

- `SRC` = `/tmp/prime-agent-0.10.10-src` — source exact du tag `v0.10.10`.
- `SHARE` = `/nix/store/fy4klviq77qxz1l3y6m396qivx3qx90h-prime-agent-0.10.10/share/prime-agent` — fichiers installés.
- `CLAUDE` = `/home/francois/.claude/skills` — plugins actuellement liés par home-manager.
- `DOTHOME` = `/home/francois/Devel/nix/dothome` — configuration home-manager.

La dérivation Nix installed declares `pname = "prime-agent"`, `version = "0.10.10"` et le source `fetchFromGitHub` du tag correspondant : `/nix/store/nipzl6lqjvrpr3kvz9fjrm8ygmnjad45-source/packages/prime-agent/package.nix:15-24`. Les fichiers `README.md`, les 36 fichiers comparés de `prime-agent-runtime` et les 55 fichiers comparés de `skills/` sont octet pour octet identiques entre `SHARE` et `SRC`. Les références `SRC` ci-dessous décrivent donc bien la version installée.

Une recherche négative a porté sur 1 635 fichiers `.rs`, `.py`, `.md`, `.toml` et `.json` de `SRC`, hors `vendor/`. Elle n’a trouvé aucune occurrence de `PreToolUse`, `PostToolUse`, `UserPromptSubmit`, `SessionEnd`, `PreCompact`, `SubagentStop`, `plugin.json`, `marketplace.json`, `CLAUDE_PLUGIN_ROOT`, `.claude-plugin`, `hooks/hooks.json`, `outputStyle`, `output-style`, `output_style`, `rust-analyzer`, `language_server`, `language server`, `.mcp.json`, `.claude/commands`, `.claude/agents` ou `.claude/output-styles`. Cette recherche, complétée par les énumérations de ressources du code, fonde les conclusions « absent » ci-dessous. Elle ne dit pas qu’une adaptation externe est impossible.

### Légende

- **Natif** : prime-agent charge ou exécute directement le mécanisme.
- **Adaptation** : le capacité existe, mais le contenu ou le manifeste Claude doit être converti.
- **Absent** : aucun chargeur natif correspondant n’a été trouvé dans cette version.
- **Complexité** : faible = principalement copie/liens ; moyen = conversion et tests ; élevé = réécriture de workflows ou plusieurs prérequis ; très élevé = mécanisme natif manquant.

## 2. Conclusions en une table

| Mécanisme Claude Code | Support de prime-agent 0.10.10 | Réutilisation | Complexité |
|---|---|---|---|
| Manifeste `.claude-plugin/plugin.json`, marketplace | **Absent.** Les capability packages Prime sont un système différent, limité à skills/prompts/themes. | Reconstruire l’installation ; ne pas pointer Prime sur le manifeste Claude. | Moyen |
| Skills Markdown `SKILL.md` | **Natif pour le format Agent Skills**, pas pour le packaging du plugin. | Copier/lier les répertoires de skills individuels dans `.prime/agent/skills` ou les fournir par package utilisateur. Sélection nécessaire en cas de doublons. | Faible à moyen |
| Skills Python | **Natif pour le contrat Prime `pyproject.toml` + `src/<import>/__init__.py`**, pas pour les scripts Claude quelconques. | Convertir en skill Python Prime ; fournir les dépendances. Les skills projet sont dégradés en Markdown. | Moyen |
| Commandes slash Markdown | **Natif sous le nom “prompt templates”**, avec une arborescence différente. | Convertir vers `.prime/agent/prompts/*.md`. `$ARGUMENTS` etc. marchent ; `allowed-tools` et les blocs shell ne sont pas exécutés. | Moyen |
| Hooks SessionStart/PreToolUse/PostToolUse/Stop/UserPromptSubmit | **Absent comme système général de hooks.** | Cas particuliers à réécrire : contexte via `AGENTS.md`/`APPEND_SYSTEM.md`, gates autonomes, heartbeat, wrapper externe ou contribution Prime. | Élevé à très élevé |
| Agents/subagents Markdown | **Runtime de subagents natif ; chargement des fichiers `.claude/agents` absent.** | Transformer le corps en prompt `rlm.spawn`, éventuellement en spec de harness ; mapper modèles et outils. | Moyen à élevé |
| Output styles | **Absent comme catégorie.** | Réutiliser le texte dans `APPEND_SYSTEM.md` ou `--append-system-prompt` ; version à la demande via skill/prompt template. | Faible à moyen |
| MCP | **Natif HTTP et stdio**, configuration utilisateur/globale. | Traduire chaque entrée `.mcp.json` vers `mcpServers` ou `prime-agent mcp add`. Pas de chargement automatique du `.mcp.json` du plugin. | Moyen, mais élevé si les outils requis sont absents |
| LSP | **Absent.** | Exposer un serveur LSP via un adaptateur MCP ou une skill Python ; aucune réutilisation directe du plugin LSP. | Élevé |
| Données persistantes du plugin | **Stores Prime natifs, format Claude absent.** | Déplacer les données vers les ressources de skill, un stockage applicatif dédié ou l’API du continual harness ; réécrire les chemins. | Moyen |
| `CLAUDE.md` comme contexte | **Natif**, avec `AGENTS.md` et variantes de casse. | Réutilisation directe du fichier de contexte, sans réutiliser les autres composants du plugin. | Faible |

**Attention au vocabulaire** : `/plugins` et `mcp.list_plugins` parcourent un catalogue de services MCP, pas les plugins Claude Code (`SRC/crates/pa-types/src/slash_commands.rs:68-70` ; `SRC/prime-agent-runtime/src/rlm/mcp.py:1-12`).

## 3. Preuves par mécanisme

### 3.1 Chargement des skills Markdown et Python

Le format est bien natif :

- La documentation installée dit que seul `name`/`description` entre au démarrage, que le corps est chargé à la demande et que Prime suit Agent Skills : `SHARE/skills/skill-creator/SKILL.md:8-15`.
- Les emplacements documentés sont projet `.prime/agent/skills/<name>`, global `~/.prime/agent/skills/<name>` et package : `SHARE/skills/skill-creator/SKILL.md:19-27`.
- Le code détecte Python uniquement avec `pyproject.toml` et `src/<import_name>/__init__.py` : `SRC/crates/pa-core/src/skills/discovery.rs:22-65`.
- `name` et `description` sont lus dans le frontmatter ; une description vide empêche le chargement : `SRC/crates/pa-core/src/skills/discovery.rs:67-157`.
- La découverte récursive s’arrête à un répertoire contenant `SKILL.md`, ignore les répertoires cachés et `node_modules` : `SRC/crates/pa-core/src/skills/discovery.rs:278-360`.
- L’inventaire initial ne contient que métadonnées/type/localisation ; le corps est expansé lors de `/skill:<name>` : `SRC/crates/pa-core/src/skills/mod.rs:206-246` et `:258-319`.
- `.agents/skills` est aussi découvert chez l’utilisateur et dans les ancêtres du projet : `SRC/crates/pa-core/src/packages/resolve/auto.rs:51-59,76-119` et `SRC/crates/pa-core/src/packages/resolve/discovery.rs:420-439`.

Limites importantes :

1. **Un skill actif n’est pas nécessairement exécutable.** Ses scripts, dépendances, outils et instructions peuvent viser Claude.
2. **Le code Python projet n’est pas exécuté au démarrage.** Il est volontairement dégradé en Markdown : `SRC/crates/pa-core/src/resources/mod.rs:179-199`.
3. Le contrat Python global est documenté dans `SHARE/skills/skill-creator/references/python-skills.md:3-14,80-93,115-122`.
4. Dans le paquet Nix actuel, le wrapper fixe `PRIME_AGENT_KERNEL_PYTHON` : `/nix/store/nipzl6lqjvrpr3kvz9fjrm8ygmnjad45-source/packages/prime-agent/package.nix:76-78`. Avec ce override, Prime vérifie les imports et avertit au lieu d’installer les skills manquants : `SRC/crates/pa-core/src/kernel/bootstrap/mod.rs:190-237`. Les dépendances Python supplémentaires doivent donc être fournies par l’environnement Nix. Le bootstrap lie néanmoins chaque import au source sélectionné : `SRC/crates/pa-core/src/kernel/bootstrap/runtime_code.rs:147-159`.
5. `allowed-tools` est mentionné comme expérimental dans la documentation (`SHARE/skills/skill-creator/SKILL.md:50-60`), mais le chargeur Rust ne lit que notamment `name`, `description` et `disable-model-invocation` (`SRC/crates/pa-core/src/skills/discovery.rs:99-155`). Il ne faut pas compter sur une préapprobation Claude.

### 3.2 Capability packages : pas des plugins Claude

L’énumération des ressources d’un package est exhaustive : `Skills`, `Prompts`, `Themes` seulement (`SRC/crates/pa-core/src/packages/resolve/mod.rs:20-32`). Les répertoires conventionnels portent les mêmes trois noms (`:269-274`). Le manifeste lu est la clé **`pi`** dans `package.json`, avec `skills`, `prompts`, `themes` : `SRC/crates/pa-core/src/packages/resolve/discovery.rs:358-376`. La collecte par défaut est limitée à ces ressources : `SRC/crates/pa-core/src/packages/resolve/collect.rs:45-75`.

Conséquences :

- pas de hooks, agents Markdown, output styles, LSP, MCP ou données arbitraires dans un capability package ;
- pas de lecture de `.claude-plugin/plugin.json`, de marketplace ou de `${CLAUDE_PLUGIN_ROOT}` ;
- `piConfig` dans le `package.json` installé sert à nommer le répertoire de configuration, pas à déclarer un plugin Claude (`SHARE/package.json:1-7`).

Surtout, **les packages dans les settings projet sont inertes** : ils restent seulement disponibles pour une suppression explicite et ne participent ni à la résolution de session ni aux updates (`SRC/crates/pa-core/src/settings/manager.rs:124-134`). Le CLI refuse également `package install --local` (`SRC/crates/pa-cli/src/package_command.rs:518-523`). Il ne faut donc pas fonder l’architecture Nix sur un `packages` du settings projet.

### 3.3 Commandes slash → prompt templates

Support natif prouvé :

- Chargement depuis `agentDir/prompts`, `cwd/.prime/agent/prompts` et chemins explicites : `SRC/crates/pa-core/src/skills/prompt_templates.rs:243-313`.
- Expansion de `/name args...` : `:316-327`.
- Substitution de `$1`, `$@`, `$ARGUMENTS` et `${@:N:L}` : `:57-130`.
- Seuls `description` et `argument-hint` sont lus dans le frontmatter ; le corps est conservé comme texte : `:146-184`.
- L’admission applique d’abord les skills puis les prompt templates : `SRC/crates/pa-core/src/session_engine/admission.rs:206-220`.

Limites prouvées par ce chemin de code : `allowed-tools` n’est pas lu, et les blocs shell ``!`...` `` ou ```!` ne sont pas évalués par `load_template_from_file`/`expand_prompt_template`. Les références de fichiers et outils Claude doivent être réécrites explicitement.

Exemple réel : `CLAUDE/code-review/commands/code-review.md:1-5` contient `allowed-tools` ; `:15-56` demande des agents haiku/sonnet/opus ; `:72` appelle `mcp__github_inline_comment__create_inline_comment`. Une simple copie dans `prompts/` ne reproduit ni les permissions, ni les alias de modèles, ni cet outil MCP.

### 3.4 Contexte global, output styles et hooks

Prime charge nativement :

- le contexte global `agentDir/AGENTS.md` ou `CLAUDE.md`, puis les contextes des ancêtres, racine d’abord : `SRC/crates/pa-core/src/resources/mod.rs:15-16,37-67` ;
- `cwd/.prime/agent/APPEND_SYSTEM.md`, sinon `agentDir/APPEND_SYSTEM.md` : `:338-352` ;
- ce append dans un segment `appended-prompt` du system prompt : `SRC/crates/pa-core/src/prompts/system_prompt.rs:247-253`.

Le fichier projet `APPEND_SYSTEM.md` **remplace le choix du fichier global** dans la découverte ; il ne fusionne pas les deux (`resources/mod.rs:338-351`).

Test isolé reproduit avec :

```bash
PRIME_AGENT_CODING_AGENT_DIR=/tmp/prime-port-probe/agent prime-agent skills --cwd /tmp --json
PRIME_AGENT_CODING_AGENT_DIR=/tmp/prime-port-probe/agent prime-agent prompt --cwd /tmp --json
```

Résultats : 15 skills Superpowers actifs ; `PRIME_GLOBAL_AGENTS_SENTINEL` et `PRIME_APPEND_SYSTEM_SENTINEL` présentes chacune une fois dans le prompt ; segments `project-context` et `appended-prompt` présents. Les sentinelles sont dans `/tmp/prime-port-probe/agent/AGENTS.md:1` et `/tmp/prime-port-probe/agent/APPEND_SYSTEM.md:1`. Voir aussi `/tmp/prime-port-root-evidence.md:5-10`.

En revanche, aucun événement de hook Claude n’a été trouvé. Les gates autonomes sont un cas particulier : commandes shell évaluées **après chaque tour en mode autonome**, pas des hooks généraux (`SRC/crates/pa-core/src/autonomous/gates.rs:1-2,84-134`).

### 3.5 Subagents

Le runtime natif expose `rlm.spawn(prompt, name, model, thinking, cwd, kind)` et `spawn_many` : `SRC/prime-agent-runtime/src/rlm/__init__.py:280-350,381-390`. Le modèle doit être un sélecteur `provider/model` exact (`:292-300`). L’admission de `spawn` ne retourne pas la réponse de l’enfant ; les résultats arrivent par `agent_message` ou fichiers, comme le rappelle le contrat du harness : `SRC/prime-agent-runtime/src/rlm/harness.py:1233-1240`.

Des specs réutilisables peuvent être stockées avec `create_subagent(title, content, ...)` (`:1069-1080`), dans un état local ou global (`:34-39,188-201`). Ce ne sont pas des fichiers `.claude/agents/*.md` découverts automatiquement.

Exemple : `CLAUDE/code-simplifier/agents/code-simplifier.md:1-7` déclare `model: opus` et un long prompt. Il faut convertir le corps en prompt de `rlm.spawn` et remplacer `opus` par un sélecteur Prime réel. Les permissions `tools` Claude n’ont pas d’équivalent automatique dans ce chargement.

### 3.6 MCP et LSP

MCP est natif :

- configurations HTTP/stdio dans `mcpServers` : `SRC/crates/pa-core/src/mcp/mod.rs:74-176` ;
- lecture des serveurs utilisateur/globaux pour le session resource loading : `SRC/crates/pa-core/src/resources/mod.rs:124-145` ;
- stockage dans le `settings.json` global : `SRC/crates/pa-cli/src/mcp_command.rs:77-79,127-155` ;
- appel kernel `mcp.list_tools(server)` et `mcp.call_tool(server, tool, arguments)` : `SRC/prime-agent-runtime/src/rlm/mcp.py:628-664`.

Le `.mcp.json` d’un plugin n’est pas découvert. Exemple : `CLAUDE/huggingface-skills/.mcp.json:1-7` déclare un serveur HTTP ; il faut le traduire dans la configuration Prime. Le settings Prime actuel contient déjà Hugging Face avec OAuth et scopes `openid profile read-mcp read-repos` : `/home/francois/.prime/agent/settings.json:15-21`.

Aucun support LSP natif n’a été trouvé. ACP/A2A et MCP ne sont pas un LSP. Un adaptateur externe MCP/Python est nécessaire.

### 3.7 Données persistantes

Le continual harness stocke `prompt`, `memory`, `skill`, `subagent`, `factory` dans `harness_state.json`, local à la session ou global : `SRC/prime-agent-runtime/src/rlm/harness.py:34-39,188-220`. Les skills peuvent aussi embarquer `scripts/`, `references/` et `assets/` libres : `SHARE/skills/skill-creator/SKILL.md:29-39`.

Il n’existe pas de replay natif des données Claude ni de variable `${CLAUDE_PLUGIN_ROOT}`. Il faut migrer les chemins et choisir un stockage Prime. `~/.prime/agent/settings.json` et `~/.prime/agent/harness/harness_state.json` sont des états mutés par le runtime : ne pas les gérer déclarativement comme des fichiers statiques home-manager (`/tmp/prime-port-root-evidence.md:37-39`).

## 4. Configuration home-manager réelle

### 4.1 Installation séparée

- NixOS installe `llm-agents.prime-agent` dans `users.users.francois.packages` : `/etc/nixos/configuration.nix:136-141`.
- Le flake déclare `llm-agents` et applique son overlay : `/etc/nixos/flake.nix:21-22,77-81`.
- Home-manager importe les modules dothome séparément : `/etc/nixos/flake.nix:91-105`.
- Le paquet `llm-agents` installe binaire, runtime et skills, puis ajoute un wrapper ; il ne crée pas de configuration utilisateur Prime : `/nix/store/nipzl6lqjvrpr3kvz9fjrm8ygmnjad45-source/packages/prime-agent/package.nix:54-80`.
- Aucun fichier de `DOTHOME` ne contient `prime` lors de la recherche effectué. Il n’existe donc pas actuellement de module home-manager Prime dans ce dépôt.

Les plugins Claude sont liés sous `~/.claude/skills/NAME` par `programs.claude-code.plugins` : `DOTHOME/claude-code.nix:117-131`. Les 15 sources sont déclarées dans `DOTHOME/claude-code/plugins.nix:21-54`. Les assertions interdisent en outre d’ajouter par ce module des MCP/LSP/skills/hooks/agents/commands/outputStyles hors du contrôle prévu : `DOTHOME/claude-code.nix:139-168`.

Prime utilise une autre racine, `~/.prime/agent`. Le `prime-agent skills --json` réel ne montre que 17 skills built-in et six skills utilisateur Prime, aucun des 15 plugins home-manager Claude. Les deux ensembles ne sont donc pas partagés automatiquement.

### 4.2 Inventaire des 15 plugins gérés

Comptage par conventions de répertoires dans les racines déclarées ; les skills personnels non gérés par ces 15 entrées sont exclus. « Hooks » compte les `hooks/*.json`, pas leur exécutabilité sous Prime.

| Plugin | SKILL.md | Commands | Agents | Hooks JSON | `.mcp.json` |
|---|---:|---:|---:|---:|---:|
| code-review | 0 | 1 | 0 | 0 | 0 |
| code-simplifier | 0 | 0 | 1 | 0 | 0 |
| commit-commands | 0 | 3 | 0 | 0 | 0 |
| claude-md-management | 1 | 1 | 0 | 0 | 0 |
| pr-review-toolkit | 0 | 1 | 6 | 0 | 0 |
| skill-creator | 1 | 0 | 0 | 0 | 0 |
| claude-code-setup | 1 | 0 | 0 | 0 | 0 |
| explanatory-output-style | 0 | 0 | 0 | 1 | 0 |
| hookify | 1 | 4 | 1 | 1 | 0 |
| superpowers | 15 | 0 | 0 | 2 | 0 |
| ralph-loop | 0 | 3 | 0 | 1 | 0 |
| security-guidance | 0 | 0 | 0 | 1 | 0 |
| plugin-dev | 7 | 1 | 3 | 0 | 0 |
| huggingface-skills | 28 | 0 | 0 | 0 | 1 |
| plugin-guard | 0 | 0 | 0 | 1 | 0 |
| **Total** | **54** | **14** | **11** | **7** | **1** |

Aucun fichier `output-styles/*.md` n’a été compté : `explanatory-output-style` implémente son comportement par un hook SessionStart.

## 5. Cas particulars et complexité réelle

### 5.1 Superpowers : chargement facile, port complet élevé

**Prouvé** : un symlink de `~/.prime/agent/skills` vers le répertoire `superpowers/skills` charge les 15 skills comme actifs. Le test isolé est décrit dans `/tmp/prime-port-root-evidence.md:5-9,17-21` et a été reproduit.

**Mais le symlink seul ne porte pas Superpowers** :

1. Le hook Claude lit le corps complet de `using-superpowers/SKILL.md` et l’injecte au démarrage : `CLAUDE/superpowers/hooks/session-start:32-41,109-148` ; la configuration vise `startup|clear|compact` : `CLAUDE/superpowers/hooks/hooks.json:2-16`.
2. Prime ne montre initialement que les descriptions. Le bootstrap complet n’est donc pas injecté par le seul symlink.
3. Le guide upstream exige précisément un bootstrap automatique, une mapping d’outils et un test d’acceptation : `CLAUDE/superpowers/docs/porting-to-a-new-harness.md:31-55,83-122,134-163`.
4. Ce guide demande de conserver les corps de skills et d’ajouter une fine couche de mapping, pas de réécrire tous les skills (`:57-73`). Il décrit aussi le repli plus faible du simple index de descriptions (`:549-563`).
5. Les corps utilisent `superpowers:foo`, par exemple `CLAUDE/superpowers/skills/using-superpowers/SKILL.md:26-31`. Le parser Prime `/skill:` n’accepte que les caractères alphanumériques, `-` et `_`, pas `:` : `SRC/crates/pa-types/src/skill_blocks.rs:61-102`. Les noms chargés sont `foo`, pas `superpowers:foo`.

**Comptage revérifié** : la note `/tmp/prime-port-root-evidence.md:20` annonce 55 occurrences. Sur le checkout actuel, le compte direct donne **57 occurrences dans 66 fichiers Markdown**, dont **32 dans les 15 `SKILL.md`**. Le chiffre exact importe peu pour la conclusion, mais 55 n’a pas été reproduit.

**Recommandation** : port de type « instructions-file » :

- conserver les 15 corps de skills ;
- générer un `APPEND_SYSTEM.md` contenant le bootstrap `using-superpowers` et une mapping Prime inline ;
- dans cette mapping, traduire `superpowers:foo` vers `/skill:foo` ou la lecture de `skills/foo/SKILL.md` ;
- mapper subagents vers `rlm.spawn`/`spawn_many`, suivi vers `agent_message`, collecte vers `rlm.collect`, shell vers `bash()`, MCP vers les noms réels découverts ;
- fournir la mapping aussi dans `references/prime-agent-tools.md` si utile à la lecture à la demande ;
- exécuter le test d’acceptation upstream dans une session propre, pas seulement `skills --json`.

Un capability package Prime ne peut pas transporter `APPEND_SYSTEM.md`, car il ne gère que skills/prompts/themes. Un module home-manager local peut posséder ce fichier statique comme mécanisme d’installation, mais ce composant supplémentaire doit être documenté. Cela ne constitue pas un plugin Superpowers autonome pour Prime.

### 5.2 `explanatory-output-style` : adaptation faible

Le plugin n’a pas de style natif à charger. Son hook SessionStart exécute un script (`CLAUDE/explanatory-output-style/hooks/hooks.json:2-15`) qui retourne un `additionalContext` éducatif (`CLAUDE/explanatory-output-style/hooks-handlers/session-start.sh:3-15`).

**Recommandation** : extraire ce texte dans `APPEND_SYSTEM.md` pour un mode global toujours actif, ou dans `--append-system-prompt` pour une session choisie. Pour un mode optionnel, utiliser une skill ou un prompt template explicite. Ne pas copier le hook en espérant qu’il s’exécute. Vérifier ensuite le segment `appended-prompt` et le comportement du modèle.

### 5.3 Hugging Face : collisions et outils manquants, complexité élevée

Tests reproduits :

```bash
PRIME_AGENT_CODING_AGENT_DIR=/tmp/prime-port-probe/hf-agent prime-agent skills --cwd /tmp --json
PRIME_AGENT_CODING_AGENT_DIR=/tmp/prime-port-probe/hf-core-agent prime-agent skills --cwd /tmp --json
```

- Racine HF complète liée : **28 lignes, 23 actives, 5 shadowed**.
- Sous-arbre `huggingface-skills/skills` seul : **18 skills actifs, aucune collision**.
- Au total : 28 fichiers, 23 noms uniques ; 18 sous `skills/`.
- Dans le test naïf, les versions **legacy gagnent** pour `hf-jobs`, `hf-sandbox`, `hf-share-trace`, `hf-space-artifact`, `hf-space-static`, et shadowent les versions PTC. Cela suit le parcours et la résolution first-wins (`SRC/crates/pa-core/src/skills/loader.rs:68-123`).

Il faut donc **curer les répertoires**, pas linker toute la racine. Choisir explicitement PTC ou legacy pour chacun des cinq doublons.

La connexion MCP Hugging Face actuelle expose seulement six outils, vérifiés par `mcp.list_tools` :

1. `hf_whoami`
2. `hub_repo_details`
3. `hf_fs`
4. `dynamic_space`
5. `hfnlweb`
6. `gr1_z_image_turbo_generate`

Les skills attendent notamment `hf_job_run`, `hf_jobs`, `hf_sandbox_*`, `hf_repo_create`, `hf_repo_write_files`, `create_repo` ou `hf_fs_write`, absents. Exemples : `CLAUDE/huggingface-skills/mcp-skills/review/ptc/hf-jobs/SKILL.md:1-12`, `.../ptc/hf-sandbox/SKILL.md:1-19`, `.../ptc/hf-space-static/SKILL.md:6-19` et leurs variantes legacy. La curation des doublons ne suffit donc pas.

Le binaire `hf` est absent du PATH (`hf: absent from PATH`). Or `CLAUDE/huggingface-skills/skills/hf-cli/SKILL.md:1-11` le requiert, et le skill Prime `artifact` dépend aussi exclusivement de ce CLI : `SHARE/skills/artifact/SKILL.md:12-25`.

**Recommandation** : linker d’abord les 18 skills du sous-arbre `skills/` après audit de leurs dépendances ; choisir séparément les cinq skills MCP ; réauthentifier avec les scopes nécessaires ou installer/configurer `hf` et réécrire les workflows CLI. Ne pas annoncer Jobs/Sandbox/Spaces comme utilisables avant un test réel autorisé.

### 5.4 GitHub / code-review : workflow à réécrire

L’outil Claude `mcp__github_inline_comment__create_inline_comment` est absent des 47 outils GitHub actuels. Les outils utiles réellement exposés sont :

- `pull_request_review_write`, avec méthodes `create`, `submit_pending`, `delete_pending`, etc. ;
- `add_comment_to_pending_review`, qui exige une review pendante et accepte path/line/side ;
- `add_issue_comment`, pour un commentaire de conversation et non une review inline.

Ces schémas ont été vérifiés avec `mcp.describe_tool`. Il faut réécrire `CLAUDE/code-review/commands/code-review.md:60-78` en création d’une review pendante, ajout des commentaires de ligne, puis `submit_pending`. Changer seulement le nom de l’outil ne suffit pas.

### 5.5 Hooks d’application et LSP

`hookify`, `security-guidance`, `ralph-loop` et `plugin-guard` dépendent de hooks d’application. Leur copier ne conserve pas leur pouvoir de blocage ou de revue. Les ré-écrire comme skills explicites, gates autonomes lorsque le timing convient, wrapper externe, adaptateur MCP/Python, ou contribuer un mécanisme de hooks à Prime. LSP suit la même conclusion : pas de support natif trouvé.

## 6. Recommandation d’architecture home-manager

1. **Créer un module Prime local séparé**, sans modifier le module de garde Claude existant. Utiliser des `home.file` explicites pour les ressources statiques :
   - `.prime/agent/skills/<name>` vers chaque skill choisi ;
   - `.prime/agent/prompts/<command>.md` vers chaque commande convertie ;
   - `.prime/agent/AGENTS.md` et/ou `.prime/agent/APPEND_SYSTEM.md` lorsque ces fichiers sont volontairement possédés par le module.
2. **Préférer des liens par skill**, pas un remplacement de tout `~/.prime/agent/skills`. Le symlink global fonctionne dans le test, mais écraserait l’organisation actuelle qui contient déjà six skills utilisateur Prime.
3. **Ne pas utiliser les packages du settings projet.** Pour un capability package, utiliser uniquement le niveau utilisateur et un manifeste `pi` ; pour ce déploiement, les liens directs sont plus simples et déclaratifs.
4. **Ne pas gérer déclarativement** `~/.prime/agent/settings.json` ou `harness/harness_state.json`, mutés par le runtime. Les fichiers statiques `AGENTS.md`/`APPEND_SYSTEM.md` peuvent être possédés par home-manager s’ils sont dédiés à ce module ; préserver tout contenu personnel existant.
5. **Fournir les dépendances Nix** : programmes appelés par les skills, CLI `hf` si choisi, et packages Python dans l’environnement `PRIME_AGENT_KERNEL_PYTHON`. Ne pas supposer que Prime les installera dans le wrapper Nix actuel.
6. **Réutiliser le contrôle de sécurité existant comme revue de source, pas comme preuve de sécurité Prime.** Prime exécute du code avec les permissions utilisateur et n’est pas un sandbox (`SHARE/README.md:80-81`). Les scripts auparavant destinés à Claude doivent être revus pour leur nouveau chemin d’exécution.

### Ordre conseillé

1. Skills Markdown simples et commandes sans dynamique Claude.
2. `explanatory-output-style` via `APPEND_SYSTEM.md`.
3. Superpowers comme port complet bootstrap + mapping + test d’acceptation.
4. HF après curation et résolution des outils/auth/CLI.
5. Agents et code-review après mapping des modèles/outils et réécriture des workflows.
6. Hooks d’application et LSP seulement avec adaptateur externe ou évolution de Prime.

## 7. Validation minimale après implémentation

```bash
prime-agent skills --cwd <project> --json
prime-agent prompt --cwd <project> --json
```

Vérifier les états `active`/`shadowed`/`invalid`, les segments `project-context` et `appended-prompt`, puis dans une session fraîche :

- invocation `/skill:<name>` et commande slash avec arguments ;
- présence du bootstrap sans outil préalable ;
- test d’acceptation Superpowers « Let's make a react todo list » qui déclenche `brainstorming` avant tout code ;
- aller-retour subagent et reprise par `agent_message` ;
- schémas MCP avec `list_tools`/`describe_tool`, puis seulement des appels autorisés ;
- scripts dans leur environnement projet/Nix natif.

## 8. Points non vérifiés

- Le test d’acceptation comportemental Superpowers n’a pas été exécuté ; seuls l’inventaire et l’injection de sentinelles ont été prouvés.
- Les scripts Superpowers et les workflows subagent de bout en bout n’ont pas été exécutés.
- Aucune commande Claude convertie n’a été implémentée ou testée.
- Les appels MCP d’écriture, la réauthentification et les changements de scopes n’ont pas été testés ; seuls `list_tools` et `describe_tool` ont été appelés. Les outils disponibles peuvent changer avec l’authentification.
- Toutes les dépendances externes de chaque skill Markdown n’ont pas été auditées. « Active » signifie découvert, pas opérationnel.
- Aucun adaptateur de hooks ou LSP n’a été implémenté.
