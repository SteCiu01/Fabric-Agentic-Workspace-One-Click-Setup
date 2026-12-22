# Fabric Agentic Workspace — One-Click Setup

[![Latest Release](https://img.shields.io/github/v/release/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup?include_prereleases&label=version)](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/releases)
[![Validate](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/actions/workflows/validate.yml/badge.svg)](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/actions/workflows/validate.yml)

**Version:** v0.10.0

Fabric Agentic Workspace gives you a team of GitHub Copilot agents in VS Code that know Microsoft Fabric and Power BI. A Windows installer sets it up in your Fabric folder in one run.

**Who it is for:** you, if you build or run Fabric content (semantic models, data engineering, reports, pipelines, administration, app development, DevOps) and want Copilot agents that know the tools, the house conventions and the DEV→PROD lifecycle.

**What the installer creates** in the folder you choose ([1.2](#12-what-the-installer-puts-on-your-machine)):
- 54 agents, generated on your machine: **000 - Fabric Workspace Master**, two reviewers and eight Team Leads in the agent picker, and 43 specialists they dispatch.
- Eleven house skills (five for Fabric, six for Power BI custom visual development), and the two original vendor skill catalogs, cloned and read in place.
- A governance hook and the MCP configuration in `.mcp.json`.
- Only on your Yes: optional CLIs and MCP tools, a custom visual (`.pbiviz`) folder with its own Git history, clones of your GitHub or Azure DevOps repositories, and Copilot folder trust for the workspace.

**You need** ([1.1](#11-before-you-start--checklist)): Windows with Windows PowerShell 5.1, VS Code 1.131.0 or later with GitHub Copilot, Git, and the Microsoft Fabric extension. Node.js is recommended: without it the MCP servers are configured but not available.

**Install and start your first session**
1. [Get the two installer files](#13-get-the-two-files) and keep them in one folder.
2. Double-click `Setup-FabricAgenticWorkspace.bat` and answer the prompts ([1.4](#14-the-installer-step-by-step-9-steps)).
3. If setup did not finish the folder trust (for example, it was deferred while VS Code was open), close every VS Code window and run the trust command setup printed.
4. In Copilot Chat, start a **new** session at the workspace root with **Folder isolation**, and select **000 - Fabric Workspace Master** or a Team Lead ([1.5](#15-your-first-session)).

**Go deeper:** [Installer Health, repair and rollback](#17-installer-health-repair-and-rollback) · [Supported runtime](#33-supported-runtime-and-portability) · [Known limitations](#311-validation-compatibility-and-known-limitations)

<p align="center">
  <img src="assets/architecture-overview.png" alt="Overview: the Fabric Workspace Master, the Solution Architect, Integration QA and Change Controller and eight Team Leads, with 43 specialists dispatched by the Master or a Team Lead and not in the agent picker; 54 agents, 11 house skills, 2 original vendor skill catalogs cloned and read in place, 3 working modes (Full Local, Full Live, Hybrid), 2 recommended and 6 specialist CLIs; native MCP configuration in the workspace-root .mcp.json: 2 optional VS Code extensions, Microsoft Learn and read-only Fabric managed by setup, one PBIVIZ server per selected visual, Fabric IQ and Fabric Data Warehouse only on your Yes, and configured does not mean signed in or callable; supported runtime: the Copilot runtime in VS Code with Folder isolation, a governance hook in enforce mode that is defence in depth and not a security boundary, folder trust for exactly the workspace root after your typed YES, and RECERTIFY on other runtime versions" width="100%"/>
</p>

---

## Contents

**Part 1 — Install it** *(what you actually do)*
- [1.1 Before you start — checklist](#11-before-you-start--checklist)
- [1.2 What the installer puts on your machine](#12-what-the-installer-puts-on-your-machine)
- [1.3 Get the two files](#13-get-the-two-files)
- [1.4 The installer, step by step (9 steps)](#14-the-installer-step-by-step-9-steps)
  - [Step 1 — Workspace Folder](#step-1-of-9--workspace-folder)
  - [Step 2 — Checking Prerequisites](#step-2-of-9--checking-prerequisites)
  - [Step 3 — Creating Folder Structure](#step-3-of-9--creating-folder-structure)
  - [Step 4 — Business Source-Control Repositories](#step-4-of-9--business-source-control-repositories)
  - [Step 5 — Cloning Skill Repositories](#step-5-of-9--cloning-skill-repositories)
  - [Step 6 — Writing Organization Sources](#step-6-of-9--writing-organization-sources)
  - [Step 7 — Generating the Agent Organization](#step-7-of-9--generating-the-agent-organization)
  - [Step 8 — Configuration, Governance and Trust](#step-8-of-9--configuration-governance-and-trust)
  - [Step 9 — Finishing Up](#step-9-of-9--finishing-up)
- [1.5 Your first session](#15-your-first-session)
- [1.6 Updating, and upgrading from v0.9.0](#16-updating-and-upgrading-from-v090)
- [1.7 Installer Health, repair and rollback](#17-installer-health-repair-and-rollback)
- [1.8 Troubleshooting](#18-troubleshooting)

**Part 2 — Use it** *(how you work day to day)*
- [2.1 How a request flows through the team](#21-how-a-request-flows-through-the-team)
- [2.2 Three ways of working](#22-three-ways-of-working)
- [2.3 The Fabric development lifecycle](#23-the-fabric-development-lifecycle)
- [2.4 Optional CLIs and MCP servers — what each unlocks](#24-optional-clis-and-mcp-servers--what-each-unlocks)
- [2.5 Approvals, authorization and governance](#25-approvals-authorization-and-governance)
- [2.6 Workspace structure](#26-workspace-structure)
- [2.7 FAQ](#27-faq)
- [2.8 Custom visual (.pbiviz) development](#28-custom-visual-pbiviz-development)
- [2.9 Versioning custom visuals — three levels](#29-versioning-custom-visuals--three-levels)

**Part 3 — Understand it** *(background and reference)*
- [3.1 Why this exists](#31-why-this-exists)
- [3.2 What this is / is not](#32-what-this-is--is-not)
- [3.3 Supported runtime and portability](#33-supported-runtime-and-portability)
- [3.4 The agent organisation](#34-the-agent-organisation)
- [3.5 Agent → tools → skills matrix](#35-agent--tools--skills-matrix)
- [3.6 Agentic design principles](#36-agentic-design-principles)
- [3.7 Skills — where they come from](#37-skills--where-they-come-from)
- [3.8 How it works under the hood](#38-how-it-works-under-the-hood)
- [3.9 A bit of history](#39-a-bit-of-history-how-fabricpower-bi-work-used-to-flow)
- [3.10 Quality & validation](#310-quality--validation)
- [3.11 Validation, compatibility and known limitations](#311-validation-compatibility-and-known-limitations)
- [3.12 Disclaimer](#312-disclaimer)
- [Contributing](#contributing) · [Files in this repository](#files-in-this-repository) · [License](#license) · [Third-party notices](#third-party-notices)

---

# Part 1 — Install it

## 1.1 Before you start — checklist

**Windows only.** The installer and the PowerShell scripts it writes need Windows with Windows PowerShell 5.1 ([3.11](#311-validation-compatibility-and-known-limitations)).

The installer **stops** when Git or VS Code is missing. It **asks** before every optional install, and only a typed `Y` or `YES` installs. Any other answer, or no answer, installs nothing ([what counts as Yes](#step-2-of-9--checking-prerequisites)).

**You install these yourself**

| | Item | Where to get it | Notes |
|---|---|---|---|
| ✅ Required | **VS Code 1.131.0+** | [code.visualstudio.com](https://code.visualstudio.com) | The installer stops on an older version. |
| ✅ Required | **GitHub Copilot** in VS Code | VS Code marketplace | Agents run in the Copilot runtime that VS Code ships ([3.3](#33-supported-runtime-and-portability)). The installer reads its version: 1.0.73 with VS Code 1.131.0 is qualified; any other runtime version is reported as **RECERTIFY**. |
| ✅ Required | **Git** | [git-scm.com](https://git-scm.com) | Also clones the skill repositories, so no npm or administrator rights are needed. |
| ✅ Required | **[Microsoft Fabric extension](https://marketplace.visualstudio.com/items?itemName=fabric.vscode-fabric)** | `code --install-extension fabric.vscode-fabric` | Pulls and pushes Fabric items. The installer warns when it is missing and continues. |
| 👍 Recommended | **Node.js on PATH** | [nodejs.org](https://nodejs.org) (LTS) | Starts the MCP launchers in `.mcp.json`. Without it those servers are configured but not available. Reported in Step 2, never installed. |
| 👍 Recommended | **[TMDL extension](https://marketplace.visualstudio.com/items?itemName=analysis-services.tmdl)** | `code --install-extension analysis-services.tmdl` | Syntax highlighting and validation for `.tmdl`. The installer reminds you. |
| 💡 Nice to have | **[Fabric Data Engineer Remote](https://marketplace.visualstudio.com/items?itemName=synapsevscode.vscode-synapse-remote)** | `code --install-extension synapsevscode.vscode-synapse-remote` | Runs notebook cells against remote Spark. Not checked by the installer. |
| 🔎 Custom visuals only | **Node.js 20.19+ and npm** | [nodejs.org](https://nodejs.org) (LTS) | Each visual uses its own project-local `powerbi-visuals-tools`; a global `pbiviz` is not required. |
| 🔎 Custom visuals only | **Git 2.28+ and a Git identity** (`user.name` / `user.email`) | — | Older Git skips the PBIVIZ repository; without an identity it is initialised but nothing is committed. |

**The installer offers these, each with its own question** — installed only on **Yes**

| Item | How it is installed | Notes |
|---|---|---|
| **Fabric CLI `fab`** (recommended) | `pip install ms-fabric-cli`, retried with `--user` | Primary CLI for live work. Needs Python 3.10–3.14. |
| **Python 3.12** | winget `Python.Python.3.12 --scope user` (gives up after 4 minutes), then python.org 3.12.10 per-user | Asked only after a Yes to `fab`, and only when no supported Python is found ([where the installer looks](#18-troubleshooting)). A Python that is not on PATH is used as it is; an out-of-range one is left untouched and 3.12 is installed alongside. |
| **Azure CLI `az`** | winget `Microsoft.AzureCLI` (a system-wide package that can fail without administrator rights), else an isolated Python environment in `%USERPROFILE%\.fabric-az` | Fallback CLI. ⚠️ The slowest install. |
| **Fabric MCP server** `fabric.vscode-fabric-mcp-server` | VS Code extension | Live and hybrid work. Setup also starts a read-only instance of it for the Team Leads and read-only specialists ([2.4](#24-optional-clis-and-mcp-servers--what-each-unlocks)). |
| **Power BI semantic-model MCP** `analysis-services.powerbi-modeling-mcp` | VS Code extension | Live DAX and model edits. |
| `sqlcmd`, Tabular Editor CLI (Tabular Editor 2), `pbir`, `pbi-tools`, `gh`, `az devops` | Portable or per-user | See [2.4](#24-optional-clis-and-mcp-servers--what-each-unlocks). Agents fall back when one is missing. |

A **No** is not remembered: a missing tool is offered again on the next run.

**Detected only** — Tabular Editor 3, the `te` CLI and `powerbi-report-author` are reported and recorded for the agents when present. The installer never installs them.

**Offered as connections, not installs** — the Microsoft-hosted **Fabric IQ** and **Fabric Data Warehouse** MCP servers. In [Step 7](#step-7-of-9--generating-the-agent-organization) the installer asks about each one; a **Yes** adds its address to `.mcp.json`. Nothing is installed and no credential is stored: you sign in when the server first starts in a Copilot session.

**MCP and your data** — setup manages two servers in the workspace-root `.mcp.json`, the public Microsoft Learn documentation server and a read-only instance of the Fabric MCP extension, plus one `pbiviz-<key>` server for each custom visual project you list ([2.8](#28-custom-visual-pbiviz-development)). The Copilot runtime loads `.mcp.json` only for a folder it trusts ([Step 8](#step-8-of-9--configuration-governance-and-trust)). The MCP extensions and the two remote data servers reach your Fabric data only after you sign in, with the permissions your account has: installing an extension or configuring a server does not connect it.

> **Git is the only command-line prerequisite.** Full Local work needs none of the optional tools, which extend live and hybrid work ([2.2](#22-three-ways-of-working)). Agents use documented fallbacks where available. "Recommended" is advice, not consent. If company policy blocks an install you agreed to, the installer prints a warning and continues.

## 1.2 What the installer puts on your machine

> [!WARNING]
> The installer does more than create a folder. Read this section once before you run it.

**In your chosen workspace folder**
- One sub-folder per Fabric workspace you name.
- The organization sources in `.github/agent-org/` (organization, roles, contracts, policies, capability catalog, tools, validators and synthetic test fixtures), the eleven house skills in `.github/skills/`, `.github/agent-docs/` (status script, helper scripts, flow documents), `copilot-instructions.md` and `AGENTS.md`.
- The 54 agents in `.github/agents/`, generated on your machine from the organization sources.
- `.mcp.json` at the workspace root (machine-local, git-ignored): the servers setup manages, and the optional remote servers you said Yes to. Your own entries are kept.
- The governance hook `.github/hooks/fabric-governance.json` (machine-local, git-ignored). Your own hook files are kept.
- `.vscode/settings.json` (editor and Git settings, merged in place) and `.vscode/tasks.json` (only when you have none, or it is still the one setup wrote).
- `.gitignore` and `.gitattributes`: merged. Your lines are kept and only the missing rules are added.
- `0 - Team of Agents Local Files/` (git-ignored): where the agents keep their working files. Existing content in a folder of that name is never moved or removed. A root `scripts/` folder is never moved or emptied; it is added to `.gitignore` only when it exists and holds nothing tracked.
- `.github/agent-docs/local/` (git-ignored): the install state, the tool inventory, your local mappings and, before each run changes anything, a backup of every file the run will change ([1.6](#16-updating-and-upgrading-from-v090)).
- Two public clones (git-ignored): [`microsoft/skills-for-fabric`](https://github.com/microsoft/skills-for-fabric) and [`data-goblin/power-bi-agentic-development`](https://github.com/data-goblin/power-bi-agentic-development). On a re-run they are refreshed to upstream, or kept at the last compatible version when upstream dropped a skill the agents use.
- Only if you opt in: your business repositories under `source-control-repositories/`, and one PBIVIZ folder for custom visual projects (default `0 - PBIVIZ Developing Environment`) with its own local Git repository on `main`. Both are independent of, and ignored by, the outer repository. Existing visuals are never imported or committed for you.
- Git: one setup commit (after `git init` when the folder is not a repository yet) with only the files this run created, updated or retired. A `.gitignore` or `.gitattributes` you had before the run is left out of it and named unless its earlier content was already committed, because setup cannot separate its rules from yours; in a new repository that is always the case. Your other files, personal agents and skills, and work you staged are never included.

**On your system** — only the optional tools from [1.1](#11-before-you-start--checklist) that you answered **Yes** to. Looking for tools changes nothing: a tool found outside PATH is used for that run only, and your PATH is extended only by an install you approved. The installer never installs Git, VS Code, Node.js or the authoring extensions.

**Outside the folder**
- A session `.code-workspace` file in `%TEMP%` (one per workspace folder), used to open VS Code.
- Only if you type **YES** in the trust tool ([Step 8](#step-8-of-9--configuration-governance-and-trust)): the workspace root is added to the folders the Copilot runtime trusts, in your Copilot user configuration. Setup itself only reads that file.

**Not changed** — your VS Code user settings, your Fabric item folders, unrelated Git work and live Fabric workspaces. Your personal agents and skills stay byte for byte. A file of yours at an organization path is never overwritten on setup's own decision: an ownership conflict stops setup until you rename or move the file, and an organization file you changed is replaced only with your consent or `-Repair`, after a verified backup ([preflight](#step-1-of-9--workspace-folder)). A business repository you already cloned changes only through the opt-in pull in [Step 4](#step-4-of-9--business-source-control-repositories).

## 1.3 Get the two files

Download both files from [fabric-agentic-installer](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/tree/main/fabric-agentic-installer) and keep them in one folder:

```
Setup-FabricAgenticWorkspace.bat    ← double-click this
Setup-FabricAgenticWorkspace.ps1    ← the engine (called by the .bat)
```

**Execution policy.** The downloaded script is not signed and carries the Windows download mark, which the `RemoteSigned` policy refuses. The `.bat` therefore starts it with `-ExecutionPolicy Bypass` for that one PowerShell process. The download mark is never removed, and your machine, user and Group Policy settings are not changed; a Group Policy setting still wins. Everything setup runs afterwards is a local file it wrote, started with `-ExecutionPolicy RemoteSigned`. If your policy prevents those organization tools from running, setup stops with that reason and changes nothing further in that step. Application allowlisting can still stop the script.

If you prefer not to start the downloaded script with `Bypass`, verify the download, run `Unblock-File` on both files, and start the `.ps1` with `-ExecutionPolicy RemoteSigned`. A copy signed by your organization also runs under `RemoteSigned`.

If setup does not complete, including when PowerShell cannot be started at all, the window says `Setup did NOT complete: exit code <n>` and the launcher returns that exit code. A window that shows only the banner means nothing was installed.

## 1.4 The installer, step by step (9 steps)

Each step prints a banner `STEP n of 9 - <title>`, and most end with `Press Enter to continue...`. For each step: what you see, what to answer, what happens.

### Step 1 of 9 — Workspace Folder

| Prompt | Answer | Notes |
|---|---|---|
| `Do you already have a local folder where you work with Fabric?`, then `Enter 1 or 2` | `1` (existing folder) or `2` (create one); `y`/`n` also accepted | Anything else re-asks. |
| *(1)* `Enter the full path to your existing Fabric folder` | full path, e.g. `C:\Users\me\Fabric_Workspaces` | Must be a rooted path. Doesn't exist → `Create it? (y/n)`. |
| *(2)* `Enter a name (default: Fabric Workspaces)` | a folder name, or a full path | A name is created under your user profile; a full path is used as-is. |
| *Information screen:* `HOW THIS WORKSPACE WORKS -- ONE LIFECYCLE, THREE WAYS` | read | Same content as [2.2](#22-three-ways-of-working) / [2.3](#23-the-fabric-development-lifecycle). |
| `Number of workspaces (default: 1)` | how many Fabric workspace folders to create | `0` is fine, and the usual answer on a re-run. |
| `Name for Workspace n` | e.g. `Sales DEV` | One sub-folder each; the Fabric extension pulls items into them. A name whose folder already exists is refused: workspace folders are never overwritten. |
| `Create a dedicated folder for Power BI custom visual development? (y/N)` | `n` unless you build `.pbiviz` visuals | Optional — see [2.8](#28-custom-visual-pbiviz-development). |
| *(y)* `Folder name (default: 0 - PBIVIZ Developing Environment)` | Enter for the default, or a single folder name | Paths, `..`, Windows device names and reserved names (`.git`, `.github`, `.vscode`, `scripts`, the skill clones, `source-control-repositories`, the agents' working folder, workspace names from this run) are refused; five invalid answers skip it. An existing folder is reused, its contents untouched. |
| *(re-run)* | — | Enabled and present → `PBIVIZ folder: <name> (kept)`, no question. Disabled → `PBIVIZ folder: not configured.` then `Configure now? (y/N)`. Enabled but missing → `[R]ecreate / [C]hoose another name / [D]isable (default: R)`. An unreadable mapping file is preserved and PBIVIZ setup skipped. |
| `Set up business source control now? (y/N)` | `n` unless you want Git repos cloned | Optional — see [Step 4](#step-4-of-9--business-source-control-repositories). |
| *(y)* `How many repositories do you want to clone?` then `Clone URL (no PAT or password)` per repo | plain HTTPS/SSH clone URL from GitHub or Azure DevOps | Provider and folder name are derived from the URL. URLs with credentials are rejected. |

⛔ The installer's own folder is refused as the workspace folder: the installer would overwrite itself.

**Preflight.** Right after Step 1, before any tool is installed, any catalog is cloned or any workspace file is written, setup prints `Checking the workspace before anything is changed...` and:

1. **Refuses redirected managed folders.** `.github`, `.github/agent-org`, `.github/agents`, `.github/skills`, `.github/agent-docs`, `.github/agent-docs/local`, `.github/hooks` and `.vscode` must be real folders, not junctions, symbolic links or other redirections.
2. **Verifies the payload in memory**: all 152 files. A damaged file stops setup (exit code 1).
3. **Checks MCP ownership.** `.mcp.json` and `.vscode/mcp.json` may contain comments. A file that cannot be read safely stops setup: correct it, setup never rewrites it. An entry in `.mcp.json` that uses a server name the organization manages (`fabric-readonly`, `microsoftDocs`, or a name starting with `pbiviz-`) stops setup unless an earlier run recorded it or it is identical to the organization's entry; then it is adopted. Rename your own entry otherwise. In `.vscode/mcp.json` such entries are only reported and left as they are.
4. **Sorts your agents and skills from the organization's.** The 54 agents listed in the organization and its 11 house skills are organization content, and so is a file an earlier installation recorded. Any other agent file in `.github/agents` or skill folder in `.github/skills` is yours: a **personal** agent or skill stays where it is, byte for byte. Setup never moves, overwrites, deletes, records, counts, backs up or commits it, and it gets no organization route, tool or permission. Setup lists it as preserved.
5. **Checks the house-skill folders against the release.** Every visible file in the 11 house-skill folders must be a file of this release. A file you added there (for example a note in `.github/skills/fabric-tmdl/`) is listed as `ADDED` under `OWNERSHIP CONFLICT` and stops setup (exit code 4); setup never deletes, moves or adopts it. Move it into a personal skill folder of your own (`.github/skills/<your-skill>/` with its own `SKILL.md`), or remove it, then run setup again. Also stopping setup with exit code 4: a junction, symbolic link or other redirection inside a house-skill folder (`UNSUPPORTED`), and a house-skill folder setup cannot read completely, for example because access is denied (`UNREADABLE`); content setup cannot read is never treated as absent. Hidden and system files such as `desktop.ini` are ignored. Cloud-sync placeholders, such as OneDrive Files On-Demand, are accepted when their reparse tag identifies them as such. A house-skill file an earlier setup installed and this release no longer ships is removed after a backup (`Retired house-skill file of an earlier release: <path>`); if you changed it, its removal is part of the decision below.
6. **Stops on a collision.** Setup stops with `OWNERSHIP CONFLICT` (exit code 4) and changes nothing when one of your files and the organization claim the same name or path: a personal agent or skill that uses an official name, two personal skills with the same name, an agent file without a readable `name:`, a copy of a generated agent the organization does not define, a file at an official agent path with no sign that setup generated it (no installation record, no `GENERATED` header, no record in the organization's provenance), or a file at an official house-skill path in a folder that no installation or organization record knows. Rename it or move it out of the folder, then run setup again. An agent file that an earlier setup installed and the organization no longer defines is removed after a backup; if you changed it, its removal is part of the decision below. A file that looks damaged (empty, with NUL bytes or not valid UTF-8) is repaired without a question only when an earlier installation recorded it (an agent file also when it carries the `GENERATED` header or a provenance record); otherwise it is yours, like any other file: a collision, or part of the decision below.
7. **Asks one decision about your files.** Under `ONE DECISION ABOUT YOUR FILES` setup lists organization files that differ from what setup installed or would install (also one at an organization path that no installation recorded), generated files (the agents and the organization's provenance record) that differ from their recorded content or that no installation recorded, and a `.vscode/tasks.json` that is not the one setup wrote. Organization content is managed: an authorized upgrade or repair replaces your changed copy with the version this release ships. Then it asks `Apply these changes? (y/N)`:

| Your answer | Agents, house skills and organization files | `tasks.json` |
|---|---|---|
| **Yes** | The release version is installed. Your version is first copied to the run's verified backup set; the console and the installed manifest name the copy. | Replaced; yours is kept as `tasks.json.user-<time>` |
| **No**, or an unattended run | Setup stops and changes nothing when a changed agent or house skill is listed, or when this run is an upgrade. On a re-run of the same release, changed organization files are kept as they are and Installer Health reports **NOT READY**. | Kept as it is |

`-Repair` authorizes the replacement without the question. An upgrade never replaces your changes on its own, and a backup is not consent.

When the preflight stops, setup says `Setup stopped: nothing was changed.` (exit code 3, or 4 for an ownership conflict). If earlier steps of this run already did something, for example created the workspace folder, the message is `Setup stopped before changing any organization file`, followed by the list of those changes; [rollback](#17-installer-health-repair-and-rollback) does not undo them. Otherwise it prints `Preflight complete: nothing has been changed yet.`

### Step 2 of 9 — Checking Prerequisites

The installer checks first, then asks. Only tools that are missing are offered.

1. **Checks** Git, VS Code 1.131.0+, the Fabric extension and the TMDL extension. Git or VS Code missing → the step ends with the list of what is missing and setup stops. An extension missing → a warning, and setup continues.
2. **Recommended tools**, in this order:
   - `Install Fabric CLI (fab) now? (Y/N)`
   - `Install Python 3.12 for the current user now? (Y/N)` — only after a Yes to `fab`, and only when no supported Python exists.
   - `Install Azure CLI (az) now? (Y/N)`
   - `Install the VS Code extension <id> now? (Y/N)` — once for each of the two MCP extensions.
3. **Specialist CLIs** — for each one the installer prints its purpose and provider, then asks `Install <tool> now? (Y/N)`: `sqlcmd`, Tabular Editor 2, `pbir` CLI, `pbi-tools`, GitHub CLI (`gh`). With `az` present it also asks `Install the azure-devops az extension now? (Y/N)`. A tool you install yourself later is detected on the next run.
4. **Node.js and custom visual tooling (detect only)** — Node.js (a warning below 20.19.0, the minimum for current `powerbi-visuals-tools`), npm, a global `pbiviz` (not required) and your Git identity. Nothing is installed.
5. `Check installed tools for updates now? (y/N)` — on **Yes**, each installed tool is shown as Current, Update or Unverified, and `Update <tool> now? (Y/N)` is asked before each update.
6. Prints `All prerequisites OK.`, or the warnings followed by `Required prerequisites are present`.

> **What counts as Yes.** Only `Y` or `YES` (any case, surrounding spaces ignored). Enter, `N`, `NO`, any other text, and *no answer at all* — the window was closed, input was redirected, the run is unattended — all mean **No**: the tool is skipped and setup continues. The same rule applies to every update question.

The result is a tool inventory, written to `.github/agent-docs/tool-status.json` in Step 8.

> ⚠️ A tool install that fails here does not block setup. Let setup finish, then see [1.8](#18-troubleshooting).

### Step 3 of 9 — Creating Folder Structure

No prompts. Creates the Fabric workspace sub-folders from Step 1, `.github/agents`, `.github/agent-docs`, the skill folders under `.github/skills`, `.vscode` and, if you opted in, the PBIVIZ folder (only the folder: existing contents are never touched).

### Step 4 of 9 — Business Source-Control Repositories

| Situation | What happens |
|---|---|
| You declined in Step 1 | `Skipped. Existing business repositories and mappings were not changed.` |
| New repository | Cloned into `source-control-repositories/<Repo>/` with your existing Git credentials. Every live branch except `main`/`master` gets its own working folder. The repository is recorded in the git-ignored `.github/agent-docs/local/repository-map.local.json`. |
| Repository already cloned | Remote refs are fetched, then the installer asks `You already have this repository locally. Pull existing branches so they match online? (y/N)`. **Yes** fast-forwards only branches that are clean *and* strictly behind; dirty or diverged branches are never touched. |
| The destination holds another repository or unrelated files | Preserved and skipped. |
| The repository map is unreadable | Preserved exactly; onboarding is skipped. |

The step ends with `Workspace ready (opens unsaved -- use File > Save Workspace As to keep it).`: the multi-root `.code-workspace` for the session was built, or merged with the roots you added before.

- **Credentials.** No PAT is ever asked for or stored; Git uses your credential manager or SSH. Nothing is connected to, or changed on, a live Fabric workspace.
- **Long paths.** The mirror gets `core.longpaths=true` in its own config (your global Git settings are not touched), because deeply nested Fabric item paths exceed Windows' 260-character limit. A branch that still cannot be mirrored prints Git's own error under the `skipped` line. Git and VS Code handle such paths; **Windows PowerShell 5.1 cannot list or delete them**, so use PowerShell 7 (`pwsh`) or VS Code for those folders. The installer prints this note when it applies.

### Step 5 of 9 — Cloning Skill Repositories

No prompts. Clones `skills-for-fabric` and `power-bi-agentic-development`. If they already exist, it **force-refreshes them to upstream**: local edits are stashed first (recover them with `git stash list` inside the clone), so treat these folders as read-only. A refresh counts as done only when `HEAD` equals the upstream commit; a failed refresh leaves the clone untouched and warns. Step 7 decides whether the refreshed catalog is kept.

### Step 6 of 9 — Writing Organization Sources

The organization is embedded in the installer as one commit-pinned payload, already verified in the [preflight](#step-1-of-9--workspace-folder). This step writes it to the workspace and applies your decision from the preflight.

1. **One run at a time.** A second installation or rollback on the same workspace stops with `Another installation or rollback is running for this workspace` (exit code 3).
2. **Backup** of every file this run will change, in `.github/agent-docs/local/installer-backups/<id>/` ([1.6](#16-updating-and-upgrading-from-v090)).
3. **Writes** the organization sources, the eleven house skills with their reference files, the agent docs, validators, scripts and synthetic test fixtures, and merges `.gitignore` and `.gitattributes`. An existing catch-all `*` rule in your `.gitattributes` is kept, and the organization's own catch-all rule is then not added. A file that changed after the preflight is kept as it is, with a warning.

The console reports how many organization sources were written, updated, unchanged, repaired, replaced with your copy kept in the backup, or kept as you changed them, and names the backup copy of every replaced file.

### Step 7 of 9 — Generating the Agent Organization

No prompts, except the optional remote servers at the end.

1. **Vendor catalogs.** Checks the two clones against the exact skill paths the agents read. When upstream renamed, removed or split one of them, the whole clone goes back to its last compatible commit and the console says it is *kept at the last compatible version*; a similarly named skill is never substituted. Then: `Vendor knowledge: <x> of <y> referenced paths present (read by their original path; never copied).`
2. **Generation.** The organization's own generator writes the 54 agents for this machine, detecting the MCP extensions you have and the servers you configured. Agents are always regenerated; an agent file you changed is replaced only with your consent in the preflight, after your version is copied to the backup set. Personal agents and skills are not touched. When the organization's earlier record of a house skill does not hold one of its files, or does not record files one by one, setup lets the generator record that house skill only after checking that every file in the folder equals the release: `House skills recorded as this release ships them (<skills>)`. Otherwise nothing is recorded and the run fails.
3. **`.mcp.json`.** Writes the servers setup manages in place: your own entries and your comments are kept. Entries an earlier setup wrote to `.vscode/mcp.json` move to `.mcp.json` only when they are positively the ones it wrote; everything else stays where it is.
4. **Optional remote MCP connections.** For each Microsoft-hosted data server, an entry for its endpoint under any key means it is reported as already configured and not asked again. Otherwise the installer explains what the server can reach and asks:

| Question | What a Yes adds to `.mcp.json` | Notes |
|---|---|---|
| `Configure Fabric IQ MCP? (Y/N)` | `FabricIQ` → `https://fabriciq.svc.cloud.microsoft/v1/mcp/fabriciq` | Read-only: finds the reports and semantic models you can already open and runs DAX queries on them. |
| `Configure Fabric Data Warehouse MCP? (Y/N)` | then `Choose I or G (Enter = cancel)` | ⚠️ Runs T-SQL as you, **including statements that change data or schema**. Preview. |
| *I* (recommended) | `fabric-dw-item`, bound to one warehouse or SQL analytics endpoint | Asks for the workspace ID and the item ID and checks both are GUIDs. Invalid or missing IDs configure nothing; the global endpoint is never used instead. |
| *G* | `fabric-dw-global`, after `Confirm the GLOBAL endpoint, which reaches every warehouse your account can open? (y/N)` | Any warehouse or SQL analytics endpoint your account can open, chosen in chat. |

The same Yes rule applies: Enter, `N` or no answer configures nothing. An existing key is never overwritten, the same endpoint is never added twice (also when it is disabled or under another name), and when `.mcp.json` cannot be read neither server is offered. A Yes adds one entry and leaves your comments and other entries unchanged. Only the type, the URL and the tool list are written — never a header, token or credential. Sign-in happens when the server first starts in a Copilot session, and agents receive its tools only after **070 - Capability Maintenance Team Lead** records them ([manual setup](#configure-the-remote-mcp-servers-yourself)).

5. **Validation.** The organization is checked: `Agents generated: 54 of 54` and `Generation drift: 0 | organization validator (with the candidate binding): 0 FAIL, <n> WARN`. Setup first writes a *candidate* governance binding to `.github/agent-docs/local/governance-candidate/` and validates the whole organization with it; the active binding in `.github/hooks/` is not moved or touched. Anything else stops the installation: the active binding is not changed, and the installation is not completed ([rollback](#17-installer-health-repair-and-rollback)).

### Step 8 of 9 — Configuration, Governance and Trust

The step writes or merges, in this order:

- The agents' working folder `0 - Team of Agents Local Files/` and, if enabled, the PBIVIZ Level 1 repository (below).
- `.vscode/tasks.json`: written when absent, or when it is still the file a run recorded; otherwise it is yours and kept as it is (unless you accepted the [preflight](#step-1-of-9--workspace-folder) decision).
- `.vscode/settings.json` — merged in place; only editor and Git settings are written. Missing recommended settings are added, your comments, order and values are kept, and a value of yours that differs from the recommendation is reported as `Your values kept (setup recommends different ones)`. A file that cannot be read safely is left exactly as it is, with a setup warning. Settings an earlier release wrote and no longer uses are reported as *kept as they are (harmless)*.
- The Copilot runtime check (`QUALIFIED`, `COMPATIBLE`, `RECERTIFY` or `UNKNOWN`, see [3.3](#33-supported-runtime-and-portability)), then `.github/agent-docs/tool-status.json`. A `guardrail-status.json` that an earlier setup wrote is removed.
- **Governance hook** — `.github/hooks/fabric-governance.json`, replaced in one step by the candidate that passed Step 7 validation. An interruption before this point leaves the previous binding in place, and the next run completes the installation. Setup then runs the registered commands directly and records the result: `Registered-command verification: GOVERNANCE-EXECUTION DEMONSTRATED ...`. That shows the commands run and decide on this machine; whether the Copilot Agent Host invokes them is observed in a real Copilot session. Your own hook files are backed up and kept. The installer says what it is: defence in depth, not a security boundary ([2.5](#25-approvals-authorization-and-governance)).
- **Copilot runtime folder trust** (below).
- Retirement of files an earlier release shipped and this one does not: only when unchanged; a file you changed is kept and reported.
- `.github/agent-docs/installed-manifest.json` (schema 2), written last.
- The **Installer Health** summary ([1.7](#17-installer-health-repair-and-rollback)).

**Copilot runtime folder trust.** The Copilot runtime loads repository hooks and `.mcp.json` only for a folder it trusts. This trust is separate from VS Code Workspace Trust. It is the documented `trustedFolders` setting in `config.json` of your Copilot home (`COPILOT_HOME`, default `%USERPROFILE%\.copilot`). Setup reads the current state and never writes it, and asks no question of its own:

| State | What setup does |
|---|---|
| Exactly the workspace root is trusted | Nothing to do. |
| Trusted through a parent folder, or allow-all (`COPILOT_ALLOW_ALL`) | Reported as inherited trust, not changed (Installer Health: READY WITH WARNING). |
| The Copilot configuration cannot be read safely | Not offered: correct the file first; it is never rewritten. |
| VS Code or a Copilot CLI session is running | **DEFERRED**: nothing is changed and no program is closed. Setup prints the command to finish later. |
| Not trusted | Explains what will be trusted — exactly the workspace root; no parent, no drive, no allow-all — and starts the owner tool `.github/agent-org/tools/Grant-CopilotFolderTrust.ps1`. |

The owner tool asks you to type `YES`; anything else grants nothing. It refuses redirected input, a non-console host and shells started by a Copilot runtime, so an agent cannot grant itself trust, and it refuses a drive, your profile folder or a folder that is not a workspace root. It adds exactly the workspace root, keeps your comments and other settings, backs the file up and reads it back. Setup does not start a trust tool whose content differs from the one this release ships. To finish a deferred or declined step, close every VS Code window and Copilot CLI session, then run (or run setup again):

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File "<workspace>\.github\agent-org\tools\Grant-CopilotFolderTrust.ps1"
```

Add `-Check` for a report only. Exit codes: `0` trusted exactly, `1` not trusted or not granted, `2` folder refused, `3` configuration cannot be read safely, `4` write or verification failed, `5` consent context refused, `6` concurrent change or lock, `7` a Copilot runtime is running. The grant happens while no Copilot runtime runs, so no restart is needed afterwards. Node.js is not needed. The result is recorded in `install-state.json` and `installed-manifest.json`.

**PBIVIZ folder (only if enabled in Step 1).** The outer `.gitignore` gets `/<folder>/` first, then the folder becomes its own repository (Level 1, see [2.9](#29-versioning-custom-visuals--three-levels)):

| Situation | Result |
|---|---|
| Empty folder, Git identity set | `git init -b main`, `core.longpaths=true`, a `.gitignore`/`.gitattributes` for visual projects, one baseline commit (trailer `Fabric-Agentic-Installer: pbiviz-baseline`) |
| Folder already had files, or no Git identity | Initialised, **no commit** — your files stay untracked until you commit them |
| Already a repository | Reused as is — never re-initialised, never committed to |
| Inside a OneDrive-synced path | Warning, then `Initialize Git here anyway? (y/N)` — default **No** (sync clients can corrupt `.git`) |
| Git older than 2.28, nested repositories, a `.git` file, or files tracked by the outer repo | Stopped/skipped with the reason; nothing in the folder changes |

The decision is recorded in the git-ignored `.github/agent-docs/local/pbiviz-workspace.json` (keys added later by agents are preserved).

### Step 9 of 9 — Finishing Up

1. `git init` if needed, then one setup commit that holds only what this run created, updated or retired among the files setup installs: organization files, generated agents, the merged `.gitignore` and `.gitattributes`, and deletions of retired managed files. It never holds business files, credentials, nested clones, personal agents and skills, organization files you chose to keep changed, backups or machine-local records.
   - A `.gitignore` or `.gitattributes` that existed before the run is left out of the commit unless its earlier content was already committed: in a new repository, or with uncommitted edits of yours, setup cannot separate its lines from yours. The console names them under `Left out of the setup commit`; commit them yourself when ready. One that setup created is committed.
   - When you already staged a change to a file setup would commit, setup makes no commit and leaves your staged changes exactly as they were.
   - An installation that is NOT READY or NOT VERIFIED is not committed.
   - The console reports the real result: `Initial commit created` or `Workspace update commit created`, `No setup commit was needed`, or the warning `No setup commit was made (<outcome>): <reason>`, where the outcome is skipped, staging failed or commit failed. When Git fails, setup restores the index of the files it staged. The commit is also skipped with a warning when `git user.name/email` is not set or Git does not accept the folder as a repository; the workspace files are complete either way.
2. `Setup complete! v0.10.0`, or `Setup finished with <n> warning(s). v0.10.0` with what was not done; the workspace path; with a PBIVIZ folder also `PBIVIZ: <folder> | n visual(s) | git: main, 1 commit(s), clean | Level 1 (local only - not an off-device backup)`.
3. `Installer Health: <status>` and the three things to do in Copilot Chat ([1.5](#15-your-first-session)), followed by the command that checks the installation at any time.
4. When the folder trust step was deferred, declined or refused: the trust command again, to run with every VS Code window and Copilot CLI session closed.
5. `RESTART REQUIRED` when the folder trust changed while VS Code is running: quit VS Code completely, then press Enter.
6. `Press Enter to open VS Code...` → opens the workspace.

## 1.5 Your first session

1. VS Code opens the workspace (unsaved multi-root — *File > Save Workspace As* if you want to keep it).
2. In Copilot Chat, start a **new** session at the workspace root with **Folder isolation**. Worktree isolation is not supported: the governance hook and the local settings are not present in a linked worktree.
3. Select **000 - Fabric Workspace Master** in the agent picker. You can also select a Team Lead (or one of the two reviewers), which then acts as root for its own scope. The 43 specialists are not in the picker: the Master or a Team Lead dispatches them.
4. Say what you need (or just "hi").

> [!IMPORTANT]
> **Select an agent.** The default Copilot agent (no custom agent selected) is blocked by governance in this folder, except inside an engineering window that you open yourself ([2.5](#25-approvals-authorization-and-governance)).
>
> **Agents, hooks and MCP servers load when a session starts.** After a re-run of setup, a trust grant or a change to `.mcp.json`, open a new session. The trust grant itself happens with VS Code closed ([Step 8](#step-8-of-9--configuration-governance-and-trust)).

On your first message the root runs one status script and shows one block. The block starts with a `GENERATED` timestamp.

| Line | Meaning |
|---|---|
| `SESSION`, `ROOT` | The session and the agent you selected as root. |
| `SKILLS` | Upstream commit dates of the two clones; maintenance is hinted only when they are older than 30 days. A clone *kept at the last compatible version* is named as such. |
| `CONFIG` | House skills load natively; vendor skill paths resolve; nested dispatch is the runtime's own. |
| `IDENTITY` | `fab auth status` → `az account show`; informational, never blocking. |
| `TOOLS` | Live re-check; refreshes `tool-status.json` if something was installed or removed since setup. |
| `MCP` | *installed* vs *connected* — installed is never presented as callable. The root opens the Power BI modeling connection itself. |
| `GOVERN`, `RUNTIME`, `ORG` | The governance hook, the Copilot runtime qualification and the organization identity. |
| `PBIVIZ` | Only with a PBIVIZ folder: visuals found, Git branch/commits/clean state and the derived level (1 local, 2 remote, 3 team). |
| `WORKFILES` | Only when working files pile up: a housekeeping hint ([2.7](#27-faq)). |

Then the root picks the shortest route that is safe ([2.1](#21-how-a-request-flows-through-the-team)). You never switch agent for normal work.

For a live semantic model, the root opens the Power BI modeling MCP connection in the main chat, where you can answer a sign-in prompt, and hands the connection down. If it cannot connect, the team uses the REST fallback from the start.

## 1.6 Updating, and upgrading from v0.9.0

1. [Download the latest two files](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/tree/main/fabric-agentic-installer).
2. Double-click the `.bat` and point it to the **same folder**: the installer runs in **update mode** and prints `Upgrading from v<old>` when the version changes.
3. The same 9 steps run. Optional tools that are still missing are offered again, and so is the update check in Step 2.
4. Start a **new** Copilot session. If setup deferred the folder trust, close VS Code and run the trust command it printed first.

**Before anything changes**, every file the run will change is copied to `.github/agent-docs/local/installer-backups/<id>/` with a `backup-manifest.json`; the id is the time of the run plus six hexadecimal characters. The folder is readable by you and SYSTEM only, and setup verifies that protection before it copies anything: where permissions cannot be set, setup stops (use a workspace on an NTFS drive). Each copy is checked against its file before it is recorded. Copies that the MCP configuration tool keeps of `.mcp.json` and `.vscode/mcp.json` are removed when the set already holds the same content, and otherwise moved into the set (`tool-copies/`), so no unprotected copy stays in the workspace. The folder is git-ignored and outside the agents' working files. It can contain MCP configuration: never share it.

**Upgrading from v0.9.0** — what to expect:

| What | What happens |
|---|---|
| Your changes | Never replaced without your consent: the [preflight](#step-1-of-9--workspace-folder) lists them and asks one question, or `-Repair` authorizes the replacement. |
| Agents | Regenerated from the organization sources. Your personal agents and skills stay where they are. A file of yours that collides with an organization name or path stops setup until you rename or move it. |
| `.vscode/mcp.json` | Only entries positively identified as written by setup (Microsoft Learn; Fabric IQ and Warehouse entries holding exactly a type and URL) are removed from it, in place, and move to `.mcp.json`. Your own entries, your comments and the file stay, and are reported as yours. |
| VS Code settings | `chat.agentSkillsLocations` and `chat.subagents.allowInvocationsFromSubagents` are no longer written. Values an earlier release wrote are kept and reported as unused. |
| `.gitignore` | The broad `.pbi/` rule an earlier setup wrote under its `# Fabric local cache` heading is replaced by the per-machine Power BI rules ([2.6](#26-workspace-structure)). A `.pbi/` rule you wrote is kept and reported. |
| `guardrail-status.json` | Removed when an earlier setup wrote it. |
| `installed-manifest.json` | Rewritten in schema 2. |
| Folder trust | New: trust the workspace root once, with VS Code closed ([Step 8](#step-8-of-9--configuration-governance-and-trust)). |

**The update rules** (the installer is the source of truth for what it ships):

| # | Rule | Means for you |
|---|---|---|
| 1 | Vendor skill clones are force-refreshed to upstream, then kept only if every skill path the agents read is still there | **Don't edit** `skills-for-fabric/` or `power-bi-agentic-development/`; edits are stashed, not kept. A held clone needs nothing from you. |
| 2 | Managed files are replaced by the release version only when unchanged, or with your consent | **Don't hand-edit** the organization's agents, its house skills, `.github/agent-org/*`, `copilot-instructions.md` or `AGENTS.md`. A file you changed is part of the preflight decision. **Yes** or `-Repair` installs the release version after a verified backup of yours; **No** stops setup for a changed agent or house skill and for an upgrade, and on a re-run of the same release keeps your file (Installer Health NOT READY). A backup is not consent. |
| 3 | Merged files keep your entries | `.mcp.json`, `.vscode/settings.json` (in place, with your comments and values), `.gitignore`, `.gitattributes` and your hook files in `.github/hooks/`. `.vscode/tasks.json` is replaced only while it is the file setup wrote. |
| 4 | Obsolete managed files are retired only when unchanged | A file you changed is kept and reported. A retired agent or house-skill file you changed is part of the preflight decision. |
| 5 | Your own files, personal agents and skills, Fabric content and business clones are left alone | Business clones update only via the opt-in `(y/N)` pull, and only clean, strictly-behind branches. |

A run that ends with an error is recorded as `failed`, with its error, in `.github/agent-docs/local/install-state.json`; a run that ends abruptly stays `running`. The next run completes it and keeps the first run's backup as the rollback point, when that backup set still verifies; otherwise the set is kept untouched, a new one is started, and setup warns.

**Rule of thumb:** to survive updates, a change lives outside the managed files — or in the organization source ([CONTRIBUTING](CONTRIBUTING.md)).

## 1.7 Installer Health, repair and rollback

**Check the installation at any time:**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<folder>\Setup-FabricAgenticWorkspace.ps1" -VerifyRoot "<workspace>"
```

It is read-only and reports three dimensions, then release qualification:

1. **Integrity** — the payload identity against this installer, the 54 official agents and 11 house skills (your personal agents and skills are listed separately, not counted; a collision with an official name is NOT READY), the complete file inventory against the installer's embedded payload (not only against the manifest's own list), managed-file integrity, whether the last run and the last rollback completed, generation drift and the organization validator. The workspace's verification scripts run only when its organization files are identical to the embedded ones; otherwise they are reported as *not run* and never executed. The steps the last run did not do (for example a deferred trust step or a skipped commit) are listed; they do not decide the status, which is always taken from the workspace as it is now.
2. **Governance and runtime readiness** — the governance hook and its binding, governance execution evidence (`DEMONSTRATED`, `STALE`, `FAILED` or `NOT DEMONSTRATED`, never inferred from the presence of a file), the Copilot runtime and VS Code host with every build found, exact-root folder trust and restart state, the last trust onboarding, Node.js and the vendor skill paths. The last session readiness recorded by the status script is shown when present.
3. **Integrations** — per MCP server the organization manages: whether `.mcp.json` is present and readable, and whether each binding is valid, absent, disabled or different from the organization's entry, evaluated from the file's current content. A binding that differs from the state recorded when setup last detected the environment is *STALE*, even when the file's timestamp did not change; run setup again. A change to your own entries only is a note. Health also reports expected availability. Actual availability, authentication and authorization are not observed by setup: they happen in a session and are checked by the services.

**Release qualification** (`Release qualification:` in the integrity part) compares the workspace with the release this installer carries and counts only what it checked. Each official file is *unchanged* (verified now), *modified*, *missing* or *unverified* (a generated file that is present but that no installation recorded); these four add up to the official files. Files *added* inside a house-skill folder, and house-skill folders that could not be read completely (*unreadable*), are counted apart. `.gitignore` and `.gitattributes` are merged with your content, so they are not verified as exact files. The generated agents must also reproduce from the release files. The result is **QUALIFIED** (the workspace files match this release; it says nothing about how the agents behave), **NOT QUALIFIED** with the reasons (the status is then NOT READY), or **NOT VERIFIED** when the workspace was installed from another release. The `Organization record` line shows the organization's own record (generation drift, validator, house skills recorded per file or per folder); it is not release qualification. With `-Json` these are `release` (`official` and `unchanged` as numbers; `modified`, `missing`, `unverified`, `added` and `unreadable` as path lists; `notRecorded` for official files missing from the installation record; and `reasons`), `organizationRecord` and `dimensions.release`.

Add `-Full` to also run the seven organization test suites: deterministic local simulations, not runtime qualification. Each result is counted by kind (PASS, FAIL, SKIPPED, NOT APPLICABLE, MISSING PREREQUISITE, ENVIRONMENT-BLOCKED, NOT RUN); only PASS counts as a pass. The MCP integration suite starts the real Fabric MCP and Power BI modeling servers, so when either VS Code extension is missing it is reported as MISSING PREREQUISITE and not run. Add `-Json` to print the same record as JSON, with the same exit code. Every outcome, including a missing or v0.9.0 manifest and an unexpected error (`status` `ERROR`, exit code 1), is one JSON document on standard output with `schema`, `status` and `exitCode`, and no prompt.

**Installer Health** — one status, the first that applies:

| Status | Meaning | What to do |
|---|---|---|
| **NOT READY** | The organization or a managed file does not match this release or fails its checks (missing or unrecorded file, drift, a file added inside a house-skill folder, a house-skill folder that cannot be read completely, validator FAIL, a suite failure under `-Full`, a changed file you kept, an ownership collision), the last installation did not complete, or a rollback did not complete. An incomplete rollback is reported even when the installed manifest is gone. | Re-run setup and accept the repair, or run `-Repair`. For an incomplete rollback, run the rollback command Health prints, or run setup again. |
| **NOT VERIFIED** | The workspace was installed from another organization payload than this installer embeds, including a v0.9.0 installation. | Run the setup of this version on the workspace. |
| **ACTION REQUIRED** (governance) | The governance hook is not installed, its binding is not valid, or its execution is not demonstrated. | Re-run setup. |
| **ACTION REQUIRED** (folder trust) | The Copilot runtime does not trust the workspace root, its state is unknown or its configuration cannot be read, or the trust step was deferred. MCP servers in `.mcp.json` are not available. | Close VS Code and run the trust tool ([Step 8](#step-8-of-9--configuration-governance-and-trust)). |
| **ACTION REQUIRED** (MCP) | `.mcp.json` is missing or cannot be read, an organization binding in it is not valid now, a binding is STALE against the last detection, the environment record is missing, or it has launcher servers while Node.js is not on PATH. | Correct the file, or install Node.js (LTS), then check again with `-VerifyRoot`. For a missing file, a STALE binding or a missing record, run setup again. |
| **RECERTIFY** | The Copilot runtime version is not qualified for this release. Governance stays in enforce mode and is never relaxed, but its enforcement there is not demonstrated. | Use a qualified version, or accept the risk knowingly ([3.3](#33-supported-runtime-and-portability)). |
| **HOST UNRECORDED** | The runtime version is qualified, but not with this VS Code version. | As for RECERTIFY. |
| **RUNTIME UNKNOWN** | No Copilot runtime was found, or several installed builds classify differently and none is running. | Check that VS Code with GitHub Copilot is installed; with several builds, start the one you use and check again. |
| **READY AFTER RESTART** | The trust configuration changed after a running Copilot runtime started. | Quit VS Code completely once. |
| **READY WITH WARNING** | The folder is trusted through a parent folder or allow-all, vendor skill paths the agents read are missing, or, with `-Full`, the MCP integration suite was not run for a missing prerequisite. | Prefer trust for exactly the workspace root; re-run setup for the vendor catalogs; install the two MCP extensions to run that suite. |
| **READY** | Everything above is in order. | — |

A declined, deferred or unavailable trust never shows READY, and READY AFTER RESTART never hides RECERTIFY or an integrity failure. Before the status, the report prints one `Problem` line for each integrity finding and one `Action required` line for each readiness finding. Exit codes: `0` READY or READY WITH WARNING, `1` NOT READY or NOT VERIFIED, `2` no installed manifest or one that cannot be read, `3` integrity verified but not ready to use. The MCP part of the report says *configured*, *not available (folder not trusted)*, *available after a full VS Code restart*, or *expected to load in new sessions* — configured is never presented as callable.

**Repair.** Run setup with `-Repair` and choose the same workspace folder in Step 1. It authorizes restoring the release version of every managed file you changed, without the preflight question. Your version is first copied to the run's verified backup set; the console, `installed-manifest.json` (`replacedOfficial`) and `tool-status.json` (`officialContentBackup`) name each copy, and setup never deletes a backup set. Personal agents and skills are not affected, and a collision still needs you to rename or move your file:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<folder>\Setup-FabricAgenticWorkspace.ps1" -Repair
```

**Rollback.** When a run fails, the console prints the rollback command. It restores the files of the latest run (or of the run you name with `-BackupId <id>`) and removes the files and empty folders that run created. To undo several runs, roll back newest first. Then start a new session.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<folder>\Setup-FabricAgenticWorkspace.ps1" -Rollback "<workspace>"
```

- **What it covers:** organization files, generated agents, governance hooks, MCP files and settings recorded in the backup set. Not installed tools, vendor catalogs, business repositories, the PBIVIZ repository, Copilot folder trust, Git commits, or your personal agents and skills (an agent file that no longer holds organization output is kept and reported, never removed).
- **Verified first.** The whole set is checked before any file changes: it belongs to this workspace (a set copied or moved from another folder is refused), every path stays inside the workspace and the set and does not pass through a junction, no path appears twice, and every replaced file has its copy with the recorded SHA-256. Sets this version writes also record a digest of their inventory, so a removed, added or edited entry is detected. A copy that no entry lists is refused in a set from a completed run, and only reported in a set from a run that did not complete. An incomplete or altered set is refused with `No file was restored or removed` (exit code 1). The console says whether the set comes from a completed run, from a run that did not complete, or from an earlier release (a legacy set that does not record its workspace).
- **Recorded while it runs.** The current files are first copied to `installer-backups/rollback-<time>/` with a `rollback-recovery.json` that is updated after every operation (done, failed, pending), and `.github/agent-docs/local/rollback-state.json` records the rollback as `applying` until it ends. If Windows stops an operation, for example on a locked file, the rollback ends with `ROLLBACK FAILED` (exit code 1) and the state says `failed`; a rollback cut off by a closed window stays `applying`. In both cases Installer Health reports NOT READY with the command that finishes it: close the program holding the file and run the rollback again. Without `-BackupId` the rollback resumes the set that did not finish; another set is refused until that one is completed, so the record is never attributed to the wrong set. Earlier attempts stay listed in the state record. A rollback is called completed only after a final check that every restored file holds its backup copy and every removed file is gone. Running setup instead replaces the mixed state with a complete installation, after a warning. The backup set itself is never changed. Windows offers no multi-file transaction: the records are durable checkpoints of the operations applied one at a time, and they are what make an interrupted rollback recoverable.
- **Exit codes:** `0` done, `1` refused or failed, `2` no backup or the named set does not exist, `3` another installation or rollback is running.

## 1.8 Troubleshooting

**Setup stopped with `Setup stopped: nothing was changed.` (exit code 3 or 4).** The preflight found something that needs your decision first, and the console names it: a managed folder that is a junction or symbolic link, an `.mcp.json` or `.vscode/mcp.json` that cannot be read safely, an entry of yours under a name the organization manages, changed organization files you did not authorize replacing, or (exit code 4, `OWNERSHIP CONFLICT`) an agent or skill of yours that uses an official name or path ([preflight](#step-1-of-9--workspace-folder)). Rename or move your file; setup never does it for you. When the message is `Setup stopped before changing any organization file`, the lines below it list what earlier steps of this run did; rollback does not undo those.

**Setup says a file `cannot be read safely`.** Comments (JSONC) are fine; a syntax error is not. Setup never rewrites or repairs such a file: correct it and run setup again. For `.vscode/settings.json`, setup leaves the file exactly as it is and continues with a warning.

**Setup or rollback says another installation or rollback is running.** Only one runs at a time per workspace (`.github/agent-docs/local/install.lock`); the second one stops with exit code 3. Wait for the first to finish.

**Rollback says `ROLLBACK FAILED`.** A file was locked or could not be written, and the workspace is not restored: it holds a mix of both states, and Installer Health reports NOT READY. The console names the `rollback-recovery.json` that says what was and was not applied. Close the program holding the file, then run the same rollback again with `-BackupId <id>`, or run setup again for a complete installation.

**Installer Health says ACTION REQUIRED (Copilot runtime folder trust).** The workspace MCP servers and repository hooks do not load until the runtime trusts the folder. Close every VS Code window and Copilot CLI session, run the trust tool from [Step 8](#step-8-of-9--configuration-governance-and-trust), type `YES`, then open the workspace and start a new session.

**Installer Health says READY AFTER RESTART, or the agents do not see the MCP servers.** Quit VS Code completely (every window), reopen the workspace and start a new session. A reload of one window is not enough after a trust change.

**The runtime reports `Failed to persist session events` or `os error 32`, or a session stalls.** The organization's own readers of the session event log let the runtime keep writing to it, which removes one known cause of that error on Windows; other runtime errors can still occur, and the cause of a stall is not established. End the session, restart VS Code and start a new session. The recovery steps and how to change governance files safely are in `.github/agent-org/README.md`, section *Operations: session event log, stalled sessions, governance changes*.

**Installer Health says RECERTIFY or HOST UNRECORDED.** Your VS Code ships a Copilot runtime version, or a runtime and VS Code pair, this release was not qualified on. The product still works and governance stays in enforce mode, but its enforcement there is not demonstrated. The qualified pair is listed in [3.11](#311-validation-compatibility-and-known-limitations). Setup never updates VS Code.

**Setup says the PowerShell execution policy does not allow the organization tools to run.** Setup starts the files it wrote with `-ExecutionPolicy RemoteSigned`; a stricter machine, user or Group Policy setting blocks them. Nothing was changed by that step. Ask your administrator, or run setup where the policy allows local scripts.

**I moved or copied the workspace folder.** Run setup again and choose the new folder. The governance hook still names the old folder: setup validates the organization with a candidate hook for the new folder and replaces the old one only after validation passed. If validation fails or the run ends before that, the old hook stays in place unchanged.

**The default Copilot agent says it is blocked.** Expected: select **000 - Fabric Workspace Master** or a Team Lead. For maintenance with the default agent, open an engineering window ([2.5](#25-approvals-authorization-and-governance)).

**The governance hook blocks legitimate work.** From a terminal in the workspace, switch it to observe mode or remove it; both take effect in new sessions:

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .github\agent-org\tools\Install-GovernanceHooks.ps1 -Mode observe
```

`-Mode default` returns to the authored mode (enforce); `-Remove` deletes the hook; `-Status` shows the state.

**Step 4 said `Could not create a worktree for '<branch>'; skipped` for every branch.** The usual cause is Windows' 260-character path limit on default Git (`Filename too long`, printed under the skipped line). Re-run the installer — it sets `core.longpaths=true` on the existing mirror and creates the missing branch folders; nothing else changes. If a branch is still skipped, the printed git line tells you why.

**Step 2 said `No real Python found` although Python is installed.** The installer looks on PATH, in the PEP 514 registry and in the usual install folders (python.org, conda). If it still reports no Python, yours is older than 3.10 or newer than 3.14. The installer says so and offers to install 3.12 alongside, only on **Yes**. You can also add a supported Python yourself and re-run. The question appears only after a Yes to the Fabric CLI, the one tool that needs it.

**A tool failed to install where company policy blocks installs.**
TLS inspection, endpoint security, winget policy, PATH delays or missing elevation can interrupt an install you agreed to. Not blocking for Full Local work.
1. Re-run setup once after any pending installer finishes (every run re-detects, and offers a still-missing tool again).
2. Still missing → select **070 - Capability Maintenance Team Lead**, name the tool and the console message. It re-checks installation, publisher version, PATH and policy, and may install or update **only after your explicit approval** (user-scope or portable), then refreshes `tool-status.json`.
3. Git, VS Code, Node.js, the Fabric and TMDL extensions remain yours/IT's to install.

**Tabular Editor 2 or `pbi-tools` download is empty (0 bytes).** Known on TLS-inspection proxies: both ship only as GitHub-release ZIPs. The installer detects it and prints the exact portable link: download the ZIP yourself, put it in Downloads and re-run setup, which picks it up. An `az` install can hit the same problem; the installer then switches to its second route.

**`az` is slow to install.** Expected when you agreed to install it from scratch; let it finish.

**I ran the installer unattended and it installed no tools.** By design. An unanswered question is a No, so a run without a person at the keyboard (redirected or closed input) only detects tools. Run it interactively and answer `Y` to the tools you want, or install them yourself and re-run.

**The PBIVIZ line says `local Git NOT initialized`.** The reason is in brackets: `synced path` (you declined Git inside OneDrive — recommended; move the workspace to a non-synced folder and re-run), `git <version> < 2.28.0` (upgrade Git and re-run), or a `stopped:` reason (nested repository, `.git` file, files tracked by the outer repo). Nothing in the folder was changed; ask **080 - PBIVIZ Development Team Lead** to resolve it.

**The PBIVIZ line says `no commits yet`.** The folder already had files, or your Git identity was not set, so the installer made no commit. Ask the 080 team for a checkpoint (or `git add` / `git commit` yourself).

---

# Part 2 — Use it

## 2.1 How a request flows through the team

The agent you selected is the **root** of the session: only it talks to you. It picks the shortest route that is safe and keeps one writer per artifact.

<p align="center"><img src="assets/adaptive-orchestration-governance.png" alt="Adaptive orchestration and governance: six routes, DIRECT where the Master answers, FAST PATH from the Master to a specialist, TEAM from the Master to a Team Lead and its specialists, CROSS-TEAM where a Team Lead asks another team's specialist and stays accountable, DESIGNED where the Master or a Lead asks the Solution Architect, which plans and does not write, and QA where the Master or a Lead asks Integration QA when the risk justifies it; bounded delegation of three levels and three parallel children, exact tools and a model per role; governance hook, approval on demand with APPROVE FAW-n, optional advance authorization with an OWNER AUTHORIZATION block and REVOKE, Power BI approval bound to the model of the named connection, separate provider consent, folder trust and RECERTIFY; note: defence in depth, not a security boundary" width="100%"/></p>

| Route | When | Path |
|---|---|---|
| **DIRECT** | a question the root can answer | root → you |
| **FAST PATH** | one specialist owns the whole job | Master → owning specialist → Master |
| **TEAM** | a domain job that needs coordination | Master → Team Lead → its specialists |
| **CROSS-TEAM** | a Lead needs help from another domain | Team Lead → another team's specialist; the Lead stays accountable |
| **DESIGNED** | complex or high-risk, cross-domain design | Master or Lead → **001 Solution Architect** (PLAN; it plans and does not write) → the owners in plan order |
| **QA** | when the risk justifies it | Master or Lead → **002 Integration QA & Change Controller** (VERDICT) |

Delegation is bounded: at most three levels deep and three children in parallel. Specialists never delegate. The coordinator that dispatches work stays accountable for it. Each role runs with the model class set in `.github/agent-org/policy/model-policy.json`.

Every hop uses one contract, defined in `.github/agent-docs/working-flow-reference.md`:
- a **WORK ORDER**: route, goal, artifact and owner, mode, constraints, acceptance, approvals granted, task folder, context;
- a **WORK RESULT**: status (`DONE | DONE WITH RISKS | NEEDS APPROVAL | NEEDS INPUT | NEEDS ARCHITECT | BLOCKED | ESCALATE | OUT OF SCOPE | FAILED`), changed, validation, evidence, risks, housekeeping, request.

Parents relay a child's request upward unchanged; only the root asks you. Nobody approves on your behalf ([2.5](#25-approvals-authorization-and-governance)).

## 2.2 Three ways of working

Full Local, Full Live and Hybrid are business working modes: they say where the work happens, and are unrelated to the Copilot runtime. All three share one promotion path ([2.3](#23-the-fabric-development-lifecycle)). Live and hybrid work still needs review and portal testing.

**A — Full Local (file-first, the default).** Needs only the Fabric extension + Git.
1. **Pull** items from DEV into the local folder with the Fabric extension.
2. **Edit locally** with the agents or by hand (TMDL, DAX, pipeline JSON, notebooks).
3. **Push** back to DEV via the extension.
4. **Test in the portal**, then commit via Git Integration.

<p align="center"><img src="assets/workflow-mode-local.png" alt="Mode A, full local: agents edit local files with the Fabric extension and Git, push to the Fabric DEV workspace, commit to the dev branch, promote by pull request to the prod branch, and sync to Fabric PROD" width="100%"/></p>

**B — Full Live (in-workspace, no local round-trip).** Works best with `fab`/`az`, the Fabric MCP and the Power BI modeling MCP. These integrations add specific capabilities (the Power BI modeling MCP, for example, supports transactional live model edits). Where available, agents use REST/CLI fallbacks when MCP tools cannot be used ([2.4](#24-optional-clis-and-mcp-servers--what-each-unlocks)).
1. Agents connect via **Fabric REST** (`updateDefinition`) and, when installed, trusted and signed in, the **MCP servers**.
2. **Run DAX** (`EVALUATE`) on running models and **SQL** on Lakehouse/SQL endpoints; read real IDs and endpoints.
3. **Edit definitions in place** and **create items**. A live write that needs approval waits for your `APPROVE FAW-<n>`.
4. **Test in the portal**, commit as usual.

<p align="center"><img src="assets/workflow-mode-live.png" alt="Mode B, full live: agents read and write the running Fabric DEV workspace through the Fabric MCP server, the Power BI modeling MCP, fab and az, then follow the same commit, pull request and sync path to Fabric PROD; a live write that needs approval waits for APPROVE FAW-n, the root opens the Power BI connection for the exact model, and the .mcp.json servers need folder trust for the workspace root" width="100%"/></p>

**C — Hybrid (local + live).** Combines the local and live toolsets.
1. **Pull only what you need** locally.
2. Work on files for some items and live for others; both end in DEV and one commit.
3. **Re-pull (or clean up local) before a new job.**

> **Golden rule: keep the local copy equal to the live workspace.**

<p align="center"><img src="assets/workflow-mode-hybrid.png" alt="Mode C, hybrid: local file edits and live edits both land in the same Fabric DEV workspace and share one commit, pull request and sync path; live writes that need approval wait for APPROVE FAW-n and the .mcp.json servers need folder trust; golden rule: keep the local copy equal to the live workspace" width="100%"/></p>

## 2.3 The Fabric development lifecycle

The path is the same for all three ways of working; only the editing step differs.

<p align="center"><img src="assets/fabric-git-workflow.png" alt="Lifecycle: Fabric DEV workspace, commit to the Azure DevOps dev branch (or revert), pull request to the prod branch, sync to the Fabric PROD workspace" width="100%"/></p>

1. **Fabric DEV workspace** — changes land here first; validate in the portal.
2. **Commit to Azure DevOps (development branch)** — *Workspace Settings → Git Integration*. Git versions the supported item definitions, not item data, unsupported items or every setting.
3. **Pull Request development → production** — with your verified branch mapping. The `DEV` and `PROD` labels in the diagram are illustrative; agents never assume those names.
4. **Production-specific configuration** — parameters, schedules, connections, environment rules.
5. **Sync the production branch to the Fabric PROD workspace.**

## 2.4 Optional CLIs and MCP servers — what each unlocks

| Tool | Who uses it | What it unlocks | Without it |
|---|---|---|---|
| `fab` | Semantic, Data Eng, Admin, ALM, Apps | Fabric API, jobs, export/import, OneLake & table ops | Portal + `az rest` fallback |
| `az` | Data Eng, Admin, ALM, Apps | `az rest` and Entra tokens for audiences `fab` does not cover | Covered by `fab` for most things |
| Fabric MCP (extension) | Data Eng, Admin, ALM, Apps specialists | Structured live Fabric ops (items, OneLake, definitions) | REST/CLI |
| Read-only Fabric MCP (`fabric-readonly`) | Team Leads 030, 040, 050, 060 and the read-only specialists 043, 053, 054, 062, 063 | Read-only Fabric lookups, started from the installed Fabric MCP extension | REST/CLI |
| Power BI modeling MCP | Semantic (the root opens the connection) | Live XMLA: DAX `EVALUATE`, transactional model edits | REST `executeQueries` → local TMDL |
| Microsoft Learn MCP (`microsoftDocs`) | The Master, the reviewers, the Team Leads, the PBIVIZ specialists | Public Microsoft documentation search | Web documentation |
| `pbir` | Reporting | Explore, edit, format, validate and publish PBIR; Desktop refresh and screenshots for report QA | Direct PBIR JSON edit, only with `APPROVED:PBIR-DIRECT-EDIT:<report>` |
| Tabular Editor CLI | Semantic | BPA, validation, automation (free TE2) | `fabric-tmdl` + `bpa-rules` checklist |
| `pbi-tools` | ALM & DevOps | PBIX/PBIP extract-compile workflows | Native PBIP/PBIR ALM via `fab`/`pbir` |
| `sqlcmd` | Semantic, Data Eng, Apps | T-SQL over Fabric SQL endpoints (its own tool; `az` does not run T-SQL) | Fabric Data Warehouse MCP (033 only, when callable) → notebook, pipeline or portal |
| `gh` | ALM & DevOps | GitHub PRs, Actions, releases | `git` + web |
| `az devops` | ALM & DevOps | Azure DevOps PRs, pipelines, boards | `git` + web |
| Tabular Editor 3, `te` CLI *(detected only)* | Semantic | Recorded separately from TE2 and never inferred from it | TE2 CLI, then the checklist |
| **Fabric IQ MCP** *(remote, optional connection — Step 7)* | 038 Fabric Intelligence & Ontology, 043 Monitoring, Catalog & Operations | Read-only questions over existing semantic models and reports; no ontology authoring | REST `executeQueries` or the Power BI modeling MCP |
| **Fabric Data Warehouse MCP** *(remote, preview, optional connection — Step 7)* | 033 Warehouse SQL only | T-SQL on a Warehouse or SQL analytics endpoint, write statements included | `sqlcmd` (preferred anyway) |

Requests are routed by **topic**. A missing tool never changes the owner: the specialist falls back. Commands and examples: [CLI-FUNCTIONALITIES.md](CLI-FUNCTIONALITIES.md).

> **Native MCP configuration.** Workspace MCP servers live in `.mcp.json` at the workspace root, under `mcpServers`, each organization server with its exact tool list. The file is machine-local and git-ignored. Setup manages `fabric-readonly`, `microsoftDocs` and one `pbiviz-<key>` server per PBIVIZ project you select ([2.8](#28-custom-visual-pbiviz-development)); the two MCP extensions provide their own servers. The Copilot runtime loads `.mcp.json` only for a trusted folder.
>
> Four things are easy to confuse. An **installed extension** (Fabric MCP, Power BI modeling MCP) is software on your machine. A **configured server** is an entry in `.mcp.json`. **Signed in** means your Microsoft Entra sign-in for it completed. **Available** means its tools appear in the current session and a call returns data. Setup does the first two only with your Yes, and neither proves the last two. Agents report the highest state they can prove: *documented* → *configured* → *callable* (its tools are listed in this session) → *signed in* (a call was accepted) → *executed* (an operation returned a result).
>
> **Grants are exact.** Every agent holds exact `server/tool` grants, never a wildcard. Fabric MCP tools are item-generic, so a grant cannot limit a write to one item type or workspace: the approval rules do that ([2.5](#25-approvals-authorization-and-governance)). Support for Fabric IQ and Project Osmos is included; availability depends on your Fabric environment, permissions and required configuration.
>
> **SQL: permission class first, tool second.** Agents class every statement before they pick a tool: `S0` offline (no connection), `S1` metadata read, `S2` data read, `S3` data or schema change (needs your approval for the named object), `S4` administration (never inferred, separately approved). A write-capable tool grants nothing by itself. Route: `sqlcmd -G` → Fabric Data Warehouse MCP (033 only, when callable) → documented alternates → the script returned unrun. Details: [CLI-FUNCTIONALITIES.md §8](CLI-FUNCTIONALITIES.md#8-sql--tds-query-sqlcmd).

#### Configure the remote MCP servers yourself

If you skipped the Step 7 question, re-run setup, or add the entry under `mcpServers` in the workspace-root `.mcp.json`:

```json
{
  "mcpServers": {
    "FabricIQ": { "type": "http", "url": "https://fabriciq.svc.cloud.microsoft/v1/mcp/fabriciq", "tools": ["*"] },
    "fabric-dw-item": { "type": "http", "url": "https://api.fabric.microsoft.com/v1/mcp/dataPlane/workspaces/<workspace-id>/items/<item-id>/sqlEndpoint", "tools": ["*"] }
  }
}
```

- Keep these key names: the agents' grants use them. The global Warehouse endpoint is `https://api.fabric.microsoft.com/v1/mcp/dataPlane/sqlEndpoint` under `fabric-dw-global`; it reaches every warehouse your account can open.
- With private links, Fabric IQ uses `https://api.fabric.microsoft.com/v1/mcp/fabriciq`.
- Comments are fine (JSONC). A file that cannot be read safely stops the next setup run at its preflight.
- Do not add an `Authorization` header or a token. You sign in with your work account when the server first starts in a Copilot session.
- Agents receive the server's tools only after **070 - Capability Maintenance Team Lead** records them.
- Fabric IQ uses delegated Microsoft Entra permissions (`Item.Read.All` and `Item.Execute.All` on the Power BI Service). If the sign-in does not complete, your tenant may need a single-tenant app registration, and its consent policy can require administrator approval. Sources: [Fabric IQ MCP](https://learn.microsoft.com/fabric/iq/connectors/fabric-iq-mcp), [Fabric Data Warehouse MCP](https://learn.microsoft.com/fabric/data-warehouse/data-warehouse-mcp-server).

> **`pbir` licence.** The `pbir-cli` package has a custom non-commercial licence. Whether your use is covered is for you or your organisation to decide; the installer only offers it.
>
> **Microsoft `powerbi-report-author`** (npm `@microsoft/powerbi-report-authoring-cli`) is **detected only** (`powerbiReportAuthor` in `tool-status.json`), never offered or installed. It cannot change a report's pages, visuals or bindings, so it does not replace `pbir`. When present, agents use it for metadata lookup, a second validation, a service preview and definition packaging, and apply every fix through `pbir`.

`tool-status.json` is refreshed when you re-run the installer or ask **070 - Capability Maintenance Team Lead**. An agent that finds a tool missing makes one live re-check before it falls back.

## 2.5 Approvals, authorization and governance

**No approval for authority that exists.** Ordinary reads and calls inside an agent's grants run without asking, and agents never ask you for permission to use a tool. Destructive or sensitive work — deleting or dropping anything, pushing, merging, a live write the rules name — needs your approval, even when you asked for it in plain words.

**Approval on demand.** An operation that needs approval returns `NEEDS APPROVAL`. The root finishes every other authorized task first, then ends its turn with one request per operation. You reply with the exact id:

```
APPROVE FAW-<n>
REJECT FAW-<n>
```

The approval covers exactly that operation and target, never a hard delete or a container, workspace or tenant action. The root records it in `<task folder>/authorization-ledger.md`, checks it with `.github/agent-org/tools/Test-OwnerAuthorization.ps1` and resumes without repeating completed work. A literal token you type yourself, `APPROVED:<ACTION>:<target>`, still works for one target.

**Optional advance authorization.** For a campaign you want to authorize in advance, write an OWNER AUTHORIZATION block in your prompt (template in `.github/agent-docs/working-flow-reference.md`):

```
OWNER AUTHORIZATION <label>
Container: workspace <workspace id>, folder <folder id>
Actions: CREATE, UPDATE, DELETE
Targets: items created by this run
Excludes: PROD, security, roles, permissions, hard delete, release, workspace/tenant actions, pre-existing items
Valid until: <UTC timestamp>
```

It covers only items the run created inside that container. `REVOKE <label>` or `REVOKE ALL` ends it.

**Power BI.** A Power BI operation that needs approval names its connection, and the approval is bound to the model that connection held when you approved. The request is meant to name that model; this is still pending acceptance ([3.11](#311-validation-compatibility-and-known-limitations)).

**Provider consent is separate.** The Fabric MCP server can ask for its own consent. An organization approval never answers it. In Autopilot that prompt is cancelled automatically; the agent then reports `NEEDS APPROVAL` and never switches to another route on its own.

**The governance hook.** `.github/hooks/fabric-governance.json` (machine-local, git-ignored) runs in enforce mode. It checks the identity of the root you selected, the routes, protected paths, that a Team Lead does not write a specialist's artifact, and the authorization gate. It is **defence in depth, not a security boundary**:
- a hook timeout fails open;
- commands built at run time, other interpreters and deeper wrappers are not recognised;
- local session records and ledgers are not cryptographic;
- it is not present in a Worktree-isolated session.

**Engineering windows.** The default Copilot agent (no custom agent selected) is blocked in this folder. For maintenance you can open a window from a terminal in the workspace; the hook commands take effect in new sessions:

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .github\agent-org\tools\Install-GovernanceHooks.ps1 -EngineeringHours <n>
```

| Switch | Effect |
|---|---|
| `-EngineeringHours <n>` | Sessions with no custom agent selected are allowed, ungoverned, for `<n>` hours. |
| `-EngineeringSession [-SessionId <id>]` | Registers one session (default: the calling one) for `-EngineeringHours` (default 12). Only that session and its sub-agents are ungoverned until then. |
| `-CloseEngineering` | Closes the window and every registered engineering session now. |
| `-Status` | Shows the hook, its mode and the open windows. |
| `-Mode observe \| warn \| enforce \| default`, `-Remove` | Recovery if the hook blocks legitimate work ([1.8](#18-troubleshooting)). |

## 2.6 Workspace structure

```
Fabric Workspaces/
├── .git/
├── .github/
│   ├── agents/                                         ← 54 generated agents (do not edit)
│   │   ├── 000-fabric-workspace-master.agent.md        ← primary orchestrator
│   │   ├── 001-fabric-solution-architect.agent.md
│   │   ├── 002-integration-qa-change-controller.agent.md
│   │   ├── 010-… 080-…-team-lead.agent.md              ← eight Team Leads
│   │   └── <43 specialist .agent.md files>
│   ├── agent-org/                                      ← organization sources
│   │   ├── organization.json, contracts/, roles/, policy/, capabilities/
│   │   ├── runtime/                                    ← governance hook, authorization, MCP launchers, trust helper
│   │   ├── tools/                                      ← generator, validator, MCP config, hook, authorization and trust tools
│   │   └── tests/                                      ← the seven organization suites (synthetic fixtures)
│   ├── agent-docs/
│   │   ├── starting-flow.md                            ← lean session startup
│   │   ├── working-flow-reference.md                   ← team protocol, routes, WORK ORDER/RESULT, approvals
│   │   ├── Get-SessionStatus.ps1                       ← status script
│   │   ├── Skill-Compat.ps1                            ← skills refresh + compatibility hold
│   │   ├── Agent-Workspace.ps1                         ← task folders + housekeeping preview/execute
│   │   ├── Test-PipelineDefinition.ps1                 ← offline check of a pipeline definition before it is saved
│   │   ├── Pbiviz-Alm.ps1                              ← deterministic PBIVIZ Git helper
│   │   ├── installed-manifest.json                     ← integrity manifest, schema 2 (git-ignored)
│   │   ├── skill-catalog-state.json                    ← vendor catalog state (git-ignored)
│   │   ├── tool-status.json                            ← tool inventory (git-ignored)
│   │   └── local/                                      ← install state, backups, mappings (git-ignored)
│   ├── hooks/fabric-governance.json                    ← governance hook (git-ignored)
│   ├── copilot-instructions.md
│   └── skills/
│       ├── fabric-tmdl/SKILL.md
│       ├── fabric-pipelines/SKILL.md
│       ├── fabric-cli-policy/SKILL.md
│       ├── fabric-housekeeping/SKILL.md
│       ├── fabric-ai-readiness/SKILL.md                ← semantic model AI readiness: who may change what, validation levels
│       └── pbiviz-<name>/SKILL.md                      ← six custom visual skills
├── .gitignore · .gitattributes
├── .mcp.json                                           ← workspace MCP servers (git-ignored)
├── .vscode/  (settings.json, tasks.json)
├── AGENTS.md
├── 0 - PBIVIZ Developing Environment/                  ← optional; its own Git repository (git-ignored outside)
├── 0 - Team of Agents Local Files/                     ← agent working files: <Project>/tasks, scripts, _archive; _shared-tools; _housekeeping (git-ignored)
├── source-control-repositories/                        ← business clones (git-ignored)
├── skills-for-fabric/                                  ← Microsoft skills (git-ignored)
├── power-bi-agentic-development/                       ← data-goblin skills (git-ignored)
└── <Your Workspace Folders>/                           ← Fabric items synced here
```

For Power BI projects, the organization's `.gitignore` ignores only the per-machine files `**/.pbi/localSettings.json` and `**/.pbi/cache.abf` (Microsoft's PBIP defaults) and `*.pbicache` files. Other `.pbi` files, such as `editorSettings.json` and `unappliedChanges.json`, are project content and stay visible to Git.

## 2.7 FAQ

**Can I move the workspace folder after creation?** Yes. Re-run the installer once in the new location, so the session workspace file and the agents point at the new path, then trust the new folder.

**Does this work on macOS or Linux?** The installer and the PowerShell scripts it writes are Windows-only.

**Why git clone instead of npm install?** Git is already a prerequisite; npm global installs often need administrator approval.

**Can I add my own agents and skills?** Yes. Put a personal agent in `.github/agents/<name>.agent.md` or a personal skill in `.github/skills/<folder>/SKILL.md`, with a `name:` of its own. Setup, upgrade, repair, regeneration and rollback leave it as it is: it is not counted among the 54 agents or 11 house skills, not committed by setup, and it gets no organization route, tool or permission (it is not governed). A name or path the organization uses stops setup until you rename or move your file, and so does a file you add inside a house-skill folder ([preflight](#step-1-of-9--workspace-folder)). Admitting an agent into the organization is an organization change: it belongs in the organization source ([CONTRIBUTING](CONTRIBUTING.md)).

**Can I edit an organization agent or house skill?** It is managed content. A changed copy is replaced only with your consent (or `-Repair`), after your version is copied to the run's backup set; without consent setup stops. Edits do not survive: make your own agent or skill instead.

**How do I update skills and tools?** Re-run the installer, or select **070 - Capability Maintenance Team Lead**.

**Where do the agents put their scripts and scratch files?** In `0 - Team of Agents Local Files/<Project>/tasks/<date>-<topic>-<id>/`: one folder per request, created by the root and cleaned up when the request ends. Reusable utilities go to `<Project>/scripts/` or `_shared-tools/`. Nothing is written to the workspace root, your Fabric item folders or your repositories. The folder is git-ignored, which does not protect it, so agents never keep tokens in files.

**My workspace is already full of old agent files. How do I clean it?** Ask **070 - Capability Maintenance Team Lead** for a *housekeeping preview*. It changes nothing: it inventories `0 - Team of Agents Local Files/` and a legacy root `scripts/` folder and reports four classes:
- *safe*: closed task folders and agent scratch files older than 14 days;
- *ambiguous*: untracked files of unknown origin;
- *secret-flagged*: reported by path and pattern, never by value; rotate the credential;
- *protected*: Git-tracked files, open or unknown task folders, backups, archives, reusable tools, links.

A cleanup runs only with the approval the preview asks for. It **moves** files to `_housekeeping/quarantine/`, can be undone with a restore, and deletes for good only after a second approval. Ambiguous files need their own approval naming their count and size; flagged files are moved one at a time.

**Does setup connect my repository to Fabric?** No. Onboarding is local only: validate URL, clone with your existing auth, mirror branches, open as an independent repo. No PAT, no push, no Fabric Git configuration.

**Can multiple people share the workspace via git?** Yes. Push it; each member clones it and re-runs the installer, which generates the agents for that machine and writes the machine-local `.mcp.json`, hook, tool inventory and skill clones; then each member trusts the folder and selects the Master.

**What do I need for live / hybrid mode?** No optional CLI is required; Git, which you already have, is the only command-line prerequisite. `fab` or `az` add REST and CLI access, and the two MCP extensions add specific capabilities, such as transactional live model edits. Agents fall back to REST/CLI where one is missing ([2.2](#22-three-ways-of-working), [2.4](#24-optional-clis-and-mcp-servers--what-each-unlocks)). [Step 2](#step-2-of-9--checking-prerequisites) offers each one and installs it only when you answer Yes. Full Local needs none.

**I configured Fabric IQ or the Warehouse server. Why does the root say it is not available?** Configured means only that the entry is in `.mcp.json`. The server becomes available when the folder is trusted, the server starts in a new session, you complete the sign-in, and Capability Maintenance has recorded its tools for the agents. Your tenant may also restrict it ([manual setup and caveats](#configure-the-remote-mcp-servers-yourself)).

**Can the agents make my semantic model "AI ready"?** They do the modelling part and tell you what is left. The house skill `fabric-ai-readiness` is used by four agents of the semantic model team: 010 Semantic Model Team Lead, 011 Model Architecture (read-only review), 015 Semantic Security & AI Metadata and 016 Semantic Validation & Performance. It splits the work in three:
- **Agents edit** the model definition through the normal semantic-model workflow: descriptions, format strings, explicit measures, data categories; renames and hiding only with your approval.
- **Agents draft, you enter**: AI instructions, verified answers, and the AI data schema with its synonyms (Power BI's *Prep data for AI*, a preview feature).
- **Only a person sets**: *Approved for Copilot*, Q&A and tenant settings.

The model's `Copilot/` folder and linguistic metadata are left byte-identical. Every finding names the level it was checked at: `L0` offline files, `L1` a local tool, `L2` a live model connection, `L3` Power BI Desktop or the service. An agent never reports a model as *AI ready* or *approved*.

**How does the workspace know which tools I have?** `.github/agent-docs/tool-status.json`, git-ignored and machine-specific; agents read `<tool>.found` before invoking anything ([2.4](#24-optional-clis-and-mcp-servers--what-each-unlocks)).

## 2.8 Custom visual (.pbiviz) development

Power BI custom visual SDK projects (TypeScript, `capabilities.json`, `pbiviz.json`, packaged `.pbiviz`) belong to **080 - PBIVIZ Development Team Lead**. In-report Deneb, SVG, Python and R visuals stay with **024** under the Reporting team.

| Worker | Role |
|---|---|
| 081 Planner | Read-only. Returns a `PBIVIZ_PLAN`: data roles, measure semantics, formatting, interactions, acceptance cases |
| 082 Developer | Scaffolds and edits one visual folder with the project-local `powerbi-visuals-tools` |
| 083 Tester | Lint, unit, package and interaction-regression checks; a check it cannot run is reported as `NOT RUN` |
| 084 Reviewer | Read-only `REVIEW VERDICT` (semantic contract, IBCS rules, release safety): `APPROVE`, `BLOCK` or `APPROVE WITH NONBLOCKING NOTES` for one exact source commit |
| 085 Maintainer | API/tooling upgrades and dependency hygiene for existing visuals |
| 086 ALM & Release | Every Git action on the PBIVIZ repository, through `Pbiviz-Alm.ps1` |

**Layout.** One folder (default `0 - PBIVIZ Developing Environment`) holds every visual as a sub-folder (`<Visual>/pbiviz.json`, `src/`, `capabilities.json`, ...). Released packages live in `<Visual>/releases/`, which is append-only; reports import packages **only** from there.

**MCP.** One rule covers every custom-visual tool: **detect first, obtain approval before installation or download, prefer the project-local toolchain, and never silently acquire or execute missing packages.** The `pbiviz` MCP server comes in two forms:
- **Workspace level** — for each project you list in `.github/agent-docs/local/pbiviz-mcp-projects.json`, setup (or Capability Maintenance) adds a `pbiviz-<key>` server to `.mcp.json`. It starts through a launcher that refuses when the project's GUID does not match or its project-local `powerbi-visuals-tools` is missing, and never uses `npx`. Without that file, no agent receives PBIVIZ MCP tools. Format: [CLI-FUNCTIONALITIES.md §28](CLI-FUNCTIONALITIES.md#28-pbiviz--power-bi-custom-visual-tools).
- **Per visual** — a `<visual>/.mcp.json`, read only when you open that visual folder as a workspace folder (snippet in the same section). `pbiviz mcp --init` writes an `npx -y` command to `.vscode/mcp.json` instead, which would download a missing package: never keep it.

**What you can do right after installation** (Node.js installed; each visual uses its own `node_modules`):
- Ask the Master, or select **080**, to plan a visual from a description, a screenshot, an existing PBIP report visual or a Deneb/HTML/D3 prototype. 081 returns the `PBIVIZ_PLAN` before anything is written.
- Have 082 create the visual in the PBIVIZ folder (`pbiviz new` downloads the template's dependencies, so it runs only after `APPROVED:INSTALL:<visual>`), or point 080 at a visual folder you already have.
- Ask for tests (083), a review (084), a checkpoint (086, Level 1) or a release (086).

**The workflow.** Plan (081) → develop (082, or 085 for an existing visual; never both on one visual) → test (083) and review (084) in parallel → release (086 builds the package with `Invoke-PbivizBuild` and archives it with `Add-PbivizRelease`) → report integration (Reporting team). 080 dispatches each step, keeps one writer per visual and returns one consolidated result.

**Using a packaged visual in a PBIP/PBIR report.** Use only packages from `<Visual>/releases/` whose integrity check is `PASS` with release class `OFFICIAL RELEASE`. 080 never edits reports: the Master routes the integration to 020 (022 adds the visual to the PBIR report, 026 runs report QA). In Power BI Desktop the equivalent is *Visualizations → Get more visuals → Import a visual from a file*. A file-imported visual lives inside each report, so re-import it in every report after a new release. This agent handoff has not yet been exercised end to end ([3.11](#311-validation-compatibility-and-known-limitations)).

**What needs your approval.** Agents stop and ask; a request in plain words is not an approval. You can answer the request with `APPROVE FAW-<n>` ([2.5](#25-approvals-authorization-and-governance)) or type the literal token:

| Action | Token |
|---|---|
| Install or download packages (creating a visual, restoring or repairing a visual's dependencies) | `APPROVED:INSTALL:<visual>` |
| Connect a remote · push · create the team branches · apply branch policies | `APPROVED:CONNECT:<url>` · `APPROVED:PUSH:<branch>` · `APPROVED:BRANCHES:<repo>` · `APPROVED:POLICY:<branch>` |
| Open a pull request · merge it (also needs every required review and check satisfied) · tag | `APPROVED:PR:<branch>` · `APPROVED:MERGE:<repo>#<pr>` · `APPROVED:TAG:<name>` |
| Archive a package from outside `<Visual>/dist/` (bound to its SHA-256) | `APPROVED:EXTERNAL-PACKAGE:<visual>:<sha256>` |
| Discard an uncommitted release candidate · resolve adoption conflicts in local files | `APPROVED:DISCARD-CANDIDATE:<branch>` · `APPROVED:MERGE-LOCAL:<paths>` |
| Distribute a release (organisational store, SharePoint, ...) | `APPROVED:DISTRIBUTE:<destination>` |

Level 1 checkpoints need no token unless you ask to confirm each commit (`APPROVED:CHECKPOINT`).

**Automated vs agent-guided.**
- *Installer*: the PBIVIZ folder, its Level 1 repository, the outer ignore rule and the status line.
- *Deterministic helper* (`Pbiviz-Alm.ps1`, run by 086): level detection, input validation, remote adoption, promotion candidates, gates G0–G6, release builds with build evidence, release pairs, provenance, integrity checks and candidate cleanup. It never pushes, merges, tags or distributes.
- *Agent-guided, with your approval*: creating visuals and installing dependencies, push, pull requests, merges, tags, distribution, the Test-stage reconciliation (a documented Git procedure, not a helper function) and report integration.
- *Never claimed*: host testing without a Power BI host run, certification readiness without an assessment, Microsoft certification.

## 2.9 Versioning custom visuals — three levels

You choose how far to go. Each level adds to the one before, and nothing is pushed, merged or published without your approval ([2.8](#28-custom-visual-pbiviz-development)).

| Level | What you have | Who sets it up | What it protects |
|---|---|---|---|
| **1 — Local** | The PBIVIZ folder is its own Git repository on `main` | Installer (Step 8) | History, checkpoints and restore on this PC. **Not an off-device backup.** |
| **2 — Remote** | The same repository connected to a GitHub or Azure DevOps remote | 086 on request, with approval | Off-device copy. Connecting **keeps both histories** (see below). |
| **3 — Team** | `PBVIZ_Team_Dev` and `PBVIZ_Team_Prod` branches (optionally `PBVIZ_Team_Test`) | 086 on request, with approval; your team protects the branches and reviews the PRs | Reviewable promotion of **one visual at a time** to Prod. |

**Working only on this PC (Level 1).** Ask the 080 team to checkpoint a visual (one commit per visual), restore an earlier checkpoint or add a release (step 4 below, on `main`). The history lives only in this folder: copy it elsewhere or move to Level 2 for an off-device backup. Levels 2 and 3 start only when you ask for them.

**Upgrading an existing local repository.**
- *Level 1 → 2*: ask 080 to connect your GitHub or Azure DevOps repository (`APPROVED:CONNECT:<url>`). 086 writes a backup ref `refs/pbiviz-backup/connect-<utc>` before any branch moves, fetches one branch (never tags) and handles three cases: an empty remote (your history is pushed only with `APPROVED:PUSH:main`), a related history (fast-forward only) and an independent remote (merged with both root commits kept; a conflict aborts the merge and leaves everything as it was). A local untracked or ignored file that the remote also tracks stops the adoption: move it aside first.
- *Level 2 → 3*: with a clean, up-to-date `main` and `APPROVED:BRANCHES:<repo>`, 086 creates `PBVIZ_Team_Dev` at `origin/main`, `PBVIZ_Team_Prod` at the commit you confirm (or empty) and, on request, `PBVIZ_Team_Test`; `main` stays untouched. Branch policies are applied only with `APPROVED:POLICY:<branch>`. Releases made before Level 3 reach Prod through an archive-only promotion.

**Level 3 promotion** (086, deterministic helper):
1. A candidate branch `release/pbiviz/<visual>/<version>` is cut from the current Prod revision in a temporary worktree; your checkout is never touched and an existing branch is never moved. The helper reads that revision from the remote's `PBVIZ_Team_Prod` without fetching (from the local branch when the repository has no remote) and refuses any other target: a local Prod that is behind, another commit, or a revision it could not verify.
2. Only that visual's source is copied from Dev, plus explicitly allowlisted shared files. Other visuals and every existing release archive stay byte-identical.
3. Gates G0–G6 must all pass: valid input and a Prod that has not moved since the candidate was cut (G0); a clean scope; no other visual touched; every dependency of the visual resolving inside it or to an allowlisted shared file (G4); a version above Prod and every archived release; the same GUID; and **no existing release file modified, renamed or deleted** (the full staged diff is checked). G4 is a static classification of the visual's own files, not a proof about the bundle: it blocks what it cannot analyse, such as computed requests, undeclared packages, executable `*.mjs` configuration, links and unreadable files. What it reads, and its limits: [CLI-FUNCTIONALITIES.md §29.6](CLI-FUNCTIONALITIES.md).
4. The helper builds the package (`Invoke-PbivizBuild`) with the visual's own `powerbi-visuals-tools` from exactly the source commit and records **build evidence** that binds the package bytes to that commit, its fingerprint, the toolchain and the command. The package is then archived as a release pair: `<guid>.<version>.pbiviz` plus a `.release.json` that records its SHA-256, the source commit, the build evidence, the test results and the review verdict. The package identity is read from the `.pbiviz` **content**, never its file name; a package outside `<Visual>/dist/` needs `APPROVED:EXTERNAL-PACKAGE:<visual>:<sha256>`. *Built* is never claimed from package metadata alone.

   The pair is marked `validated: true` only when the build evidence matches, lint and unit tests are recorded as passed and an approving review is recorded for that exact source commit. **Level 3 accepts only `validated: true`**; anything less is blocked before it is written. The helper itself establishes only the build evidence and the package identity. The test results and the review verdict are **attestations**: recorded as the Tester (083) and Reviewer (084) report them, checked for their form and the reviewed commit, not re-run or authenticated. *Host tested*, *certification ready* and *Microsoft certified* are separate labels and never implied.
5. The release branch is pushed and the PR to `PBVIZ_Team_Prod` opened only with your approval (`APPROVED:PUSH`, `APPROVED:PR`). A merge needs `APPROVED:MERGE` **and** every required review and check reported satisfied by GitHub or Azure DevOps. The helper never pushes, merges, uses admin bypass, rewrites history or writes to Prod. After the merge it **derives** the Prod commit (merge, squash or rebase) and verifies the archive at that commit and, separately, against the Dev source commit. Only **PASS** (complete verification) of an **OFFICIAL RELEASE** counts as a verified production release; when the Dev commit is not in the clone the result is **PARTIAL** (commit evidence only), never PASS.
6. The temporary worktree is removed, without force, only when its candidate is committed. An uncommitted candidate is discarded only with `APPROVED:DISCARD-CANDIDATE:<branch>`; unexpected changes are never removed.

At Levels 1 and 2 a release without complete evidence is kept as a **development/test candidate** (`validated: false`, the missing evidence listed): it is never promoted to Prod, presented as an official release or distributed. Legacy packages already in `dist/` can be archived once as `releases/legacy/...` (marked `validated: false`; a package whose content does not match its file name is skipped). Releases are append-only: a rollback is a new, higher version built from the earlier validated source.

**With a Test stage.** There is one release candidate per visual and version, always cut from Prod. Pull request 1 takes it to `PBVIZ_Team_Test`, where it is host-tested from Test's archive; pull request 2 takes the *same, unchanged* branch to Prod. A release rejected in Test is fixed with a new Dev commit and a new version; the rejected pair stays in Test's archive as history and never reaches Prod. When Test still holds the rejected source, 086 reconciles only that visual through a local `test-sync/<visual>/<version>` branch and stops if anything else differs ([CLI-FUNCTIONALITIES.md §29.7](CLI-FUNCTIONALITIES.md)).

**What a release build does on your machine.** `Invoke-PbivizBuild` refuses (BLOCKED, nothing run) when `pbiviz package` would itself download or change dependencies; the fix needs `APPROVED:INSTALL:<visual>`. It runs the visual's CLI under process supervision with a disposable profile, offline npm, a private TEMP and a guard against certificate creation. A timeout, a process left running, or any sign of a certificate or dependency change is a failed build with no evidence. Your `%USERPROFILE%\pbiviz-certs` folder and your certificate store are not changed. This is **not** a sandbox: the visual's toolchain and its packages run with your rights ([SECURITY.md](SECURITY.md)). Archiving is transactional: a release or legacy archive that fails removes exactly what it wrote and staged, and never touches pre-existing files. Details and commands: [CLI-FUNCTIONALITIES.md §29](CLI-FUNCTIONALITIES.md).

**Known limitations.** Release builds are Windows-only. G4 does not analyse `node_modules`. The Test-stage `test-sync` reconciliation is a documented Git procedure, not verified against a real remote. Full list: [3.11](#311-validation-compatibility-and-known-limitations).

---

# Part 3 — Understand it

## 3.1 Why this exists

This is a personal project that started from a real need. I work across **Microsoft Fabric**: semantic models, ETL in Spark notebooks, data pipelines and workspace management.

The **[Microsoft Fabric](https://marketplace.visualstudio.com/items?itemName=fabric.vscode-fabric)** and **[Fabric Data Engineering - Remote](https://marketplace.visualstudio.com/items?itemName=SynapseVSCode.vscode-synapse-remote)** VS Code extensions sync items locally and run notebooks against remote Spark. But GitHub Copilot did not know my TMDL and DAX conventions (table naming, measure structure, folder organisation), and I found no good guidance for authoring pipeline JSON.

So I built a multi-agent workspace. A **master agent** starts the session and routes work to **specialist teams**, one per Fabric workload. They read two community skill repositories, Microsoft's [skills-for-fabric](https://github.com/microsoft/skills-for-fabric) and data-goblin's [power-bi-agentic-development](https://github.com/data-goblin/power-bi-agentic-development), plus the house skills shipped with this workspace, such as TMDL and pipeline authoring, which I maintain and keep refining from daily work.

The **agent → tools → skills** chain turned out to matter as much as the agents. Each agent owns a small, fixed set of tools. It uses a tool when the machine's `tool-status.json` inventory says it is installed and falls back when it is not, so the workspace stays usable without the optional tools. Each agent loads only the skills its current subtask needs ([3.5](#35-agent--tools--skills-matrix)).

What started as a small team of agents has now grown into an organisation of 54 agents: a Master, two cross-domain reviewers, eight Team Leads and 43 workers ([3.4](#34-the-agent-organisation)). It keeps evolving as I use it. I packaged it as a one-click installer so that others can reproduce it.

## 3.2 What this is / is not

**Is:** a VS Code workspace bootstrapper for Fabric developers · a configuration bundle for GitHub Copilot in VS Code, running in the Copilot runtime with Folder isolation · a local-first Fabric accelerator with optional live tooling · a repeatable setup based on my daily Fabric development workflow.

**Is not:** an official Microsoft product · a hosted service · a plugin distribution for GitHub Copilot CLI or Claude Code · a security boundary · a replacement for Fabric Git integration, deployment review or governance · a guarantee that AI edits are correct without human review.

## 3.3 Supported runtime and portability

Fabric Agentic Workspace is supported in **VS Code with GitHub Copilot**, with agents running in the **Copilot runtime** that VS Code ships (the "Copilot harness"), in a session started at the workspace root with **Folder isolation**.

- **Qualified versions:** Copilot runtime 1.0.73 with VS Code 1.131.0. The installer requires VS Code 1.131.0 or later and never updates it. The product reports **QUALIFIED** only when both the runtime and its VS Code host are on record. A qualified runtime on another VS Code version is **COMPATIBLE**, reported as **HOST UNRECORDED**; another Copilot runtime version is **RECERTIFY**; no runtime found, or several installed builds that classify differently with none running, is **UNKNOWN**. Installer Health lists every build it finds. In all these cases governance still runs in enforce mode and is never relaxed, but its enforcement is not demonstrated on that version until it is recertified.
- **Worktree isolation is not supported:** the governance hook and the local settings are not present in a linked worktree.
- **The Legacy Local Harness is retired.** The earlier local Agent Mode of VS Code Chat is no longer a supported way to run the organization. VS Code has deprecated that Local harness, to be removed in February 2027, and in the Copilot harness workspace MCP configuration moves from `.vscode/mcp.json` to the workspace-root `.mcp.json` (VS Code documentation, "Move from the Local to the Copilot harness").

**Portability.** The organization, its contracts, its methodology and its skills may be adapted to other agentic environments, for example GitHub Copilot CLI or other CLI-based systems. Such adaptations are the adapter's responsibility and outside product qualification: no equivalence of governance, tools, delegation or execution is claimed for them.

The product does **not** redistribute or install the upstream plugin bundles for other runtimes. If you use one, install the upstream projects directly, ideally in one project folder with only the plugins the task needs:

| Project scope | Consider installing |
|---|---|
| PBIP / source-controlled Power BI project | [pbip](https://github.com/data-goblin/power-bi-agentic-development/tree/main/plugins/pbip) |
| Semantic model / DAX / TMDL-heavy work | [semantic-models](https://github.com/data-goblin/power-bi-agentic-development/tree/main/plugins/semantic-models), optionally [tabular-editor](https://github.com/data-goblin/power-bi-agentic-development/tree/main/plugins/tabular-editor) |
| Power BI Desktop live-model work | [pbi-desktop](https://github.com/data-goblin/power-bi-agentic-development/tree/main/plugins/pbi-desktop) |
| Report / PBIR / visual work | [reports](https://github.com/data-goblin/power-bi-agentic-development/tree/main/plugins/reports), optionally [pbip](https://github.com/data-goblin/power-bi-agentic-development/tree/main/plugins/pbip) |
| Fabric CLI / service operations | [fabric-cli](https://github.com/data-goblin/power-bi-agentic-development/tree/main/plugins/fabric-cli) |
| Fabric admin / governance work | [fabric-admin](https://github.com/data-goblin/power-bi-agentic-development/tree/main/plugins/fabric-admin) |

> **Tool vs runtime.** The **Fabric CLI (`fab`)** is a *tool* the agents call. **GitHub Copilot CLI** and **Claude Code** are other *runtimes*; this product ships no plugin hooks, manifests or bundled plugin items for them.

## 3.4 The agent organisation

<p align="center">
  <img src="assets/agent-organisation.png" alt="Agent organisation: the Fabric Workspace Master, the Solution Architect and Integration QA &amp; Change Controller, and eight Team Leads, each of which can also be selected as the root for its domain, with the 43 specialists assigned to each team; the specialists are dispatched by the Master or a Team Lead and are not in the agent picker" width="100%"/>
</p>

11 entries in the agent picker (Master, two reviewers, eight Team Leads) and 43 specialists dispatched by them.

| Component | Description |
|---|---|
| **000 — Fabric Workspace Master** | Startup, working-mode choice, route choice, one writer per artifact, one consolidated result |
| **001 — Fabric Solution Architect** | Cross-domain architecture, dependencies, sequencing, validation and rollback planning; returns a PLAN and does not write |
| **002 — Integration QA & Change Controller** | Independent cross-artifact, security, source-control and release-readiness validation; returns a VERDICT |
| **010 — Semantic Model Team Lead** | Model architecture, relationships/storage, TMDL, DAX, semantic security/AI metadata, validation, performance |
| **020 — Reporting Team Lead** | Report planning, PBIR authoring, themes, custom visuals, paginated reports, report QA |
| **030 — Data Engineering Team Lead** | Spark/notebooks, Lakehouse/Delta/MLV, Warehouse, SQL Database, Dataflows, pipelines, RTI, ontology |
| **040 — Fabric Administration & Governance Team Lead** | Workspace/capacity administration, access/governance, monitoring, catalog, operations |
| **050 — ALM & DevOps Team Lead** | GitHub, Azure DevOps, Fabric Git Integration, deployments/releases, Power BI ALM |
| **060 — Applications & Integration Team Lead** | Python/Fabric SDK, REST/authentication/XMLA, SQL/ODBC, data-access integrations |
| **070 — Capability Maintenance Team Lead** | Vendor repo refresh, skill and agent coverage, tool lifecycle, failed-install recovery, installer health |
| **080 — PBIVIZ Development Team Lead** | Power BI custom visuals: planning, development, testing, review, maintenance, and Git/release work on the PBIVIZ repository ([2.8](#28-custom-visual-pbiviz-development)) |
| **House Fabric skills** *(original to this repo)* | `fabric-tmdl` (TMDL syntax and validation); `fabric-pipelines` (pipeline activity contract with an offline check before a definition is saved); `fabric-cli-policy` (`fab`-first / `az`-fallback policy, SQL permission classes, remote MCP states); `fabric-housekeeping` (working files and housekeeping); `fabric-ai-readiness` (semantic model AI readiness) |
| **House PBIVIZ skills** *(original to this repo)* | `pbiviz-pbip-reconstruction`, `pbiviz-source-conversion`, `pbiviz-ibcs-semantic-contract`, `pbiviz-interaction-regression`, `pbiviz-release-safety`, `pbiviz-alm-release` |
| **Microsoft `skills-for-fabric`** | Spark, SQL, Eventhouse, medallion, and more |
| **data-goblin `power-bi-agentic-development`** by [Kurt Buhler](https://www.linkedin.com/in/kurtbuhler/) | PBIP, DAX, reports, Fabric CLI, Fabric admin |
| **Git version control** · **Business repository onboarding** · **VS Code configuration** | See Part 1 |

**How the agents are made.** The organization is defined in `.github/agent-org/`: `organization.json` (every agent, its team, its artifacts, its tool profiles, its skills), the contracts, one guidance file per role, the route, model and session policies, and the capability catalog. On every run the organization's generator writes the 54 agent files to `.github/agents/` for this machine and the organization's validator checks them. Each agent file carries its role class, its delegation and routing rules, its model class and its exact capabilities. Never edit `.github/agents/` by hand: changes belong in the organization source ([CONTRIBUTING](CONTRIBUTING.md)).

## 3.5 Agent → tools → skills matrix

Each agent has a bounded purpose, a minimum set of tools, and reads only the skills its current subtask needs. CLIs run through `execute` and are gated on `tool-status.json`. MCP access is granted as exact `server/tool` names from the capability catalog, never a wildcard. A grant does nothing until that server is in `.mcp.json`, the folder is trusted and you have signed in.

| Agent | Tools used (gated) | Skills / docs used (selective) |
|---|---|---|
| **000 Master** | Reads tool status for routing; opens the Power BI modeling MCP connection; Microsoft Learn MCP; delegates | Startup docs, working-flow reference, task-relevant skills only |
| **001 Architect** | Read/search, Microsoft Learn MCP, delegates approved plans; no edit or execute | Orchestration, working modes, source-control safety |
| **002 QA** | Read/search/execute validation, Microsoft Learn MCP | Orchestration, working modes, source-control safety |
| **010 Semantic Model** | Tabular Editor 2, Power BI modeling MCP (query on the Lead; authoring tools on 012–015, trace on 016), TMDL, `fab`, `sqlcmd` | `fabric-tmdl`, `fabric-ai-readiness` (010, 011 read-only, 015, 016) + selective Microsoft and data-goblin (`power-bi-agentic-development`) semantic skills |
| **020 Reporting** | `pbir`, report JSON, Desktop verification; no MCP server | Selective data-goblin PBIR/report/theme/visual skills |
| **030 Data Engineering** | `fab`, `sqlcmd`, `fabric-readonly` on the Lead, Fabric MCP on 031–038, Fabric Data Warehouse MCP (033), Fabric IQ (038), workload-native tools | `fabric-pipelines` + selective Microsoft engineering skills |
| **040 Administration & Governance** | `fab`, `az`, `fabric-readonly` on the Lead and 043, Fabric MCP on 041 and 042, REST, Fabric IQ (043) | Selective Microsoft admin/governance skills |
| **050 ALM & DevOps** | `git`, `gh`, `az devops`, `fab`, `fabric-readonly` (Lead, 053, 054), `pbi-tools` | Source-control safety, CLI policy, definition reads |
| **060 Applications & Integration** | `fab`, `az`, REST/XMLA, `fabric-readonly` (Lead, 062, 063), Fabric MCP on 061, `sqlcmd` | `fabric-cli-policy` + selective Microsoft SDK/integration skills |
| **070 Capability Maintenance** | `git`, approved user-scope/portable installers, live detection | Maintenance, tool policy, source-control safety |
| **080 PBIVIZ Development** | Project-local `pbiviz`/npm, `pbiviz-<key>` MCP (inspect on 080 and 081, verify on 083 and 084, all five tools on 082 and 085), `Pbiviz-Alm.ps1` for Git, Microsoft Learn MCP | The six PBIVIZ house skills + data-goblin `powerbi-custom-visuals` |

The 43 workers inherit the same gates and loading rules, each with a narrower artifact. Every tool in [2.4](#24-optional-clis-and-mcp-servers--what-each-unlocks) has an owning agent; installing, updating and recovering tools belongs to Capability Maintenance and needs explicit approval. Fabric MCP tools are item-generic: a grant cannot restrict a write to one item type or workspace, so that limit comes from the role contract, the approval rules and your Fabric permissions.

> `tool-status.json` records `found`, `version`, `command`, `path`, `category`, `installMode` and, when a tool is missing, a `reason`. Keys follow the real command names: Tabular Editor 2 (`TabularEditor.exe`/`TabularEditor2.exe`) is `tabularEditor`; Tabular Editor 3 and the `te` CLI have their own keys, `tabularEditor3` and `teCli`, and are never inferred from each other.

## 3.6 Agentic design principles

| Principle | What it means | How the organisation applies it |
|---|---|---|
| **Bounded scope, single responsibility** | One agent owns one workload | One writer per artifact; the dispatching coordinator stays accountable |
| **Adaptive, bounded routing** | The shortest safe route | DIRECT, FAST PATH, TEAM, CROSS-TEAM, DESIGNED, QA; at most three levels and three parallel children ([2.1](#21-how-a-request-flows-through-the-team)) |
| **Least privilege** | Exact tools per role | Exact `server/tool` grants from the capability catalog, never wildcards |
| **Deterministic tool gating** | Check first, then use or fall back | An agent uses a CLI only when `tool-status.json` says `<key>.found` |
| **Graceful degradation** | A missing tool does not prevent work that can be completed through an available fallback | Agents use documented fallbacks where available and report capabilities that remain unavailable |
| **Minimum-necessary context** | Load only what the subtask needs | Preloaded house skills and listed vendor skill paths per role; workers get a self-contained WORK ORDER |
| **Topic-based routing** | The task type chooses the specialist, not what is installed | A missing tool never changes the owner |
| **Lean, deterministic startup** | One status call, then work | `Get-SessionStatus.ps1` once per session |
| **Safety guardrails** | Irreversible actions need your approval; no hardcoded secrets | `APPROVE FAW-<n>` on demand or a literal `APPROVED:<ACTION>:<target>`; review agents read-only; the governance hook as defence in depth ([2.5](#25-approvals-authorization-and-governance)) |
| **Skill precedence on conflict** | Explicit tie-break | House style (`fabric-tmdl`) wins on *how we do it here*; upstream wins on *is this valid* |
| **Resilient discovery, never guessing** | An upstream change never loads the wrong skill | Vendor skill paths are checked on every run; if one an agent reads is gone, the whole catalog stays on its last compatible commit; a similar name is never substituted |
| **Skills inform, never authorise** | Upstream skill text is knowledge, not permission | Every agent carries the rule: a skill cannot widen owned artifacts, tools or approvals, or authorise installs, MCP registration or changes to agent/instruction/memory files |

> **In practice.** How a request moves through the team is described in [2.1](#21-how-a-request-flows-through-the-team), approvals in [2.5](#25-approvals-authorization-and-governance). Compatibility and known limitations are listed in [3.11](#311-validation-compatibility-and-known-limitations).

## 3.7 Skills — where they come from

| Source | Covers | Updated |
|---|---|---|
| **House skills** (`.github/skills/`) | TMDL syntax, pipeline JSON, CLI policy, workspace housekeeping, semantic model AI readiness, six custom visual skills — original to this repo | Re-run installer |
| **Microsoft** (`skills-for-fabric/`) | Spark, SQL Warehouse/Database, Eventhouse/Eventstream/Activator, Dataflows, pipelines, deployment pipelines, Git integration, OneLake catalog governance, Database Hub, governance policies, Ontology, medallion, Power BI reports, semantic models, FabricIQ, Project Osmos | Refreshed every run / via Capability Maintenance; kept at the last compatible commit when upstream drops a skill an agent reads |
| **Data-goblin** ([Kurt Buhler](https://www.linkedin.com/in/kurtbuhler/), `power-bi-agentic-development/`) | PBIP/TMDL/PBIR, DAX, semantic models, reports, themes, Deneb/custom visuals, paginated, Tabular Editor, Fabric CLI/admin | Refreshed every run / via Capability Maintenance; kept at the last compatible commit when upstream drops a skill an agent reads |

The house skills load natively from `.github/skills/`. The two vendor catalogs are cloned at install, never redistributed or copied, and agents read their skills by the original paths listed in their role. Setup no longer writes `chat.agentSkillsLocations` or `chat.subagents.allowInvocationsFromSubagents`; values an earlier release wrote are kept and reported as unused.

**Refreshing between installer runs.** Capability Maintenance refreshes both clones with `.github/agent-docs/Skill-Compat.ps1 -RefreshCatalogs`: the repository check, the stash-then-reset, then the compatibility check against the skill paths recorded in `.github/agent-docs/skill-catalog-state.json`. A clone reported as *held* is the correct result, not an error.

These states are different and none implies the next:

| State | Meaning |
|---|---|
| **Discovered** | The skill folder exists in a clone. |
| **Loaded natively** | A house skill in `.github/skills/`, available to the agents. |
| **Listed for a role** | The organization lists its path for an agent as part of that agent's job. |
| **Installed tool / MCP configured** | The CLI the skill describes is installed, or its MCP server is installed (an extension) or configured (an entry in `.mcp.json`). Neither means signed in. Support for Fabric IQ and Project Osmos is included. Availability depends on your Fabric environment, permissions and required configuration. |
| **Callable / succeeded** | The tool actually ran in this session and returned a result. |

Whatever its state, a skill grants nothing: skills inform, they never authorise ([3.6](#36-agentic-design-principles)).

Skills hold the exact rules: TMDL tabs-only indentation, property ordering, lineageTag handling, activity references, file structure. Agents are instructed to read the relevant skill **before** they generate code.

**Provenance & licensing.** `skills-for-fabric` is MIT. `power-bi-agentic-development` is **GPL-3.0** and used **only as a locally cloned, gitignored reference** — never copied, AI-rewritten or redistributed here. The house skills are original to this project. `fabric-tmdl` and `fabric-cli-policy` are based on my own development practices, while `fabric-pipelines` draws on Microsoft documentation and my practical experience. A repository renamed or removed at GitHub level breaks the clone step until references are updated.

## 3.8 How it works under the hood

`Setup-FabricAgenticWorkspace.ps1` is self-contained. The organization (its sources, house skills, agent docs, validators, scripts and synthetic test fixtures) is embedded in the script as a payload pinned to one commit of the organization source, and is verified in memory before anything is written. External content is limited to the two public skill repositories, any business repositories you choose, and the tools you agree to install.

**Execution policy.** `Setup-FabricAgenticWorkspace.bat` starts the downloaded, unsigned setup script with `-ExecutionPolicy Bypass` for that one process: `RemoteSigned` would refuse a downloaded file, and the download mark is never removed. Your machine, user and Group Policy settings are unchanged, and a Group Policy setting still wins. Everything setup runs afterwards is a local file it wrote, started with `-ExecutionPolicy RemoteSigned`, including the governance hook. If policy prevents those tools from running, setup stops with that reason. Alternatives to `Bypass`: [1.3](#13-get-the-two-files).

**Update mode** backs up what it will change, refreshes managed files, force-refreshes vendor clones and keeps them only when compatible, retires obsolete managed files only when unchanged since recorded, and commits only declared installer-owned paths ([1.6](#16-updating-and-upgrading-from-v090)).

**Other entry points:**
- `-EmitAgentsTo <dir>` provisions the organization into a folder without questions: payload, generation, `.mcp.json`, validation, governance hook and manifest; no prerequisite checks, installs, cloning, trust grant, Git commit or VS Code launch. Exit code 0 when validation passed, 1 when it failed, 3 when the preflight stopped, 4 for an ownership conflict. Used by the test suite.
- `-VerifyRoot <folder>` runs the read-only Installer Health; `-Full` adds the seven organization test suites and `-Json` prints the result as JSON ([1.7](#17-installer-health-repair-and-rollback)).
- `-Rollback <folder>` (optionally `-BackupId <id>`) and `-Repair` ([1.7](#17-installer-health-repair-and-rollback)).
- `-StopAfterStep1` runs the Step 1 questions and exits before the prerequisite step, so nothing is detected, installed or generated (used by the prompt tests).

## 3.9 A bit of history: how Fabric/Power BI work used to flow

There used to be two places to build, neither friendly to source control: the portal, where versioning meant saving copies, and Power BI Desktop, whose `.pbix` binaries are hard to diff, review or keep in Git. Then **Fabric Git integration** exposed item definitions as readable files (TMDL, JSON, notebook source), and the **Fabric VS Code extension** let you pull and push those files locally. This workspace adds agents that understand those formats and edit either the local files or the running workspace, which is what makes the [three ways of working](#22-three-ways-of-working) possible.

## 3.10 Quality & validation

- **Pester suite** (`tests/`) — checks the installer and what it writes: the embedded payload and its tamper stop, the install lifecycle (clean install, upgrade from the real v0.9.0 installer output, preflight and consent, re-run, repair, interruption, rollback and its verification, junction refusal, concurrent runs, Installer Health), folder trust onboarding, consent (only `Y`/`YES` installs), update safety, skill resolution and the compatibility hold, the housekeeping, pipeline and PBIVIZ Git helpers, documentation consistency and repository neutrality. The prompt tests run the installer with `-StopAfterStep1`, so it exits before anything can be installed. [tests/README.md](tests/README.md) says what each test file proves.
- **Organization suites** — seven suites shipped with the organization (organization, governance, authorization, folder trust, housekeeping, MCP integration, pipeline validator), run in an installed workspace with `-VerifyRoot <workspace> -Full`. They are local simulations, not runtime qualification.
- **Stand-in, not the real SDK** — builds in the PBIVIZ suites use a stand-in Node script for the project-local `pbiviz` CLI, not the real `powerbi-visuals-tools`.
- **CI** (`.github/workflows/validate.yml`) — runs the suite on every push and pull request, with the full Git history, in two jobs: the whole folder in PowerShell 7, and each test file in its own Windows PowerShell 5.1 process; badge above.
- **Integrity manifest** — `installed-manifest.json` (schema 2) with the SHA-256 of every managed file, checked by Installer Health.

Run locally, one test file per Windows PowerShell 5.1 process, for example:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "Import-Module Pester; Invoke-Pester -Path '.\tests\Payload.Tests.ps1' -Output Detailed"
```
or the whole folder in PowerShell 7, as CI does ([tests/README.md](tests/README.md)).

Not covered by the suite: a full end-to-end install against live Fabric and VS Code, the Copilot runtime itself, builds with the real `powerbi-visuals-tools`, and the *behavioural* quality of prompts. Compatibility and limits: [3.11](#311-validation-compatibility-and-known-limitations).

## 3.11 Validation, compatibility and known limitations

The automated suite is described in [3.10](#310-quality--validation).

**Compatibility**

| Component | Supported or tested |
|---|---|
| Installer | Windows 10/11. The installer and the PowerShell helper scripts it writes require Windows with Windows PowerShell 5.1. The agent and skill files are Markdown and not Windows-specific. CI runs the suite on Windows with PowerShell 7 and with Windows PowerShell 5.1. |
| VS Code | 1.131.0 or later, with GitHub Copilot; agents in the Copilot runtime with Folder isolation |
| Copilot runtime | Qualified: 1.0.73 with VS Code 1.131.0; on another VS Code version HOST UNRECORDED, any other runtime version RECERTIFY |
| MCP extensions | Tool lists qualified with the Fabric MCP extension 1.9.0 and the Power BI modeling MCP extension 1.0.1 |
| Node.js | Required for the MCP launchers; 20.19 or later for custom visuals |
| Python (for `fab`) | 3.10–3.14 |
| Git | 2.28 or later for the PBIVIZ repository |
| Custom visual toolchain | Project-local `powerbi-visuals-tools` (tested with 7.2.1) |
| Remotes for custom visuals | Azure DevOps and GitHub (the GitHub route is not verified end to end) |
| Power BI Desktop | Tested with 2.158 |

**Pending acceptance** (not yet verified; not claimed):
- folder trust onboarding on a clean machine profile;
- the installed product in a new Copilot session: the Master and Team Leads as roots, `APPROVE FAW-<n>` continued end to end, a live consent cancellation;
- the Power BI approval request naming the bound model;
- report rendering observed in the Fabric service;
- qualification of the optional Fabric Data Warehouse MCP server.

**Known limitations**

- Only what the compatibility table above states is supported or tested; anything else, including features that depend on live services or Power BI hosts, is not claimed as validated.
- The governance hook is defence in depth, **not a security boundary**: a hook timeout fails open; commands built at run time, other interpreters and deeper wrappers are not recognised; local session records and ledgers are not cryptographic ([2.5](#25-approvals-authorization-and-governance)). Its shell rules decide by what a command names, not by what it does: some read-only shell commands are refused for every agent (for example one that names a protected path together with a write verb), and a Team Lead's shell write is refused unless its target is a literal absolute path. A refusal is final; read those files with the file tools.
- Worktree isolation is not supported ([3.3](#33-supported-runtime-and-portability)).
- Setup verifies that the governance hook's registered commands run and decide on this machine by running them directly; whether the Copilot Agent Host invokes them is observed only in a real Copilot session.
- Setup refuses junctions, symbolic links and other redirections inside the workspace for every file it writes, backs up, restores or removes, as well as any reparse point whose tag is unknown or cannot be read; the workspace root itself is your choice. Cloud-sync placeholders, such as OneDrive Files On-Demand, are accepted when their reparse tag identifies them, but installing, upgrading or repairing a workspace inside a OneDrive-synced folder has not been tested. This is not an operating-system sandbox: a folder that another process swaps between the check and the write is not detected.
- Windows offers no multi-file transaction: a rollback stopped by a locked file or a closed window is reported by Installer Health and finished by running it again, guided by its recovery record ([1.7](#17-installer-health-repair-and-rollback)).
- Fabric MCP tools are item-generic: an exact grant cannot restrict a write to one item type or workspace ([3.5](#35-agent--tools--skills-matrix)).
- A configured MCP server is not a callable one: `.mcp.json` loads only for a trusted folder, and sign-in happens in the session.
- Fabric IQ and Project Osmos availability depends on your Fabric environment, permissions and required configuration; MCP integrations that access your Fabric data need the matching environment configuration and permissions ([2.4](#24-optional-clis-and-mcp-servers--what-each-unlocks)).
- The installer can configure the Fabric IQ and Fabric Data Warehouse MCP servers, but it cannot sign in to them or confirm that their tools work. Microsoft documents the Fabric IQ client setup for GitHub Copilot CLI, not for VS Code.
- Agent *behaviour* is prompt-driven: a dispatched agent can occasionally return nothing, and its parent re-dispatches it once.
- Custom visual release builds are Windows-only.
- Release build isolation is **not** an operating-system sandbox: the visual's toolchain runs with your rights ([SECURITY.md](SECURITY.md)).
- G4 is a static check of a visual's own files and does not analyse `node_modules` ([2.9](#29-versioning-custom-visuals--three-levels)).
- Lint, unit and review results are recorded as the Tester and Reviewer report them; the helper does not re-run tests or authenticate reviewers.
- `pbiviz start` and development `pbiviz package` runs outside the helper may regenerate the developer certificate in your profile, as the SDK intends.
- A file-imported custom visual lives inside each report: re-import it in every report that uses it after a release.
- Windows PowerShell 5.1 cannot list or delete paths longer than 260 characters in mirrored business repositories; use PowerShell 7 or VS Code there.
- Behind TLS-inspection proxies, Tabular Editor 2 and `pbi-tools` may need a manual download ([1.8](#18-troubleshooting)).
- Optional tools the installer downloads directly (`gh`, `sqlcmd`, Tabular Editor 2, `pbi-tools`, and Python when winget cannot install it) are accepted over HTTPS only. The publisher's SHA-256 file is checked when the release has one, and a signed executable needs a valid Authenticode signature. A release without a checksum file and an unsigned executable are accepted on that HTTPS origin and a basic file check alone. Certificate revocation is not checked, so that downloads work behind TLS-inspection proxies: the certificate chain is validated, a revoked certificate is not detected. Where your policy requires more, install the tool yourself.
- Skills that are new upstream reach the agents' role lists only through a new release of Fabric Agentic Workspace ([3.7](#37-skills--where-they-come-from)).
- *Prep data for AI* content (AI instructions, AI data schema, verified answers) is drafted for you to apply in Power BI, never written by the agents; a model's `Copilot/` folder is left untouched.
- *Prep data for AI* and the Fabric Data Warehouse MCP server are preview features; the facts in the house skills carry the date they were read.
- Optional tools install only on a typed `Y`/`YES` ([1.1](#11-before-you-start--checklist)), so an unattended run installs nothing and no switch pre-approves installs.
- The suite starts PowerShell child processes and uses Git; where endpoint policy blocks either, the affected test files fail. Run the tests from an ordinary terminal.

Found a problem? [Open an issue](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/issues).

## 3.12 Disclaimer

This is a **personal and community project**, not an official Microsoft product and not affiliated with Microsoft; no guarantees of any kind.

**AI involvement:** I built this project with significant help from **GitHub Copilot**, from installer scripts and agent definitions to skills and documentation. I define the core ideas, make the design decisions and oversee the testing.

**Use with care:** review the code before running it, and do not use it in production without understanding what the scripts do.

**Third-party dependencies:** the two cloned repositories are independent open-source projects; this project has no control over their content or availability. See [3.7](#37-skills--where-they-come-from) for licensing.

I use this workspace regularly in my Fabric work, across local, live and hybrid workflows. The automated test suite covers the structure of the workspace, while agent *behaviour* is prompt-driven and something I keep refining through everyday use.

---

## Contributing

Feedback, ideas and improvements welcome — from typo fixes to new agent workflows to cross-platform support. See **[CONTRIBUTING.md](CONTRIBUTING.md)**.
[Report a bug](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/issues/new?template=bug_report.yml) · [Request a feature](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/issues/new?template=feature_request.yml) · [Open issues](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/issues)

## Files in this repository

| File | Purpose |
|---|---|
| `fabric-agentic-installer/Setup-FabricAgenticWorkspace.bat` | Double-click entry point — share this with your team |
| `fabric-agentic-installer/Setup-FabricAgenticWorkspace.ps1` | The full installer, with the embedded organization payload — same folder as the .bat |
| `CHANGELOG.md` | Version history |
| `CLI-FUNCTIONALITIES.md` | Per-CLI deep dive |
| `CONTRIBUTING.md` · `CODE_OF_CONDUCT.md` · `SECURITY.md` | Community and security |
| `tools/` | Maintainer tool that embeds one commit of the organization source, and the payload manifest it writes |
| `tests/` | Pester suite |
| `.github/` | CI workflow, issue templates and the maintainers' documentation tooling ([CONTRIBUTING](CONTRIBUTING.md)) |
| `assets/` | README diagrams, with their editable sources in `assets/diagram-source/` and `assets/agent-organisation-source/` |
| `LICENSE` · `THIRD_PARTY_NOTICES.md` | MIT licence; notices for the third-party skill repositories |

## License

MIT — see [LICENSE](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/blob/main/LICENSE).

## Third-party notices

Third-party skill repositories remain the property of their authors and are licensed separately. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
