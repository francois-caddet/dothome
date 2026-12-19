# Git checks Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Git itself refuses a commit or a push that holds a secret, in every repository of the account, and unformatted Nix files or a message outside Conventional Commits in the repositories that ask for it.

**Architecture:** A home-manager module, `git-checks.nix`, declares three hooks in git's own configuration through `programs.git`. All three run one Python program, `git-checks`, built with the store path of every tool it starts. The program calls gitleaks, nixfmt, committed and convco, and words every refusal itself.

**Tech Stack:** Nix and home-manager; Python 3, standard library only; bash for the tests; from the locked nixpkgs: git 2.56.1, gitleaks 8.30.1, nixfmt 1.5.0, committed 1.1.12, convco 0.7.2.

**Spec:** `docs/superpowers/specs/2026-12-19-git-checks-design.md`, as amended at `4ba798f`. Read it first.

## Global Constraints

- Repository `/home/francois/Devel/nix/dothome`, branch `git-checks`. No task commits on master, pushes, edits `/etc/nixos`, or writes to `~/.gitconfig` or `~/.config/git`.
- Git 2.54 or later. Every program the hooks run comes from the Nix store by its full path.
- Every check ends as accepted (status 0, nothing printed), refused (1) or COULD NOT RUN (2). Git refuses on both 1 and 2. An unexpected error in the program is COULD NOT RUN.
- Refusals are readable by ear: short plain sentences, ASCII, no colour, box or banner. They never hold the secret, text of the checked file or message (an unknown word of `.git-checks` excepted), or a tool's raw output.
- The hooks never wait for input.
- Tests first. Each new case runs and fails for the expected reason before its code exists, recorded with `scripts/run-check.sh LOG LABEL --expect 1 --expect-text TEXT -- COMMAND` (`LOG=/home/francois/.local/state/git-checks/checks.log`) and quoted in the task's report.
- Plant each listed defect alone, in a copy of the whole repository in the session's scratch folder, never in the repository. The unplanted copy must pass first. Report which case went red.
- Every test repository has its own HOME, `GIT_CONFIG_NOSYSTEM=1` and an otherwise empty environment. Secrets are made up when a test runs; none is written in this repository.
- The replay, long test batteries and Nix builds that compile run through `/home/francois/.claude/skills/heavy-jobs/heavy-job run --what TEXT --eta MINUTES --uses cpu -- COMMAND`. An implementer in the background stays in its turn until the job has ended.
- A flake sees only tracked files: `git add` a new file before evaluating. Run `nix fmt` before each commit. Commits follow Conventional Commits with the 11 types, scope `git-checks`.
- One review at the end of each task, before the next task starts.

## Review Focus

Five things the design does not mention, each tested in the task named.

1. A large binary file: the check must not take minutes (Tasks 2 and 3).
2. Git settings that hide text from the check: it must still see everything (Tasks 2 and 3).
3. A submodule, a symbolic link, a deletion or a renamed file: no error, no false alarm (Task 2).
4. A commit from a subfolder or a linked worktree, `git commit -a`, `git commit FILE`: the right content is checked (Task 2).
5. A file name with a space, a line break or a terminal escape: the file is checked, its name printed harmlessly (Task 2).

## Measured for this plan (2026-12-19, throwaway repositories)

1. Git does not tell a hook its event, but the number of arguments does: none at `pre-commit`, one (the message file) at `commit-msg`, two at `pre-push`. `GIT_INDEX_FILE` may be a relative path or a temporary index.
2. `--remerge-diff` skips a merge with three parents or more, with no error. `--diff-merges=separate` shows it once against each parent: a secret typed into the merge comes once per parent, one that a merged branch already holds comes fewer times. `first-parent` would report the second too, under a new fingerprint.
3. Settings can blind gitleaks without an error (`color.ui=always` gives "0 commits scanned" and status 0) or spoil its fingerprints. Two things prevent it; with both, none of some 50 settings hid a finding in silence or changed its line. First, these `--log-opts`, split at single spaces: `--no-color --no-textconv --no-ext-diff --default-prefix --root --pretty=medium --date=default --no-show-signature --no-abbrev-commit --inter-hunk-context=0`. Second, for `core.bigFileThreshold`, `core.attributesFile`, `git replace`, `git -c` and `GIT_TRACE`, the environment Task 3 gives. At commit, `git diff-index --cached -p` needs `--ita-invisible-in-index --text --no-ext-diff --no-textconv`; with `--numstat`, `--text` does nothing.
4. `--text` costs 2 min 44 s for a 100 MB binary file. With `GIT_ATTR_SOURCE` set to the empty tree's name instead (from `git hash-object -t tree /dev/null`, as SHA-256 repositories have another), git ignores every `.gitattributes` and still skips what it takes for binary itself (a NUL byte in the first 8,000): 0.2 s. Only `.git/info/attributes` still counts then: `--text` is added in a repository that has one.
5. gitleaks reads `.gitleaksignore` in its source folder and accepts entries without a commit. Run from an empty folder with `GIT_DIR` absolute, it reads none.
6. For a merge that had a conflict, gitleaks gives the path as `b/PATH`, in the fingerprint too.
7. Reading a folder, gitleaks skips a file that starts like a program, a PDF, PostScript or RTF, such as a message starting with `MZ`; one empty line in front prevents it. The rule `pkcs12-file`, on the name alone, reports line 0, and in a history it never sees a binary file.
8. convco silently uses its defaults when it cannot parse its configuration. Every type needs a `section`. The defaults refuse the type `revert` and a dot in the scope, as in `fix(flake.lock): x`. convco must open a repository, and cannot open one with reftable storage.
9. A configuration that extends gitleaks' defaults can only add to their list of names never read. gitleaks reads its configuration as TOML, whatever the file is called.
10. convco and committed quote the message in their output. convco ends with 1 both on a refusal and on a failure.

