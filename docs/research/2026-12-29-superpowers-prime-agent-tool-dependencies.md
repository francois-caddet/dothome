# Superpowers 7.1.0 vers prime-agent 0.10.10 : dépendances et portabilité

Date : 2026-12-29  
Statut : rapport de recherche et de validation technique, pas un portage implémenté.  
Corrigé le 2026-12-29 après relecture du source 0.10.10 et du runtime Python installé (sections 3, 4, 6, 8, 9 et 11) ; aucun subagent n’a été lancé pour cette relecture.
Précisions complémentaires le 2026-12-29 après contre-revue de `/skill` et de `/rlm-max-depth`, puis ajout de la section 12 sur les rôles absents, de la section 13 sur les hooks, de la section 14 sur les workflows et de la section 15 sur les questions et accords.

## 1. Résumé

**Verdict : je n’ai trouvé aucune dépendance stricte à un outil exclusif de Claude dont l’équivalent fonctionnel manque pour les workflows principaux de Superpowers.**

**Superpowers n’est toutefois pas utilisable tel quel sur prime-agent.** Le format `SKILL.md` est natif, mais plusieurs syntaxes doivent être traduites :

- invocation des skills et références `superpowers:foo` ;
- bootstrap `using-superpowers`, actuellement assuré par un hook ;
- dispatchs `Subagent (general-purpose)` et collecte asynchrone des résultats ;
- todos, qui doivent être tenus dans un ledger ou une checklist Markdown ;
- paramètres de background Bash et gestion du répertoire courant ;
- chemins d’installation et dépendances externes.

Le portage est donc **faisable avec un mapping prime-agent explicite**, mais pas sous forme de simple copie des fichiers.

## 2. Périmètre et méthode

Sources évaluées :

- Superpowers **7.1.0**, révision `522986dabe61efd8bee711a6ffe30df679cf6195` ;
- prime-agent **0.10.10**, tag `v0.10.10` et runtime installé ;
- les **15 skills** et leurs **81 fichiers** : `SKILL.md`, références, prompts, templates, scripts et assets, soit 467 368 octets inspectés.

Méthode :

1. recherche statique des outils, commandes, imports, variables d’environnement, chemins et services externes ;
2. comparaison avec le code et l’interface réelle de prime-agent ;
3. tests de syntaxe et tests upstream des scripts ;
4. test du serveur de brainstorming via `bash()` ;
5. test de reprise d’une session de subagent déjà terminée ;
6. deux revues indépendantes, dont les conclusions ont été comparées aux tests.

L’audit n’a modifié aucun fichier source. Ce rapport est ajouté à la demande de l’utilisateur.

## 3. Outils absents sous leur nom Claude, et leurs équivalents

| Référence Superpowers | Situation sur prime-agent | Adaptation nécessaire |
|---|---|---|
| `Skill` | Le format `SKILL.md` est natif, mais pas l’outil `Skill` | Pour l’agent : lire le `SKILL.md` avec Python. `/skill:foo` est une syntaxe de soumission utilisateur, pas un outil appelable par l’agent. |
| `superpowers:foo` | Namespace non valide pour le paquet fourni | Pour l’agent : lire `foo/SKILL.md`. Pour l’utilisateur : `/skill:foo` |
| `Subagent (general-purpose)` | Pas de type d’agent portant ce nom | Traduire en `rlm.spawn` avec prompt et modèle |
| `Task` / `TaskOutput` | Pas de retour synchrone équivalent | `rlm.spawn_many`, `rlm.collect`, inbox, `agent_message` et fichiers |
| `TodoWrite` | Absent | Checklist ou ledger Markdown ; SDD utilise déjà un ledger |
| `Read` / `Write` / `Grep` / `Glob` | Pas d’outils portant ces noms | `Path.read_text()`, `write_text()`, recherches Python, `grep`/`find` |
| `Edit` | Équivalent sous un autre nom | `edit` et `apply_patch` |
| `Bash` | Équivalent sous un autre nom | `bash()` et ses handles |
| `EnterWorktree` / `create_worktree` | Absents | Utiliser le fallback `git worktree` déjà prévu par Superpowers |
| `run_in_background`, `is_background`, `block_until_ms` | Paramètres inexistants | Utiliser le handle retourné par `bash()` |
| `AskUserQuestion` | Absent, mais **zéro occurrence dans Superpowers** | Question texte suivie d’une fin de tour |
| `WebFetch` / `WebSearch` | Absents sous ces noms, mais **zéro occurrence dans Superpowers** | `websearch`, `httpx`/`requests` ou `curl` si nécessaire |

Les dispatchs de subagents sont asynchrones sous prime-agent : le mapping doit être réécrit, mais la capacité existe.

### Démarrage et résultat d’un subagent

Un enfant lancé pendant un tour ne reçoit normalement sa tâche qu’à la **fin du tour du parent**. Un `rlm.collect` avec un délai positif la lui remet plus tôt (`crates/pa-daemon/src/rlm_children/host.rs`, tests `watch_tests/collect_release.rs`). Avec `timeout_ms=0`, la valeur par défaut, `collect` ne fait que lire l’état : un parent qui l’appelle en boucle dans le même tour attend un enfant qui n’a pas commencé.

Le schéma à utiliser est donc :

```python
handle = await rlm.spawn(task_prompt, name="implementer-1")
results = await rlm.collect(handle, timeout_ms=120000)
```

