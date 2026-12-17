# README diagrams — source

Editable sources of the diagrams in the [README](../../README.md). Each `.html` file here renders to the `.png` of the same name in [`assets/`](..).

| Source | Image | Shown in |
|---|---|---|
| `architecture-overview.html` | `assets/architecture-overview.png` | Top of the README |
| `adaptive-orchestration-governance.html` | `assets/adaptive-orchestration-governance.png` | [2.1](../../README.md#21-how-a-request-flows-through-the-team) |
| `workflow-mode-local.html` | `assets/workflow-mode-local.png` | [2.2](../../README.md#22-three-ways-of-working), mode A |
| `workflow-mode-live.html` | `assets/workflow-mode-live.png` | [2.2](../../README.md#22-three-ways-of-working), mode B |
| `workflow-mode-hybrid.html` | `assets/workflow-mode-hybrid.png` | [2.2](../../README.md#22-three-ways-of-working), mode C |
| `fabric-git-workflow.html` | `assets/fabric-git-workflow.png` | [2.3](../../README.md#23-the-fabric-development-lifecycle) |
| `diagram.css` | — | Shared style of all six |
| `Render-Diagrams.ps1` | — | Renders the HTML to PNG with a locally installed browser |

The agent organisation diagram ([3.4](../../README.md#34-the-agent-organisation)) has the same style and its own folder: [`agent-organisation-source`](../agent-organisation-source/README.md).

## Regenerate

From the repository root, in Windows PowerShell 5.1 or PowerShell 7:

```powershell
# every diagram
powershell -NoProfile -ExecutionPolicy RemoteSigned -File assets/diagram-source/Render-Diagrams.ps1

# one diagram, as a preview that leaves the published image alone
powershell -NoProfile -ExecutionPolicy RemoteSigned -File assets/diagram-source/Render-Diagrams.ps1 -Name workflow-mode-live -OutDir $env:TEMP
```

Every image is 2000 px wide (a 1000 px page at 2x); the height follows the content. On the same machine, rendering an unchanged source gives a byte-identical image, so `git status` shows only the diagrams you changed.

**Requirements:** Windows with Microsoft Edge (or Google Chrome; pass `-Browser <path>` for another location). The design uses the Segoe UI Variable fonts of Windows 11; other systems fall back to Segoe UI or a system font and render slightly different line widths. Nothing is installed or downloaded: the script starts the browser headless with a throw-away profile in `%TEMP%` and deletes it afterwards.

**GitHub Copilot icon:** the teal agent card shows the GitHub Copilot icon, a third-party trademark that is not stored in this repository. The script takes it from the local VS Code installation (`resources/app/extensions/copilot/assets/copilot.png`), or from `-CopilotIcon <path>`. Without it, a neutral placeholder is drawn and a warning is printed. Do not commit the icon file. No other third-party logo is used.

## Maintain

- **Figures mirror the organization the installer provisions** (`.github/agent-org/organization.json` and the policies in the installer's organization payload) and the installer itself (`fabric-agentic-installer/Setup-FabricAgenticWorkspace.ps1`). When one changes, change it here and in the README text together:
  - agents: 54 = 3 executives + 8 Team Leads + 43 specialists, and the specialists per Team Lead;
  - house skills: 11 = 5 for Fabric + 6 for PBIVIZ;
  - tools: 2 recommended CLIs and 6 specialist CLIs, as offered in installer Step 2 and listed in README 2.4;
  - MCP: workspace-root `.mcp.json` with the servers setup manages (Microsoft Learn, read-only Fabric, one PBIVIZ server per selected visual), the 2 optional VS Code extensions and the 2 Microsoft-hosted data servers (Fabric IQ, Fabric Data Warehouse) added only on a Yes. Keep the line that *configured* does not mean signed in or callable;
  - routes and approvals: `.github/agent-org/policy/route-policy.json` and the approval rules of `.github/agent-docs/working-flow-reference.md`. Keep the line that the governance hook is defence in depth, not a security boundary.
- **Texts mirror the README.** The diagrams add no capability the README does not describe, and claim no qualification that has not been done. `DEV` and `PROD` are illustrative names.
- **One style.** Colours, type and card shapes live in `diagram.css` and match the agent organisation diagram. Change the style there, not in one page.
- Open an `.html` file in a browser for a quick preview (it shows the placeholder icon), render, then check the PNG in the README before committing.
