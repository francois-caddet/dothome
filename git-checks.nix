# Git checks. Git itself refuses a commit or a push that holds a secret, in every repository. In a repository that asks
# for it, git also refuses a Nix file that is not formatted, and a commit message outside Conventional Commits. The
# design is docs/superpowers/specs/2026-12-19-git-checks-design.md.
#
# What is checked, and when:
# - At git commit, the files as they are staged. Secrets: in the lines that the commit adds or changes. Formatting,
#   where it is asked for: each Nix file that the commit adds, changes or moves.
# - At git commit and at git merge, the message. Secrets, and its form, where that is asked for.
# - At git push, each commit that no branch known from a remote has. Secrets: in the lines that it adds, and in its
#   message.
# A refusal says where the fault is and what to do next. It never shows the secret. When a check cannot run, it says
# COULD NOT RUN, why, and how to go on, and git refuses. No check changes a file.
#
# How a repository asks: with a file named .git-checks at its top, in git, with one word on each line.
# - formatting: every Nix file is as nixfmt writes it.
# - commits: every message follows Conventional Commits. The types are build, chore, ci, docs, feat, fix, perf,
#   refactor, revert, style and test. The scope is free. The first lines that git itself writes are accepted too: those
#   of a merge and of a revert, and fixup!, squash! and amend!, which are for git rebase --autosquash. On the NixOS
#   machine, nix flake update --commit-lock-file commits with the message "chore(flake): update inputs", which nixos.nix
#   sets; to give another one for one run, add --commit-lock-file-summary "TEXT".
# Empty lines, and lines that start with #, do not count. Any other word is refused, so that a typing mistake turns no
# check off. The file counts as it is staged. Nothing in it changes the check of secrets.
#
# When what is refused is no secret:
# - At commit, put the comment gitleaks:allow on that line, or on the first line of a list of numbers.
# - At push, put the fingerprint that the refusal prints on a line of the file .gitleaksignore, at the top of the
#   repository, and commit that file. A fingerprint names the commit, the file, the kind of secret and the line, so it
#   lets no other line through.
# - A file named .p12 or .pfx is always refused, as it usually holds a private key. When one belongs in the repository,
#   such as a test certificate, commit it with git commit --no-verify, then push. That push is refused, and prints the
#   fingerprint for .gitleaksignore.
# - A message has no exception: reword it.
#
# How to turn a check off:
# - In one repository: git config hook.NAME.enabled false. The names are dothome-secrets, for all that is said of
#   secrets above, dothome-formatting and dothome-commits.
# - For one commit, one merge or one push: the option --no-verify. While a merge, a cherry-pick or a revert is being
#   finished, only git commit takes it, not --continue. The push still looks for secrets in a commit that was made with
#   it. Nothing looks at the formatting of that commit, or at the form of its message, again.
#
# After a refused push, the rebase that the refusal names, for a commit that is not the last one:
# - It makes each later merge again. Their conflicts have to be solved again, and what was changed in a merge itself
#   without a conflict is gone, without a word. git reflog still has the commits as they were.
# - When the refused commit is itself a merge, the rebase also copies the commits that this merge brought. If they came
#   with a git pull, others have them already, and git then rejects the push until the next git pull.
#
# The limits. First, what nothing looks at:
# - A git older than 2.54, for example from a project's development shell, runs none of these checks and says nothing.
# - A rebase, git am, and a cherry-pick or a revert without a conflict make commits without the checks of a commit. The
#   push looks for secrets in them. Nothing looks at their formatting or at the form of their messages.
# - A merge brings in a Nix file that is not formatted, also after a conflict, when it takes the file as it is from one
#   side.
# - The form of a message is not checked when a cherry-pick, a revert or a rebase is finished after a conflict, nor
#   after git revert -n.
# - The push does not read again what a branch known from a remote has, such as a commit that went through once with
#   --no-verify.
# - In a message, a line that starts with # does not count for the form, even where git keeps it, as it does with the
#   option -m.
#
# Secrets that neither the commit nor the push finds:
# - A value of no known kind without a telling name beside it, such as ?sig= in an address.
# - Anything in a binary file, which is one with a NUL byte near its start. A text in UTF-16 is one too.
# - Anything in a file named go.sum, in the name of a file, in the name and the address of an author, and in the message
#   of a tag. Of a git-lfs file, only the pointer is read.
# - A password in an address, when it holds a $, a brace or an angle bracket.
# - A Wi-Fi password or another shared key without quotes in YAML, or after a name in capitals; without quotes
#   elsewhere, when it holds a space, a $ or a brace; in a #define of C; after config["psk"] = or 'psk' =>; and behind a
#   function such as lib.mkDefault.
# - A key as a list of numbers in vec![], Some([]), bytes([]) or lib.mkForce [], or with quotes around its numbers.
# - A value that starts with true, contains false or ends with null: gitleaks takes it for none.
# Secrets that the commit misses, and that the push finds when they are new as a whole:
# - What a symbolic link points to, what a repository's own pre-commit hook stages, and what a commit holds already when
#   it is amended.
# - A secret across two of the parts in which gitleaks reads a text. They are of about 125,000 bytes where it has no
#   empty line.
# Secrets that the commit finds, and that the push misses:
# - One of several lines whose first line is not new: a private key in the place of another one or of a placeholder, or
#   new numbers under an old name.
#
# What is refused without a new secret:
# - A list of 16 numbers or more under a name that contains key, psk, secret or passw, such as "keypoints".
# - A prompt for a passphrase, when a quoted text that starts with a $ or a backslash follows on the same line.
# - At commit, an old secret in a moved file, when the commit moves more files than diff.renameLimit allows.
# - An old secret on a last line without a line break, when a line is added after it.
# - At push, an old secret in a merge that had a conflict, and in a file that was binary before, which is read whole. A
#   .p12 that both sides of a merge changed is refused again when the version of the merged branch is kept. At a push to
#   an address in place of a named remote, what was pushed there before is read again.
# - A message that ends with one word and a colon, such as "Files:", alone in its paragraph or under a footer such as
#   "Note: x", or with "Closes:" and then a line "#12". It is taken for a footer without a text.
#
# When it says COULD NOT RUN, and nothing is broken:
# - A Nix file that is not in UTF-8, where the formatting is asked for.
# - In a partial clone, a content that git does not have and cannot fetch: try again when the remote answers.
# - At push, a file .git/info/grafts, a pattern that starts with ! in .git/info/attributes, or more than 40,000
#   references at once.
# - A text that gitleaks does not read whole. At commit: one that holds the mark of an archive or of a disc image, and
#   one in a folder named go.sum. Use --no-verify: the push can read them. At push: a file whose name ends in a
#   backslash, and a message with such a mark. There, --no-verify skips the check of every commit of the push. So push
#   in three steps, where COMMIT is the one that the text names:
# - First the commits before it, which are then checked: git push REMOTE COMMIT^:refs/heads/BRANCH. For a merge, do the
#   same with COMMIT^2, and another branch.
# - Look at that commit yourself. If it holds no secret, push it alone:
#   git push --no-verify REMOTE COMMIT:refs/heads/BRANCH.
# - Then push the rest as usual.
#
# Time, and the programs that run:
# - A small commit takes 0.13 seconds, and 0.24 where both words are asked for. An ordinary Nix file adds less than
#   0.01.
# - A large text takes up to 0.3 seconds for each megabyte at commit, and up to 1.5 at push. nixfmt takes about 1 second
#   for each megabyte.
# - Where there is a file .git/info/attributes, the push reads binary files as texts, and a large one takes minutes. The
#   push makes merges again to see what they changed: git may then start a program of the user's for merges, one that a
#   line merge=NAME of that file names, or one that is named text.
# - nixfmt is the one of this configuration. Where a repository locks another version, its own check and this one may
#   disagree until both are updated.
# - With core.commentChar set to auto, a refused message that is opened again may hold git's own comment lines as a
#   text: take them out.
# - A check that is stopped with SIGKILL leaves its texts in the temporary folder, in a folder whose name starts with
#   git-checks-.
#
# For who changes this module: it declares three hooks in git's own configuration, ~/.config/git/config, which
# home-manager installs with the git that they need. Git runs them beside the repository's own hooks, and they run the
# program git-checks (git-checks/). dothome-secrets is one name for three events, so that one setting turns it off.
# Git reads ~/.config/git/config and ~/.gitconfig, which stays the user's own, as does ~/.config/git/ignore: so
# programs.git.ignores stays unset here. So does programs.git.hooks: it sets core.hooksPath for every repository, and
# git then no longer runs the hooks in a repository's own .git/hooks.
# Tested by scripts/test-git-checks-install.sh, for what is installed, scripts/test-git-checks-commit.sh,
# scripts/test-git-checks-push.sh and scripts/test-git-checks-push-whole.sh, for secrets,
# scripts/test-git-checks-asked.sh, for what a repository asks for, and scripts/test-git-checks-rules.sh, for the rules
# that gitleaks is given and for what the build refuses. The build itself tries nixfmt, committed and convco, so it
# fails when an update changes the words that the program looks for. scripts/replay-git-checks.sh reads the commits that
# exist, for false alarms.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.programs.git) package;
  cfg = config.fcaddet.gitChecks;
in
{
  options.fcaddet.gitChecks.package = lib.mkOption {
    type = lib.types.package;
    default = pkgs.callPackage ./git-checks/package.nix { git = package; };
    internal = true;
    description = "The program that the hooks run. An option so that the tests take it from here.";
  };

  config = {
    programs.git = {
      enable = true;
      # A hook must not have the name of a git event: git then stops with an error.
      settings.hook = {
        dothome-secrets = {
          event = [
            "pre-commit"
            "commit-msg"
            "pre-push"
          ];
          command = "${lib.getExe cfg.package} secrets";
        };
        dothome-formatting = {
          event = "pre-commit";
          command = "${cfg.package}/bin/git-checks-if-asked formatting";
        };
        dothome-commits = {
          event = "commit-msg";
          command = "${cfg.package}/bin/git-checks-if-asked commits";
        };
      };
    };
    assertions = [
      {
        assertion = package != null && lib.versionAtLeast (lib.getVersion package) "2.54";
        message =
          "git-checks.nix needs git 2.54 or later, and programs.git.package is "
          + (if package == null then "null" else "git ${lib.getVersion package}")
          + ". An older git ignores the hooks of its configuration and says nothing, so nothing would be checked.";
      }
    ];
  };
}
