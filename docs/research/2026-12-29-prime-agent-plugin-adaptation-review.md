# Adaptation des plugins Claude Code vers prime-agent 0.10.10

Date : 2026-12-29
Périmètre : `/home/francois/Devel/nix/dothome`, inputs verrouillés, sources `/nix/store` et prime-agent 0.10.10.
Aucun fichier du projet n’a été modifié. Un effet de bord externe est signalé en annexe.

## Recommandation

Combiner **A. conversion statique avec allowlist** et **C. réécriture native**. Ne pas retenir **B. adaptateur de compatibilité** comme solution transparente : prime-agent 0.10.10 n’a pas d’équivalent aux hooks Claude `PreToolUse`, `PostToolUse`, `UserPromptSubmit` et `Stop`.

- Commencer par les skills, avec un lien par skill et non par racine de plugin.
- Faire de Superpowers un pilote en deux étapes : chargement des 15 skills, puis bootstrap et mapping d’outils si un port fonctionnel est voulu.
- Convertir seulement les commandes dont les blocs `!` et permissions ont été réécrits.
- Réécrire agents et workflows avec `rlm.spawn`, skills Python, goals et gates autonomous.
- Exclure initialement les hooks et les workflows Hugging Face dont les outils manquent.
- Ajouter des assertions prime-agent distinctes ; celles de `programs.claude-code` ne couvrent pas `home.file`.

## 1. Constats sur dothome

`flake.nix:13-19` déclare les inputs `claude-code`, `superpowers`, `claude-plugins-official` et `huggingface-skills`. `flake.nix:44-51` importe `claude-code.nix`. `claude-code/plugins.nix:21-54` définit 14 plugins upstream plus `plugin-guard`. `claude-code.nix:19-22` applique `check-plugin-programs.nix`, et `claude-code.nix:132-171` contient les assertions de sécurité.

Inputs réutilisables sans nouveau verrou :

| Input | Révision | Store path |
|---|---|---|
| `claude-plugins-official` | `c9308d8f85c0dd11919e9c9620743e5246980241` | `/nix/store/j8iq4i56s3bj0fczqww4x8kw9pb7jh36-source` |
| `superpowers` | `522986dabe61efd8bee711a6ffe30df679cf6195` | `/nix/store/kdywm9723rbaxg9gwx2zlfvacw1rpk4a-source` |
| `huggingface-skills` | `a36995947892afcd42e27f168c9d9962f54ff273` | `/nix/store/0b48k94cj01yvbrl1wf4nhgs50bhbj25-source` |
| `nixpkgs` | `cdaea047fcab9e534ffff5011e32872ec500665d` | `/nix/store/zimbf2mqc7ky8x7z0mj9m8idm3m0pv9s-source` |

`claude-code` est verrouillé à `72d81fd7fd858478ac46857caa01696ffc5c88d7`, mais ses patches propres à Claude ne suffisent pas pour prime-agent. Prime-agent n’est pas un input du flake et le nixpkgs verrouillé ne le référence pas : gérer le binaire dans dothome demande un nouvel input épinglé ou de conserver le paquet externe.

Home-manager est verrouillé à `46141248e1f027240150fe3c140c25ec66523efa` (`/nix/store/b8l1syyh9rlwfy6pf9lvc2l5jm526452-source`). Son source ne contient ni `prime-agent` ni `prime_agent`. Il n’y a donc pas de `programs.prime-agent` upstream à présumer. Utiliser `home.packages`, `home.file` et, si nécessaire, un module local avec assertions.

### Inventaire

| Plugin | Skills dans `skills/` | Autres composants | Décision |
|---|---:|---|---|
| code-review | 0 | 1 commande | Réécrire ; agents et publication GitHub à remapper. |
| code-simplifier | 0 | 1 agent | `rlm.spawn` ou skill Python. |
| commit-commands | 0 | 3 commandes | Prompt templates après réécriture. |
| claude-md-management | 1 | 1 commande | Conversion après mapping du contexte. |
| pr-review-toolkit | 0 | 1 commande, 6 agents | Réécriture native. |
| skill-creator | 1 | — | Collision avec le builtin prime-agent. |
| claude-code-setup | 1 | — | Texte Claude à réécrire. |
| explanatory-output-style | 0 | SessionStart | Prompt opt-in ou `APPEND_SYSTEM.md`. |
| hookify | 1 | 4 commandes, 1 agent, hooks | Skill seul convertible ; hooks exclus. |
| superpowers | 15 | SessionStart | Meilleur pilote, mais bootstrap requis pour un port complet. |
| ralph-loop | 0 | 3 commandes, Stop | Goal/autonomous borné, pas de copie brute. |
| security-guidance | 0 | hooks multiples | Réécriture native/externe. |
| plugin-dev | 7 | 1 commande, 3 agents | Priorité faible, très spécifique à Claude. |
| huggingface-skills | 18 | 10 skills `mcp-skills`, 1 MCP | Allowlist et dépendances à résoudre. |
| plugin-guard | 0 | SessionStart | Remplacer par checks Nix et `prime-agent skills --json`. |

