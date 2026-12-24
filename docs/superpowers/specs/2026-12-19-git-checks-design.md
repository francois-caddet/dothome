# Git checks: no secret, formatted Nix files, conventional commit messages

Design, 2026-12-19, approved by the user that day with the check of the whole commit message (`2bde884`).
Amended the same day after the review of the plan: files gitleaks skips by name, `.p12` files, merges of three branches or
more, and the limits found by trial. The amendment is approved with the plan. Decisions marked USER are the user's; those marked CALL are the author's, open to correction.

## Intent

Git itself refuses a commit that contains a secret, has unformatted Nix files, or has a message outside Conventional
Commits. A leak "must never be committed" (USER, 2026-12-15); today only a scan run by hand before a push stands in the
way. The two other rules should hold without anyone having to remember them.

## Goals

1. Secrets are checked in every repository of the user's account, with nothing to set up in a repository (USER).
2. Formatting and commit messages are checked only in repositories that ask for it, dothome first (USER).
3. A repository's own hooks keep working, unchanged.
4. Every refusal can be read by ear: short plain sentences, no colour, no box, no banner. It says what is wrong, where,
   and what to do next. It never shows the secret.

## Non-goals

- Stopping someone who wants to skip the checks: `git commit --no-verify` exists.
- Cleaning secrets out of commits that already exist.
- Checks for people who do not use dothome. A project that gets other contributors can add git-hooks.nix later; its hooks
  run beside these.
- A rule on commit messages in the global CLAUDE.md: later, when the user says so (USER).

## What would make it a failure

- A check that cannot run and stays silent. It must refuse and say COULD NOT RUN. At commit it then names `--no-verify`, as
  the push checks for secrets again; at push it asks only for a repair (USER, 2026-12-20).
- False alarms frequent enough that the user turns it off.
- A repository that loses its own hooks, such as the git-lfs hooks of `llms/supertonic`.

## Approaches

1. **Hooks in git's own configuration, installed by home-manager. Chosen (USER, "Ok for now").** Git 2.54 and later run
   hooks declared as `hook.NAME.event` and `hook.NAME.command`, in addition to the repository's own. Trades off: an older
   git ignores them without a word.
2. **A global `core.hooksPath`.** Works with older versions. Git then ignores every repository's `.git/hooks` unless ours
   call them, and the repositories that set their own `core.hooksPath` (`bcbl`, `mcus/alif-b1`) escape the checks.
3. **git-hooks.nix in each repository.** The checks travel with the project. It needs a development shell in each one,
   entered once per clone; a new or forgotten repository has no secret check.

## What happens, and when

1. **Commit or amend** (`pre-commit`): secrets in the staged content; formatting, if asked for.
2. **Commit, amend or merge** (`commit-msg`): secrets in the message; its form, if asked for.
3. **Push** (`pre-push`): secrets in the content and the messages of every commit about to be published.

A cherry-pick or a revert that meets no conflict runs none of the commit events, and neither does `--no-verify`. A rebase
runs none, with or without a conflict, except for a commit that `git rebase -i` rewords without a conflict; `git am` runs
none (measured again during Task 2). The check at push is what catches those.

### Secrets

- Tool: gitleaks, with its default rules, one of them replaced by two narrower ones, and three more (CALL, after a comparison with trufflehog that the user asked
  about; see Measured). It never contacts another service. trufflehog, which by default tries each candidate with the service it seems to belong to, stays
  a tool to run by hand, to learn whether a leaked key still works.
- gitleaks has a list of file names it never reads (lock files, `go.sum`, SVG images, `node_modules` and others). It is not
  used, except for `go.sum`, which holds only checksums (USER, 2026-12-19): a tool that writes a lock file can put the
  password of a private package server in it.
- A file named `.p12` or `.pfx` is refused at commit and at push, whatever it holds (USER, 2026-12-19): it is the usual
  container of a private key, and nothing can read it without its password. A `.pem` file is judged on its content: a
  private key is refused, a certificate is accepted.
