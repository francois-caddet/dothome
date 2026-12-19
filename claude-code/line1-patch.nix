# The line-1 patch shared by the plugin copies whose upstream starts files with #!/bin/bash or #!/bin/sh, a program by
# its absolute path, which decision 8 does not allow (and NixOS has no /bin/bash): ralph-loop, plugin-dev and
# superpowers (design, decision 8, as amended on 2026-12-18). Each copy's file gives its name and its listed files,
# each with its expected line 1, and calls this one. The copy is named claude-plugin-NAME. It rewrites line 1 of each
# listed file from exactly #!/bin/bash to #!/usr/bin/env bash, or from exactly #!/bin/sh to #!/usr/bin/env sh, and
# changes nothing else: no other byte, and no mode. runCommand runs only this buildCommand, with no fixup phase, so
# nothing else rewrites a line.
# The guard, described here only:
# - an empty set of files, and an expected line 1 other than #!/bin/bash and #!/bin/sh, are refused at evaluation,
#   naming the copy, so that a copy cannot patch nothing or name a line this patch does not rewrite;
# - the build is refused when a listed file is missing ("NAME: RELPATH is missing from SRC") or its line 1 is anything
#   but exactly its expected line ("NAME: line 1 of RELPATH is not exactly EXPECTED (it is: LINE)", LINE escaped as
#   bash's printf %q), so that an upstream change cannot leave a listed file silently unpatched.
# A new file that breaks decision 8 is caught by decision 8's check (claude-code/check-plugin-programs.sh), not by this
# guard. Tested by scripts/test-plugin-patch.sh.
{ runCommand, lib }:
{
  name,
  src,
  files,
}:
let
  # The line 1 each accepted form becomes.
  rewrite = {
    "#!/bin/bash" = "#!/usr/bin/env bash";
    "#!/bin/sh" = "#!/usr/bin/env sh";
  };
  other = lib.filterAttrs (_: line: !(builtins.hasAttr line rewrite)) files;
in
assert lib.assertMsg (
  files != { }
) "${name}: the set of files to patch is empty; line1-patch.nix patches at least one file";
assert lib.assertMsg (other == { }) (
  "${name}: "
  + lib.concatStringsSep "; " (
    lib.mapAttrsToList (file: line: "the line 1 expected for ${file} is ${line}") other
  )
  + "; line1-patch.nix rewrites only #!/bin/bash and #!/bin/sh"
);
runCommand "claude-plugin-${name}" { } ''
  cp -r "${src}" "$out"
  chmod -R u+w "$out"
  # check RELPATH EXPECTED NEW: RELPATH exists and its line 1 is exactly EXPECTED; line 1 becomes NEW.
  check() {
    local file=$1 want=$2 new=$3 first
    if [ ! -f "$out/$file" ]; then
      echo ${lib.escapeShellArg name}": $file is missing from ${src}" >&2
      exit 1
    fi
    first=$(head -n 1 "$out/$file")
    if [ "$first" != "$want" ]; then
      # %q prints the line escaped: nix's build log keeps only what follows a raw carriage return on a line, so one
      # printed as is would drop this message.
      printf '%s: line 1 of %s is not exactly %s (it is: %q)\n' ${lib.escapeShellArg name} "$file" "$want" "$first" >&2
      exit 1
    fi
    sed -i "1s|.*|$new|" "$out/$file"
  }
  ${lib.concatStrings (
    lib.mapAttrsToList (file: line: ''
      check ${
        lib.escapeShellArgs [
          file
          line
          rewrite.${line}
        ]
      }
    '') files
  )}
''
