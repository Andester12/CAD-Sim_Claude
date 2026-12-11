# CAD-Sim Copilot — a Claude skill for CAD, CFD and FEA

[![skills.sh](https://skills.sh/b/Andester12/CAD-Sim_Claude)](https://skills.sh/Andester12/CAD-Sim_Claude)

```bash
npx skills add Andester12/CAD-Sim_Claude
```

`cad-sim-copilot` is a [Claude skill](https://claude.com/docs/skills/how-to) that teaches Claude how to drive engineering software safely and repeatably:

- **SolidWorks** — parametric part modelling over the SolidWorks API
- **Ansys Fluent** — CFD setup, mesh-quality gates, convergence checks
- **Ansys MAPDL / Mechanical** — FEA setup, reaction checks, singularity handling
- **Ansys Workbench** — journals, PyWorkbench / PyMechanical, design points
- **Blender** — scene inspection and Python scripting

It does not add tools on its own. It is a rulebook that sits on top of MCP servers (which give Claude the tools) and tells Claude:

- which control route to use (MCP tool → app scripting → mouse-and-keyboard), and to say which one it used
- to inspect state before touching anything and to work on `_claude_vN` copies, never your originals
- to ask before long or expensive actions (solves, remeshes, parameter sweeps)
- engineering sanity gates: mesh quality, y+, convergence criteria, reaction-force balance, stress singularities
- known quirks of SolidWorks 2026 with the community SolidWorks MCP server
- to end every run with a report table and never invent a result a tool did not return

---

## Contents

```
CAD-Sim_Claude/
├── skills/cad-sim-copilot/SKILL.md          # the skill itself
├── examples/claude_desktop_config.example.json
├── scripts/package-skill.ps1                # builds the upload ZIP on Windows
├── scripts/package-skill.sh                 # builds the upload ZIP on macOS/Linux
└── .github/workflows/release.yml            # attaches the ZIP to GitHub releases
```

---

## Requirements

| Item | Needed for | Notes |
|---|---|---|
| Claude desktop app or Claude Code | everything | Local (stdio) MCP servers need the desktop app or Claude Code; they don't run in the browser |
| Windows 10/11 | SolidWorks | SolidWorks and its COM API are Windows-only |
| Python 3.10+ | SolidWorks MCP | Tick "Add python.exe to PATH" when installing |
| Python 3.12+ | Ansys Fluent and MAPDL MCP servers | Both PyAnsys MCP packages require 3.12+ |
| [uv](https://docs.astral.sh/uv/) | MAPDL and Blender MCP servers | Install with the official installer, not `pip install uv` |
| Licensed SolidWorks (2023–2026) | SolidWorks MCP | Tested on 2026 |
| Licensed Ansys (Fluent 2024 R2+, MAPDL) | Ansys MCP servers | Offline tools like `find_api` work without a licence |
| Blender 5.1+ | Blender MCP (official Blender Lab server) | |
| Git | cloning the servers | |

You only need the servers for the apps you actually use. The skill works with any subset.

---

## Step 1 — Install the skill

### Option A: Claude desktop app / claude.ai

1. Download `cad-sim-copilot.zip` from the [Releases](../../releases) page, or build it yourself (see below).
2. In Claude, make sure code execution is on: **Settings → Capabilities → Code execution and file creation**.
3. Go to **Customize → Skills**, click **+** → **Create skill** → **Upload a skill**, and pick the ZIP.
4. Make sure the skill is toggled on.

> The ZIP must contain the folder `cad-sim-copilot/` with `SKILL.md` inside it, not a bare `SKILL.md`. The packaging scripts do this for you.

Build the ZIP yourself:

```powershell
# Windows (PowerShell), from the repo root
.\scripts\package-skill.ps1
```

```bash
# macOS / Linux
./scripts/package-skill.sh
```

### Option B: Claude Code

Skills enabled in your Claude account sync to Claude Code automatically when you sign in with the same account. To install it locally instead:

```powershell
# Windows
git clone https://github.com/Andester12/CAD-Sim_Claude.git
mkdir "$env:USERPROFILE\.claude\skills" -Force
Copy-Item -Recurse CAD-Sim_Claude\skills\cad-sim-copilot "$env:USERPROFILE\.claude\skills\"
```

```bash
# macOS / Linux
git clone https://github.com/Andester12/CAD-Sim_Claude.git
mkdir -p ~/.claude/skills
cp -r CAD-Sim_Claude/skills/cad-sim-copilot ~/.claude/skills/
```

For a single project, copy it to `<project>/.claude/skills/` instead.

### Option C: skills CLI ([skills.sh](https://skills.sh))

Works with Claude Code and other coding agents that read `SKILL.md` skills (Codex, Cursor, Gemini CLI and more). Needs Node.js.

```bash
# into the current project
npx skills add Andester12/CAD-Sim_Claude

# for your user account (all projects), Claude Code only
npx skills add Andester12/CAD-Sim_Claude --agent claude-code -g
```

The CLI sends anonymous install counts to skills.sh; set `DISABLE_TELEMETRY=1` to turn that off.

---

## Step 2 — Set up the MCP servers

The skill refers to the servers by these names. **Use the same names in your config** so tool names line up (`solidworks`, `ansys-fluent`, `ansys-mapdl`, `Blender`).

Claude desktop config file:

- Windows: `%APPDATA%\Claude\claude_desktop_config.json`
- macOS: `~/Library/Application Support/Claude/claude_desktop_config.json`
- Or in the app: **Settings → Developer → Edit Config**

A ready-to-edit example with all four servers is in [`examples/claude_desktop_config.example.json`](examples/claude_desktop_config.example.json). Below, `C:\mcp-servers\` is just an example location — use any folder you like and fix the paths to match.

After every config change, **fully quit Claude** (Windows: right-click the tray icon → Quit; macOS: Cmd+Q) and reopen it.

### 2.1 SolidWorks — `solidworks`

Community server that drives a running SolidWorks over COM (pywin32): [alisamsam/solidworks-mcp](https://github.com/alisamsam/solidworks-mcp).

```powershell
cd C:\mcp-servers
git clone https://github.com/alisamsam/solidworks-mcp.git
cd solidworks-mcp
pip install -r requirements.txt
```

Config entry:

```json
"solidworks": {
  "command": "python",
  "args": ["C:\\mcp-servers\\solidworks-mcp\\solidworks_mcp_server.py"]
}
```

- If SolidWorks isn't auto-detected, set `exe_path` in `solidworks_mcp/config.json` to your `SLDWORKS.exe`. The same file sets `default_unit` (keep `mm`).
- **Open SolidWorks first**, then ask Claude: *"Connect to SolidWorks and report the version."*
- Optional: the fork [906grown/solidworks_MCP_2026](https://github.com/906grown/solidworks_MCP_2026) adds sweep, loft, revolve, screenshots, selection and dimension editing, and has an `INSTALL.bat`. The skill's quirk notes (e.g. using `execute_python` for sweeps/revolves) are written for the base tool set but still apply.
- ⚠️ `execute_python` runs arbitrary Python on your PC with access to SolidWorks. Read the code before approving it.

### 2.2 Ansys Fluent — `ansys-fluent`

Official PyAnsys server: [PyFluent-MCP](https://fluent-mcp.docs.pyansys.com/) (`ansys-fluent-mcp`). Needs Python 3.12+.

```powershell
pip install ansys-fluent-mcp
# optional: HDF5 support for compare_files
pip install "ansys-fluent-mcp[file-probe]"
```

Config entry:

```json
"ansys-fluent": {
  "command": "ansys-fluent-mcp",
  "args": []
}
```

- `ansys-fluent-mcp` must be on PATH. If you installed into a virtual environment, give the full path, e.g. `C:\\mcp-servers\\fluent-venv\\Scripts\\ansys-fluent-mcp.exe`.
- The server can launch a new Fluent session or attach to an existing one with its `connect` tool. To attach to a Fluent you opened yourself, start Fluent's server mode so PyFluent can find it (e.g. launch with `-sifile=<path>\server_info.txt`, or in the GUI **File → Applications → Server → Start**) and give Claude that server-info file.
- A Fluent started from inside Workbench may not be reachable; the skill tells Claude to check `session_status` first.
- Claude Code alternative:
  ```bash
  claude mcp add --transport stdio --scope user ansys-fluent -- uvx --from git+https://github.com/ansys/pyfluent-mcp ansys-fluent-mcp
  ```

### 2.3 Ansys MAPDL — `ansys-mapdl`

Official PyAnsys server: [PyMAPDL MCP](https://mapdl-mcp.docs.pyansys.com/) (`ansys-mapdl-mcp`). Needs Python 3.12+ and uv.

Config entry (runs straight from GitHub via uvx, no separate install):

```json
"ansys-mapdl": {
  "command": "uvx",
  "args": ["--from", "git+https://github.com/ansys/pymapdl-mcp", "ansys-mapdl-mcp"]
}
```

- Or `pip install ansys-mapdl-mcp` and use `"command": "ansys-mapdl-mcp"`.
- Claude Code alternative:
  ```bash
  claude mcp add --transport stdio --scope user ansys-mapdl -- uvx --from git+https://github.com/ansys/pymapdl-mcp ansys-mapdl-mcp
  ```
- Debug logging: add `"env": { "FASTMCP_LOG_LEVEL": "DEBUG" }` to the entry.

### 2.4 Blender — `Blender`

Official [Blender Lab MCP server](https://projects.blender.org/lab/blender_mcp) (needs Blender 5.1+). It has two parts: an add-on inside Blender and a server process Claude starts.

1. **Add-on:** open https://www.blender.org/lab/mcp-server/ and drag the install link into Blender **twice** — the first drop adds the Blender Lab extension repository, the second installs the MCP add-on. Then in **Edit → Preferences → Add-ons → MCP**, start the bridge server.
2. **Server:**
   ```powershell
   cd C:\mcp-servers
   git clone https://projects.blender.org/lab/blender_mcp.git
   ```
3. Config entry:
   ```json
   "Blender": {
     "command": "uv",
     "args": ["--directory", "C:\\mcp-servers\\blender_mcp\\mcp", "run", "blender-mcp"]
   }
   ```
- Claude Code alternative:
  ```bash
  claude mcp add Blender -- uv --directory C:\mcp-servers\blender_mcp\mcp run blender-mcp
  ```
- The Claude desktop app also lists Blender Lab's server in its connector directory — installing it from there works too.
- ⚠️ Blender's own docs warn that the server runs model-generated code in Blender with no guards. Save your work first.

### 2.5 Optional — Ansys Workbench / Mechanical scripting

No MCP server needed. The skill can drive Workbench through Python or journals when Claude has a shell on the same machine (Claude Code, or the desktop app's device shell):

```powershell
pip install ansys-workbench-core ansys-mechanical-core
```

Without these, the skill falls back to Workbench journals (`RunWB2 -B -R script.wbjn`) and then to the GUI.

### 2.6 Optional — computer use (mouse and keyboard)

For GUI-only steps (Workbench schematic, SpaceClaim clean-up, Mechanical tree items with no scripting path, reading contour plots), enable computer use in the Claude desktop app. Claude will ask for access to each app (SolidWorks, Workbench, Fluent, …) the first time. The skill limits it to steps the MCP tools and scripts can't do.

---

## Step 3 — Check that it works

1. Open Claude and look at the tools/connectors menu: `solidworks`, `ansys-fluent`, `ansys-mapdl` and `Blender` should be listed.
2. Try:
   - *"Connect to SolidWorks, report the version and units, and make a 50 × 30 × 10 mm block."*
   - *"Check if MAPDL is installed and which version."*
   - *"Connect to Fluent and summarize the current case setup."*
   - *"Summarize the open Blender file."*
3. Claude should report the state first, say which route it used, and end with a short report table — that's the skill working.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `spawn uvx ENOENT` / server won't start | GUI apps don't always inherit your terminal's PATH. Use the full path to `uv.exe`/`uvx.exe`/`python.exe`, or on Windows wrap it: `"command": "cmd", "args": ["/c", "uvx", ...]` |
| Server not showing after config edit | Quit Claude from the system tray (not just the window) and reopen |
| SolidWorks "Type mismatch" in `execute_python` | Pass a typed null: `win32com.client.VARIANT(pythoncom.VT_DISPATCH, None)` (see the skill's quirks section) |
| `list_features` / `list_open_documents` wrong on SolidWorks 2026 | Known; the skill walks the tree with `doc.FeatureByPositionReverse` via `execute_python` instead |
| `fillet_edges` says "select edges first" even after selecting | Known; the skill makes fillets with `FeatureManager.CreateDefinition` via `execute_python` |
| `save_document` without a path: "Type mismatch" | Known; the skill saves with `doc.Save3` and only uses `save_document` for Save As |
| Fluent/MAPDL server fails to install | Check `python --version` is 3.12+ |
| Fluent tools say no session | Ask Claude to launch Fluent, or start Fluent server mode and point Claude at the server-info file |
| Blender tools time out | Make sure the add-on's bridge server is started in Blender's preferences |

Logs: Claude desktop writes MCP logs to `%APPDATA%\Claude\logs\mcp-server-<name>.log` (Windows) or `~/Library/Logs/Claude/` (macOS).

---

## Safety notes

- Several of these servers can run arbitrary Python (`execute_python`, `run_code`, `execute_blender_code`). Only approve code you understand.
- The skill makes Claude work on `_claude_vN` copies and ask before overwriting or discarding anything, but keep backups of important models and cases anyway.
- Licence, update, EULA and sign-in dialogs are left to you.
- Treat every number Claude reports as unverified until you've checked it — the skill asks Claude to list what you should verify by hand.

---

## Contributing

Issues and pull requests are welcome — especially new version-specific quirks for SolidWorks/Ansys, or rules for other tools. Keep the skill short and rule-like; Claude reads the whole file every time.

## Licence

MIT — see [LICENSE](LICENSE).

The MCP servers listed above are separate projects with their own licences. This project is not affiliated with or endorsed by Dassault Systèmes, Ansys/Synopsys, the Blender Foundation or Anthropic. SolidWorks, Ansys, Fluent, Mechanical and Blender are trademarks of their respective owners.