- The rule replaced is gitleaks' own `private-key` (USER, 2026-12-23). Its pattern runs from a BEGIN line over at least 64
  characters of anything to the first KEY and dashes. So an empty example of a key, with fewer than 64 characters inside, is
  taken together with the next block up to the next key's BEGIN line: a real key filled in below an example is then not new
  where the finding starts, and goes out unseen, and a change between two examples is refused with no secret in it. Two
  rules take its place (USER, 2026-12-23, after one pattern stopping at the next END or BEGIN line still let a lone BEGIN
  line take the next key's BEGIN line, so that key's body was in no finding). Both need at least 64 characters with no five
  dashes in a row, so a block never runs past the first line of the next one, and both take five dashes or more before the
  line that ends them (a removed line of a patch, a comment of SQL or Lua):
  1. `private-key`, its name kept: from a BEGIN line to the next END line that names a key, and no further on that line,
     a whole key.
  2. `private-key-no-end`: from a BEGIN line to the first line of the next block of any kind (a key, a certificate, a
     signature), which it leaves to that block: a key without its last line followed by another block. It may start
     without the dashes of its BEGIN line, so that it leaves them to the block below. So it also refuses a first line with
     fewer dashes, and prose with "egin" (as in "begin") before "private key-----" followed by the same shape, though only
     in a text that holds "-----begin" (gitleaks tries a rule only on a text holding its keyword). And a lone BEGIN line of
     a private key followed by the first line of a certificate or a signature is refused, where gitleaks' own pattern
     refuses it only when a line naming a key follows.
  A lone BEGIN line, or a key without its last line, then takes nothing from the block below it, which is found from its
  own first line. Two shapes stay outside, both rare (USER, 2026-12-24: such shapes are named limits, not more rounds):
  - A key without its last line and no block below it is in no finding, as with gitleaks' own pattern: to end the rule at
    the end of the text too would refuse every document that quotes a first line of a key in prose.
  - A key without its last line whose next five dashes start the last line of another kind of block (a certificate whose
    first line is gone) is in no finding; gitleaks' own pattern takes it, with the first line of a key that follows. When
    that last line is joined on one line to the next key's first line, as `cat` joins two files, `private-key` takes that
    first line too, and the next key's body is in no finding, as with gitleaks' own pattern.
  The build
  puts the first in place of gitleaks' rule and adds the second, and fails when gitleaks' own pattern is no longer the one
  replaced.
- The three added rules:
  1. a key written as a list of 16 or more numbers, on one line or several, when the name it is given contains key, psk,
     secret or passw: a Nix list, a YAML list (inline and with dashes), a Rust array, a C array such as
     `key[16] = { ... }` (USER, 2026-12-19, during Task 1). This is the form of the key that leaked into tool output on
     2026-12-10;
  2. a password inside an address, as in a database URL;
  3. a pre-shared key or passphrase given as text, such as a Wi-Fi password; between quotes it may hold spaces (USER,
     2026-12-19, during Task 1).
- **At commit**, each added or changed file is read whole, as staged, and only the findings that touch a line the commit
  changes are reported (CALL). Reading whole files catches a key whose numbers change while its name line does not, and
  leaves nothing for the repository's `.gitattributes` to hide.
- **At push**, the commits checked are those that no branch known from a remote already has. For a repository with no
  remote yet, that is its whole history. Content added by the merge itself is checked too, also when
  it joins three branches or more, and neither `.gitattributes` nor a git setting may hide a file or stop the check without
  a word. The plan says how: `--text`, which an earlier version named here, took almost three minutes on a file of 100 MB. A branch deletion checks nothing.
- At push too, each added or changed file is read whole, as each commit has it, and the findings that touch a line the commit
  adds are reported (USER, 2026-12-20). So a private key that replaces another one or a placeholder, between two lines that
  do not change, is refused also when the check at commit did not run. The first push of a long history takes longer for it.
- The message is checked whole, lines starting with `#` included, down to the cut line under which `git commit -v` puts the
  diff.
- The configuration is always dothome's, never a `.gitleaks.toml` found in the repository: a project must not be able to
  weaken the check (CALL).
