#!/usr/bin/env python3
"""
Issue Checker Agent — GitLab (econsultants).
Uses `glab api` (compatible with glab 1.36+; no reliance on issue list --json).
"""
import subprocess
import json
import os
import sys
from datetime import datetime

TEMP_DIR = os.path.dirname(os.path.abspath(__file__))
TASKS_DIR = os.path.join(TEMP_DIR, "tasks")

GH_REPO = (
    os.environ.get("AGENT_GH_REPO", "").strip()
    or os.environ.get("GH_REPO", "").strip()
    or "econsultants/econsultants"
)
GITLAB_HOST = os.environ.get("AGENT_GITLAB_HOST", "git.amvara.de").strip()
GITLAB_URL = os.environ.get(
    "AGENT_GITLAB_URL", "https://git.amvara.de/econsultants/econsultants"
).strip()
PROJECT_ENC = GH_REPO.replace("/", "%2F")


def has_task_file(issue_num):
    prefix = f"{issue_num}-"
    if os.path.exists(TASKS_DIR):
        for name in os.listdir(TASKS_DIR):
            if name.startswith(f"FEAT-{prefix}") or name.startswith(f"WIP-{prefix}"):
                return True
    done_root = os.path.join(TASKS_DIR, "done")
    if os.path.isdir(done_root):
        for root, _dirs, files in os.walk(done_root):
            for name in files:
                if name.startswith(f"CLOSED-{prefix}") and name.endswith(".md"):
                    return True
    return False


def glab_api(path, method=None):
    cmd = ["glab", "api", "--hostname", GITLAB_HOST]
    if method:
        cmd.extend(["--method", method])
    cmd.append(path)
    return subprocess.run(cmd, capture_output=True, text=True, check=True, timeout=60)


def normalize_issue(item):
    labels = item.get("labels") or []
    if labels and isinstance(labels[0], str):
        labels = [{"name": n} for n in labels]
    elif labels and isinstance(labels[0], dict):
        labels = [{"name": l.get("name", l.get("title", ""))} for l in labels]
    num = item.get("iid") or item.get("number")
    web = item.get("web_url") or item.get("url") or f"{GITLAB_URL}/-/issues/{num}"
    return {
        "number": int(num),
        "title": item.get("title") or "",
        "url": web,
        "labels": labels,
        "body": item.get("description") or item.get("body") or "",
        "state": item.get("state") or "",
        "createdAt": item.get("created_at") or item.get("createdAt") or "",
    }


def get_open_issues():
    if not GH_REPO:
        print("AGENT_GH_REPO unset", file=sys.stderr)
        return []
    try:
        result = glab_api(f"projects/{PROJECT_ENC}/issues?state=opened&per_page=40")
        data = json.loads(result.stdout or "[]")
        return [normalize_issue(i) for i in (data if isinstance(data, list) else [])]
    except FileNotFoundError:
        print("glab not on PATH — install GitLab CLI", file=sys.stderr)
        return []
    except subprocess.CalledProcessError as exc:
        err = (exc.stderr or exc.stdout or str(exc)).strip()
        print(f"glab api failed: {err}", file=sys.stderr)
        return []
    except Exception as exc:
        print(f"glab api failed: {exc}", file=sys.stderr)
        return []


def fetch_issue_details(issue_num):
    try:
        result = glab_api(f"projects/{PROJECT_ENC}/issues/{issue_num}")
        return normalize_issue(json.loads(result.stdout))
    except Exception:
        return None


def create_task(issue):
    num = issue["number"]
    title = issue["title"]
    url = issue.get("url") or f"{GITLAB_URL}/-/issues/{num}"
    body = issue.get("body", "")
    created = issue.get("createdAt", "")
    labels = issue.get("labels", [])
    labels_str = ", ".join(str(l.get("name", "")) for l in labels) if labels else "none"

    clean_body = body.replace("\n", " ") if body else "[No issue body available]"
    summary = clean_body[:250].strip()
    if len(clean_body) > 250:
        summary += "..."

    instructions = f"""### Task: {title}

**Priority:** Implement as described in the GitLab issue

### Issue Summary
{summary}

### Steps
1. Read full issue at: {url}
2. Identify affected HTML/CSS/JS/assets
3. Implement with pure static HTML/CSS/JS (reusable, efficient, clean)
4. Preview with `python3 -m http.server 8080`
5. Commit with descriptive messages

### Files
- **Must:** root `*.html` and/or `css/` `js/` `assets/` as needed
- **Protect:** `agents/` (except this task), secrets

### Criteria
- [ ] Issue #`{num}` implemented
- [ ] User-facing: `{summary[:100]}...`
- [ ] No console errors on preview

### Testing
- [ ] Manual: open affected pages on http://127.0.0.1:8080/
- [ ] Links and layout OK

### Notes
[Add notes during implementation]

### References
- Issue: {url}
- Preview: python3 -m http.server 8080
"""

    os.makedirs(TASKS_DIR, exist_ok=True)
    now = datetime.now().strftime("%Y%m%d-%H%M")
    filename = f"FEAT-{num}-{now}.md"
    filepath = os.path.join(TASKS_DIR, filename)

    with open(filepath, "w", encoding="utf-8") as f:
        f.write(
            f"""# FEAT-Task: {title}

## Issue
- **Number:** `#{num}`
- **Title:** {title}
- **URL:** {url}
- **Labels:** {labels_str}
- **Created:** {created}

## Meta
- **Status:** ready-for-dev
- **Generated:** `{now}`

---

{instructions}

---

| Phase | Status |
|-------|-------|
| Created | ✅ |
| Review |  |
| Development |  |
| Testing |  |
| Deploy |  |
"""
        )
    return filepath


def run_workflow():
    print("=" * 60)
    print("AGENT: Issue Checker (GitLab)")
    print("=" * 60)

    issues = get_open_issues()
    if not issues:
        print("\nPASS: No open GitLab issues detected (or glab/auth unavailable).")
        return True

    for issue in issues:
        print(f"\n  OPEN: #{issue['number']} - {issue['title'][:60]}")
        if issue.get("body"):
            print(f"     Preview: {issue['body'][:100].replace(chr(10), ' ')}...")

    print("\nChecking for existing task files...")
    created_count = 0
    to_create = []
    for issue in issues:
        num = issue["number"]
        labels = issue.get("labels") or []
        if any(l.get("name") == "agent:planned" for l in labels):
            print(f"\n  SKIP #{num}: labeled agent:planned")
            continue
        if has_task_file(num):
            print(f"\n  SKIP #{num}: FEAT/WIP already in tasks/")
            continue
        details = fetch_issue_details(num) or issue
        body = (details.get("body") or "").lower()
        if "task planned" in body or "agent 001" in body:
            print(f"\n  SKIP #{num}: body mentions Task planned / Agent 001")
            continue
        to_create.append({**issue, **details})

    if to_create:
        print(f"\nCreating task files for {len(to_create)} open issue(s)...")
        for merged in to_create:
            filepath = create_task(merged)
            print(f"  → Created: {os.path.basename(filepath)}")
            created_count += 1

    if created_count:
        print(f"\nCreated {created_count} task file(s)")

    print("\n" + "=" * 60)
    print("AGENT HANDOFF: Feature Agent")
    print("=" * 60)
    print("\n--- Workflow Complete ---")
    return created_count > 0


if __name__ == "__main__":
    run_workflow()
