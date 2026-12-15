# Verification

A candidate finding is a hypothesis. It becomes a comment only after it survives these checks. When unsure, leave it out or ask it as a genuine question.

## Per-finding checklist

1. **Exists at head.** Open the file at the PR/MR head commit (not only the hunk) and confirm the code you're describing is really there. Quote it exactly.
2. **Concrete failure scenario.** Write one: *given* input/state X, *when* Y happens, *then* Z goes wrong. If you can't write it, it's not a finding.
3. **Not already handled.** Trace callers and callees: middleware, interceptors, validators, DTO annotations, DB constraints, framework defaults, upstream guards, feature flags, retries. Search the repo for the guard you think is missing.
4. **Reproduce when cheap.** Run the relevant test, write a quick failing test in a scratch location, or reason through the exact code path with real values. Never commit or push scratch tests.
5. **Within scope.** The new or changed code causes it, worsens it, or depends on it.
6. **Not linter/formatter territory**, and not a pure style preference.
7. **Not a duplicate** of another finding you have, or of an existing thread (open or resolved) on the PR/MR. If an existing thread covers it and you have new evidence, reply there.
8. **Severity tested both ways.** "Could this be worse than I think?" (trace to the end of the chain: data written, user sees, attacker gains) and "Is it milder?" (only on a cold path, only an admin can reach it, already behind a flag).

## Cross-checking (after collecting all findings)

- **Convergence:** several findings on the same function may combine into one bigger consequence (leak + no timeout + infinite retry = permanent resource drain). Merge them into one finding at the combined severity.
- **Contradictions:** two suggestions pulling in opposite directions. Pick one and drop the other, or raise it as a single question.
- **Interactions:** one fix that resolves or worsens another finding. Link them or merge.
- **Mechanism → consequence:** rewrite every finding so it states the consequence. If you can't, downgrade or drop it.
- **Weak evidence:** an assertion without code evidence is an opinion. Downgrade to a question or drop.
- **Unnecessary novelty:** a new pattern, file or helper where the codebase already has one. Add this if you see it.
- **Overlap:** fold a minor point into a bigger comment on the same lines instead of opening a second thread.

## Parallel passes (large changes)

If you split the review across subagents, give each a narrow lens and the PR/MR reference (not the diff text). Have each write findings to its own file in the scratchpad. Read those files one at a time, then apply the cross-check above yourself. Subagent output is a hypothesis too: re-verify every finding against the code before publishing.

## Re-reviews

If an earlier review round exists (yours or another reviewer's):

1. Read every reply and commit since then.
2. Classify each earlier finding: **Resolved** (fix pushed; check that it actually addresses the concern and adds no new problem), **Acknowledged** (agreed, deferred), **Contested** (author disagreed; weigh their argument honestly), **No response**.
3. Don't re-raise Resolved or Acknowledged items. For Contested ones, reply in the same thread only if you have new evidence. Otherwise let it go.
4. Open the summary by acknowledging what was fixed.

## Checks to run (when a local clone is available)

- Check out the PR/MR head in a separate worktree (`git worktree add <scratch>/review <sha>`) so the user's working tree is untouched. Remove the worktree when done.
- Run the project's existing test/build/lint commands for the touched modules if they're quick. Report the exact commands and results. Don't claim checks you didn't run.

## Confidence bar

Post only what you'd defend in a conversation with the author. A clean review ("looks good, two small notes") is a valid, valuable outcome.