À l’expiration du délai, `collect` rend l’état courant, sans erreur : vérifier `settled` avant de lire le résultat. `answer_text` contient la réponse finale de l’enfant, jusqu’à 65 536 caractères ; `answer_preview` n’est qu’un aperçu. Garder un fichier de rapport pour les résultats longs.

### Attente d’une commande

Dans une session avec daemon, `await bash(...)` attend au plus 30 secondes par défaut, et moins quand plusieurs travaux tournent. Si la commande n’est pas finie, il rend un `BashSnapshot` : `running` vaut `True` et `exit_code` vaut `None`, pendant que la commande continue. **Un `exit_code` à `None` n’est pas un succès.** Le mapping doit le dire explicitement, surtout pour `test-driven-development` et `verification-before-completion` : attendre la fin de la commande et lire un code entier avant de conclure.

### Précision sur `superpowers:foo`

Les 15 frontmatter fournis déclarent des noms simples comme `brainstorming`, sans namespace. Le parser de références `/skill:` au milieu d’un message n’accepte que les caractères alphanumériques, `-` et `_`. En tête de message, l’expandeur recherche un nom exact, mais cela ne fait pas de `superpowers:foo` un namespace supporté ou documenté. L’expansion est effectuée lors de l’admission d’une soumission utilisateur : `/skill:foo` y est transformé en un bloc contenant le chemin et le contenu du skill. Une réponse assistant ordinaire ne repasse pas par cette admission et n’appelle donc pas, à elle seule, le chargement du skill. La généralisation à tous les types de messages reçus (`agent_message`, lots, ACP, etc.) n’a pas été testée. D’après le source, la tâche donnée par un parent et les `agent_message` sont des messages injectés, « never template-expanded or command-parsed » (`session_engine/admission.rs`) : un parent doit donc demander à l’enfant de lire le `SKILL.md`, pas écrire `/skill:foo` dans la tâche. **Le mapping destiné à l’agent doit donc lire directement `foo/SKILL.md` ; `/skill:foo` reste une syntaxe de soumission utilisateur.**

## 4. Adaptations obligatoires

1. **Bootstrap** : générer un `APPEND_SYSTEM.md` contenant `using-superpowers` et un mapping `prime-agent-tools.md`. Un simple lien vers les skills ne reproduit pas le hook `SessionStart`. Ce texte doit aussi lever deux conflits avec les consignes intégrées de prime-agent : elles poussent à lancer des workers en parallèle, alors que SDD interdit plusieurs implementers en parallèle ; elles proposent `uv pip install`, alors que les paquets Python viennent ici de Nix.
2. **Noms de skills** : traduire `superpowers:foo` en lecture de `skills/foo/SKILL.md` par l’agent.
3. **Subagents** : traduire les gabarits en `rlm.spawn`/`spawn_many`, conserver les handles et collecter avec `rlm.collect` et un délai positif (section 3), l’inbox, `agent_message` et des fichiers de rapport. **Limitation** : le `prompt` n’est pas un system prompt et l’API 0.10.10 ne permet pas d’en fournir un différent par enfant à `cwd` identique ; voir la section 11.
4. **Reprise SDD** : conserver le child et utiliser `agent_message.send(..., receiver_role="child", receiver_name=...)`. Ne pas le supprimer avant la fin du follow-up.
5. **Contrat “no subagents”** : conserver dans le prompt la consigne « You Do Not Dispatch Subagents » des gabarits Superpowers. `subagent_effort="off"` **n’interdit rien** : il n’ajoute aucune consigne de délégation, et un test upstream exige un prompt identique à celui sans ce paramètre. La profondeur maximale vaut 2 par défaut, ce qui permet racine → enfant → petit-enfant. Réglée à 1 **avant le lancement des enfants concernés**, `/rlm-max-depth 1` autorise encore l’enfant direct depuis la racine mais refuse ses spawns RLM ordinaires. C’est un garde-fou de récursivité, **pas une interdiction absolue de toute délégation** : le kind interne `refine` est exempté et ce n’est pas une sandbox.
6. **Todos** : utiliser le ledger `progress.md`, une checklist ou `TODO.md`. `goal` ne remplace pas une liste de todos.
7. **Questions utilisateur** : poser une question texte et terminer le tour ; il n’y a pas de questionnaire structuré équivalent à `AskUserQuestion`.
8. **Web** : utiliser `websearch` pour la recherche et HTTP Python/`curl` pour récupérer une URL.
9. **Shell** : utiliser les handles `bash()` plutôt que `run_in_background`, vérifier que la commande est finie avant de lire son code de sortie (section 3), et utiliser des chemins absolus, `git -C` ou `os.chdir` plutôt que l’état d’un shell précédent.
10. **Worktrees** : utiliser le fallback Git prévu par `using-git-worktrees`, avec `cwd=` pour les children ou `os.chdir` pour le parent.
11. **Chemins** : remplacer l’exemple `~/.claude/skills/` par `~/.prime/agent/skills/` ou `.prime/agent/skills/`.
12. **Arborescence** : conserver les skills voisins pour préserver les références entre scripts SDD.
13. **Environnement projet** : utiliser l’environnement natif du projet pour npm/pip/poetry/cargo/go, pas le kernel Python de prime-agent.

## 5. Références Claude à ne pas copier