Total : 44 skills dans les dossiers prévus, 54 si toute la racine HF est exposée, 14 commandes, 11 agents, six plugins à hooks et un MCP. Aucun `pyproject.toml` actuel : tous ces skills sont du Markdown pour prime-agent.

Le frontmatter de `hookify/skills/writing-rules/SKILL.md` déclare `writing-hookify-rules`, différent du dossier. Prime-agent avertit mais charge ; corriger la paire nom/dossier lors de la conversion.

## 2. Chemins prime-agent réellement lus

Le paquet est `/nix/store/fy4klviq77qxz1l3y6m396qivx3qx90h-prime-agent-0.10.10`. Sa dérivation `/nix/store/mmb819gs2l9ca6z8qxqw2pdgr7qflyvf-prime-agent-0.10.10.drv` donne le source `/nix/store/ibykqack4qy41k8b6sbpp9vzcywfpjaz-source`. Les fichiers clés de `/tmp/prime-agent-0.10.10-src` ont des SHA-256 identiques.

Preuves principales :

- Répertoire agent : `PRIME_AGENT_CODING_AGENT_DIR`, sinon `$HOME/.prime/agent` (`pa-cli/src/config.rs:7-14,108-115`).
- Settings : `<agentDir>/settings.json` et `<cwd>/.prime/agent/settings.json` (`settings/storage.rs:12,68-76`).
- Dans le scope projet, `packages`, `mcpServers`, `mcpCatalogSources`, `shellPath`, `shellCommandPrefix`, `npmCommand` et `sessionDir` sont retirés (`settings/manager.rs:1151-1163`). Ne pas fonder le packaging sur les packages projet.
- Skills automatiques : `<cwd>/.prime/agent/skills`, ancêtres `.agents/skills`, `<agentDir>/skills`, `~/.agents/skills`, puis `<packageDir>/skills` (`packages/resolve/auto.rs:24-59,76-129`).
- Les packages ne portent que skills/prompts/themes (`packages/resolve/mod.rs:20-31`).
- La récursion s’arrête à un dossier contenant `SKILL.md` et ignore notamment les dossiers cachés (`skills/discovery.rs:278-360`).
- Les skills Python de projet sont rétrogradés en Markdown (`resources/mod.rs:179-199`). Les skills globaux Python dépendent du kernel ; le wrapper Nix actuel fixe `PRIME_AGENT_KERNEL_PYTHON`, qui empêche l’installation automatique et désactive les imports manquants (`kernel/bootstrap/mod.rs:195-238`).

Ne pas gérer déclarativement `~/.prime/agent/settings.json` ou `harness/harness_state.json` : le runtime les modifie. Préférer `home.file` dans les répertoires auto-découverts.

### Collisions

Le rang initial est projet, utilisateur, package, builtin (`packages/resolve/mod.rs:117-127`), mais la résolution finale replace les builtins avant les chemins CLI et les autres (`resources/resolution.rs:187-225`). Les collisions sont first-wins (`skills/loader.rs:68-124`). Ainsi le `skill-creator` Claude perd contre le builtin prime-agent. Le document `skill-creator/SKILL.md` du paquet donne une précédence simplifiée différente ; pour 0.10.10, le code Rust et ses tests font foi.

### Contexte global : channels de prompt à sécuriser

- `<agentDir>/AGENTS.md` (ou `AGENTS.MD`, `CLAUDE.md`, `CLAUDE.MD`) est injecté avant les contextes des ancêtres (`resources/mod.rs:15-67`).
- `<cwd>/.prime/agent/SYSTEM.md`, sinon `<agentDir>/SYSTEM.md`, remplace le prompt système (`resources/mod.rs:263-268,324-336`).
- `<cwd>/.prime/agent/APPEND_SYSTEM.md`, sinon `<agentDir>/APPEND_SYSTEM.md`, est ajouté au prompt (`resources/mod.rs:270-282,338-352` ; `prompts/system_prompt.rs:247-253`).

