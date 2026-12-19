# The test set of scripts/test-security-guidance-patch.sh. It reads dothome's lock from the working tree (no ?rev=), and
# it patches through claude-code/security-guidance.nix itself, called with pkgs.callPackage, never through a copy.
#   upstream, hookPython, claude  the locked upstream folder, and the hook Python and Claude Code the patch is given
#   real-*           security-guidance patched from the locked upstream, with each prompt hook choice (spec.real)
#   plants.NAME      that upstream with one change planted: the first OLD in FILE replaced by NEW; its builder fails
#                    when OLD is not in FILE, so a plant that builds holds its change
#   plant-NAME       plants.NAME patched (prompt hook keep), which claude-code/security-guidance.nix must refuse to
#                    build, with the guard's message of spec.plants
#   bad-choice-NAME  security-guidance.nix given a wrong prompt hook choice, which it must refuse when it is evaluated,
#                    with the message of spec.badChoices
#   spec             the lists the test reads, in this order: real, plants and badChoices
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  system = builtins.currentSystem;
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${system};
  inherit (pkgs) lib;
  upstream = "${dothome.inputs.claude-plugins-official}/plugins/security-guidance";
  hookPython = pkgs.python3.withPackages (ps: [ ps.claude-agent-sdk ]);
  claude = "${dothome.inputs.claude-code.packages.${system}.default}/bin/claude";
  patch =
    promptHook: src:
    pkgs.callPackage (/. + "${repo}/claude-code/security-guidance.nix") {
      inherit
        src
        hookPython
        claude
        promptHook
        ;
    };
  real = [
    {
      name = "real-keep";
      choice = "keep";
    }
    {
      name = "real-drop";
      choice = "drop";
    }
    {
      name = "real-limit";
      choice = 7;
    }
  ];
  rewakes = "security-guidance: hooks/hooks.json: the rewakeMessage values are not the 5 commit texts and the 1 Stop text expected (6 found)";
  plantSpecs = [
    {
      name = "preamble";
      file = "hooks/llm.py";
      old = "Address each, or briefly";
      new = "Address every one, or briefly";
      message = "security-guidance: hooks/llm.py: the findings preamble is not there exactly once (0 times)";
    }
    {
      name = "review-api";
      file = "hooks/review_api.py";
      old = "you've already surfaced";
      new = "you have already surfaced";
      message = "security-guidance: hooks/review_api.py: the findings preamble is not there exactly once (0 times)";
    }
    {
      name = "continuation";
      file = "hooks/security_reminder_hook.py";
      old = "this finding, continue with the";
      new = "this finding, go on with the";
      message = "security-guidance: hooks/security_reminder_hook.py: CONTINUATION_SUFFIX is not there exactly once (0 times)";
    }
    {
      name = "no-edit-note";
      file = "hooks/security_reminder_hook.py";
      old = "handle the finding as usual.";
      new = "handle the finding as you see fit.";
      message = "security-guidance: hooks/security_reminder_hook.py: the last sentence of NO_EDIT_RECORD_NOTE is not there exactly once (0 times)";
    }
    {
      name = "commit-rewake";
      file = "hooks/hooks.json";
      old = "address or acknowledge the findings below";
      new = "address the findings below";
      message = rewakes;
    }
    {
      name = "stop-rewake";
      file = "hooks/hooks.json";
      old = "This is supplementary";
      new = "This is extra";
      message = rewakes;
    }
    {
      name = "command";
      file = "hooks/hooks.json";
      old = "/hooks/sg-python.sh";
      new = "/hooks/sg-python2.sh";
      message = "security-guidance: hooks/hooks.json: a hook does not run through hooks/sg-python.sh";
    }
    {
      name = "stop-switch";
      file = "hooks/security_reminder_hook.py";
      old = ''("ENABLE_STOP_REVIEW", "1")'';
      new = ''("SG_ENABLE_STOP_REVIEW", "1")'';
      message = "security-guidance: hooks/security_reminder_hook.py: the ENABLE_STOP_REVIEW switch is not there exactly once (0 times)";
    }
    {
      name = "cli-path";
      file = "hooks/llm.py";
      old = ''os.environ.get("SG_AGENTIC_CLI_PATH")'';
      new = ''os.environ.get("SG_AGENTIC_CLI")'';
      message = "security-guidance: hooks/llm.py: the SG_AGENTIC_CLI_PATH read is not there exactly once (0 times)";
    }
    {
      name = "new-event";
      file = "hooks/hooks.json";
      old = ''"Stop": ['';
      new = ''"SubagentStop": [], "Stop": ['';
      message = "security-guidance: hooks/hooks.json: the events are not exactly PostToolUse, SessionStart, Stop, UserPromptSubmit";
    }
    {
      name = "manifest-hooks";
      file = ".claude-plugin/plugin.json";
      old = ''"name": "security-guidance",'';
      new = ''"name": "security-guidance", "hooks": "./extra-hooks.json",'';
      message = ''security-guidance: .claude-plugin/plugin.json has a "hooks" key: hooks declared outside hooks/hooks.json would run unpatched'';
    }
    {
      name = "other-file";
      file = "hooks/gitutil.py";
      old = "diff parsing for the security-guidance plugin.";
      new = "diff parsing for the security-guidance plugin. Address each, or briefly note why not.";
      message = "security-guidance: hooks/gitutil.py holds 'Address each, or briefly note', an old text the patch does not rewrite";
    }
    {
      name = "missing-script";
      file = "hooks/hooks.json";
      old = "/hooks/ensure_agent_sdk.py";
      new = "/hooks/ensure_agent_sdk2.py";
      message = "security-guidance: hooks/hooks.json: a hook runs hooks/ensure_agent_sdk2.py, which does not exist";
    }
  ];
  badChoices = [
    {
      name = "word";
      choice = "sometimes";
    }
    {
      name = "zero";
      choice = 0;
    }
  ];
  badChoice = ''security-guidance: promptHook must be "keep", "drop" or a whole number of seconds above 0'';
  # upstream, with the first plantOld in plantFile replaced by plantNew
  plant =
    s:
    pkgs.runCommand "security-guidance-plant-${s.name}"
      {
        nativeBuildInputs = [ pkgs.python3 ];
        plantFile = s.file;
        plantOld = s.old;
        plantNew = s.new;
      }
      ''
            cp -r ${upstream} $out
            chmod -R u+w $out
            python3 -c '
        import os, sys
        p = os.path.join(os.environ["out"], os.environ["plantFile"])
        with open(p, encoding="utf-8") as f:
            text = f.read()
        if os.environ["plantOld"] not in text:
            sys.exit("plant: the text to change is not in " + os.environ["plantFile"])
        with open(p, "w", encoding="utf-8") as f:
            f.write(text.replace(os.environ["plantOld"], os.environ["plantNew"], 1))
        '
      '';
  plants = lib.listToAttrs (map (s: lib.nameValuePair s.name (plant s)) plantSpecs);
  named =
    prefix: f: list:
    lib.listToAttrs (map (x: lib.nameValuePair "${prefix}${x.name}" (f x)) list);
in
{
  inherit
    upstream
    hookPython
    claude
    plants
    ;
  spec = {
    inherit real;
    plants = plantSpecs;
    badChoices = map (c: c // { message = badChoice; }) badChoices;
  };
}
// named "" (r: patch r.choice upstream) real
// named "plant-" (s: patch "keep" plants.${s.name}) plantSpecs
// named "bad-choice-" (c: patch c.choice upstream) badChoices