- `using-superpowers/references/claude-code-tools.md` utilise `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` pour une optimisation optionnelle. Il ne faut pas utiliser ce mapping sur prime-agent.
- `writing-skills/SKILL.md:12` donne `~/.claude/skills/` comme exemple de répertoire personnel. Le chemin doit être adapté.
- `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` ne sert qu’à désactiver le logo distant. Sous prime-agent, utiliser `SUPERPOWERS_DISABLE_TELEMETRY=1` ou `DISABLE_TELEMETRY=1`.
- Les mappings Gemini, Codex, Pi, Hermes, Muse et Antigravity sont des références pour d’autres hôtes, pas des dépendances à exécuter sur prime-agent.

## 6. Dépendances externes et cas particuliers

| Dépendance | Évaluation |
|---|---|
| **SDD / executing-plans** | Nécessite Bash, Git, `awk`, utilitaires Unix, un commit initial et `.superpowers/sdd` inscriptible. Les tests upstream passent. |
| **Companion visuel** | Nécessite Node, un processus persistant et un navigateur. Node est absent du `PATH` actuel mais présent dans le Nix store. Le serveur n’utilise que des modules Node intégrés, pas de package npm. `bash(..., persistent=True)` est prévu pour un processus qui doit survivre au redémarrage du kernel, du worker ou du daemon ; à tester avec ce serveur. |
| **Graphviz** | `render-graphs.js` nécessite Node et `dot`, ainsi qu’une **copie inscriptible** du skill. Dans le Nix store read-only, il échoue avec `EACCES`. |
| **Diagnostic GitHub/export** | `gh`, `jq` et `zip` sont absents du `PATH` actuel, mais présents dans le store. Des fallbacks `curl`, `tar`, Python ou MCP GitHub existent pour plusieurs étapes. |
| **Réponse inline GitHub** | `receiving-code-review` utilise `gh api` sans fallback écrit pour cette branche précise. Il faut fournir `gh` ou effectuer cette action hors du workflow. |
| **`find-polluter.sh`** | Suppose un projet npm avec `npm test` en dur. Il masque aussi les échecs avec `|| true` : adapter le runner et vérifier les tests séparément. |
| **Exemple TypeScript** | `condition-based-waiting-example.ts` importe `~/threads/thread-manager` et `~/threads/types`, propres au projet Lace. Ce n’est pas un fichier autonome à exécuter tel quel ; c’est un exemple à adapter. |
| **Installation des dépendances projet** | Les commandes npm/pip/poetry/cargo/go doivent utiliser l’environnement natif du projet, pas le kernel Python de prime-agent. |
| **Écriture dans les skills** | `render-graphs.js` écrit dans `<skill>/diagrams`, et `writing-skills` crée ou modifie des skills. Prévoir des copies inscriptibles plutôt que de simples liens read-only. |

Node, npm, `dot`, `gh`, `jq` et `zip` sont absents du `PATH` courant, mais des binaires existent dans `/nix/store`. Ce sont des **dépendances externes à packager ou à expliciter**, pas des capacités prime-agent manquantes. `curl`, `tar` et `xdg-open` sont présents.

## 7. Couverture par famille de skills

| Famille | Conclusion |
|---|---|
| `brainstorming` | Portable après mapping. Le builder check a un fallback inline. Le companion visuel est optionnel et nécessite Node/navigateur. |
| `diagnosing-superpowers` | Portable après mapping des transcripts et des subagents. Le format de session doit être établi à partir des enregistrements réels, sans le déduire d’un autre harness. Les outils GitHub/export sont conditionnels. |
| `dispatching-parallel-agents`, `requesting-code-review` | Équivalent natif avec `rlm.spawn`/`spawn_many` ; collecte asynchrone à adapter. |
| `subagent-driven-development` | Faisable, mais c’est l’orchestration la plus complexe : reprise du child, rapports fichiers, modèles et contrat “no subagents”. |
| `executing-plans`, `finishing-a-development-branch`, `using-git-worktrees`, `test-driven-development`, `verification-before-completion`, `writing-plans` | Principalement Bash/Git/fichiers et commandes de test ; capacités natives ou fallbacks déjà prévus. |
| `receiving-code-review` | Principalement lecture/édition et interaction utilisateur ; `gh api` est nécessaire pour la branche de réponse inline. |
| `systematic-debugging` | Principalement shell et runners du projet. `find-polluter.sh` suppose npm ; l’exemple TypeScript dépend de modules Lace. |
| `using-superpowers` | Mapping des noms, bootstrap et todos à adapter. |
| `writing-skills` | Subagents disponibles pour les tests ; chemins Prime, copie inscriptible et Graphviz optionnel à gérer. |

## 8. Validations effectuées