Le test isolé rapporté dans `/tmp/prime-port-root-evidence.md` confirme par sentinelles que `AGENTS.md` et `APPEND_SYSTEM.md` globaux sont injectés, le second dans le segment `appended-prompt`. Ne pas utiliser `SYSTEM.md` pour un plugin. Toute gestion de `AGENTS.md` ou `APPEND_SYSTEM.md` doit être une option explicite, revue et testée.

### Commandes, agents, hooks et MCP

- Les prompt templates lisent `description`, `argument-hint` et substituent `$1`, `$@`, `$ARGUMENTS`, `${@:N:L}` (`skills/prompt_templates.rs:57-130,146-184,316-327`).
- `allowed-tools` et `tools` ne sont pas appliqués par le chargeur ; le source Rust ne contient aucun `allowed-tools`/`allowed_tools`.
- Les commandes Claude préfixées par `!` dans les templates ne sont pas exécutées par `load_template_from_file`/`expand_prompt_template`. Le raccourci TUI `!command` de prime-agent est une autre fonction, déclenchée par l’utilisateur, pas l’expansion d’un template Claude.
- Les agents Claude ne sont pas découverts. Les réécrire en prompts `rlm.spawn` ou en skills Python ; ne pas gérer l’état mutable du continual harness depuis Nix.
- Aucune lecture de `.claude-plugin`, `CLAUDE_PLUGIN_ROOT`, `hooks.json`, `UserPromptSubmit` ou `PostToolUse` n’existe dans le source prime-agent.
- Le `.mcp.json` HF (`https://huggingface.co/mcp?login`) n’est pas chargé par les capability packages. Une traduction dans les settings MCP globaux serait un chantier séparé.

## 3. Résultats des tests et limites fonctionnelles

Preuves consignées dans `/tmp/prime-port-root-evidence.md` et éléments revérifiés :

- Un symlink projet `.prime/agent/skills -> .../superpowers/skills` charge les 15 skills Superpowers comme actifs via `prime-agent skills --json`.
- Ce chargement n’injecte pas le bootstrap Superpowers.
- Le guide upstream `docs/porting-to-a-new-harness.md` exige : skills partagés, mapping `<harness>-tools.md`, et injection du `using-superpowers/SKILL.md` à chaque session. Son test d’acceptation demande le déclenchement automatique de `brainstorming` avant toute écriture de code.
- Il y a 55 lignes contenant `superpowers:` sous `skills/` (57 occurrences). Le parser `/skill:` n’accepte que alphanumérique, `-`, `_` (`pa-types/src/skill_blocks.rs:61-103`). La mapping doit expliquer `superpowers:foo` → `/skill:foo` ou lecture de `skills/foo/SKILL.md`.
- Pour Superpowers, conserver les corps upstream autant que possible, ajouter `prime-agent-tools.md` et un bootstrap généré. `APPEND_SYSTEM.md` peut porter ce bootstrap, mais prime-agent n’a pas de contexte déclaré par package équivalent au mécanisme préféré par le guide. Cette option globale demande donc une décision explicite et ne doit pas être activée par défaut.
- Test HF naïf rapporté : 28 lignes découvertes, 23 actives, 5 shadowed ; les versions `mcp-skills/review/legacy/*` gagnent sur PTC. Ne jamais linker toute la racine HF.
- La connexion MCP Hugging Face actuelle expose six outils : `hf_whoami`, `hub_repo_details`, `hf_fs`, `dynamic_space`, `hfnlweb`, `gr1_z_image_turbo_generate`. Les recherches live n’ont trouvé aucun outil `job` ou `sandbox`. Les skills attendent aussi notamment `hf_job_run`, `hf_sandbox_*`, `hf_repo_create`, `hf_repo_write_files`.
- `hf` est absent du PATH (`hf: command not found`). Le nixpkgs verrouillé contient néanmoins `pkgs.huggingface-cli`, avec `mainProgram = "hf"` et `huggingface-hub` 2.8.0 (`pkgs/by-name/hu/huggingface-cli/package.nix`, `pkgs/development/python-modules/huggingface-hub/default.nix:47,119`). Son adéquation aux scripts et scopes reste à tester.
- L’outil Claude `mcp__github_inline_comment__create_inline_comment` n’existe pas dans la connexion Prime GitHub. Les outils live utiles sont `pull_request_review_write`, `add_comment_to_pending_review` et `add_issue_comment`. Le workflow de publication doit être réécrit et testé, pas renommé mécaniquement.

## 4. Architectures et complexité

