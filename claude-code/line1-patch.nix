# The line-1 patch shared by the plugin copies whose upstream starts files with #!/bin/bash, which NixOS does not have
# (/bin holds only sh): ralph-loop, plugin-dev and huggingface-skills (design, decision 8 and fact 17). The copy is
# named claude-plugin-NAME. It rewrites line 1 of each listed file to #!/usr/bin/env bash and changes nothing else: no
# other byte, and no mode. Its guard refuses to build when a listed file is missing or its line 1 is anything but
# exactly #!/bin/bash, so an upstream change cannot leave a listed file silently unpatched; a new file that breaks
# decision 8 is caught by decision 8's check (claude-code/check-plugin-programs.sh), not by this guard. runCommand runs
# only this buildCommand, with no fixup phase, so nothing else rewrites a line. Tested by scripts/test-plugin-patch.sh.
{ runCommand, lib }:
{
  name,
  src,
  files,
}:
runCommand "claude-plugin-${name}" { } ''
  cp -r "${src}" "$out"
  chmod -R u+w "$out"
  for file in ${lib.escapeShellArgs files}; do
    if [ ! -f "$out/$file" ]; then
      echo ${lib.escapeShellArg name}": $file is missing from ${src}" >&2
      exit 1
    fi
    first=$(head -n 1 "$out/$file")
    if [ "$first" != '#!/bin/bash' ]; then
      # %q prints the line escaped: nix's build log keeps only what follows a raw carriage return on a line, so one
      # printed as is would drop this message.
      printf '%s: line 1 of %s is not exactly #!/bin/bash (it is: %q)\n' ${lib.escapeShellArg name} "$file" "$first" >&2
      exit 1
    fi
    sed -i '1s|.*|#!/usr/bin/env bash|' "$out/$file"
  done
''