| Validation | Résultat |
|---|---|
| Recherche statique sur les 81 fichiers | Zéro occurrence de `AskUserQuestion`, `WebFetch`, `WebSearch`, `Grep`, `Glob`, `TaskOutput`, `KillShell`, `NotebookEdit`, `${CLAUDE_PLUGIN_ROOT}`, `EnterPlanMode` et `ExitPlanMode`. `TodoWrite` n’apparaît que dans deux mappings historiques. |
| Syntaxe Bash | Tous les scripts passent `bash -n`. |
| Syntaxe JavaScript | `server.cjs`, `helper.js` et `render-graphs.js` passent `node --check` avec Node 24.22.3. |
| Scripts SDD | `tests/claude-code/test-sdd-workspace.sh` : **PASS**, y compris worktrees, briefs et `review-package`. |
| Chemins des helpers SDD | `tests/sdd-helper-paths/test-sdd-helper-paths.sh` : **14/14 PASS**. |
| Graphviz | `tests/writing-skills/test-render-graphs.sh` : **18 passed, 0 failed** avec Node 24.22.3 et Graphviz 15.1.1. |
| Companion via `bash()` | Handle actif après 2 s, deux réponses HTTP **200**, marqueur HTML servi, `stop-server.sh` exit **0**, puis handle terminé. |
| Cible read-only | Copie conservant les modes `0555` : `mkdir` échoue avec `EACCES` ; après rendu inscriptible, génération SVG réussie. |
| Reprise d’un subagent | Message envoyé à une session déjà `completed` : réponse **`RESUME_OK`** dans la même session. |
| Contrat “no subagents” | **Non validé.** Un appel réel a accepté `subagent_effort="off"`, mais ce réglage n’interdit pas les subagents (section 4). De plus, l’objet `rlm` du REPL refuse ce paramètre dans `rlm.spawn` avec une `TypeError` ; `rlm.spawn_many` l’accepte. La sonde n’a pas noté quel appel elle a utilisé. |

Commandes principales rejouables, avec `SUPERPOWERS_SRC` pointant vers la révision verrouillée :

```bash
bash "$SUPERPOWERS_SRC/tests/claude-code/test-sdd-workspace.sh"
bash "$SUPERPOWERS_SRC/tests/sdd-helper-paths/test-sdd-helper-paths.sh"
PATH="$NODE_DIR:$DOT_DIR:$PATH"   bash "$SUPERPOWERS_SRC/tests/writing-skills/test-render-graphs.sh"
```

Le companion a été testé avec `start-server.sh --foreground` et un `PATH` contenant Node. Cette forme laisse le handle `bash()` propriétaire du processus. Le test HTTP n’inclut ni ouverture de navigateur ni interaction WebSocket.

## 9. Limites de preuve

Les points suivants n’ont **pas** été validés :

- un workflow Superpowers complet piloté par le modèle ;
- une boucle SDD complète implementer → reviewer → fix-loop ;
- l’ouverture réelle du navigateur, les clics et les événements WebSocket ;
- les publications GitHub, installations de paquets et autres effets externes ;
- Windows et la survie du companion après redémarrage du daemon ou du kernel, y compris avec `persistent=True` ;
- le comportement de `/rlm-max-depth 1` sur les spawns RLM ordinaires et l’exception `refine`, lus dans le source mais non rejoués ici ; un test upstream, `print_inline_subagents_enforce_the_depth_limit`, couvre le refus du spawn d’un enfant avec `RLM_MAX_DEPTH=1` en mode non interactif, pas la commande slash ;
- le démarrage d’un enfant libéré par `rlm.collect`, lu dans le source et ses tests mais pas rejoué ici ;
- le patch de system prompt par sous-agent décrit en section 11, qui reste à implémenter et à valider ;
- les trois rôles de la section 12, planner et relecteurs de plan, lancés avec un fichier de rôle ;
- les hooks de la section 13 dans une vraie session prime-agent : seul le runtime Python a été testé, sans agent ni daemon ;
- les deux équivalents des workflows de la section 14, skill Python et factory, lus dans leurs guides et le source mais jamais lancés ;
- la section 15 : rien n’a été essayé dans une session, ni `!commande` face à la garde, ni la garde chez un enfant, ni la lecture des menus par Orca.

Les 15 liens Markdown relatifs non résolus sont tous dans les gabarits PDF/BigQuery/DOCX de `writing-skills/references/anthropic-best-practices.md`. Ce ne sont pas des références runtime cassées.

## 10. Recommandation de portage

1. Créer un mapping `prime-agent-tools.md` couvrant skills, fichiers, shell, web, todos, subagents, worktrees et scripts.
2. Générer le bootstrap dans `APPEND_SYSTEM.md`, sans activer les extensions Pi ou les hooks Claude.
3. Conserver l’arborescence complète des 15 skills et utiliser des liens individuels avec allowlist dans home-manager.
4. Prévoir des **copies inscriptibles** pour `render-graphs.js`, `writing-skills` et tout workflow qui écrit à côté d’un skill.
5. Fournir Node/Graphviz et les outils GitHub nécessaires dans l’environnement d’exécution, sans les installer arbitrairement dans le kernel.
6. Commencer par les workflows Markdown/Bash/Git, puis SDD, puis le companion visuel.
7. Exiger un test comportemental de bout en bout avant de considérer le port comme terminé.
8. Pour les agents qui exigent leur propre system prompt, ne pas utiliser un `APPEND_SYSTEM.md` partagé comme solution per-enfant : choisir entre une approximation dans `prompt` et le patch décrit en section 11.

**Conclusion opérationnelle : les skills restent portables après mapping, mais le mapping strict des agents avec system prompt propre est bloqué par l’API 0.10.10 à `cwd` partagé. Les autres blocages identifiés sont précis : syntaxes Claude, bootstrap absent, dépendances hors `PATH`, écritures dans le Nix store read-only et patch de system prompt décrit en section 11.**

## 11. Patch proposé : un system prompt propre à chaque sous-agent

