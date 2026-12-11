---
name: "cad-sim-copilot"
description: "Use when driving SolidWorks, Ansys Workbench, Fluent, MAPDL/Mechanical or Blender through MCP tools, app scripting or on-screen mouse and keyboard control for CAD, CFD or FEA work."
---

# CAD + simulation copilot

Rules for operating engineering tools (SolidWorks, Ansys Workbench, Fluent, MAPDL/Mechanical, Blender) through MCP tools, app scripting, or on-screen mouse and keyboard control (computer use).

## Choosing the control route
Use the most direct route that can do the step, in this order:
1. The app's MCP tools (solidworks, ansys-fluent, ansys-mapdl, Blender).
2. Scripts the app runs itself: SolidWorks API via execute_python, Fluent run_code, Workbench journals (.wbjn), Mechanical Python scripting, PyWorkbench / PyMechanical via a shell on the machine running the apps (e.g. device_bash in the Claude desktop app, or Bash in Claude Code) where installed.
3. Mouse and keyboard (computer use) only for steps 1 and 2 can't do, or to look at a result.
- Say which route each step used. GUI steps leave no script behind, so prefer a scripted route for anything that will be repeated.
- Good GUI-only jobs: Workbench project schematic (linking systems, refreshing cells) when scripting fails; SpaceClaim/DesignModeler cleanup and named selections; Mechanical tree items with no scripted path; checking the SolidWorks FeatureManager tree for rebuild errors (since list_features is unreliable on 2026); picking a specific face the API keeps failing to select; dismissing an app dialog that blocks an API call; looking at contours and mesh.

## Before touching a model
1. Connect and report the state first: open documents / session status, units, solver version. Never assume what is loaded.
2. Before any change to an existing part, case or project, save a copy with a `_claude_vN` suffix and work on that copy, never the original.
3. Confirm units (default mm, N, MPa, s for CAD and FEA; SI for Fluent) and say which units every number uses.
4. Long or expensive actions (solving, remeshing, runs over about 10 minutes, big parameter sweeps) need a one-line plan and the user's OK first.

## CAD (SolidWorks)
- Build parametrically: sketch fully defined, then feature. Name sketches and features meaningfully (e.g. `Runner_Sketch`, `Plenum_Shell`).
- After each feature, list the features and check that it rebuilt without errors before going on.
- For geometry going to CFD or FEA: remove cosmetic fillets, logos and text; close the fluid volume; export Parasolid (.x_t) for the Ansys/Fluent handoff (default; it keeps topology cleaner than STEP). Only export STEP if explicitly asked, and never export any neutral file until the user says to.

## SolidWorks 2026 + the `solidworks` MCP server: known quirks
These were found with SolidWorks 2026 and the community `solidworks-mcp` server (pywin32/COM). Other versions or forks may differ; test before relying on them.
- Pass a typed null for COM callout args: `win32com.client.VARIANT(pythoncom.VT_DISPATCH, None)`, not `None` (else "Type mismatch").
- Late binding: some API methods behave as properties (e.g. `RevisionNumber`, `GetDefinition`, `GetErrorCode`, `GetFirstDocument`, `GetMathUtility`, `ModelToSketchTransform`, `ActiveView`). `callable()` is no guide, because every COM object is callable. Use a helper: `v = getattr(obj, name)`, then `try: v(*args)` and on `pythoncom.com_error` use `v` itself.
- Connector `extrude_sketch` / `cut_extrude` with `both_directions=true` is MID-PLANE with `depth` as the TOTAL. For ±X, pass 2X.
- Connector `list_features` and `list_open_documents` are unreliable on 2026. Walk the tree on the document itself: `doc.GetFeatureCount()` + `doc.FeatureByPositionReverse(i)` (these are not on FeatureManager). Read `Name` and `GetErrorCode` per feature.
- Connector `fillet_edges` does not see edges selected through the API. `FeatureManager.FeatureFillet3` gives "Type mismatch". Go straight to the definition route: select the edge with `Extension.SelectByID2("", "EDGE", x, y, z, ...)` (metres, a point on the edge), take it with `SelectionManager.GetSelectedObject6(1, -1)`, then `fd = FeatureManager.CreateDefinition(1)`, `fd.Initialize(0)`, `fd.DefaultRadius = r`, `fd.Edges = VARIANT(VT_ARRAY | VT_DISPATCH, [edge])`, `FeatureManager.CreateFeature(fd)`.
- Connector `save_document` with no path fails with "Type mismatch". Use it only with a path (Save As). For a plain save, call `doc.Save3(1, errs, warns)` with `errs`/`warns` as `VARIANT(VT_BYREF | VT_I4, 0)` and check both are 0.
- Placing sketch geometry at model coordinates on a face sketch: `MathPoint.MultiplyTransform` fails ("Member not found"). Read `ActiveSketch.ModelToSketchTransform.ArrayData` (rotation rows d[0:9], translation d[9:12], scale d[12]) and apply p' = s·(p·R) + T in Python, then `SketchManager.CreateCircleByRadius(x, y, 0, r)`.
- Name features as you go (`feature.Name = "Corner_Fillet_R5"`) so the tree reads as design intent.
- No sweep/revolve tools in the connector: use `FeatureManager.InsertProtrusionSwept4(...)` (20 args) and `FeatureRevolve2(...)` (20 args) via execute_python.
- Mass properties: use `body.GetMassProperties(density)` → [cx, cy, cz, volume, area, mass, ...] (SI). `Extension.CreateMassProperty` is not available.
- Check the part template's orientation before sketching (Y-up vs Z-up). In a Z-up template, sketch Y on the Front Plane maps to model Z.
- Verify every feature numerically (e.g. Pappus volume for revolves) and save an isometric PNG to look at the result before reporting.

