#!@bash@
# The git that gitleaks runs, which finds it on PATH, for the check at push (git-checks.py, History). gitleaks takes each
# line that git writes on its error output for an error, but for a few that it knows, and stops reading there (sources/
# git.go of gitleaks 8.30.1, listenForStdErr). git writes a warning on such a line where nothing is wrong, for example at
# each command for core.fsyncObjectFiles, an old setting. So this one leaves out each line that starts with "warning: ",
# and passes on all else that git writes, and its status. Whether gitleaks read all is checked apart, by the bytes.
# git speaks English here, as LC_ALL=C wins over LC_ALL, LC_MESSAGES, LANG and LANGUAGE of the user: in French its warning
# starts otherwise. What git log shows of the commits does not depend on the language.
{ LC_ALL=C @git@ "$@" 2>&1 1>&3 3>&- | @sed@ '/^warning: /d' >&2 3>&-; status=${PIPESTATUS[0]}; } 3>&1
exit "$status"