Estimations indicatives pour un ingénieur connaissant Nix, tests inclus, non mesurées. Elles supposent une allowlist et des tests fail-closed ; elles ne comprennent pas un fork de prime-agent, sauf mention explicite.

| Chantier | A. Conversion statique | B. Adaptateur runtime | C. Réécriture native |
|---|---|---|---|
| Superpowers, simple chargement | 0,5–1 j | 1–2 j | 0,5–1 j |
| Superpowers, port fonctionnel avec bootstrap/mapping/acceptation | 3–5 j | 5–8 j | 4–6 j |
| Autres skills statiques | 2–4 j | 4–8 j | 3–6 j |
| HF, 18 fichiers seulement | 1–2 j, mais non fonctionnel pour plusieurs workflows | 3–5 j, mêmes dépendances | 2–4 j |
| HF, workflows Jobs/Sandbox/Spaces fonctionnels | 5–10 j avec CLI/MCP à fournir | 8–15 j | 5–10 j |
| Commandes simples | 2–4 j | 3–6 j | 2–5 j |
| Agents/code-review avec vraies capacités MCP | 4–8 j si figés dans des prompts | 6–12 j | 6–12 j |
| Hooks/security-guidance | Non couvert | 15–30+ j et fork pour approcher la fidélité | 5–10 j pour une sémantique externe explicite, pas des hooks identiques |
| Maintenance par update upstream | Faible à moyenne : inventaire et tests fail-closed | Élevée : deux schémas et comportements runtime | Moyenne : port manuel et tests de régression |

### A. Conversion statique — recommandée pour le socle

Factoriser la liste de `claude-code/plugins.nix` et les copies patchées dans un module partagé, puis générer ou lier seulement les composants approuvés. Réutiliser `check-plugin-programs.nix` comme contrôle minimal des scripts conservés, pas comme preuve de compatibilité prime-agent.

Règles :

