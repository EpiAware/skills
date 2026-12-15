# [Use a skill in an interactive session](@id how-to-interactive)

**Who this is for:** an analyst working with an agent at the keyboard, checking each step as it happens.

## Example

Install one skill, open your project, and describe the task in plain words.

```text
I have a linelist in data/linelist.csv with onset and admission dates up to 28 March.
Estimate the onset-to-admission delay.
Use the delay-distribution skill and stop after Stage 1 so I can check the audit.
```

The agent loads `delay-distribution` because the task matches its description.
It creates `delay-analysis-log.md` and records the estimand, the interval widths and the active biases, such as right truncation.
It stops at the end of Stage 1 and asks you to confirm before it specifies models.

## Tips

- Name the skill and the stage to stop at, so that you review each gate before the agent moves on.
- Ask for evidence, not a summary: the command the agent ran and its output ([Claude Code best practices](https://code.claude.com/docs/en/best-practices)).
- Watch the first steps and correct drift early. After two failed corrections, clear the session and restate the task ([Claude Code best practices](https://code.claude.com/docs/en/best-practices)).
- Start a fresh session for an unrelated task, so that one analysis log does not leak into the next.
- Skills load only their name and description until a task needs them, so several can stay installed ([Agent Skills overview](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview)).
- Install only the skills you use, so the agent picks between fewer descriptions.

## Pitfalls

- Letting the agent skip Stage 3: the canonical fixtures catch model bugs before they reach real data.
- Accepting a point estimate: ask for posterior draws or intervals in every handoff file.