### Constat et recommandation

Dans prime-agent 0.10.10, `rlm.spawn()` et `rlm.create_session()` n’exposent ni `system_prompt` ni `append_system_prompt`. Le `prompt` de `spawn` devient un message de tâche `[task from parent]`, pas un system prompt. À `cwd` identique, les fichiers `SYSTEM.md`, `APPEND_SYSTEM.md`, `AGENTS.md` et `CLAUDE.md` sont découverts depuis des chemins partagés : ils ne permettent donc pas de donner un `agents/foo.md` différent à chaque enfant.

Je recommande un **premier patch minimal qui expose les réglages déjà supportés par le daemon**, sans changer le resource loader :

```python
await rlm.spawn(
    task_prompt,
    name="reviewer",
    cwd=project_dir,  # Peut être identique à celui du parent.
    system_prompt=None,
    append_system_prompt=combined_bootstrap_and_agent_prompt,
)
```

Sémantique proposée, identique à celle de la création de session existante :

- `None` : paramètre omis sur le wire, comportement actuel inchangé ;
- `system_prompt: str | None` : transmis comme `systemPrompt` ; une valeur non vide remplace les couches statiques prime-agent tout en conservant la queue dynamique, tandis que `""` supprime le `SYSTEM.md` découvert et retombe sur les couches built-in ;
- `append_system_prompt: str | None` : transmis comme `appendSystemPrompt` sur `rlm.run`, puis converti en liste de une chaîne pour le `Create` du worker ;
- une chaîne vide est transmise, pas traitée comme `None` ; comme pour l’existant, une liste explicite, même `[""]`, supprime la découverte de `APPEND_SYSTEM.md` ;
- **une valeur qui correspond à un chemin existant est lue comme un fichier** (`resolve_prompt_input` dans `resources/mod.rs`). C’est utile avec Nix, qui peut fournir le chemin d’un prompt généré, mais cela doit être documenté et testé ;
- `system_prompt` retire aussi la couche `core`, donc la documentation des outils de prime-agent : préférer `append_system_prompt` pour un rôle d’agent ;
- le prompt de tâche et son étiquette `[task from parent]` restent inchangés ;
- les overrides sont refusés avec `kind="decision"`, dont le moteur dédié les ignorerait.

**Choix wire :** `appendSystemPrompt` reste une **chaîne sur `rlm.run`**, car l’API publique proposée ne prend qu’une chaîne. Sa conversion en liste n’a lieu qu’à la frontière `Create` du worker. Si une API `list[str]` est ajoutée plus tard, les deux sauts devront être changés ensemble.

**Point essentiel pour Superpowers :** un `appendSystemPrompt` explicite remplace la découverte du fichier au lieu de s’y ajouter. L’appelant doit donc fournir lui-même le **bootstrap + mapping Prime + prompt de l’agent**. Pour une intégration home-manager, le plus sûr est de générer ce contenu combiné lors de la conversion, plutôt que de supposer que l’agent retrouvera toujours le prompt effectif de son parent. Le hook Pi n’est de toute façon pas exécuté.

### Fichiers à modifier pour ce patch minimal

| Fichier | Modification proposée |
|---|---|
| `prime-agent-runtime/src/rlm/__init__.py` | Ajouter `system_prompt` et `append_system_prompt` à `spawn()`, `_spawn()` et `_RLMNamespace.spawn` ; les sérialiser en `systemPrompt` et `appendSystemPrompt`, en omettant seulement `None`. |
| même fichier | Ajouter les deux clés à `_SPAWN_MANY_KWARGS` et à `_validate_spawn_spec`, pour que `spawn_many` les accepte et les valide avant tout lancement. |
| `crates/pa-core/src/session_engine/rlm_host.rs` | Ajouter deux `Option<String>` à `RlmSpawnRequest`, les autoriser dans `spawn_request_from_payload`, valider les types, les transmettre et refuser les overrides avec `kind="decision"`. |
| `crates/pa-daemon/src/rlm_children/host.rs` | Passer les deux options de la requête à `create_child`. |
| `crates/pa-daemon/src/rlm_children/lifecycle.rs` | Écrire `systemPrompt` dans la config `Create` et convertir `append_system_prompt` en `appendSystemPrompt: [valeur]`, y compris pour une chaîne vide. |
| `crates/pa-cli/src/print_rlm.rs`, `print_runtime.rs` et `print_runtime/faux.rs` | Propager les overrides via `ChildEngineOverrides` et le `SessionEngineConfig` headless, y compris dans la variante faux, **sans muter le `recipe` Arc partagé**. |
| `crates/pa-core/src/prompts/layers/core.md` et tests | Documenter la signature et mettre à jour les littéraux `RlmSpawnRequest` ainsi que les tests Python/Rust. |

Pour ce patch minimal, **aucun changement n’est nécessaire** dans `worker/create.rs`, `agent_engine/config.rs`, `agent_engine/lifecycle.rs`, `resources/mod.rs` ou `prompts/system_prompt.rs` : les réglages y sont déjà consommés. `supervisor/worker_lifecycle.rs` contient déjà `systemPrompt` et `appendSystemPrompt` dans les clés durables rejouées après un redémarrage.

`rlm.create_session()` peut recevoir les mêmes options dans un second patch pour garder une API cohérente, mais il ne faut pas l’inclure dans le patch minimal destiné aux sous-agents.