- Exceptions (CALL), only two forms, both committed and so visible:
  1. the comment `gitleaks:allow` on the line, or on the first line of a list of numbers;
  2. for a commit that already exists, its fingerprint, which names the commit, the file, the rule and the line, in
     `.gitleaksignore`. It is read from the last commit, never from the working folder. An entry without a commit is
     ignored: it would exempt whatever is later written on that line. The refusal at push prints the fingerprint.
  A message has no exception: it is reworded. A `.p12` file that really belongs in a repository, such as a test certificate,
  cannot hold a comment: it is committed with `--no-verify`, and its fingerprint is recorded before the push (CALL).
- A repository where the check makes no sense: `git config hook.NAME.enabled false` in that repository. The refusal does
  not suggest it.

### Formatting

- `nixfmt --check` on the staged content of each added or changed `.nix` file, not on the file in the working folder: a
  partial commit is judged on what it commits.
- The refusal names the files and says to run `nix fmt`, then to stage them again. The hook changes no file (CALL).

### Commit messages

- The whole message is checked against Conventional Commits 1.0.0, not only its first line: type, scope, description, the
  blank line before the body, the footers and the breaking change footer.
- Two tools from nixpkgs run, `committed` and `convco`, and both must accept the message (USER, 2026-12-19): each refuses
  faults the other lets through (see Measured). Their configuration is dothome's, never one found in the repository.
- Types: build, chore, ci, docs, feat, fix, perf, refactor, revert, style, test. `scripts`, used 42 times in dothome,
  becomes a scope: `feat(scripts): ...` (CALL, told to the user on 2026-12-19). No rule on length, capitals or mood (CALL).
- Messages whose first line git writes itself are accepted: `Merge ...`, `Revert "..."`, `Reapply "..."`, `fixup!`,
  `squash!` and `amend!` (CALL). The text `merge --squash` proposes is refused: it is a draft to rewrite. Both tools refuse
  the first three forms and `convco` the last three as well (measured), so the hook recognises all six itself.
- Messages are checked when a commit is made, not at push, and not while a cherry-pick, a revert or a rebase is under way
  (CALL): commits that already exist are left alone. A message reworded during a rebase is therefore not checked.
- `nix flake update --commit-lock-file` writes its own first line, `flake.lock: Update`, which is refused. On the NixOS
  machine the user's nix configuration sets it to `chore(flake): update inputs` (USER, 2026-12-20). Not in `flake.nix`: the
  setting there wins over a message given on the command line (measured).
- A merge keeps the first line that git writes. `merge.log` is on in the user's git configuration, so that its message lists
  the merged commits (USER, 2026-12-20).

### Asking for a check

- A file named `.git-checks` at the top of the repository, committed, one check per line: `formatting`, `commits`. Empty
  lines and lines starting with `#` are ignored.
- It is read from the staged content, so that the commit that adds it is already checked.
- An unknown word refuses the commit and names the word: a typing mistake must not turn a check off.
- It can only add checks. Nothing in it can turn off the secret check.
- dothome gets one with both words.

## Where it lives

- A module of its own, in `homeModules.fcaddet`, so that fcaddet and f_caddet, on NixOS or not, both get it (CALL).
- It declares the hooks through home-manager's `programs.git`, which also installs a recent git. `~/.gitconfig`, which
  home-manager does not manage (name, email, git-lfs), stays as it is: git reads both files. `~/.config/git/ignore` is the
  user's file too, so `programs.git.ignores` stays unset.
- The module refuses to evaluate when the git it installs is older than 2.54.
- Every program the hooks run comes from the Nix store by its full path, the `git` that gitleaks looks for on its PATH
  included.
- gitleaks can fail without saying so: on a wrong range it prints "no leaks found" and exits 0, and without git it exits
  1, its usual code for a finding (measured). A finding therefore gets an exit code of its own, and any error line or any
  other code is COULD NOT RUN.
- A hook's name must not be the name of a git event: git then stops with an error (measured).

## Measured on 2026-12-19

- Git 2.56.1 runs a hook from the global configuration beside a hook in `.git/hooks` and beside one in a local
  `core.hooksPath`. At push, each receives the list of commits. A failure of one does not stop the others from running, and
  the push is refused.
