# ralph-loop runs its two scripts by their path, and both start with #!/bin/bash, which NixOS does not have (/bin holds
# only sh). This copy rewrites line 1 of each to #!/usr/bin/env bash and changes nothing else. It refuses to build when
# a script is missing or its line 1 is anything but exactly #!/bin/bash, so an upstream change cannot leave a script
# silently unpatched (design, decision 8). runCommand runs only this buildCommand, with no fixup phase, so nothing else
# rewrites a shebang. Tested by scripts/test-ralph-loop-patch.sh.
{ runCommand, src }:
runCommand "claude-plugin-ralph-loop" { } ''
  cp -r "${src}" "$out"
  chmod -R u+w "$out"
  for script in hooks/stop-hook.sh scripts/setup-ralph-loop.sh; do
    if [ ! -f "$out/$script" ]; then
      echo "ralph-loop: $script is missing from ${src}" >&2
      exit 1
    fi
    first=$(head -n 1 "$out/$script")
    if [ "$first" != '#!/bin/bash' ]; then
      # %q prints the line escaped: nix's build log keeps only what follows a raw carriage return on a line, so one
      # printed as is would drop this message.
      printf 'ralph-loop: line 1 of %s is not exactly #!/bin/bash (it is: %q)\n' "$script" "$first" >&2
      exit 1
    fi
    sed -i '1s|.*|#!/usr/bin/env bash|' "$out/$script"
  done
''
