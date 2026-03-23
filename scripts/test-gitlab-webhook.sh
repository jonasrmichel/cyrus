#!/usr/bin/env bash
#
# test-gitlab-webhook.sh — Integration tests for the /gitlab-webhook endpoint
#
# Usage:
#   ./scripts/test-gitlab-webhook.sh [PORT] [API_KEY]
#
# Defaults:
#   PORT=3700, API_KEY=test-secret
#
# Prerequisites:
#   - Cyrus must be running with a repository configured with:
#       gitlabUrl: "https://gitlab.com/mygroup/test-repo"
#   - CYRUS_API_KEY must match the API_KEY argument
#   - GITLAB_BOT_USERNAME should be set to "cyrusagent"
#

set -euo pipefail

PORT="${1:-3700}"
API_KEY="${2:-test-secret}"
BASE_URL="http://localhost:${PORT}/gitlab-webhook"

PASS=0
FAIL=0

# --- Helpers ---

pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1 (got HTTP $2, expected $3)"; FAIL=$((FAIL + 1)); }

check_status() {
  local test_name="$1" actual="$2" expected="$3"
  if [ "$actual" = "$expected" ]; then
    pass "$test_name"
  else
    fail "$test_name" "$actual" "$expected"
  fi
}

# --- Payloads ---

NOTE_ON_MR='{
  "object_kind": "note",
  "event_type": "note",
  "user": {
    "id": 1, "name": "Test User", "username": "testuser",
    "avatar_url": "https://gitlab.com/avatar.png"
  },
  "project": {
    "id": 42, "name": "test-repo",
    "path_with_namespace": "mygroup/test-repo",
    "web_url": "https://gitlab.com/mygroup/test-repo",
    "default_branch": "main",
    "git_ssh_url": "git@gitlab.com:mygroup/test-repo.git",
    "git_http_url": "https://gitlab.com/mygroup/test-repo.git",
    "namespace": "mygroup",
    "homepage": "https://gitlab.com/mygroup/test-repo",
    "url": "git@gitlab.com:mygroup/test-repo.git",
    "ssh_url": "git@gitlab.com:mygroup/test-repo.git",
    "http_url": "https://gitlab.com/mygroup/test-repo.git"
  },
  "object_attributes": {
    "id": 100,
    "note": "@cyrusagent add a hello world function",
    "noteable_type": "MergeRequest",
    "author_id": 1,
    "created_at": "2026-03-22T00:00:00Z",
    "updated_at": "2026-03-22T00:00:00Z",
    "project_id": 42,
    "url": "https://gitlab.com/mygroup/test-repo/-/merge_requests/1#note_100",
    "type": null
  },
  "merge_request": {
    "id": 200, "iid": 1,
    "title": "Test MR",
    "description": "A test merge request",
    "state": "opened",
    "url": "https://gitlab.com/mygroup/test-repo/-/merge_requests/1",
    "source_branch": "feature/test",
    "target_branch": "main",
    "source_project_id": 42, "target_project_id": 42,
    "author_id": 1, "assignee_id": null,
    "created_at": "2026-03-22T00:00:00Z",
    "updated_at": "2026-03-22T00:00:00Z"
  }
}'

NOTE_ON_ISSUE='{
  "object_kind": "note",
  "event_type": "note",
  "user": {
    "id": 1, "name": "Test User", "username": "testuser",
    "avatar_url": "https://gitlab.com/avatar.png"
  },
  "project": {
    "id": 42, "name": "test-repo",
    "path_with_namespace": "mygroup/test-repo",
    "web_url": "https://gitlab.com/mygroup/test-repo",
    "default_branch": "main",
    "git_ssh_url": "git@gitlab.com:mygroup/test-repo.git",
    "git_http_url": "https://gitlab.com/mygroup/test-repo.git",
    "namespace": "mygroup",
    "homepage": "https://gitlab.com/mygroup/test-repo",
    "url": "git@gitlab.com:mygroup/test-repo.git",
    "ssh_url": "git@gitlab.com:mygroup/test-repo.git",
    "http_url": "https://gitlab.com/mygroup/test-repo.git"
  },
  "object_attributes": {
    "id": 101,
    "note": "This is a comment on an issue, not a MR",
    "noteable_type": "Issue",
    "author_id": 1,
    "created_at": "2026-03-22T00:00:00Z",
    "updated_at": "2026-03-22T00:00:00Z",
    "project_id": 42,
    "url": "https://gitlab.com/mygroup/test-repo/-/issues/5#note_101",
    "type": null
  }
}'