- gitleaks 8.30.1 with trial versions of the three rules, on every commit the user made in 2026 on any branch (`--all`,
  by author, 25 repositories under `~/Devel`, 4,140 commits, content and messages): 3 findings, all false. Two are in
  `mcus/alif-b1`, `tools/ahi-probe/src/main.rs`, test patterns of numbers counting up by one in variables named KEY; one is
  in `llms/tts/burn-tts`, an old `CLAUDE.md`, a sentence about "Key settings". Neither project has a
  remote: the first push of each will be refused until its fingerprints are recorded.
- The skipped names: of 7 planted secrets, 6 of them in such files, gitleaks finds 1 with its list and 7 without. On the 307
  text files with such names in the repositories under `~/Devel`, reading them raises findings in one file only, nixpkgs'
  `go.sum`, present twice. No repository there holds a `.p12` or `.pfx` file; 71 `.pem` files hold no private key, 59 do,
  all in other people's projects.
- 90 secrets made up for the test, five each of 18 common kinds: gitleaks with its default rules caught 74, trufflehog
  3.100.1 without its online test 55, gitleaks with the three rules 89. The rules were written after seeing what was missed,
  so 89 flatters them. trufflehog knows services that were not among the 18 kinds. On the user's commits it raised one
  finding, false, in `burn-tts`.
- `committed` 1.1.12 and `convco` 0.7.2, on 6 correct messages and 8 faulty ones: both accept the 6. `committed` misses a
  missing space after the colon; `convco` misses a body with no blank line before it and a breaking change footer without
  text; neither refuses "breaking change" in lowercase, which the specification makes ordinary text. On dothome's 281
  commits, both accept the 207 whose first line follows the specification and refuse the 74 others.
- About 20 ms for each gitleaks run and for nixfmt, 2 ms for `committed`; `convco` was not timed.

## Limits, stated

- A git older than 2.54, for example from a project's development shell, runs none of this and says nothing.
- gitleaks does not see short random values without a telling name, author names and addresses, file names, or the inside
  of a file that git takes for binary (a NUL byte near its start). Nor does it see a token of unknown form at the end of an
  address, as in `?token=...`.
- At commit, a secret that lies across a cut is not seen: a file with no empty line is read in pieces of about 125,000
  bytes. The check at push reads it whole.
- The message of an annotated tag is not read, nor a tag that points straight at a file. Of a git-lfs file only the pointer
  is. A commit that any remote already has, another clone on the same disk included, is not read again.
- Large text files cost about a third of a second per MB at commit, and half a second at push.
- The hooks use the nixfmt of the installed configuration. If a repository locks another version, `nix flake check` and the
  hook can disagree until both are updated.

## How it is proven

- A test in `scripts/`, in throwaway repositories with their own HOME, in the repository's usual form: PASS, FAIL or COULD
  NOT RUN.
- Each check is seen refusing a planted defect and accepting a clean commit, through a real `git commit` or `git push`.
  Planted secrets are made up when the test runs and never written in this repository.
- Covered at least: a secret in a file, in a message, in a commit made with `--no-verify` then pushed, in a cherry-picked
  commit, in a merge commit; a secret in a file that `.gitattributes` hides; new numbers under an unchanged name; an
  untracked `.gitleaksignore`; a first push to a new remote; a merge of
  three branches; a secret in a lock file; a `.p12` file, at commit and at push; a `.pem` file with a key and one without; a partial commit of a file whose other part is unformatted; a
  cherry-pick finished after a conflict; a fault that only `committed` sees and one that only
  `convco` sees; a wrong word in `.git-checks`;
  a repository without `.git-checks`; a repository with its own hook in `.git/hooks` and one with its own `core.hooksPath`;
  a tool that cannot run; a refusal that does not contain the secret.
- The secret check is replayed on the same commits before it is installed, chosen by the same rule: no finding beyond the
  three above.

## Left to the builder

The number of scripts and their language, the hooks' names, the exact text of the three rules, how messages are handed to
gitleaks at push, and the exact wording of the refusals within goal 4.
