# GitLab Integration Test Drive

**Date:** 2026-03-22
**Purpose:** Validate the GitLab integration end-to-end

---

## Prerequisites

- Cyrus built: `pnpm install && pnpm build`
- `glab` CLI installed and authenticated: `glab auth status`
- A local git repository to test against
- (Optional) A real GitLab repo with webhook configured for full round-trip

---

## Test A: Webhook Endpoint (Simulated Events)

Tests the `/gitlab-webhook` endpoint with curl payloads. No real GitLab needed.

### Setup

```bash
# Terminal 1: Start F1 server with a test repo
cd apps/f1
./f1 init-test-repo --path /tmp/gitlab-test-repo

CYRUS_PORT=3600 \
CYRUS_REPO_PATH=/tmp/gitlab-test-repo \
CYRUS_API_KEY=test-secret \
GITLAB_BOT_USERNAME=cyrusagent \
bun run server.ts
```

Wait for: `GitLab event transport registered (proxy mode)` and `Webhook endpoint: POST /gitlab-webhook`

### Run Tests

```bash
# Terminal 2: Run the test script
./scripts/test-gitlab-webhook.sh 3600 test-secret
```

### Expected Results

| # | Test | Expected |
|---|------|----------|
| 1 | Valid MR note | HTTP 200, session creation attempted |
| 2 | Note on Issue | HTTP 200, `ignored: true` |
| 3 | Bad auth token | HTTP 401 |
| 4 | Bot's own comment | HTTP 200, ignored in logs |
| 5 | Unknown repo | HTTP 200, "No repository configured" in logs |

### What to Check in Logs

- `Received note webhook from mygroup/test-repo`
- `Processing GitLab webhook: mygroup/test-repo!1 by @testuser`
- `Ignoring comment from bot user @cyrusagent`
- `No repository configured for GitLab repo: unknown/repo`

---

## Test B: Linear -> GitLab Procedure Routing (F1 Framework)

Tests that Linear issues routed to a GitLab-configured repo use `glab-mr` subroutines.

### Setup

```bash
# Terminal 1: Start F1 with GitLab platform
cd apps/f1
./f1 init-test-repo --path /tmp/gitlab-f1-repo

F1_PLATFORM=gitlab \
CYRUS_PORT=3600 \
CYRUS_REPO_PATH=/tmp/gitlab-f1-repo \
bun run server.ts
```

### Run Test

```bash
# Terminal 2:
cd apps/f1
CYRUS_PORT=3600 ./f1 ping
CYRUS_PORT=3600 ./f1 create-issue \
  --title "Add a greeting function" \
  --description "Create a greet() function that returns 'Hello, World!'"

CYRUS_PORT=3600 ./f1 start-session --issue-id issue-1
CYRUS_PORT=3600 ./f1 view-session --session-id session-1
```

### What to Verify

In the session activity timeline, look for procedure routing that selects:
- `changelog-update-gitlab` (not `changelog-update`)
- `glab-mr` (not `gh-pr`)

The subroutine names should appear in the routing activity or session metadata.

---

## Test C: Full GitLab MR Round-Trip (Requires Real GitLab)

End-to-end test with a real GitLab repo.

### Prerequisites

- A GitLab repo you can push to
- `glab` CLI authenticated for that repo
- A webhook URL (ngrok or Cloudflare tunnel pointing to your Cyrus instance)

### Setup

1. Configure `~/.cyrus/config.json`:
   ```json
   {
     "repositories": [{
       "id": "gitlab-test",
       "name": "your-repo",
       "repositoryPath": "/path/to/your-repo",
       "baseBranch": "main",
       "gitlabUrl": "https://gitlab.com/your-group/your-repo",
       "workspaceBaseDir": "~/.cyrus/worktrees"
     }]
   }
   ```

2. Set environment variables:
   ```bash
   export CYRUS_API_KEY="your-secret"
   export GITLAB_BOT_USERNAME="your-bot-username"
   export GITLAB_ACCESS_TOKEN="glpat-..."  # For posting replies
   ```

3. Configure GitLab webhook:
   - Go to your project's **Settings > Webhooks**
   - URL: `https://your-tunnel.ngrok.io/gitlab-webhook`
   - Secret token: (leave empty for proxy mode, or set for signature mode)
   - Trigger: **Comments** (note events)

4. Start Cyrus: `cyrus start`

### Test Steps

1. Create a branch and MR:
   ```bash
   cd /path/to/your-repo
   git checkout -b test/cyrus-gitlab
   echo "# Test" > TEST.md
   git add TEST.md && git commit -m "initial"
   git push -u origin test/cyrus-gitlab
   glab mr create --draft --title "Test Cyrus GitLab integration"
   ```

2. Comment on the MR in GitLab UI:
   ```
   @your-bot-username add a hello world function to src/index.ts
   ```

3. Watch Cyrus logs for:
   - Webhook received
   - Session created
   - Worktree checked out on `test/cyrus-gitlab` branch
   - Claude runner started
   - Code changes committed and pushed
   - Reply posted back to the MR

### Pass Criteria

- Cyrus responds with a comment on the MR
- Code changes are pushed to the branch
- The MR shows new commits from Cyrus

---

## Results

| Test | Status | Notes |
|------|--------|-------|
| A: Webhook endpoint | | |
| B: Procedure routing | | |
| C: Full round-trip | | |
