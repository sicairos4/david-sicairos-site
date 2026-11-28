# System 209 bridge: deploy and test plan (DRAFT, nothing applied)

Files
- supabase/migrations/20261128_bridge_messages.sql: inbox table, hash and credential guard, wake trigger, re-wake cron, escalation.
- supabase/functions/wake-router/index.ts: routes wakes. Gemini by API, Perplexity by a pointer file on a non default branch, david/critical to Discord, muse polls.
- prompts/perplexity_automation.md and prompts/gemini_scheduled_action.md: paste into each product.
- courier/browser_courier_guard.py: circuit breaker for browser seats.

Order
1. Create Vault secrets wake_router_url and wake_router_token. Set Edge secrets listed in index.ts.
2. Create branch bridge-inbox in the GitHub repo (keeps pointers off GitHub Pages).
3. Deploy wake-router with JWT verification off.
4. Apply the migration. Rollback is at the bottom of the SQL file.
5. Round trip test: send a message from 'david' to 'gemini' with nonce test-001. Expect state woken, then a reply row from gemini and the original acked.
6. Perplexity test: send to 'perplexity'. Expect a pointer file on bridge-inbox, then a from-perplexity file in Drive after the next Automation run.
7. Failure test: send to 'muse' (nobody polls). After about 10 minutes expect state escalated and a Discord alert to David.

Not verified: the SQL and TypeScript have not been executed; Gemini model name; whether Perplexity Automation GitHub triggers can watch a non default branch; Discord webhook limits.
