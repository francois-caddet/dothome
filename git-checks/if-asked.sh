#!@shell@ -p
# git-checks-if-asked ARGUMENT...: git-checks with these arguments, where the repository has a .git-checks at its top.
# Elsewhere it ends with status 0. The program would find the same by itself. This spares every repository that asks for
# nothing the start of Python, 40 ms for each hook, where this takes 3. When git fails here, the program runs, and says
# so.
# These variables come from options such as `git --literal-pathspecs`, and change what a path means. -p: no file that
# the user's BASH_ENV names is read.
unset GIT_LITERAL_PATHSPECS GIT_GLOB_PATHSPECS GIT_NOGLOB_PATHSPECS GIT_ICASE_PATHSPECS
# Only a git that has worked adds the point: where bash cannot start it, $() gives an empty text and no error.
if listed=$(@git@ ls-files -- ':(top).git-checks' 2>/dev/null && echo .) && [ "$listed" = . ]; then
  exit 0
fi
exec @program@ "$@"