- un `home.file` par skill, jamais un remplacement de tout `~/.prime/agent/skills` ;
- allowlist des 18 `skills/` HF, exclusion de `mcp-skills` ;
- échec du build sur composant inconnu, collision, frontmatter invalide, `${CLAUDE_PLUGIN_ROOT}` non mappé, ``!` ``/```!` non réécrit ou nouvelle capacité non revue ;
- `skill-creator` renommé avec revue de ses références, ou exclu ; ne pas modifier les settings globaux pour désactiver le builtin sans décision séparée ;
- prompts placés à plat dans `~/.prime/agent/prompts`, car ce chargeur ne récurse pas.

Avantages : inputs verrouillés, sorties immuables, revue facile. Limites : pas de hooks/agents/MCP automatiques, et conversion de fichiers ne garantit pas un workflow fonctionnel.

### B. Adaptateur runtime — déconseillé comme compatibilité générale

Un skill Python pourrait lire les manifests, exposer des commandes et appeler `rlm.spawn`. Un wrapper pourrait générer un `PRIME_AGENT_CODING_AGENT_DIR` isolé. Cela ajoute toutefois un second chargeur, des états de session/auth séparés et des traductions non vérifiables statiquement.

Surtout, un adaptateur externe ne peut pas intercepter fidèlement tous les outils du REPL pour reproduire Pre/PostToolUse et Stop. Une fidélité réelle demanderait une API d’événements dans prime-agent ou un fork suivi. Déléguer à `claude` ne serait pas du native prime-agent et réintroduirait la configuration Claude.

### C. Réécriture native — recommandée pour les comportements

- Agents : prompts versionnés appelés par `rlm.spawn`, avec modèle/thinking explicites.
- Code-review : utiliser les vrais outils GitHub ci-dessus et demander confirmation avant publication.
- Commandes : prompt templates + skill Python qui collecte le contexte Git au lieu des blocs `!`.
- Explanatory : prompt opt-in ; `APPEND_SYSTEM.md` seulement si le comportement global est voulu.
- Ralph : goal/autonomous avec maximum de tours, tokens, temps et gates ; ne pas recréer une boucle Stop illimitée.
- Security-guidance : skill Python explicite ou CI/pre-commit, avec « findings reportés avant correction » et interprèteurs Nix. Une garantie automatique équivalente demande une API prime-agent nouvelle.
- Plugin-guard : assertions Nix + inventaire `prime-agent skills --json`, pas un hook qui appelle `claude plugin list`.
- HF : paquet `hf` à tester ou réécriture vers `mcp.call_tool`, en excluant les capacités absentes.

## 5. Implications pour les assertions de sécurité

1. **Conserver inchangées les assertions Claude.** Elles ne voient pas les nouveaux `home.file` prime-agent.
2. **Partager les sources vérifiées.** Une source brute dans `home.file` contourne actuellement `checkedPaths` et `unchecked` de `claude-code.nix:41,134`.
3. **Ajouter une allowlist prime-agent** sur chaque source de `home.file` sous `.prime/agent/{skills,prompts}` et sur `AGENTS.md`, `CLAUDE.md`, `SYSTEM.md`, `APPEND_SYSTEM.md`. Refuser toute autre origine par store path, comme pour les plugins Claude.
4. **Contrôler les settings globaux sensibles** si un jour ils sont gérés : `packages`, `skills`, `prompts`, `mcpServers`, `mcpCatalogSources`, `shellPath`, `shellCommandPrefix`, `npmCommand`, `enableBuiltinSkills`, ainsi que les variables `PRIME_AGENT_CODING_AGENT_DIR`, `PRIME_AGENT_KERNEL_PYTHON`, `PRIME_AGENT_KERNEL_VENV` et `PI_PACKAGE_DIR`.
5. **Ne pas réutiliser aveuglément le check Claude.** Ses listes et limites sont liées à Claude 2.1.337 (`check-plugin-programs.sh:36-88,327`). Il ne valide ni frontmatter prime-agent, ni collisions, ni découverte récursive, ni capacité MCP, ni injection de prompt.
6. **Permissions perdues.** `allowed-tools`/`tools` ne sont pas appliqués : copier une commande peut donc élargir ce que le modèle est invité à faire. Prime-agent exécute Python et commandes avec les permissions utilisateur et n’est pas un sandbox (README du paquet).
7. **Patches spécifiques non portables.** `security-guidance.nix` configure Python/Claude SDK et textes Claude ; `plugin-guard` interroge `claude plugin list`. Leurs propriétés doivent être réécrites et retestées, pas héritées par nom.
8. **Revoir la liste à chaque update prime-agent**, comme `settingsKeys` est revu à chaque update Claude.

## 6. Plan de mise en œuvre proposé

1. Module local `prime-agent.nix` utilisant `home.file`, sans settings mutable, avec allowlist et tests de collision.
2. Pilote Superpowers en liens par skill ; vérifier les 15 noms et l’absence de hook exécuté. Décision séparée pour le bootstrap global et `prime-agent-tools.md`.
3. Conversion des skills simples restants ; exclusion initiale de `skill-creator`, `plugin-dev` et des workflows HF non fonctionnels.
4. Prompt templates pour commandes simples après suppression/réécriture des blocs `!` et permissions.
5. Réécriture native priorisée : code-simplifier, commit-commands, explanatory, puis code-review.
6. Security-guidance, hookify, ralph-loop et HF Jobs/Sandbox/Spaces seulement après spécifications et capacités validées.

Tests minimaux dans un `PRIME_AGENT_CODING_AGENT_DIR` isolé :

- `prime-agent skills --json` : noms actifs exacts, aucun doublon/shadowing inattendu ;
- `prime-agent prompt --json` : sentinelles `AGENTS.md`/`APPEND_SYSTEM.md` présentes seulement quand prévu, et absence de `SYSTEM.md` ;
- un hook et un bloc `!` plantés avec un fichier marqueur : aucun marqueur créé ;
- test d’acceptation Superpowers avec transcript réel, pas seulement inventaire JSON ;
- tests MCP en lecture seule puis publication GitHub/HF explicitement autorisée dans un environnement jetable.

## Points non vérifiés

- Comportement des versions prime-agent posthérieures à 0.10.10.
- Adéquation de `pkgs.huggingface-cli` 2.8.0 à chaque script HF et scopes nécessaires.
- Coûts en jours : estimations, pas mesures.
- Équivalence fonctionnelle complète de Superpowers sans transcript d’acceptation réel.
- Faisabilité d’une fidèle émission Pre/PostToolUse/Stop sans modification upstream : aucune solution n’a été validée, et le code lu n’offre pas ces événements.

## Annexe — effet de bord à signaler

Pendant une recherche de racines Nix, `nix-store -q --roots ...` a affiché puis effectué des `removing stale link` dans `/nix/var/nix/gcroots/auto/*`, pour des liens obsolètes pointant vers des chemins temporaires `/tmp/claude-1000/...` inexistants. Je n’avais pas anticipé cet effet de bord et je ne les ai pas restaurés. La sortie ne montrait que ces liens obsolètes. Aucun fichier du projet n’a été modifié ; cette commande ne doit pas être reproduite dans une revue strictement en lecture seule.
