> **Historical template.** This page records how the original project was published. To work on the current Mac app, use [Contributing](../CONTRIBUTING.md).

# Switch Metal Backend — Operating Manual

> This historical example shows how the original team published its template and tested the workflow with a second agent. The remote address belongs to the upstream project. Use your own repository address when following the example.

---

## Step 1: Upload the template to GitHub


### 1.1 Initialize Git and push


```bash
# Initialize repository
git init
git add -A
git commit -m "Initialization: Switch Metal backend project template (Phase 0 completed, 15/220 tasks)"

# Create a new repository on GitHub (assuming it's called metal-backend)
# https://github.com/new — Do not check the README/.gitignore/LICENSE (the template includes it)

# Associate remotely and push
git remote add origin git@github.com:skybuleli/metal-backend.git
git branch -M main
git push -u origin main
```

### 1.2 Enable Git Hooks

```bash
# Configure pre-commit hook (automatic verification before commit + generate the next task)
git config core.hooksPath .githooks
chmod +x .githooks/pre-commit
```

---

## Step 2: The workflow of another Agent

### 2.1 How the files work together

The entire project is driven by 4 core files and does not require any external framework:

```
┌──────────────┐     ┌──────────────┐
│  AGENTS.md   │────▶│  NEXT_TASK   │────▶ Execute tasks
│  Entry documents     │     │  Current instructions     │
└──────────────┘     └──────────────┘
                             │
       ┌─────────────────────┘
       ▼
┌──────────────┐     ┌──────────────┐
│  PROGRESS.md │◀────│  gen_next_   │
│  State machine       │     │  task.py     │
└──────────────┘     └──────────────┘
```

### 2.2 Agent session Protocol (Agent Perspective)

After any Agent opens the repository, follow the following sequence of actions:

```
1. Read AGENTS.md    → Understand identity, language constraints, and architectural decisions
2. Read NEXT_TASK.md → Know what to do now (for example, P1.1)
3. Read blueprint/   → Understand technical specifications and architectural constraints
4. Read PROGRESS.md  → Understand the global progress context
5. Mark 🔄          → Mark tasks as in progress in PROGRESS.md
6. Execute tasks          → Write code, run tests, verify
7. Mark ✅          → Task completed, mark completion time + evidence
8. Generate the next task    → python3 tools/gen_next_task.py
9. Record the session          → Update SESSION_LOG.md
10. Git commit         → Commit in a standard format
```

### 2.3 P1.1 Expected execution of tasks

For P1.1, the agent writes `test_slang_dxil.sh` as follows.

1. **Read NEXT_TASK.md** → See task description, acceptance standards, reference documents
2. **Read `tools/tools-verify.sh`** → Learn script style
3. **Read `docs/toolchain.md`** → Learn about Path A commands
4. **Write `tools/test_slang_dxil.sh`**:
   - Embedded VS + PS two GLSL shaders
   - Call `slangc` Compile GLSL → DXIL
   - Call `metal-shaderconverter` Convert DXIL → metallib
   - Verify the size of the output file
   - Output PASS/FAIL
5. **Running verification**: `bash tools/test_slang_dxil.sh` → Expect to see PASS
6. **Update PROGRESS.md** — P1.1 Mark ✅
7. **Running `python3 tools/gen_next_task.py`** → Automatically generate NEXT_TASK.md (P1.2)
8. **Update SESSION_LOG.md** — Append the session notes
9. **Git commit**: `feat(tools): P1.1 Add an end-to-end Path A verification script [done]`

---

## Step 3: Verify that the verification process is operating correctly

### 3.1 Checklist

After completing P1.1 in another Agent, check the following items:

| Check point | File | Expected results |
|--------|------|----------|
| PROGRESS.md | P1.1 row | `✅ Completion time evidence` |
| PROGRESS.md | P1.2 row | `🔄` (In progress, only when it has started) |
| NEXT_TASK.md | Task ID | Point to P1.2 or the next one `⬜` Task |
| SESSION_LOG.md | End | Add a session record |
| tools/ | New file | `test_slang_dxil.sh` Exists |
| tools/ | Script is executable | `bash tools/test_slang_dxil.sh` Output PASS |
| Git log | Latest commit | `feat(tools): P1.1 Add an end-to-end Path A verification script [done]` |

### 3.2 Possible problems you may encounter

| Problem | Cause | Solution |
|------|------|------|
| Comments use the wrong language | The original template required Chinese. This fork uses English. | Review the language rule in AGENTS.md section 1. |
| Agent skips blueprint/ | Not executed according to the session protocol | Check if AGENTS.md §3 is clear |
| gen_next_task.py error | Python not installed or path issues | Check that `python3` is available |
| pre-commit hook does not trigger | `core.hooksPath` Not configured | Re-execute `git config core.hooksPath .githooks` |
| Agent modified ADR | Agent does not comply with the ADR lock rules | AGENTS.md has a clear statement that any violations will be intercepted during code review |

### 3.3 Recommended new Agents

The following agents can all read correctly `AGENTS.md` And follow the agreement:

- **Claude Code**(through `claude` CLI)
- **Cursor**(Built-in Agent mode)
- **GitHub Copilot**(Workspace / Chat mode)
- **Windsurf**(Cascade mode)

It is recommended to use it first **Claude Code** Test, because it is for `AGENTS.md` The support is the most mature.

---

## Step 4: Long-term operation

### 4.1 Daily rhythm

```
Agent A session              Agent B session              Agent C session
    │                         │                         │
    ├─ P1.1 Write a script          ├─ Read NEXT_TASK         ├─ Read NEXT_TASK
    ├─ Verification passed               ├─ P1.2 Write tests          ├─ P1.3 Integrated Testing
    ├─ Update PROGRESS          ├─ Verification passed               ├─ ...
    ├─ git commit             ├─ Update PROGRESS          │
    └─ push ─────────────────▶├─ git commit             │
                              └─ push ─────────────────▶│
```

Each commit is automatically verified by CI, and the pre-commit hook automatically generates the next task.

### 4.2 File protection rules

The following documents **It can only be modified by humans**, Agent must not change:

- `AGENTS.md` — Project Constitution
- `blueprint/architecture.md` — ADR Lock
- `blueprint/agent-ops.md` — Operating specifications
- `README.md` / `CONTRIBUTING.md` — Project front page

Agent can modify:
- `PROGRESS.md` — Mark the task status
- `NEXT_TASK.md` — Generated through script
- `SESSION_LOG.md` — Additional records
- `src/` / `tools/` / `tests/` — Write code

---

## Appendix: Reference on file size

| File | Size | Explanation |
|------|------|------|
| AGENTS.md | 7.3KB | Agent entry constraints |
| PROGRESS.md | 14.4KB | 220 Complete task list |
| NEXT_TASK.md | 1.6KB | Current task = P1.1 |
| blueprint/architecture.md | 3.1KB | Mermaid architecture diagram + ADR |
| blueprint/agent-ops.md | 1.6KB | Agent operation specifications |
| tools/tools-verify.sh | 3.6KB | 15 Tool inspection |
| tools/gen_next_task.py | 3.7KB | Automatically generate the next task |
| tools/verify_progress.py | 3.5KB | PROGRESS format validation |

---

> **Next step** — Create a repository on GitHub → Push the template → Open the repository using Claude Code or Cursor → Check if it can automatically read AGENTS.md and execute P1.1.