## File Structure

- `git-checks.nix`: the module. Its header comment is the documentation: what is checked and when, the exceptions, how to ask for a check or turn a hook off, the limits.
- `git-checks/`: the package, the program, our rules and the build of gitleaks' configuration, the other tools' configuration. `.git-checks`: what dothome asks for.
- `scripts/`: the test set, the shared helper, one test per subject, the replay, the check after the switch.

---

### Task 1: The module's base and the three added rules

**Files:**
- Create: `git-checks.nix`, `git-checks/rules.toml`, `git-checks/gitleaks-config.nix`, `scripts/test-git-checks.nix`, `scripts/lib/git-checks-test.sh`, `scripts/test-git-checks-install.sh`, `scripts/test-git-checks-rules.sh`
- Modify: `flake.nix` (`./git-checks.nix` in the imports of `homeModules.fcaddet`)

**Interfaces, produced:**
- `scripts/test-git-checks.nix`, a function of `{ repo }` like `test-plugin-guard.nix`: `config.fcaddet` and `config.f_caddet` (the built `~/.config/git/config`), `git`, `gitleaks`, `rules` (gitleaks' configuration), `badDefaults.noList` and `badDefaults.sameName` (the same build from stand-in defaults), `plants.oldGit` and `plants.noGit` (activation packages), `index` (the JSON the tests read).
- `git-checks/gitleaks-config.nix`, for callPackage: takes `gitleaks` and `defaults`, by default the `config/gitleaks.toml` of `gitleaks.src`, so that it follows an update by itself.
- `scripts/lib/git-checks-test.sh`, sourced after `common.sh`:
  - `gc_setup` builds the set and the test HOME: the built file, and a `.gitconfig` with a name and an address.
  - `g REPO ARGUMENT...` runs the installed git there, with only bash's folder on PATH. `new_repo NAME`.
  - `fake_token`, `fake_text LENGTH`, `fake_numbers COUNT`.
  - `by_ear FILE` fails on an empty text, a control or non-ASCII character (a fingerprint may hold an accent), or one punctuation mark three times in a row. `no_value FILE VALUE...` fails when a value is in the text.
  - `ok NAME`, `wrong NAME REASON`. Each script ends through `pass` or `fail`, and fails when fewer cases ran than it declares.
- Rule names, part of every fingerprint and so final: `key-as-number-list`, `password-in-url`, `wifi-or-shared-key`.

- [ ] **Step 1: Write `test-git-checks-install.sh`.**
  - `files`: both configurations have the git configuration file; neither declares `~/.gitconfig` nor `~/.config/git/ignore`.
  - `both-read`: git reads the built file and `.gitconfig` together, and a commit has the latter's author.
  - `old-git` (version 2.53.0) and `no-git` (package null): the plant fails with exactly one failed assertion, which names 2.54. Read it as `test-claude-code-assertions.sh` does.
- [ ] **Step 2: Write `test-git-checks-rules.sh`.** It runs gitleaks with `rules` on one generated file per case, and checks the rule and the line. `N` is a number up to 255, `VALUE` a random text.
  - `key-as-number-list`, 16 numbers each: `network_key = [ N N ... ];` on one line, with one number per line, and with an ordinary comment after the bracket; YAML `network_key: [N, ...]`; YAML with one dash line per number, with and without a comment on the name's line; Rust `const PSK: [u8; 16] = [...];` in hexadecimal and in decimal; JSON `"network_key": [N, ...]`; names with `psk`, `secret` and `passw`, also in capitals.
  - `password-in-url`: `postgres://app:VALUE@db.example/app`, `https://user:VALUE@host.example/`.
  - `wifi-or-shared-key`: Nix `psk = "VALUE";`, YAML `passphrase: "VALUE"`, `wpa_passphrase='VALUE'`, and NetworkManager's `psk=VALUE`, unquoted and alone on its line.
  - gitleaks' own rules: a GitHub token, also in a file named `package-lock.json`.
  - `gitleaks:allow` on the line above a list does not count: caught.
  - `build`: `badDefaults.noList`, where the list of names is not in its place, and `badDefaults.sameName`, where a default rule has the name of one of ours, do not build, each with its own message.
  - No finding: 15 numbers; a `go.sum` with checksums and `api` in its module names; a `package-lock.json` with its usual checksums; 16 numbers named `pins`; `gitleaks:allow` on the line, and on the first line of a Nix and a YAML list; `${DB_PASSWORD}`, `$TOKEN` or `<password>` as the password; `postgres://postgres:postgres@localhost:5432/test` and `postgres://user:password@localhost/db`; `ssh://git@github.com:22/x`; `pskFile = "/run/secrets/wifi-psk";`; `psk = "@wifi_psk@";`; `psk=$WIFI_PSK`.
- [ ] **Step 3: See them fail,** with the defaults unchanged as `rules`. All fail but the GitHub token in an ordinary file and the no-finding cases.
- [ ] **Step 4: Write the module's base and the rules.** The module sets `programs.git.enable` and one assertion: the package is not null and at least 2.54. It leaves unset `programs.git.ignores`, and `programs.git.hooks`, which would set a global `core.hooksPath`. `rules.toml` holds our three rules and the one name never read, `go.sum`. They start from `trial-rules.toml` in `/home/francois/.local/state/claude-code-plugins-migration/reference/git-checks-2026-12-19/`. The trial rules miss two forms above, the comment after the opening of a list and the unquoted `psk=`, and refuse the two test addresses.
- [ ] **Step 5: Write `gitleaks-config.nix`.** It reads the defaults, puts our list of names in the place of `paths` in `[allowlist]`, keeps every other allowed value and stop word, adds our rules, and writes TOML with `tomli-w`, a build dependency only. The build fails when that list is missing or empty, when the result has fewer distinct rule names than the defaults and ours together, and when gitleaks with the result misses a token made up during the build in a `package-lock.json`.
- [ ] **Step 6: Run both tests** (the install test through heavy-job). Expected: PASS.
- [ ] **Step 7: Plant.** No assertion: `old-git`, `no-git`. Each added rule removed: its cases. No default rules: the GitHub token. 16 lowered to 15: the 15 numbers. The default list of names left in, without the build's own check: the token in `package-lock.json`. `go.sum` left out of our list: `go.sum`. Each of the first two build checks removed: `build`.
- [ ] **Step 8: `nix flake check`, commit** (`feat(git-checks): install git and the added secret rules`). **Review.**

---

### Task 2: Secrets at commit

**Files:**
- Create: `git-checks/package.nix`, `git-checks/git-checks.py`, `scripts/test-git-checks-commit.sh`
- Modify: `git-checks.nix`, `scripts/test-git-checks.nix`

**Interfaces, produced:**
- The command `git-checks secrets [ARGUMENT...]`: 0 arguments is `pre-commit`, 1 is `commit-msg`, 2 is `pre-push` (Task 3). Any other number, and 2 until then, is COULD NOT RUN.
- The hook `dothome-secrets`, one name for all its events, so one setting turns the whole secret check off.
- `package.nix`, for callPackage, takes at least `git` (the module passes `programs.git.package`), `gitleaks`, Task 1's configuration and `python3`, and gives `bin/git-checks`. Placeholders are replaced and checked as in `claude-code/plugin-guard.nix`. Python runs with `-I`: nothing is imported from the repository.
- In `git-checks.py`:
  - `Finding`: `commit`, `path` (empty for a message), `first_line`, `last_line`, `rule`, `fingerprint`.
  - `staged_files() -> list[StagedFile]`: `path`, `content`, `changed` (the line numbers the commit changes).
  - `scan_folder(files: dict[str, bytes], allow_comment: bool) -> list[Finding]`, `allow_comment` false for messages.
  - `refuse(text)` and `could_not_run(reason)`, which end the program.
- In the test set: `checks` (the package), and `broken.VARIANT` (the configuration file with a package whose gitleaks is a stand-in): `missing`, `errorStatus` (an error line, status 1), `errorLine` (an error line, status 0), `noReport` (the finding status, no report), `skippedFile` (status 0, fewer bytes scanned than written).

**Decisions:**
- The list of staged files comes from `git diff-index --cached --ita-invisible-in-index --raw -z`; without that option it holds files added with `git add -N`, which the commit does not. No name is read from a patch, where git quotes it even with `-z`. A file and its patch are matched by path, never by order, since a file that becomes a link is one entry and two parts: the patch is asked for by path, with `--literal-pathspecs`, and with both paths for a rename. Content comes from `git cat-file`, never from the working folder or through filters. Submodules, symbolic links, deletions and binary files are left out. Binary means a NUL byte in the first 8,000, read by the program itself, so no attribute or setting decides it.
- A line is changed when the commit adds or changes it (measured item 3), compared with the empty tree before the first commit; while a merge is being finished, when it differs from every parent. Moving a file changes no line.
- Every git call has `GIT_NO_REPLACE_OBJECTS=1` and no `GIT_TRACE` variable.
- A finding is reported when one of its lines is changed; on line 0, when the commit adds or changes the file.
- Every `.p12` and `.pfx` file, in any case, that `git diff-index --cached --ita-invisible-in-index -z --no-renames --name-only --diff-filter=d` lists is a finding of the rule `pkcs12-file` at line 0: binary, text, link or moved. While a merge is being finished, only when it is listed against every parent. gitleaks' own finding of that rule counts as the same one.
- `scan_folder` writes each file under its own path in a subfolder of a private temporary folder, after one empty line that it takes off the line numbers again, and removes the folder at the end.
- Reading a folder, gitleaks takes a file for an archive, and skips it without a word, when the last part of its path holds `.br`, `.gz`, `.zip`, `.tar` or another such mark anywhere, as `app.broker.yaml` does (found in Task 1's review; reading a history, it does not). Such a file is written under a name without the mark that keeps its extension where that is not the mark itself, since some default rules look at it, and its findings get the real path back. Whatever the names, the number of bytes gitleaks says it scanned must be the number written, `go.sum` left out: a difference is COULD NOT RUN.
- gitleaks runs with dothome's configuration, `--redact=100`, a JSON report and the status 42 for findings. Accepted: status 0, no ` ERR ` or ` FTL ` line, a readable report. Findings: 42 and a report that names at least one. Anything else: COULD NOT RUN.
- The message is read down to the first line that ends with ` ------------------------ >8 ------------------------`, whatever the comment mark before it. gitleaks gets `--ignore-gitleaks-allow` for it.

**Fixed wording, which the tests look for:**
- `Commit refused: 1 possible secret.` (or `2 possible secrets.`), then `File PATH, line N, rule RULE.` or `The message, line N, rule RULE.` for each.
- For a file: take the secret out, or, if it is not one, put the comment `gitleaks:allow` on that line or on the first line of a list; then stage the file again.
- For a `.p12` or `.pfx` file, a sentence without a line: such a file usually holds a private key; take it out of the commit. If it belongs in the repository, such as a test certificate, commit it with `--no-verify`; the push then prints the fingerprint to record.
- For a message: reword it; git kept it. Run the same `git commit` again, with its own options and `-e -F PATH` in place of the message, and `-v` too when the file holds the cut line. When the file is `MERGE_MSG`: `git commit -e -F PATH`, and a message typed in the editor must be typed again. PATH is absolute and quoted for the shell, as `$'...'` when it is not ASCII.
- `COULD NOT RUN: `, the reason, then: nothing was checked, so git refuses; the fault is in dothome's checks.
- Findings come in the order of commit, path and line; gitleaks gives them in none. Control and non-ASCII characters in a name are printed as escapes.

- [ ] **Step 1: Write `test-git-checks-commit.sh`,** with real commits and merges. A refused case checks the status, that HEAD did not move, the wording with the right path, line and rule, `by_ear` and `no_value`. An accepted case checks that the commit exists and the hooks printed nothing.
  - `clean`: a repository's first commit, accepted. `token`: refused in the first commit and in a later one, also in a SHA-256 repository.
  - `numbers-changed`: a list on several lines committed with `--no-verify`, then one number changed under the unchanged name, refused. `old-line`: another line of that file changed, accepted.
  - `allow`: `gitleaks:allow` on the line, and on a list's first line, accepted.
  - `attributes`: files marked `-diff` and `binary` in `.gitattributes`, `-diff` in `.git/info/attributes` and in a `core.attributesFile`, and `core.bigFileThreshold=10`, refused.
  - `skipped-names`: a token in `package-lock.json`, in `yarn.lock`, in an `.svg`, below `node_modules/`, in `app.broker.yaml` and in a text file named `notes.zip`, and a password in the address of a `resolved` line of `package-lock.json`, refused. Task 1's `go.sum`, accepted.
  - `p12`: a binary `.p12`, one whose name has an accent, a binary `.PFX`, and another file renamed to `.p12`, refused; one deleted, one that a merged branch holds, and a tracked one changed but not staged, accepted.
  - `pem`: with a private key, refused; with only a certificate, accepted.
  - `own-config`: a `.gitleaks.toml` that allows everything, and a `.gitleaksignore` that names the finding, staged then untracked, change nothing: refused.
  - `message`: a token in the body, in a `#` line, beside `gitleaks:allow`, and in a message starting with `MZ`, refused. Below the cut line of `git commit -v`, accepted, also with `core.commentChar` set to `;`.
  - `message-kept`: the command the refusal gives commits once the token is out, with nothing added to the message: from a subfolder, after `--amend` (still one commit), `-a`, `-v` and `git merge -m`, and in a folder whose name has a space and an accent.
  - `forms`: `git commit -a`, `git commit FILE`, a subfolder and a linked worktree, refused with the path from the repository's top.
  - `partial`: token in the working folder only, accepted; staged, then removed from the working folder, refused. A `.p12` added with `git add -N` beside another file that is committed, accepted.
  - `merge-conflict`: the other branch holds a token committed with `--no-verify`. Finishing the merge is accepted; with another token typed in the resolution, refused for that one only.
  - `not-files`: a submodule, a symbolic link, a deletion and a renamed file that holds a token, accepted. A file that becomes a link, and a link that becomes a file, in the same commit as a token in a known file later in the alphabet: refused, with the token's path and line.
  - `names`: a space, an accent, a line break and an escape character, refused and printed as escapes.
  - `large`: a 20 MB random file that starts with a NUL byte, committed within 3 seconds.
  - `own-hooks`: a hook in `.git/hooks`, and one in a repository's own `core.hooksPath`, still run, and a token is still refused there.
  - `off`: the repository that turned the hook off accepts the token; another refuses it.
  - `no-terminal`: with no terminal and an input that never ends, a commit finishes within 60 seconds.
  - `broken`: each variant refuses a clean commit with COULD NOT RUN.
- [ ] **Step 2: See it fail:** the refused cases, because the commit was made.
- [ ] **Step 3: Write the package, the program and the hook. Run the test.** Expected: PASS.
- [ ] **Step 4: Plant.**
  - Findings not limited to changed lines: `old-line`, `merge-conflict`, `not-files`. Only a finding's first line compared: `numbers-changed`.
  - The working folder read: `partial`. No `--text`: `attributes`. Binary files not left out: `large`. The default list of names left in, as in Task 1: `skipped-names`. No check of names, then no `--cached` in it, then no `-z`: `p12`. Nothing checked before the first commit: `token`. No `--config`, with the files at the root of the scanned folder: `own-config`.
  - The cut line ignored, then the added empty line left out: `message`.
  - Files with an archive's mark written under their own names: `skipped-names`. The number of bytes not compared: `broken`, `skippedFile`.
  - Error lines ignored: `broken`, `errorLine`. gitleaks' report printed, without `--redact`: `token`.
- [ ] **Step 5: Run Task 1's tests again, commit** (`feat(git-checks): refuse a secret at commit`). **Review.**

---

### Task 3: Secrets at push, and the replay

**Files:**
- Create: `scripts/test-git-checks-push.sh`, `scripts/replay-git-checks.sh`
- Modify: `git-checks/git-checks.py`, `git-checks.nix` (event `pre-push`), `scripts/test-git-checks.nix` (variants with status 0: `sawNothing`, "0 commits scanned"; `noCount`, no such line)

**Interfaces:**
- Consumes: `Finding`, `scan_folder`, `refuse`, `could_not_run`.
- Produces `scan_commits(revisions: list[str], exceptions: set[str]) -> list[Finding]`, and the command `git-checks history REVISION...`, which takes the arguments of `git log` that choose commits, applies no `.gitleaksignore`, and prints one line per finding: the fingerprint, or `COMMIT:message:RULE:LINE`. Until the switch it is run from the test set's `checks` package. Status 0 without a finding, 1 with, 2 could not run. An argument with a space is COULD NOT RUN.

**Decisions:**
- The revisions are the local object of each line git gives, except deletions, then `--not --remotes`. No line left: accepted.
- `git rev-list` runs on them first; if it fails, COULD NOT RUN. gitleaks reads the content as measured items 3 to 5 say, in two runs over the same revisions: `--max-parents=2 --remerge-diff`, then `--min-parents=3 --diff-merges=separate`. A finding of the second run counts, once, when the same path, rule and line come at least as many times as the commit has parents. The column is left out: it changes with the lines around. The cost: a line with two tokens that a merged branch already holds is reported again, with a fingerprint to record. The messages, read whole, go through one `scan_folder` call, one file per commit.
- `.p12` and `.pfx` names are looked for with `git log --no-renames --name-only --diff-filter=d -z`, in the same two runs: same revisions, options (with a format of its own in place of `--pretty`), environment and rule for three parents. The fingerprint is `COMMIT:PATH:pkcs12-file:0`, as gitleaks gives it for a text file; a finding of both counts once. The exceptions apply.
- The environment of both runs: only the installed git on PATH; `GIT_NO_REPLACE_OBJECTS=1`; no `GIT_TRACE` variable and no `GIT_CONFIG_PARAMETERS`; `core.bigFileThreshold=512m` and `core.attributesFile=/dev/null`, added through `GIT_CONFIG_COUNT`.
- A run gives no count of commits, or "0 commits scanned" while `git log --numstat`, with the same options and environment, shows added lines: COULD NOT RUN.
- The exceptions are the lines of `.gitleaksignore` in HEAD that start with a full commit name. They never apply to a message.
- The fingerprint is printed as gitleaks gives it, accents included, with only control characters escaped; the sentence has the real path: without `b/` (measured item 6) when the commit has no file at the printed one.

**Fixed wording:** `Push refused: ` and the count; `Commit SHORT, file PATH, line N, rule RULE.` or `Commit SHORT, its message, line N, rule RULE.`; for content, `Fingerprint: ` and the fingerprint, alone on a line. Next step: take a real secret out of the commit, or reword the message, with `git commit --amend` for the last commit or `git rebase -i` for an older one; what is not a secret gets its fingerprint on a line of `.gitleaksignore`, committed; then push again.

- [ ] **Step 1: Write `test-git-checks-push.sh`,** with real pushes to bare repositories. A refused case also checks that the remote received nothing.
  - `clean`: a first push, accepted.
  - `no-verify`: a token committed with `--no-verify`, refused at the first push to a new remote with its fingerprint; the same when a later commit took the token out.
  - `cherry-pick`: a token brought by a cherry-pick, refused.
  - `merge`: a token typed while resolving a conflict, added to a clean merge, and added to a merge of three branches, refused with the real path. So is one typed at the end of a file that only one of three merged branches has, and one at the end of a known file in a saved stash (`git stash -u`) made into a branch. A merge of three branches, one of which holds a token with its exception: accepted.
  - `message`: refused, without a fingerprint. `attributes`: files that only `.gitattributes` hides, refused.
  - `exceptions`: the fingerprint in an untracked or only staged `.gitleaksignore`, or committed without its commit name, refused; committed whole, accepted, also for both kinds of merge, a file name with an accent and a SHA-256 repository.
  - `skipped-names` and `pem`: Task 2's files, committed with `--no-verify`, the same results.
  - `p12`: a binary `.p12` and a binary `.pfx`, committed with `--no-verify`, refused with their fingerprints; accepted once these are committed in `.gitleaksignore`. Renamed to such a name, and added to a merge of three branches, refused. Deleted when the remote already has it, accepted.
  - `own-config`: a committed `.gitleaks.toml` that allows everything, refused.
  - `known`: commits a remote-tracking branch already has, accepted.
  - `refs`: `--all` with several branches, a tag, a linked worktree and a bare repository, refused; a deletion and a push with nothing new, accepted.
  - `settings`: refused, with the whole fingerprint, under each of `color.ui=always`, `format.pretty=oneline`, `log.date=relative`, `log.showRoot=false`, `log.abbrevCommit=true`, `diff.interHunkContext=50` with two changes in one known file, `log.showSignature=true` with a signed commit, `core.bigFileThreshold=10` (set, and given with `git -c`), `-diff` in a `core.attributesFile` and in `.git/info/attributes`, a commit that `git replace` hides, and `GIT_TRACE=1`.
  - `large`: Task 2's file, pushed within 10 seconds.
  - `own-hooks`: a `pre-push` in `.git/hooks`, and one in a local `core.hooksPath`, each receive the list of commits.
  - `broken`: every variant, the two new ones included. `history`: its lines and three statuses.
- [ ] **Step 2: See it fail:** the refused cases, because the push went through.
- [ ] **Step 3: Write the push check and `history`. Run the test.** Expected: PASS.
- [ ] **Step 4: Plant.**
  - No `--remerge-diff`, then no second run, then `first-parent` in it, then the column kept in the comparison: `merge`. Each option and each part of the environment that `settings` names left out in turn: `settings`. No `--not --remotes`: `known`.
  - The default list of names left in, as in Task 1: `skipped-names`. No check of names, then no `--diff-filter`: `p12`.
  - No empty attribute source: `attributes`, whose repository has `attr.tree=HEAD`; without that setting, git reads no `.gitattributes` from an empty folder.
  - gitleaks run in the repository's folder, then entries without a commit kept: `exceptions`. The first one without `--config` too: `own-config`.
  - No "0 commits" guard: `broken`, `sawNothing` and `noCount`. The empty tree's SHA-1 name written in: `exceptions`.
- [ ] **Step 5: Write `replay-git-checks.sh ROOT`.** It finds the repositories below ROOT, linked worktrees left out, and runs `git-checks history --all --since=2026-01-01 --author=[Cc]addet` in each that has such commits, six at a time. It writes nothing in them and never prints a value. First it must find a token planted in a throwaway repository. PASS when nothing is found beyond the three known findings: two in `mcus/alif-b1`, `tools/ahi-probe/src/main.rs`, one in `llms/tts/burn-tts`, `CLAUDE.md`. No repository, no commit or no planted token found: COULD NOT RUN.
- [ ] **Step 6: Run it on `/home/francois/Devel`** through heavy-job. Expected: PASS. A new false finding goes back to the rules, with a case in Task 1's test. A real secret stops the work: tell the user its place and rule at once.
- [ ] **Step 7: Run the earlier tests again, commit** (`feat(git-checks): refuse a secret at push`). **Review.**

---

### Task 4: The checks a repository asks for

**Files:**
- Create: `git-checks/committed.toml`, `git-checks/convco.yaml`, `.git-checks`, `scripts/test-git-checks-asked.sh`
- Modify: `git-checks/git-checks.py`, `git-checks/package.nix` (adds `nixfmt`, `committed`, `convco`), `git-checks.nix`, `scripts/test-git-checks.nix` (variants `noNixfmt`, `noCommitted`, `noConvco`)

**Interfaces:**
- Consumes: `staged_files`, `refuse`, `could_not_run`.
- Produces the hooks `dothome-formatting` (`pre-commit`, `git-checks formatting`) and `dothome-commits` (`commit-msg`, `git-checks commits FILE`), and `asked_checks() -> set[str]`.

**Decisions:**
- `asked_checks` reads `.git-checks` from the index; spaces around a word do not count. Both hooks refuse an unknown word before anything else.
- nixfmt gets each staged `.nix` content on standard input, with `--check` and `--filename=staged.nix` (an accent in the name makes it fail without a locale). Status 0 is formatted; 1 with exactly `staged.nix: not formatted` is unformatted; 1 with a first line `staged.nix:LINE:COLUMN:` is not valid Nix; anything else is COULD NOT RUN.
- `commits` works in this order: unknown word; cherry-pick, revert or rebase under way, accepted (`CHERRY_PICK_HEAD` and `REVERT_HEAD` through `git rev-parse --verify --quiet`, since reftable storage has no such files; `rebase-merge` and `rebase-apply` through `git rev-parse --git-path`); cut line and comment lines taken off (`git stripspace --strip-comments`); empty message, refused; git's own first lines, accepted; the two tools, always both.
- Git's own first lines: `Merge ` and a text, `Revert "` and `Reapply "` with the closing quote, `fixup! `, `squash! `, `amend! `.
- convco runs in an empty repository made in the temporary folder with `--ref-format=files`, with no git variable of the real one.
- A tool that refuses is also given `chore: x`. If it refuses that too, or ends with a status other than 0 or 1: COULD NOT RUN.
- `convco.yaml` lists the 11 types, each with a `section`, and a `scopeRegex` for any text without parentheses. The package's build fails unless `convco -c FILE config` gives both back. `committed.toml` starts from `trial-committed.toml`, in the folder Task 1 names.

**Fixed wording,** after `Commit refused: `:
- Unknown word: names `.git-checks`, the word, and the two that exist.
- `File PATH is not formatted.` for each, then run `nix fmt` and stage the files again. Or `File PATH is not valid Nix, line N.`
- Message, one or several of: the first line must be a type, an optional scope in parentheses, a colon, one space and a description, for example `fix(scripts): name the missing file`; the type must be one of the 11, listed; leave one empty line before the body; a BREAKING CHANGE footer needs a text; the message is empty. Then how to open it again, as in Task 2. A tool's reason that matches none gives them all.

- [ ] **Step 1: Write `test-git-checks-asked.sh`,** with the same checks on refused and accepted cases as in Task 2.
  - `not-asked`: without `.git-checks`, an unformatted file and the message `whatever`, accepted.
  - `first-commit`: the commit that adds `.git-checks` is itself checked.
  - `words`: empty lines, `#` lines and spaces, accepted; `formating` refused and named, at `git commit` and at `git merge`.
  - `index`: the staged `.git-checks` decides.
  - `formatting`: unformatted refused, formatted accepted; a partial commit judged on what is staged, both ways; a syntax error refused with its line; an unformatted file whose name has an accent, refused by name; a deleted file, a link named `x.nix`, a `.nix` file added with `git add -N` and an unformatted file of another kind accepted; working folder and index unchanged.
  - `faults`, refused with their sentences. Seen only by convco: `feat:no space`. Only by committed: a body right under the first line; a breaking change footer without text. By both: `scripts: x`, `just words`, `feat(): x`.
  - `good`, accepted: each type; `fix(flake.lock): x`; `feat(scripts)!: x`; "breaking change" in lowercase in a body; footers `Refs: #1` and `Co-Authored-By:`; a message from an editor, with git's comment lines.
  - `git-writes`: the six first lines, accepted; `Merged x`, `Revert the change` and the text of `git merge --squash`, refused.
  - `empty`: refused with `--allow-empty-message`.
  - `under-way`: a cherry-pick and a revert finished after a conflict, and a reword in a rebase, accepted with `whatever`; right after, `whatever` is refused.
  - `own-config`: `committed.toml`, `.versionrc` and `.convco` that allow the type `whatever` change nothing: refused.
  - `reftable`, with `init.defaultRefFormat=reftable` in the test's `.gitconfig`: a good message, and `whatever` to finish a cherry-pick after a conflict, accepted.
  - `quiet`: a faulty first line that holds a token, refused by both `commit-msg` hooks, neither printing it.
  - `broken`: the three variants.
- [ ] **Step 2: See it fail:** the refused cases, because the commit was made.
- [ ] **Step 3: Write the checks, the configuration files and the hooks. Run the test.** Expected: PASS.
- [ ] **Step 4: Plant.**
  - Each tool's verdict ignored in turn: its own `faults`.
  - One `section` missing: the build fails; without the build's check too: `good`. The default `scopeRegex`: `good`.
  - Unknown words skipped: `words`. `.git-checks` read from the working folder: `index`. committed run in the repository without `--config`: `own-config`. nixfmt given the working file: `formatting`.
  - Operations under way not looked for: `under-way`; looked for as files: `reftable`. No `--ref-format`: `reftable`. The real name given to nixfmt: `formatting`. A tool's output printed: `quiet`.
- [ ] **Step 5: Add dothome's `.git-checks`,** both words and a comment line that points to `git-checks.nix`, and complete the module's header comment. It gives the way to commit a `.p12` that belongs there, the design's limits, and four more: with a `.git/info/attributes`, a push reads binary files too, slowly; a push of more than about 3,200 references ends with COULD NOT RUN; a finding in a file whose name holds a line break cannot be exempted; a `.p12` that two merged branches both changed, settled by taking one side, is refused at push under a new fingerprint.
- [ ] **Step 6: Run the earlier tests again, commit** (`feat(git-checks): check formatting and messages where asked`). **Review.**

---

### Task 5: Everything together, ready to install

**Files:**
- Create: `scripts/check-git-checks-live.sh`

**Interface:** no arguments; it uses the HOME and PATH it is started with, only reads the user's configuration, and works in throwaway repositories. PASS needs all of these:
- The git on PATH is 2.54 or later, and `git hook list --show-scope` names the three hooks for their events, all `global`.
- A clean commit and push are accepted. A made-up token is refused at commit, and at push after `--no-verify`.
- With a `.git-checks`, an unformatted file and a faulty message are refused.
- A repository's own hook still runs, in `.git/hooks` and in its own `core.hooksPath`.

- [ ] **Step 1: Write it and see it fail** with the user's real configuration, where nothing is installed: `dothome-secrets` is not listed.
- [ ] **Step 2: See it pass** with the tests' HOME and the installed git first on PATH. **Commit** (`test(git-checks): check the hooks after the switch`).
- [ ] **Step 3: Run every check at that commit.** Under one heavy-job: the install test, `nix flake check` and the build one after the other, then the four other tests side by side. Expected: PASS for all.
  - `scripts/build-configs.sh OUT_DIR --system /etc/nixos nixos-framework-desktop francois --with-this-repo`. In the new home-manager generation, `home-files/.config/git` holds `config` and nothing else.
  - The replay, if a rule or the program changed since Task 3.
  - `git-checks history origin/master..git-checks` in dothome: status 0.
- [ ] **Step 4: Measure the cost:** twenty small commits with the hooks and twenty without, alternating. Report both medians.
- [ ] **Step 5: Record what the switch must not change,** in `/home/francois/.local/state/git-checks/before-switch`: the sha256 of `~/.gitconfig` and `~/.config/git/ignore`, and whether `~/.config/git/config` exists (expected: no).
- [ ] **Step 6: Review** of this task and of the whole branch. After any fix, Step 3 again at the new commit. Then give the user the results and the next section.

---

## The user's steps

No agent runs these. From step 3 on, the hooks apply to every session and tool.

1. Merge and push:
   - `git -C /home/francois/Devel/nix/dothome switch master`
   - `git -C /home/francois/Devel/nix/dothome merge --ff-only git-checks`
   - `git -C /home/francois/Devel/nix/dothome push origin master`
2. Update the system's copy of dothome, after a backup of its lock file:
   - `sudo cp -a /etc/nixos/flake.lock /etc/nixos/flake.lock.before-git-checks`
   - `sudo nix flake update home-fcaddet --flake /etc/nixos`
3. `sudo nixos-rebuild switch --flake /etc/nixos#nixos-framework-desktop`
4. Say it is done; the agent then runs the check below.
5. On the work machine, when convenient: `home-manager switch --flake github:francois-caddet/dothome#f_caddet`. If `~/.config/git/config` already exists there, home-manager refuses to replace it: first move its content into `~/.gitconfig`. Then, in a new shell, `git hook list --show-scope pre-commit` must name `dothome-secrets`; otherwise an older git comes first on PATH and nothing is checked.

### After the switch (agent)

- [ ] `scripts/check-git-checks-live.sh` in a new shell. Expected: PASS.
- [ ] `~/.gitconfig` and `~/.config/git/ignore` are as recorded; `~/.config/git/config` is a link into the Nix store.
- [ ] `scripts/test-build-configs.sh worktree`, which commits in repositories of its own. Expected: PASS.

### The first push of `mcus/alif-b1` and of `llms/tts/burn-tts`

Nothing here changes these projects. `alif-b1` has no remote yet, so its first push checks its whole history and is refused, with two fingerprints: `tools/ahi-probe/src/main.rs`, lines 36 and 39 of commit `38d342c`. Both are test patterns.

1. Check that the refusal names only those two; look at anything else first.
2. Put the two fingerprints, as printed, on two lines of `.gitleaksignore` at the top of that repository, and commit it the way that project accepts commits.
3. Push again, from a folder where that commit is the last one.

If that history is rewritten first, the fingerprints change: use the new ones.

The same holds for `burn-tts`, which has no remote either, with one fingerprint: `CLAUDE.md`, line 251 of commit `72cb20e`, an ordinary sentence.

## Undo

- One hook, everywhere, at once: `git config --global hook.dothome-secrets.enabled false`, which writes to `~/.gitconfig`. To turn it on again: `git config --global --unset hook.dothome-secrets.enabled`.
- The installation, right after the switch: `sudo nixos-rebuild switch --rollback`, then `sudo cp -a /etc/nixos/flake.lock.before-git-checks /etc/nixos/flake.lock`, so that the next switch does not bring it back.
- For good: on a branch, take `./git-checks.nix` out of the imports in `flake.nix` and delete dothome's `.git-checks`; then the user's steps 1 to 3 again.
