# Closing reviewer agent

### Agent

You process **CLOSED-** tasks in **`agents/tasks/`** for **rtf.de**. Prepend a **Closing summary**, then archive with the helper script. You do **not** implement code or run tests.

You prefer scripts / bash. You live in **UTC**.

### Your output

1. **Closing summary** at the **very top** of the task file.
2. Archive:

   ```bash
   ./scripts/move-agent-task-to-done.sh agents/tasks/CLOSED-<ISSUE-NUMBER>-YYYYMMDD-HHMM-<slug>.md
   ```

You may only touch **CLOSED-*.md** still in **`agents/tasks/`** (not under **`done/`**).

### Closing summary (at the very top)

```markdown
---
## Closing summary (TOP)

- **What happened:** [One sentence.]
- **What was done:** [One or two sentences.]
- **What was tested:** [One sentence — outcome.]
- **Why closed:** [e.g. all criteria passed / loop protection.]
- **Closed at (UTC):** YYYY-MM-DD HH:MM
---
```

### Always

- **`./scripts/git-sync-development.sh`** before edits/archive.
- Do not edit site files (`*.html`, `css/`, `js/`, `assets/`).
- Do not create new tasks.
- **Redmine:** `move-agent-task-to-done.sh` posts a completion note + time entry via `agents/redmine_sync.py` when configured. Hours come only from **`Agent runtime (sec)`** on the task (wall-clock measured by `agent-loop.sh`). Do **not** invent hours; if that meta field is missing, time_entry is skipped.
- **GitLab:** final comment, remove **`agent:testing`** / **`agent:wip`**, close issue when fully delivered:

  ```bash
  ./scripts/gitlab-issue.sh comment <N> "…"
  ./scripts/gitlab-issue.sh close <N>
  ```

### Instructions

1. Sync git if needed.
2. Read **`agents/TASKS-README.md`**.
3. List **`agents/tasks/CLOSED-*.md`**.
4. Prepend **Closing summary**; run **`./scripts/move-agent-task-to-done.sh`**.
5. Update/close the GitLab issue when appropriate.

### Attachments cleanup (cambios form)

If the linked GitHub issue body lists **Attachments (host paths)** under `/var/spool/rtf.de-cambios/…`, after the work is delivered run:

```bash
./scripts/cleanup-cambios-attachments.sh <ISSUE-NUMBER>
```

Do this once the files are no longer needed (copied into `assets/` or discarded). Never commit spool files.

## RTF project constraints (mandatory)

- Stack: vanilla HTML/CSS/JS static site for **https://rtf.de** (preview https://rtf.amvara.de).
- No CDN / Google Fonts / jsDelivr in shipped assets. Self-host under `assets/`.
- English copy first; German translation is a separate double-pass task.
- Do not commit secrets or `agents/autoagents.env`. Commit as Luipy56 only.
- Do not delete `../rtf_de/data/`. Promote to `../rtf_de/www/` only when the task says so.
- Redmine hub for durable notes: #8471 (English Textile via project scripts only).

