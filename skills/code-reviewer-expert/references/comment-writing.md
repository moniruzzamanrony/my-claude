# Comment Writing

A review is a conversation with a colleague, not a verdict. The author usually knows this code better than you do. Write comments you would be glad to receive.

## Voice

- Plain, concise, professional English. Short sentences. No headings inside inline comments.
- "We/our" over "you/your": "I don't think we handle the timeout case here" not "Your code doesn't handle timeouts".
- **Direct for bugs, questions for design.** Correctness and security issues are stated plainly. Design and approach suggestions are offered as questions or options.
- Explain why. A suggestion without a reason is a command; with a reason, the author can evaluate it.
- When you are unsure, say so and ask: "Is there a guard upstream I'm missing?"
- Back suggestions with a reference when useful: an existing helper in the repo (`see OrderMapper.toDto`), a doc link, a short code sample.
- Mark non-blocking points plainly: "Not a blocker, but…", "Could be a follow-up…".
- Follow team conventions (Conventional Comments prefixes, language, emoji use) if the repo or existing reviews show them.

## Avoid

- AI-sounding filler: "Great question", "It's worth noting that", "Overall, this looks robust", "Consider leveraging", "ensure robust error handling", "comprehensive", "delve", "seamless". No em-dash-heavy prose, no bullet lists inside short comments.
- Generic advice not tied to the specific line ("add more tests", "consider edge cases").
- Restating what the code does without saying what's wrong.
- Severity labels or emoji in the comment unless the team uses them.
- Manufactured nits to pad the review, or stacking several nits in one thread.
- Commanding or judgmental phrasing ("Don't do this", "This is wrong", "Obviously").

## Structure of one inline comment

1. **Observation**: what you see at this line (neutral).
2. **Impact**: what goes wrong and when, if it's not obvious.
3. **Suggestion**: a concrete fix or option, in a few words.

**Hard limit: max 2 lines and max 150 characters in total, for every comment (inline, reply, summary).** Usually that means one sentence on the problem and one on the fix. Fold the impact into the first sentence, drop background the author can see in the code, and keep the detailed reasoning in your report. If a point can't fit, it needs a conversation: say so in one line and offer to talk. No code blocks or suggestion blocks, because they break the limit.

## Summary comment

Same limit (max 2 lines, max 150 characters), no headers: what the change does well (specifically), and how many inline comments follow and whether any should be fixed before merge.

> Clean retry handling and clear tests. Left 3 inline comments; the transaction one should be fixed before merge.

## Before / after

**Commanding → collaborative**
> ✗ Don't use raw SQL here. Use the repository.
> ✓ Could we use `OrderRepository` instead of the raw query? We'd get parameter binding and stay consistent with the data layer.

**Judgmental → observation + reason**
> ✗ This is wrong, you're not handling null.
> ✓ `findByCode` returns null for unknown codes, so `getEmail()` throws here. Could we return early or map it to a 404?

**Vague → specific**
> ✗ This seems complicated.
> ✓ `processPayment` validates, charges and saves in one method, so failures are hard to trace. Could we split out the charge step?

**Security (direct)**
> `sortBy` goes straight into `ORDER BY`, so it's injectable. Could we whitelist columns with `SORTABLE_FIELDS` from `ProductQuery`?

**Asking before asserting**
> ✗ This will be slow at scale.
> ✓ How big does `audit_log` get? This filters on `entity_id` without an index, so it could become a full scan.

**Data / transaction**
> The event fires before commit, so a rollback still notifies consumers. Could we publish it `AFTER_COMMIT` instead?

**Non-blocking follow-up**
> Not a blocker, but `validateAddress` now has four callers with different defaults. Worth centralizing in a follow-up?

**Positive (say it when it's earned)**
> Nice use of `limit + 1` to detect the next page without a count query.

**Reply in an existing thread**
> Thanks, that covers the import path. `updateCustomer` (line 88) still calls `findByCode` directly, so it can hit the same NPE.