### Option additive en seconde étape

Si la composition manuelle du bootstrap devient trop fragile, on pourra ajouter un nouveau réglage `additionalAppendSystemPrompt`, distinct de l’existant. Il faudrait alors le traverser jusqu’à `CreateSessionResources`, `SessionEngineConfig` et `ResourceLoaderOptions`, puis l’ajouter **après** la découverte dans `resources/mod.rs`. Il faudrait aussi l’ajouter à la persistance du worker et au chemin headless.

Cette option préserverait automatiquement le bootstrap avant d’ajouter le prompt de l’enfant. Elle est plus invasive ; **je ne la mettrais pas dans le premier patch**.

### Coût mécanique et compatibilité

Ce n’est pas un patch d’une ligne. La réception daemon existe déjà, mais il faut traverser le wrapper Python, la requête Rust, la création de session et le chemin headless. On compte **43 occurrences de `RlmSpawnRequest {` dans 15 fichiers**, entre définition, constructions de production et tests ; les littéraux concernés devront recevoir explicitement les nouvelles valeurs `None`.

Les nouveaux kwargs doivent être refusés clairement par un ancien host plutôt que ignorés silencieusement. Le runtime Python et le daemon patchés doivent être déployés ensemble. Home-manager peut porter le patch et reconstruire le paquet, mais ne peut pas fournir cette sémantique avec la seule configuration actuelle.

### Tests nécessaires avant de l’utiliser pour Superpowers

1. **Tests Python** dans `prime-agent-runtime/test` : forwarding camelCase, omission de `None`, transmission de `""`, types invalides et acceptation par `spawn_many`. Vérifier aussi `rlm.spawn` sur l’objet du REPL, `_RLMNamespace` : c’est là que `subagent_effort` a été oublié.
2. **Tests du parser Rust** : nouvelles clés acceptées, comportement inchangé sans elles, types invalides refusés et overrides refusés avec `kind="decision"`. Tester aussi une valeur qui est un chemin existant, et une qui ne l’est pas.
3. **Test daemon e2e à `cwd` identique** : le projet contient `BOOTSTRAP_MARKER` dans `APPEND_SYSTEM.md`. Un enfant sans option doit le recevoir. Un enfant avec `append_system_prompt="ROLE_MARKER"` doit recevoir le rôle et **ne plus recevoir le bootstrap découvert**, conformément à la sémantique existante.
4. **Test du cas Superpowers** : passer `BOOTSTRAP_MARKER + MAPPING_PRIME_MARKER + ROLE_A_MARKER` à un enfant et `BOOTSTRAP_MARKER + MAPPING_PRIME_MARKER + ROLE_B_MARKER` à un second. Chacun doit recevoir le bootstrap, le mapping Prime et son seul rôle ; le parent ne doit recevoir aucun des deux rôles.
5. Vérifier que le message initial reste `[task from parent]`, que `systemPrompt` remplace bien les couches statiques tout en gardant la queue dynamique, et que les réglages survivent au rejeu du worker.
6. Répéter les tests d’isolation en mode headless et avec `spawn_many`, y compris un e2e inline faux avec `{"systemPrompt":true}`, sans muter le `recipe` Arc partagé.
7. Terminer par une boucle SDD réelle avec un implementer et un reviewer ayant des prompts combinés différents dans le même projet.

Commandes de validation à exécuter dans l’environnement natif des sources, pas dans le kernel prime-agent :

```bash
cargo test -p pa-core
cargo test -p pa-daemon
cargo test -p pa-cli
cd prime-agent-runtime
uv run python -m unittest discover -s test
```

### Limites de cette proposition

Le patch est **proposé, non implémenté et non testé** à la date de ce rapport. Il ne personnalise pas les fichiers `AGENTS.md`/`CLAUDE.md` du `# Project Context`, qui restent découverts depuis le `cwd`. Si un plugin doit aussi recevoir un contexte projet différent, il faut soit l’inclure dans le prompt combiné, soit ajouter un override explicite des context files. Le mapping des alias de modèles `opus`/`sonnet`/`haiku`/`inherit` reste un chantier séparé.

## 12. Rôles absents : planner et relecteurs de plan

Prime-agent 0.10.10 n’a pas d’équivalent de l’agent `Plan`, qui est intégré à Claude Code. `rlm.spawn` ne lance qu’un enfant général ou un enfant `decision`, et aucun mode plan n’a été trouvé dans le source. Le « planner » que le source mentionne est une partie interne du raffinement de la mémoire.

Superpowers n’en a pas besoin : son skill `writing-plans` s’adresse à l’agent principal. **Les règles de l’utilisateur, elles, demandent trois rôles** : un plan écrit par l’agent `Plan`, puis relu par `plan-reviewer` et `spec-correctness-checker`. Ces deux derniers sont des fichiers de `~/.claude/agents/`, que prime-agent ne charge pas.

### Reconstruction proposée, sans le patch de la section 11

1. **Planner** : écrire un fichier de rôle court avec les règles de l’utilisateur : suivre `writing-plans`, ne jamais écrire le code à implémenter, faire ses essais dans le seul dossier prévu pour lui. La tâche donnée à l’enfant lui demande de lire ce fichier, la spec approuvée et le `SKILL.md` de `writing-plans`.
2. **Relecteurs** : reprendre les deux fichiers existants comme fichiers de rôle, après adaptation de ce qui est propre à Claude Code. Chaque relecteur est un enfant neuf, qui reçoit les chemins du plan et de la spec.
3. **Révisions** : renvoyer les remarques au même planner avec `agent_message`. La reprise d’un enfant terminé a été validée (section 8).
4. **Profondeur** : `/rlm-max-depth 1` convient, car la session principale lance directement les trois rôles.

