# [Chain several skills in one workflow](@id how-to-chaining)

**Who this is for:** an analyst running a full outbreak analysis that needs several skills in order.

## Example

Use `modelling-workflow` to plan the chain, then run one skill at a time.

```text
Use modelling-workflow to plan an analysis of data/linelist.csv: audit the linelist, estimate the onset-to-report delay, estimate Rt, forecast four weeks ahead, and evaluate past forecasts.
Write the plan to workflow-log.md, then run each skill in turn.
Pass only the handoff files between skills, and stop after each skill for my review.
```

The agent records the plan and the handoffs in `workflow-log.md`.
It then runs `linelist-data-audit`, `delay-distribution`, `rt-estimation`, `epidemic-forecasting` and `forecast-evaluation` in that order.
Each skill reads the previous skill's handoff file, such as the delay posterior draws, and writes its own analysis log.

## Tips

- Gate each step: check one skill's output before the next one starts ([Building effective agents](https://www.anthropic.com/research/building-effective-agents)).
- Pass files that can be checked, such as posterior draws and handoff JSON, rather than prose summaries ([Skill authoring best practices](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices)).
- For long chains, run each skill in its own subagent so each starts with a clean context ([Create custom subagents](https://code.claude.com/docs/en/sub-agents)).
- In a non-interactive `claude -p` run, start a separate run for each skill rather than stacking several in one prompt ([Run Claude Code programmatically](https://code.claude.com/docs/en/headless)).

## Pitfalls

- Double counting: do not estimate the same delay from both a linelist and a reporting triangle built from the same cases.
- Plugging in medians: pass full posterior draws between skills, not single values.
- Index mismatches: keep observation delays lag-0-first and generation intervals lag-1-first across every handoff.
