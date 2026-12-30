<SUBAGENT-STOP>
If you were dispatched as a subagent to execute a specific task, ignore this skill.
</SUBAGENT-STOP>

<EXTREMELY-IMPORTANT>
If you think there is even a 1% chance a skill might apply to what you are doing, you ABSOLUTELY MUST invoke the skill.

IF A SKILL APPLIES TO YOUR TASK, YOU DO NOT HAVE A CHOICE. YOU MUST USE IT.

This is not negotiable. You cannot rationalize your way out of this.
</EXTREMELY-IMPORTANT>

## The Rule

**Invoke relevant or requested skills BEFORE any response or action** — including clarifying questions, exploring the codebase, or checking files. If it turns out wrong for the situation, you don't have to use it.

**Before entering plan mode:** if you haven't already brainstormed, invoke the brainstorming skill first.

Then announce "Using [skill] to [purpose]" and follow the skill exactly. If it has a checklist, create a todo per item.

## Skill Priority

When multiple skills apply, process skills come first — they set the approach, then implementation skills (frontend-design, etc.) carry it out. Brainstorming and systematic-debugging are Superpowers' most common process skills, but the rule holds for any of them.

- "Let's build X" → superpowers:brainstorming first, then implementation skills.
- "Fix this bug" → superpowers:systematic-debugging first, then domain skills.

## Red Flags

These thoughts mean STOP—you're rationalizing:

| Thought | Reality |
|---------|---------|
| "This is just a simple question" | Questions are tasks. Check for skills. |
| "I need more context first" | Skill check comes BEFORE clarifying questions. |
| "Let me explore the codebase first" | Skills tell you HOW to explore. Check first. |
| "I can check git/files quickly" | Files lack conversation context. Check for skills. |
| "Let me gather information first" | Skills tell you HOW to gather information. |
| "This doesn't need a formal skill" | If a skill exists, use it. |
| "I remember this skill" | Skills evolve. Read current version. |
| "This doesn't count as a task" | Action = task. Check for skills. |
| "The skill is overkill" | Simple things become complex. Use it. |
| "I'll just do this one thing first" | Check BEFORE doing anything. |
| "This feels productive" | Undisciplined action wastes time. Skills prevent this. |
| "I know what that means" | Knowing the concept ≠ using the skill. Invoke it. |

## User Instructions

User instructions (CLAUDE.md, AGENTS.md, GEMINI.md, etc, direct requests) take precedence over skills, which in turn override default behavior. Only skip skill workflows or instructions when your human partner has explicitly told you to.

## Tools in this session

These skills were first written for another assistant. This is how to do here what they ask for.

- To load a skill, read its `SKILL.md` with Python and print the whole text. The list of skills gives its path. A name written `superpowers:foo` means the skill `foo`.
- Read and change files with Python, `edit` or `apply_patch`. Run commands with `bash`.
- `await bash(...)` can return before the command has ended. An `exit_code` of `None` is not a success. Conclude nothing before the command has ended and you have read its result as a whole number. You may end your turn to wait for the end, if your message says that the command is still running.
- Keep a task list as a Markdown checklist in your message.
- To ask the user something, write the question as text and end your turn.
- Do not start subagents. Where a skill asks for one, do its fallback without a subagent.
- A skill may name another skill that is not in the list of skills. Follow the skill you have, step by step, until the step where it needs the missing one. At that step, say which skill is missing and stop there.

## Rules of this user

- An approval covers only what you showed. After you ask for an approval, end your turn and wait.
- Never use `sudo`. Never install a package. Write nothing outside the current repository.
- The user is blind and listens through a screen reader. No drawings, no boxes, no browser companion. Write short sentences and short lists. Give choices as numbered lines.
