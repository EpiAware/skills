# [Share skills across a team and in CI](@id how-to-team-ci)

**Who this is for:** a team that keeps analysis code in a repository and wants every member, and every automated agent, to use the same skills.

## Example

Add the skills the team uses to the repository, for example under `.claude/skills/` or `.agents/skills/`, and commit them.
Then ask an agent to review pull requests against them.

```text
/forecast-evaluation Review this pull request.
Check that scores use the forecast vintage, that the plots from Stage 2 are present, and that evaluation-analysis-log.md is complete.
Comment on gaps; do not push changes.
```

In GitHub Actions, the workflow checks out the repository and passes this prompt to the Claude Code action.
The agent reads the diff, loads `forecast-evaluation` and leaves review comments.
A person decides whether to merge.

## Tips

- Commit project skills so the whole team gets the same version ([Extend Claude with skills](https://code.claude.com/docs/en/skills); [Gemini CLI skills](https://geminicli.com/docs/cli/skills/)).
- In CI, start a skill by beginning the prompt with `/skill-name`, and narrow the tools the agent may use ([Claude Code GitHub Actions](https://code.claude.com/docs/en/github-actions)).
- Grant the workflow only the permissions it needs, keep API keys in repository secrets, and cap turns and run time ([Claude Code GitHub Actions](https://code.claude.com/docs/en/github-actions)).
- Get a skill working by hand first, then automate it; manual use is where you debug the instructions ([OpenAI: skills for OSS maintenance](https://developers.openai.com/blog/skills-agents-sdk)).
- Treat a third-party skill like software you install: read it before you add it ([Agent Skills overview](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview)).

## Pitfalls

- Letting the agent merge: keep a person approving every merge.
- Pinning different skill versions in different repositories, so that reviews disagree.