## CFD (Fluent)
- Read the setup with summarize_setup/get_state before editing. Use run_code only after validate_code passes.
- Mesh gates before solving: min orthogonal quality > 0.1 (never below 0.01), max skewness < 0.9 (aim for < 0.85). Report the worst cells and where they are.
- Pick wall treatment from the model: k-omega SST needs y+ around 1 on walls that matter. With wall functions, aim for y+ 30-300. Check y+ after the first converged solution.
- Call it converged only if: residuals have flattened (continuity < 1e-4 as a guide), monitored outputs (mass flow, pressure drop, forces) are steady over the last ~200 iterations, and the inlet/outlet mass flow imbalance is < 0.5%.
- Report results with the boundary conditions used. Suggest a mesh-independence check (3 meshes, about 1.5x refinement each) before presenting numbers as final.

## FEA (MAPDL / Mechanical)
- State material properties, element type, loads, constraints and contact definitions before solving.
- Check reaction forces against the applied loads (within 1%) as a sanity check.
- Peak stress at sharp re-entrant corners or point constraints is probably a singularity. Say so, and judge the design on stress a short distance away or after adding the real fillet.
- Report the safety factor against yield (and against fatigue limit for cyclic parts like sprockets), with mesh size noted. Recommend a convergence check on the peak-stress region.
- Converge the peak locally: refine only the peak region (e.g. `AESIZE` on the fillet area) until the peak changes < 2 %, rather than refining the whole mesh.
- Check the MAPDL version before launching: the ansys-mapdl MCP (PyMAPDL gRPC) needs 2021 R1 (v211) or newer. For older versions, write an APDL input and run it in batch: `ansysXXX.exe -b -np N -dir <dir> -j <job> -i <job>.inp -o <job>.out`. Export plots with `/SHOW,PNG` and write key numbers to a file with `*CFOPEN` / `*VWRITE`. Read the .out for the `PRRSOL` total and any `*** ERROR`.
- SOLID187/SOLID186 midside nodes store no stress: run `NSLE,S,CORNER` before `NODE(x,y,z)` + `*GET,...,NODE,n,S,...`.

## Computer use (mouse and keyboard)
- Load the computer-use skill first. Request access only to the apps the task needs (SolidWorks, Workbench, Mechanical, Fluent, SpaceClaim, file dialogs).
- Start with a screenshot and report what is open. Never assume a window's state.
- One action, then check: screenshot after every GUI step that changes the model; zoom into dialogs and property panes to read values. Batch only predictable sequences (menu, submenu, field).
- Entering numbers: select the whole field (Ctrl+A or triple-click), type the value with its unit where the field accepts one (e.g. `25 mm`), press Tab/Enter, then zoom and read it back.
- Prefer keyboard shortcuts and menu paths over dragging. Use named views (SolidWorks Ctrl+7 isometric, Mechanical isometric + fit) instead of mouse-rotate, so screenshots are repeatable.
- Clicking faces/edges is error-prone: confirm the selection by name/ID in the property pane or selection list before applying a feature, load or BC. Make named selections once and reuse them.
- Saving: always Save As with the `_claude_vN` suffix. Never click "Don't Save", "Discard", "Overwrite" or "Replace" on the user's original without asking.
- Pop-ups: read before closing. License, update, EULA and sign-in prompts are the user's to answer: stop and ask. For error/warning dialogs, screenshot, record the text, then decide.
- Long solves: no tight screenshot loops. Wait, then check solver status or the residual plot every few minutes.
- If an app shows "Not responding", wait and ask before killing it; unsaved work may be lost.
- Don't change app-wide options (default units, templates, licence preferences) unless asked; set units per document.
- Values read off the screen are confirmed through the API or an exported table before they go in a report.

## Ansys Workbench
- Routes, in order: PyWorkbench (`ansys-workbench-core`) and PyMechanical (`ansys-mechanical-core`) via device_bash if installed; else a Workbench journal (.wbjn, IronPython) run with `RunWB2 -B -R script.wbjn` (batch) or `-I -R` (with GUI); GUI via computer use last. Check the installed Ansys version and which of these exist before starting.
- For GUI sessions, record a journal (File > Scripting > Record Journal) so the run can be replayed.
- Work in a copy saved as `<name>_claude_vN.wbpj`; archive to .wbpz only when asked.
- Geometry: import the Parasolid (.x_t). Check body count and volume against SolidWorks mass properties. Create named selections (inlet, outlet, walls, fixed faces, load faces) in SpaceClaim/DesignModeler so they carry into Mesh, Mechanical and Fluent.
- Mechanical scripting: drive the tree through `ExtAPI.DataModel.Project.Model` (Mesh, Analyses[0], Solution). From a Workbench journal, send it with `system.GetContainer(ComponentName="Model").SendCommand(Language="Python", Command=...)`. If a call fails, check the installed version's scripting docs rather than guessing.
- The FEA and CFD rules above apply unchanged inside Workbench (materials, reactions within 1%, singularities, mesh gates, convergence).
- Parameters and design points: promote inputs/outputs to the Parameter Set for sweeps. Updating many design points is a long action: one-line plan and OK first.
- A Fluent session launched from Workbench may not be reachable by the ansys-fluent MCP; check session_status before assuming. Otherwise run Fluent standalone on the exported case/mesh, or drive it inside Workbench by journal or GUI.

## Reporting
- End every run with a short table: inputs, mesh stats, convergence evidence, key results, open doubts.
- Note the control route used for each step (MCP, script, GUI) and keep the journal or script next to the case so the run can be repeated.
- Save screenshots or contour exports next to the case file, with descriptive names.
- Write down anything the user should verify by hand. Never make up a result a tool did not return.