### Limite : aucune restriction d’outils

Dans Claude Code, ces trois agents n’ont ni `Edit` ni `Write`. `rlm.spawn` n’a pas d’option pour restreindre les outils d’un enfant : « ne rien modifier » n’y est qu’une consigne. Le parent peut comparer `git status` et `git diff` avant et après chaque passage, mais ce contrôle ne voit pas les changements hors du dépôt. Une limite plus forte demande une vraie sandbox, qui est un chantier séparé.

Pour le pilote, ces rôles viennent juste après le chargement des règles de l’utilisateur : sans eux, prime-agent ne peut pas suivre son processus de plan.

## 13. Hooks : ce qui est possible depuis Python

Prime-agent n’a pas de système de hooks comme celui de Claude Code. Mais l’agent agit presque toujours à travers un seul processus Python, le kernel : du code chargé dans ce processus peut donc contrôler les commandes et les fichiers, sans patch de prime-agent.

### Deux techniques comparées

- **Monkeypatching** : remplacer la fonction `bash` par la nôtre.
- **Audit hook** : `sys.addaudithook` voit des événements comme « lancer un programme » ou « ouvrir un fichier », et peut les refuser par une exception. Il ne peut plus être retiré une fois ajouté. Prime-agent en utilise déjà un pour suivre les fichiers lus (`prime-agent-runtime/src/rlm/file_guard.py`).

Test du 2026-12-29, avec le runtime Python installé et des commandes sans effet, hors de toute session d’agent :

- commande interdite par `bash` : refusée par les deux techniques ;
- même commande par la fonction `bash` d’origine, par `subprocess` ou par `os.system` : passe avec le monkeypatching, refusée par l’audit hook ;
- écriture Python dans un fichier protégé : passe avec le monkeypatching (seul `bash` était remplacé), refusée par l’audit hook ;
- redirection du shell vers ce fichier : passe avec les deux ;
- mot interdit assemblé dans le shell : passe avec les deux.

**L’audit hook est donc le meilleur choix pour refuser une action.** Il protège contre les erreurs, mais ce n’est pas une sandbox : il ne voit pas ce qu’une commande shell fait elle-même.

### Équivalents des hooks Claude

- **PreToolUse** : possible avec l’audit hook, pour refuser. Aucun moyen prêt à l’emploi de poser une question à l’utilisateur n’a été trouvé.
- **PostToolUse** : possible en enveloppant `bash`, `edit` et `apply_patch`. Le monkeypatching suffit ici, car il ne fait qu’ajouter des notes. Non testé.
- **SessionStart** : inutile, `APPEND_SYSTEM.md` remplit ce rôle.
- **UserPromptSubmit** et **Stop** : impossibles depuis Python, ils relèvent de la partie Rust. Le plus proche de `Stop` est constitué par les gates du mode autonome.

### Installation proposée

Un skill Python **global** est importé à chaque démarrage du kernel, avant le code de l’agent (`kernel/bootstrap/runtime_code.rs`). Un skill de projet ne convient pas : il est ramené à du Markdown.

- **Si l’import du skill échoue, la session continue sans la garde.** Le pilote doit donc vérifier au début de chaque session qu’elle est active.
- Un audit hook qui lance un programme déclenche ses propres événements : il faut empêcher cette récursion si la garde appelle un script externe.
- Les scripts de garde existants de `~/.claude/hooks` attendent le JSON des hooks Claude : les adapter plutôt que les réécrire.
- Pour le pilote, commencer par trois contrôles : `sudo`, chemins protégés et lecteurs audio.

## 14. Workflows : skill Python ou factory

**Le port de Superpowers n’a pas besoin de workflows** : ses skills n’utilisent jamais l’outil `Workflow` de Claude Code. Aucune mention n’en a été trouvée non plus dans les autres plugins et skills installés, et il n’existe pas de workflow enregistré dans `~/.claude/workflows`.

### Équivalent direct : un skill Python

Un workflow Claude Code est un programme JavaScript qui lance des agents, avec des boucles et des conditions libres. **Son équivalent le plus proche est un skill Python** : le guide de prime-agent indique qu’un tel skill peut lancer lui-même des subagents avec `rlm.spawn` (`skills/skill-creator/references/python-skills.md`). Le script se traduit donc de JavaScript en Python, en gardant sa structure :

1. lancer les agents avec `rlm.spawn_many` ;
2. attendre leurs réponses avec `rlm.collect` et un délai positif (section 3) ;
3. décider de la suite avec des `if` et des `for` ordinaires ;
4. rendre le résultat à l’agent principal.

Le skill peut s’arrêter entre deux phases et rendre la main, pour que l’utilisateur donne son accord avant la suivante. Il doit être **global** : prime-agent n’exécute pas le code Python des skills d’un projet.

### La factory