BOT_OWN_COMMENT='{
  "object_kind": "note",
  "event_type": "note",
  "user": {
    "id": 99, "name": "Cyrus Agent", "username": "cyrusagent",
    "avatar_url": "https://gitlab.com/avatar.png"
  },
  "project": {
    "id": 42, "name": "test-repo",
    "path_with_namespace": "mygroup/test-repo",
    "web_url": "https://gitlab.com/mygroup/test-repo",
    "default_branch": "main",
    "git_ssh_url": "git@gitlab.com:mygroup/test-repo.git",
    "git_http_url": "https://gitlab.com/mygroup/test-repo.git",
    "namespace": "mygroup",
    "homepage": "https://gitlab.com/mygroup/test-repo",
    "url": "git@gitlab.com:mygroup/test-repo.git",
    "ssh_url": "git@gitlab.com:mygroup/test-repo.git",
    "http_url": "https://gitlab.com/mygroup/test-repo.git"
  },
  "object_attributes": {
    "id": 102,
    "note": "Task completed. Please review the changes.",
    "noteable_type": "MergeRequest",
    "author_id": 99,
    "created_at": "2026-03-22T00:00:00Z",
    "updated_at": "2026-03-22T00:00:00Z",
    "project_id": 42,
    "url": "https://gitlab.com/mygroup/test-repo/-/merge_requests/1#note_102",
    "type": null
  },
  "merge_request": {
    "id": 200, "iid": 1,
    "title": "Test MR",
    "description": "A test merge request",
    "state": "opened",
    "url": "https://gitlab.com/mygroup/test-repo/-/merge_requests/1",
    "source_branch": "feature/test",
    "target_branch": "main",
    "source_project_id": 42, "target_project_id": 42,
    "author_id": 1, "assignee_id": null,
    "created_at": "2026-03-22T00:00:00Z",
    "updated_at": "2026-03-22T00:00:00Z"
  }
}'

UNKNOWN_REPO='{
  "object_kind": "note",
  "event_type": "note",
  "user": {
    "id": 1, "name": "Test User", "username": "testuser",
    "avatar_url": "https://gitlab.com/avatar.png"
  },
  "project": {
    "id": 99, "name": "unknown-repo",
    "path_with_namespace": "unknown/repo",
    "web_url": "https://gitlab.com/unknown/repo",
    "default_branch": "main",
    "git_ssh_url": "git@gitlab.com:unknown/repo.git",
    "git_http_url": "https://gitlab.com/unknown/repo.git",
    "namespace": "unknown",
    "homepage": "https://gitlab.com/unknown/repo",
    "url": "git@gitlab.com:unknown/repo.git",
    "ssh_url": "git@gitlab.com:unknown/repo.git",
    "http_url": "https://gitlab.com/unknown/repo.git"
  },
  "object_attributes": {
    "id": 103,
    "note": "@cyrusagent do something",
    "noteable_type": "MergeRequest",
    "author_id": 1,
    "created_at": "2026-03-22T00:00:00Z",
    "updated_at": "2026-03-22T00:00:00Z",
    "project_id": 99,
    "url": "https://gitlab.com/unknown/repo/-/merge_requests/1#note_103",
    "type": null
  },
  "merge_request": {
    "id": 300, "iid": 1,
    "title": "Some MR",
    "description": null,
    "state": "opened",
    "url": "https://gitlab.com/unknown/repo/-/merge_requests/1",
    "source_branch": "feature/x",
    "target_branch": "main",
    "source_project_id": 99, "target_project_id": 99,
    "author_id": 1, "assignee_id": null,
    "created_at": "2026-03-22T00:00:00Z",
    "updated_at": "2026-03-22T00:00:00Z"
  }
}'

# --- Tests ---

echo ""
echo "GitLab Webhook Integration Tests"
echo "================================="
echo "Target: ${BASE_URL}"
echo ""

# Test 1: Valid note on MR (happy path)
echo "Test 1: Note on MR (happy path)"
STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST "$BASE_URL" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_KEY}" \
  -d "$NOTE_ON_MR")
check_status "Valid MR note returns 200" "$STATUS" "200"

# Test 2: Note on Issue (should be ignored)
echo "Test 2: Note on Issue (should be ignored)"
RESPONSE=$(curl -s -w "\n%{http_code}" \
  -X POST "$BASE_URL" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_KEY}" \
  -d "$NOTE_ON_ISSUE")
STATUS=$(echo "$RESPONSE" | tail -1)
BODY=$(echo "$RESPONSE" | head -1)
check_status "Issue note returns 200" "$STATUS" "200"
if echo "$BODY" | grep -q '"ignored":true'; then
  pass "Issue note body contains ignored:true"
else
  fail "Issue note body should contain ignored:true" "$BODY" '{"success":true,"ignored":true}'
fi

# Test 3: Bad auth token
echo "Test 3: Bad auth token"
STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST "$BASE_URL" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer wrong-token" \
  -d "$NOTE_ON_MR")
check_status "Bad token returns 401" "$STATUS" "401"

# Test 4: Bot's own comment (should be skipped silently)
echo "Test 4: Bot's own comment"
STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST "$BASE_URL" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_KEY}" \
  -d "$BOT_OWN_COMMENT")
check_status "Bot comment returns 200" "$STATUS" "200"

# Test 5: Unknown repository
echo "Test 5: Unknown repository"
STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST "$BASE_URL" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_KEY}" \
  -d "$UNKNOWN_REPO")
check_status "Unknown repo returns 200" "$STATUS" "200"

# --- Summary ---

echo ""
echo "================================="
echo "Results: ${PASS} passed, ${FAIL} failed"
echo ""

if [ "$FAIL" -gt 0 ]; then
  echo "Check Cyrus logs for details on failures."
  exit 1
fi

echo "All tests passed. Check Cyrus logs for:"
echo "  - 'Received note webhook from mygroup/test-repo'"
echo "  - 'Processing GitLab webhook: mygroup/test-repo!1 by @testuser'"
echo "  - 'Ignoring comment from bot user @cyrusagent'"
echo "  - 'No repository configured for GitLab repo: unknown/repo'"
