# [Delegate a whole analysis to an agent](@id how-to-delegated)

**Who this is for:** an analyst who wants an agent to run a complete skill in the background, then review the result.

## Example

Write the task so the agent knows what done looks like, how to check its work and what it may touch.

```text
Use the nowcasting skill on data/reports.csv.
Work only in analysis/nowcast/.
Done means all five stages are complete in nowcast-analysis-log.md, the Stage 3 fixtures pass, and outputs/nowcast-draws.csv exists.
Do not open reference/tier2/ before committing the blind fixture results.
Stop and report if any fixture check fails.
```

The agent runs the five stages without prompts.
It verifies its own code against the canonical fixtures, commits the blind results and only then reveals the expected values.
You review the analysis log and the outputs at the end.

## Tips

- Check the five points for unattended work: a clear end state, a way to self-check, limited scope, a cap on turns or spend, and a person who approves the result ([Claude Code best practices](https://code.claude.com/docs/en/best-practices)).
- The skill's analysis log and fixtures are the self-check. Ask for the log as the main deliverable.
- In a script, run Claude Code with `claude -p`, restrict tools with `--allowedTools` and request structured output with `--output-format json` ([Run Claude Code programmatically](https://code.claude.com/docs/en/headless)).
- With Codex, `codex exec` starts in a read-only sandbox; widen it only as far as the task needs ([OpenAI non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode)).
- Set a stopping condition and keep a human checkpoint at the end ([Building effective agents](https://www.anthropic.com/research/building-effective-agents)).

## Pitfalls

- A vague goal: without an end state the agent may stop early or keep going after the useful work is done.
- Reading the reference values first: this breaks commit-before-reveal and makes the fixture check meaningless.