La factory n’est pas un script : c’est une description d’étapes et de règles de passage, que le code Python de prime-agent exécute. Une étape est un subagent ou une fonction Python. Elle apporte ce qu’un skill devrait programmer lui-même : limites de durée et de nombre d’agents, nouvelles tentatives, arrêt et reprise, état conservé après un redémarrage. Elle est désactivée par défaut ; l’utilisateur l’active avec `/factory on`. Son guide s’obtient avec `rlm.factory.help()`, même désactivée.

Ses limites pour le processus de l’utilisateur :

- **Aucune étape n’attend l’accord de l’utilisateur.** Une exécution se met en pause sur un échec ou une limite atteinte, mais le guide indique que les étapes d’attente (`wait`) ne sont pas encore prises en charge.
- **Une étape relancée démarre un nouvel agent**, alors que les remarques de relecture doivent revenir au même planner (section 12).
- **Chaque sortie déclarée en JSON doit être rendue dans un format exact**, sinon l’étape échoue après un nouvel essai. La fiabilité du modèle local sur ce point n’est pas connue.

### Choix

- **Skill Python** : le choix par défaut pour un travail qui a sa propre logique ou qui demande un accord au milieu.
- **Factory** : seulement pour un travail long, sans décision de l’utilisateur, qui doit survivre à un redémarrage.
- **Pilote** : ni l’un ni l’autre n’est nécessaire. Plus tard, avec un modèle local, commencer par un seul agent à la fois.

## 15. Questions et accords de l’utilisateur

### État actuel

Prime-agent 0.10.10 n’a ni demande d’autorisation avant une commande, ni outil équivalent à `AskUserQuestion`. Rien de tel non plus dans la branche `main` lue le 2026-12-29. L’agent peut seulement écrire sa question en texte, finir son tour et attendre la réponse.

### À venir : `rlm.ask_user_choice`

La pull request amont [4343](https://github.com/PrimeIntellect-ai/prime-agent/pull/4343), ouverte et en conflit avec `main` au 2026-12-29, ajoute cette fonction :

- une question, de 2 à 9 options d’une ligne, pas de réponse libre ;
- elle rend le numéro de l’option choisie, ou une erreur si l’utilisateur annule ou si le délai passe ;
- seule la session principale peut l’appeler ; un enfant reçoit un refus qui lui dit de s’adresser à son parent ;
- c’est l’agent qui décide de demander : elle n’arrête pas une commande d’elle-même.

Ne pas appliquer cette pull request localement : elle modifie 63 fichiers.

### Présentation à l’écran

Dans le terminal, la question remplace la zone de saisie : la question, puis les options numérotées, puis une ligne d’aide sur les touches. Un chiffre répond tout de suite ; les flèches et Entrée choisissent ; Échap annule. S’il y a plusieurs questions, la plus ancienne s’affiche d’abord. Un éditeur connecté par ACP reçoit la question comme `session/request_permission` et la présente à sa façon.

Pour Orca : l’option choisie n’est signalée que par un signe `›` et le style de la ligne. Aucune prise en charge des lecteurs d’écran n’a été trouvée dans le source, et aucun signal sonore dans la pull request. Répondre par un chiffre évite de suivre la sélection. À essayer avant de l’adopter.

### Extensions de l’interface

Il n’y a pas de système d’extensions de l’interface. Une ancienne clé `extensions` des réglages est encore tolérée, mais ignorée. Restent possibles :

- un thème et des raccourcis clavier personnels ;
- un autre client : `docs/frontend-contract.md` décrit le protocole du daemon, et le mode ACP sert les éditeurs. C’est un vrai développement, hors du pilote.

### Questions d’un subagent

1. L’enfant envoie sa question et les options au parent avec `agent_message`.
2. Le parent répond s’il connaît la réponse ; sinon il demande à l’utilisateur.
3. Le parent renvoie la réponse au même enfant.

Deux règles à écrire dans les textes du port : l’enfant ne devine jamais une décision qui revient à l’utilisateur ; le parent transmet ces questions sans changer leur sens ni leurs options, et n’y répond jamais lui-même.

### Accords demandés par un hook

La garde de la section 13 peut laisser passer ou refuser, pas demander. Parmi les contrôles de `rule-checks.py`, un seul est écrit pour demander : l’écriture git sur la branche principale, réglée sur `note` au 2026-12-29.

Remplacer « demander » par « refuser, puis l’utilisateur lance lui-même » :

1. la garde refuse et explique pourquoi ;
2. l’agent donne la commande exacte et sa raison ;
3. si l’utilisateur est d’accord, il la tape avec `!` devant. D’après le source, le daemon la lance hors du kernel, donc hors de la garde, et sa sortie revient dans le contexte.

Un « oui » dans la conversation ne suffit pas : la garde ne le voit pas, et l’agent pourrait écrire lui-même un fichier d’accord. Chez un enfant, le refus remonte au parent, puis à l’utilisateur.

## Annexe — preuves de session temporaires

Les rapports de travail détaillés produits pendant l’audit sont disponibles dans l’environnement de session :

- `/tmp/superpowers-dependency-audit.md` ;
- `/tmp/prime-superpowers-tool-mapping.md` ;
- `/tmp/superpowers-root-evidence.md` ;
- `/tmp/superpowers-prime-smoke-result.json` ;
- `/tmp/superpowers-completed-resume-probe.json` ;
- `/tmp/prime-subagent-effort-probe.json`.

Ces fichiers sont temporaires ; les conclusions nécessaires au portage sont consignées dans le présent document.
