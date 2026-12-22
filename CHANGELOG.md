# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [v0.10.0]

The organization now runs in the Copilot runtime in VS Code, generated on your machine from a commit-pinned source.

**Upgrading:** Re-run the v0.10.0 setup on the same folder. Setup checks the workspace before it changes anything. Your personal agents and skills stay as they are. If it lists organization files you changed or your own `.vscode/tasks.json`, answer its one question `Apply these changes? (y/N)`, or run with `-Repair`; your versions are copied to the backup set first. If it stops (exit code 3, or 4 for an ownership conflict), resolve what it names, for example a server entry or a personal agent that uses an official name. Then close VS Code, trust the workspace root with the command setup prints, and start a new Copilot session at the root with Folder isolation and select **000 - Fabric Workspace Master** or a Team Lead.

### Added

- Support for the Copilot runtime in VS Code with Folder isolation; qualified with Copilot runtime 1.0.73 and VS Code 1.131.0. **QUALIFIED** needs both the runtime and its VS Code host on record; a qualified runtime on another VS Code version reports **HOST UNRECORDED**, another runtime version **RECERTIFY**, and no runtime or an ambiguous set of builds **RUNTIME UNKNOWN**.
- The organization is reproduced from an embedded payload of 152 files, pinned to one commit of the organization source and verified before anything is written; the 54 agents are generated on your machine and must pass the organization's validator.
- Native MCP configuration in the workspace-root `.mcp.json`, with exact tool grants per agent: Microsoft Learn, a read-only Fabric MCP instance for the Team Leads and read-only specialists, and one `pbiviz-<key>` server per PBIVIZ project you list.
- Copilot runtime folder trust onboarding through the documented `trustedFolders` setting: the owner tool adds exactly the workspace root after you type `YES`, keeps your other settings and comments, and needs no Node.js. While VS Code or a Copilot CLI session runs, setup defers the step, closes nothing and prints the command to finish it.
- Governance hook in enforce mode: root identity, routes, protected paths, Lead write guard and authorization gate. It is defence in depth, not a security boundary.
- Governance activation through a validated candidate: the organization is validated with the new binding before it replaces the active one in one step, and an interruption leaves the previous binding in place. Setup then runs the registered commands directly and records the result; this is not proof that the Copilot Agent Host invokes them.
- Approval on demand: the root collects every operation that needs approval into one request; you answer `APPROVE FAW-<n>` or `REJECT FAW-<n>`. Literal `APPROVED:<ACTION>:<target>` tokens still work.
- Optional `OWNER AUTHORIZATION` block for a campaign authorized in advance, limited to items the run creates in one container; `REVOKE <label>` or `REVOKE ALL` ends it.
- Power BI approvals are bound to the model of the named connection. Fabric MCP's own consent prompts stay separate; a cancelled prompt returns `NEEDS APPROVAL`, never a route change.
- Engineering windows (`Install-GovernanceHooks.ps1 -EngineeringHours <n>` or `-EngineeringSession`) for maintenance with the default agent.
- `Test-HookCandidate.ps1` checks a changed copy of the governance hook (it must parse and decide six allow and deny cases; `-Full` also runs the hook test suite on a temporary copy of the workspace) before it replaces the live hook.
- Adaptive routes (DIRECT, FAST PATH, TEAM, CROSS-TEAM, DESIGNED, QA) with bounded delegation and a model class per role.
- Installer Health in three parts (integrity, governance and runtime readiness, integrations) with one status: READY, READY WITH WARNING, READY AFTER RESTART, HOST UNRECORDED, RECERTIFY, RUNTIME UNKNOWN, ACTION REQUIRED, NOT VERIFIED or NOT READY. `-VerifyRoot <workspace>` checks a workspace read-only, `-Full` also runs the seven organization test suites and counts each result by kind (only PASS is a pass; the MCP integration suite is reported as a missing prerequisite when the Fabric MCP or Power BI modeling extension is absent), and `-Json` prints every outcome, including a missing or v0.9.0 manifest, as one JSON document. Health also lists the steps the last run did not do. It evaluates each MCP binding the organization manages from the current content of `.mcp.json` (valid, absent, malformed, a different entry, or STALE against the last environment detection), so a change is seen even when the file's timestamp did not change; an unexpected error with `-Json` is still one JSON document. Release qualification (QUALIFIED, NOT QUALIFIED or NOT VERIFIED) compares the workspace with the release the installer carries and counts only what it checked: each official file is unchanged, modified, missing or unverified (present but recorded by no installation), and files added inside a house-skill folder and house-skill folders it cannot read are counted apart; the organization's own record is reported apart from it. Exit codes: 0 ready, 1 not ready or not verified, 2 no readable manifest, 3 verified but not ready to use.
- A protected backup of every file a run changes, `-Rollback <workspace>` (optionally `-BackupId <id>`) and `-Repair`; an interrupted run is completed by the next one. Rollback verifies the whole backup set before it changes anything, refuses a set that belongs to another workspace, and records every operation as it goes; a rollback stopped by a locked file or a closed window is reported as NOT READY by Installer Health, also when the installed manifest is gone, and finished by running it again on the same backup set (another set is refused until then). A rollback is reported completed only after every restored and removed file is checked. Backup sets record a digest of their inventory, so a removed, added or edited entry is refused.
- One installation or rollback at a time per workspace; a second run stops with exit code 3.
- Personal agents in `.github/agents/` and personal skills in `.github/skills/` are preserved byte for byte by setup, upgrade, repair, regeneration and rollback. They are not counted among the 54 agents and 11 house skills, not committed by setup and not governed. A personal agent or skill that uses an official name, a file at an official agent path that setup did not generate, and a file at an official house-skill path in a folder no installation or organization record knows stop setup (exit code 4) until you rename or move them; setup never overwrites, moves or deletes them. A file you add inside an official house-skill folder also stops setup (exit code 4, `ADDED`) until you move it into a personal skill folder or remove it; it is never deleted, moved or adopted.
- The organization records each house-skill file. A file added to a house-skill folder is named by the session status report (`skills EXTRA <skill>/<path>`, NOT READY), by `Build-AgentOrganization.ps1 -Check` (`EXTRA skill <skill>/<file>`) and by the validator (`SKILL-OFFICIAL-UNRECORDED-FILE`), and a regeneration refuses it until you move it into a personal skill folder or adopt it with `-AdoptHouseSkillFiles`.
- Running setup again on a moved or copied workspace repairs it: the governance hook is rewritten for the new folder once the organization passes validation.
- Setup preflight, right after the Step 1 questions and before anything is installed, cloned or written: it verifies the payload, refuses managed folders that are junctions, symbolic links or other redirections, stops on a house-skill folder it cannot read completely (`UNREADABLE`, exit code 4) instead of treating its content as absent, checks MCP ownership, separates your personal agents and skills from the organization's, and asks one decision about your files. When it stops (exit code 3, or 4 for an ownership conflict), nothing was changed, or the earlier changes of that run are listed.

### Changed

- Steps 6–8 are now *Writing Organization Sources*, *Generating the Agent Organization* and *Configuration, Governance and Trust*. The Fabric IQ and Data Warehouse questions moved to Step 7 and write to `.mcp.json`.
- VS Code 1.131.0 or later is required. Node.js is also used by the MCP launchers.
- Organization tools and the governance hook run with `-ExecutionPolicy RemoteSigned`; only the `.bat` launcher starts setup with a one-process `Bypass`. The README describes how to run setup with `RemoteSigned` instead.
- On upgrade and re-run, organization files you changed are replaced only with your consent (`Apply these changes? (y/N)` or `-Repair`), after your copy is saved in the run's verified backup set and named in the console, the installed manifest and `tool-status.json`. If you decline, a changed agent or house skill, or any change during an upgrade, stops setup before anything changes; on a re-run of the same release other changed files stay as they are and Installer Health reports NOT READY. Only entries setup wrote move from `.vscode/mcp.json` to `.mcp.json`. A file that looks damaged (empty, NUL bytes, invalid UTF-8) is repaired without a question only when an earlier installation recorded it, or, for an agent file, when it carries the `GENERATED` header or a provenance record; otherwise it is treated as yours.
- `.mcp.json`, `.vscode/mcp.json` and `.vscode/settings.json` are read as JSONC and changed in place: comments, order and your values are kept. A file that cannot be read safely is never rewritten. `.vscode/tasks.json` is written only when absent or still the file setup wrote.
- Setup refuses junctions, symbolic links, other redirections and any reparse point whose tag is unknown or cannot be read, inside the workspace, for every file it writes, backs up, restores or removes. Only cloud-sync placeholders, such as OneDrive Files On-Demand, identified by their reparse tag are accepted.
- The installed manifest uses schema 2; Installer Health reports a v0.9.0 manifest as NOT VERIFIED until you run the v0.10.0 setup.
- House skills load natively from `.github/skills/`; agents read the vendor catalogs by their original paths.
- The `fabric-ai-readiness` skill is used by agents 010, 011 (Model Architecture, for its read-only review), 015 and 016.
- The default Copilot agent is blocked in the workspace outside an engineering window.
- The governance hook, the authorization gate and the session status read the Copilot session event log through one shared reader that lets the runtime keep appending to it, with bounded retries. This removes a cause of contention on Windows that could stop the runtime from saving session events. It does not address every possible runtime error. The hook denies when the reader is missing.
- The governance hook resolves every file a tool or a recognised shell command would write (relative paths, links, shares and alternate path forms) before it decides, and refuses what it cannot resolve. Team Leads get the same write decision for shell commands as for file tools. Known limitation: some read-only shell commands are refused because of what they name, for example a protected path together with a write verb; read such files with the file tools instead.
- An update leaves the house skills exactly as the release ships them: a house-skill file an earlier setup installed and this release no longer ships is removed after a backup (with your consent if you changed it), and files the organization's earlier record does not hold are recorded only after setup checks that the whole folder equals the release.
- Regenerating the agent organization is recoverable: a regeneration cut off midway is detected by the status report and the validator and is finished or restored by the next regeneration or `Build-AgentOrganization.ps1 -Recover`.
- The setup commit contains only the files this run created, updated or retired, in a new repository as in an existing one; v0.9.0 committed every file in a new repository's folder. Your other files, personal agents and skills, and organization files you kept changed are never included. A `.gitignore` or `.gitattributes` that existed before the run is left out and named unless its earlier content was already committed (in a new repository it never is); one setup created is committed. A file you already staged skips the commit and leaves your index as it was, an installation that is not qualified is not committed, and a Git failure is reported as a failure, never as already current.
- Power BI project ignore rules: only `**/.pbi/localSettings.json`, `**/.pbi/cache.abf` and `*.pbicache` are ignored, so `editorSettings.json` and `unappliedChanges.json` stay visible to Git. The broad `.pbi/` rule an earlier setup wrote under `# Fabric local cache` is replaced; a `.pbi/` rule you wrote is kept and reported.

### Fixed

- An existing but empty `.gitignore` now receives the organization's rules.

### Removed

- Support for the Legacy Local Harness, the earlier local Agent Mode of VS Code Chat.
- The embedded agent manifest, `schema/agent-manifest.schema.json`, the v0.9.0 agent generator and knowledge catalog.
- `guardrail-status.json` (deleted on upgrade when setup wrote it).
- The `.vscode/mcp.json` writer, the user-settings offer and saved-workspace patching for `chat.agentSkillsLocations` and nested dispatch; values an earlier release wrote are kept and reported as unused.
- Tool-set aliases and handoffs in agent files.
- The Manifest, Hierarchy, Tools, Tools.LeastPrivilege, Generated and SkillMap test suites.

## [v0.9.0] - 2026-11-24

Safer setup, controlled agent work, and clearer tool status.

**Upgrading:** Re-run the installer in your existing workspace. Optional installs require `Y` or `YES`; no answer installs nothing. PBIVIZ promotion requires the current remote Prod revision when a remote is configured.

### Added

- `Test-PipelineDefinition.ps1`: read-only pipeline checks that return `PASS`, `UNCHECKED` or `BLOCKED`.
- Pipeline agent (036) safeguards: approval before deployment; wrong item types are `BLOCKED`, dynamic references `UNCHECKED`.
- `fabric-housekeeping` and `0 - Team of Agents Local Files/`: session-separated work and approval-gated quarantine or purge.
- `fabric-ai-readiness`: semantic-model preparation for Copilot and Fabric data agents, with human-only settings clearly separated.
- SQL permission classes `S0`–`S4` in `fabric-cli-policy`, including specific approvals for data and schema changes.
- Optional Fabric IQ and Data Warehouse MCP configuration in VS Code: explicit consent, endpoint-only entries, item-scoped Warehouse by default.
- `-StopAfterStep1` to stop after setup questions, before installation or file generation.
- Communication Writer skill, completion hook and documentation gate for maintainers; policy edits require recorded owner approval.

### Changed

- Optional Fabric CLI, Python, Azure CLI and MCP-extension installs now require an explicit Yes; detection leaves your PATH untouched.
- Upstream skill refreshes keep the last compatible revision when required skills move or disappear.
- Session status distinguishes MCP configuration, sign-in and successful calls, and reports actual skill refresh dates.
- Warehouse agents discover executable SQL tools from the server; `sqlcmd -G` remains the preferred SQL route.
- Project Osmos files under `.dataprojects/` survive refreshes; shareable files within Power BI `.pbi/` folders remain visible to Git.
- Fabric pipeline guidance and templates now follow published activity names and safer deployment steps.
- README diagrams rebuilt from editable HTML; Microsoft Learn MCP remains automatic when configuration is safe to update.

### Fixed

- Unanswered prompts no longer trigger optional installs or cause the workspace-name question to repeat forever.
- Launcher and installer now report failures, skipped steps and Git ownership errors accurately.
- Incorrect SQL endpoint refresh activity and unsupported pipeline templates corrected or removed.
- PBIVIZ promotion refuses stale or unverifiable production targets.
- Per-session status snapshots stop concurrent sessions overwriting each other's records.
- Agent text encoding, Master instructions and tool-routing descriptions corrected.

### Removed

- The inline installation-demo GIF.

## [v0.8.0] - 2026-11-16

Introduces end-to-end Power BI custom visual development, from planning and implementation to testing, packaging and controlled release. The organisation expands to 54 agents across eight teams.

### Added

- **PBIVIZ Development Team (080–086):** seven specialised agents and six skills covering visual planning, development, testing, review, maintenance and ALM.
- **Optional PBIVIZ environment:** a dedicated development folder with an independent local Git repository, integrated into the existing workspace.
- **Three-level ALM:** local versioning (Level 1), remote collaboration (Level 2) and selective DEV/TEST/PROD promotion (Level 3), with release manifests, integrity verification, provenance and approval gates.
- **Custom visual build and release tooling:** project-local SDK packaging, build evidence, dependency validation and controlled release archives.
- **Microsoft Learn MCP integration:** added without replacing existing MCP configuration.
- **Guidance for newer upstream skills:** Project Osmos routing with approval tokens, staged semantic-model organisation and Prep data for AI readiness, OneLake catalog audit and curation modes, Database Hub, capacity, governance policies, FabricIQ and Ontology.
- **PBIR edit policy** in the CLI-policy skill, and report QA through `pbir desktop` that stops when the target Desktop instance has unsaved changes.
- **Skill map regression suite** (`tests/SkillMap.Tests.ps1`) with a committed skill-catalogue snapshot and an agent identity baseline.
- Detect-only recording of Microsoft's `powerbi-report-author` CLI; it is never offered or installed.

### Changed

- Custom visual SDK development is assigned to the PBIVIZ team; the Reporting team continues to own in-report visuals and report integration.
- Agent workflows include review-finding carry-forward, improved release validation and explicit approval requirements.
- Keyword-matched upstream skills are listed as reference only, with narrower keywords and out-of-scope skills excluded; every agent states that skills inform but never authorise.
- The generated `.gitignore` excludes `.dataprojects/` (Project Osmos authentication and routing files).
- Documentation separates skills that are discovered, registered, pinned or suggested from tools that are installed, configured or actually called.

### Fixed

- Improved Azure CLI detection to avoid unnecessary installation attempts.
- Hardened custom visual builds against certificate side effects, unintended dependency downloads, concurrent-build conflicts and incomplete certificate verification.
- Corrected release integrity validation for archive-only promotions and PowerShell 5.1 promotion-gate output.
- Documented safe reconciliation of rejected TEST candidates.
- Updated skill references renamed or retired upstream (`onelake-catalog-govern-cli`, `fabriciq-ontology-cli`, `standardize-naming-conventions`).
- Skill resolution no longer substitutes a similarly named skill; only verified renames are followed, and unresolved references are reported.

## [v0.7.3] - 2026-10-21

A maintenance release for installation reliability; agents, skills and orchestration are unchanged.

### Added

- `BusinessRepo.Tests.ps1` and `PythonDetection.Tests.ps1` regression suites.

### Changed

- Python selection prefers versions supported by the Fabric CLI (3.10–3.14) and explains incompatible installations.
- The installer warns when mirrored paths exceed the Windows path limit and recommends PowerShell 7 or VS Code for those folders.

### Fixed

- **Long paths in business repositories:** each mirror sets `core.longpaths=true` in its own configuration, so deeply nested Fabric items can be mirrored without changing global Git settings.
- **Branch mirroring:** `origin/HEAD` is no longer treated as a branch, and failed worktree operations show Git's own error.
- **Python detection:** existing installations are found through PATH, the Windows registry (PEP 514) and common folders; winget times out after four minutes and falls back to the python.org installer.

[Changes since v0.7.2](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/compare/v0.7.2...7d3cd7e699c9626806715875d61a4448dd1dce9d)

## [v0.7.2] - 2026-10-14

The agent team now works however the workspace folder is opened — *File > Open Folder*, *Add Folder to Workspace* or any saved `.code-workspace`.

### Added

- **User-level enablement (Step 8, default Yes):** the nested-dispatch flag and the workspace-relative skill folders are added to the VS Code user `settings.json`, edited in place with comments, formatting and BOM preserved. Its effect is described in [README Step 8](https://github.com/SteCiu01/Fabric-Agentic-Workspace-One-Click-Setup/blob/v0.7.2/README.md#step-8-of-9--writing-configuration-files) of that release.
- **Status reporting** of the settings scope in effect, and a `GENERATED` timestamp so an outdated status block is never presented as current.
- The Master can add the setting to the open workspace file after `APPROVED:EDIT:<file>`.

### Changed

- Patching individual saved workspace files is now the fallback when the user-level option is declined.

## [v0.7.1] - 2026-10-05

A hardening release from two external reviews and a full internal pass; no new capabilities.

### Changed

- One vendor-refresh policy with explicit stop conditions, run only by 071; business repositories are never touched.
- Dispatch rules for a single shared terminal: retries never repeat writes, and parallel work requires independent artifacts.
- The Architect's PLAN and QA's VERDICT travel in a WORK RESULT `payload:` field.
- Report skills realigned to Microsoft's `powerbi-report-cli`, with `pbir` as the preferred tool.
- New `SessionStatus.Tests.ps1` and `UpdateSafety.Tests.ps1` suites.

### Fixed

- Saved `.code-workspace` files missing the window-scoped settings are detected and can be patched.
- Step 1 accepts `y`/`n` and full paths instead of crashing.
- Vendor refresh verifies the repository root and `origin`, never resets after a failed stash and reports its result accurately.
- Session workspace and JSONC settings are merged instead of rebuilt or discarded.
- Safer portable installs, winget downloads and purging of obsolete installer files.
- The Master is granted the modeling MCP connection tools and resolves workspace and item GUIDs before connecting.
- Embedded skills corrected against Microsoft documentation (pipeline variables, `compatibilityLevel`, Direct Lake modes, Warehouse fallbacks, `executeQueries` limits).
- More precise tool identity (`fab`; Tabular Editor 2, TE3 and `te`) and time-bounded status probes.

## [v0.7.0] - 2026-09-13

Makes the 47-agent organisation work as a team. Verified end to end in a real workspace, including a live semantic model publish and an approval-gated destructive action.

### Added

- **Specialist agents:** each agent carries knowledge, playbook, validation, tool-ladder and avoid sections; skill paths are resolved at install time and new upstream skills attach by keyword.
- **Native skill registration** of both cloned skill repositories in `chat.agentSkillsLocations`.
- **Team protocol:** Simple, Designed (Architect PLAN, QA VERDICT) and Blocked loops with a shared WORK ORDER / WORK RESULT contract; the WORK RESULT is the mandatory final message.
- **Approval tokens:** deleting or dropping anything requires a literal `APPROVED:<ACTION>:<artifact>` token.
- **`Get-SessionStatus.ps1`:** one deterministic startup check of skills, settings, identity, tools and MCP servers.
- **Master-owned live-model connection** passed to the teams, with a REST fallback.
- Routing for documents built from Fabric data (060) and a capability-maintenance handoff button.

### Changed

- Lean startup without menus, tier-aware agent contracts, and a skill catalog aligned to Microsoft's restructured skills.

### Fixed

- Vendor skill refresh no longer stops silently before reaching upstream.
- The installer configures nested delegation, so Team Lead → Worker dispatch works out of the box.
- Step 9 reports the commit result accurately; the `fabric-cli-policy` skill name is corrected.

## [v0.6.2] - 2026-07-25

### Added

- **Self-pruning updates:** files a previous version shipped but the current one no longer ships are removed through a strict `installed-manifest.json` difference; user files, Fabric folders and business clones are never touched.
- **Opt-in pull** for existing business clones, fast-forwarding only clean, strictly-behind branches.
- README section on keeping the workspace up to date.

### Changed

- Vendor skill repositories are force-refreshed to upstream on every run, with local edits stashed first.
- The self-test accepts user-authored agents.

## [v0.6.1] - 2026-07-20

### Added

- **Manifest JSON Schema** (`schema/agent-manifest.schema.json`) with `tools` required per agent.
- **Pester test suite and CI** for manifest integrity, hierarchy, least-privilege tools and version consistency.
- **Installer self-test and integrity manifest** (`guardrail-status.json`, SHA-256 `installed-manifest.json`).
- Repository `.gitignore`.

### Changed

- **Least-privilege tools:** every agent declares an explicit minimum `tools` set; the default is read-only.

## [v0.6.0] - 2026-07-15

### Added

- **47-agent organisation:** a Master coordinator, two executive reviewers, seven Team Leads and 37 delegated workers on a stable three-digit dropdown scheme.
- **Capability Maintenance team** for vendor refresh, skill coverage, tool detection and approved installs.
- **Cross-domain governance:** a Solution Architect, Integration QA and one writer per artifact.
- **Optional GitHub/Azure DevOps onboarding** recorded in the machine-local `repository-map.local.json` and opened as a multi-root workspace.

### Changed

- The Master is a strict coordinator and never edits an artifact itself.
- MCP availability is verified rather than assumed, with REST/CLI fallbacks.
- Tabular Editor 2 and `pbi-tools` print a portable download link on locked-down networks.
- Tool update review shows `Current` / `Update` / `Unverified` per installed CLI.
- Ownership-scoped commits, transactional portable installs, publisher-verified downloads and isolated business clones (no stored PAT, excluded from outer commits).

### Fixed

- **Agents can use the MCP servers:** the generator grants `powerbi-modeling-mcp/*` or `Fabric MCP/*` to the 27 agents that need them.

## [v0.5.1-pre-release] - 2026-07-13

### Added

- **Optional tool update check** — a single `Check for updates? (y/N)` gate looks up the latest versions of installed managed tools and offers per-tool upgrades; best-effort and silently skipped when blocked/offline.

### Changed

- **Install-failure messages point to the README** — locked-down specialist-CLI failures reference the README recovery section and its ready-to-paste agent prompt.

### Fixed

- **More robust locked-down downloads** — the winget-download path enforces a timeout, the direct-download fallback forces TLS 1.2, and a dead Tabular Editor URL was removed.

## [v0.5.0-pre-release] - 2026-07-13

### Added

- **Agent → tools → skills optimization** — every agent has a bounded purpose, a minimum tool set, and loads only the skills its subtask needs.
- **Canonical tool inventory `tool-status.json`** — the installer detects each tool by its real command names/aliases and records `found`/`version`/`path`/etc.; agents read it before invoking any CLI and degrade gracefully when a tool is absent.
- **Per-specialist-tool opt-in install** — `pbir`, Tabular Editor CLI, `pbi-tools`, `sqlcmd`, `gh`, `az devops` follow detect → explain → ask Y/N → best-effort install; core tools keep their auto behaviour.
- **Skills Maintainer refreshes the tool inventory** — re-detects installed tools live and rewrites `tool-status.json` (detect-only, never installs).
- **New agent: Fabric DevOps** — ALM/DevOps coordination (Git integration, deployment pipelines, PRs/CI-CD); not an artifact-authoring agent.
- **README matrix + CLI-FUNCTIONALITIES Part II** — agent → tools → skills tables plus a provider-sourced chapter per specialist CLI.

### Changed

- **Narrow MCP ownership** — Fabric MCP with the live-read/DevOps agents, Power BI MCP with the semantic-model agents; gated on `tool-status.json`.
- **Master routes by topic, not tool availability** — a missing tool never changes the correct specialist.

## [v0.4.0-pre-release] - 2026-06-19

### Added

- **Three ways of working documented** — full local, full live (REST `updateDefinition` + MCP) and hybrid; all safe because the DevOps commit captures workspace state regardless of edit mechanism.
- **MCP server auto-install** — detects the two MCP extensions via `code --list-extensions` and installs any missing (non-blocking; only needed for live/hybrid modes).

### Changed

- **Working-modes guidance** — startup and the working-flow reference explain the three modes and hybrid drift discipline.

### Fixed

- **Hardened `fab`/`az`/MCP installs** — more reliable PATH refresh and idempotent re-runs on locked-down machines.

## [v0.3.0-pre-release] - 2026-06-17

### Changed

- **fabric-pipelines skill — battle-tested practices** — added production-generalised notes on `RefreshSQLEndpoint` semantics, Direct Lake freshness, endpoint-vs-item ids, Variable Library promotion and a pipeline-audit checklist (no proprietary data).

## [v0.2.0-pre-release] - 2026-06-15

### Added

- **House modelling decisions** in the fabric-tmdl skill (storage mode, measure home, folder taxonomy, naming, hygiene).
- **Provenance & licensing notes** across the custom skills — independent works; data-goblin's GPL-3.0 repo used only as a local reference.
- **fabric-pipelines refreshed against Microsoft docs** — added the `RefreshMaterializedLakeView` and `Approval` activities.

### Changed

- **Real freshness signals** — git commit dates for cloned repos, on-disk time for custom skills (no faked dates).
- **Resilient skill discovery** — skills found dynamically by keyword, surviving upstream folder renames.
- **Per-request routing** — the Master recommends the best specialist for free-text requests.
- **Explicit skill precedence** — custom fabric-tmdl wins on house style, data-goblin wins on TMDL/DAX correctness.

## [v0.1.0-pre-release] - 2026-05-04

### Added

- **One-click Windows setup** (`.bat` + `.ps1`) — interactive folder choice, multi-workspace scaffolding, idempotent re-runs.
- **Initial agent set** — Master + Skills Maintainer, Semantic Model, Data Engineer, Admin, App Dev, Reports and Pipelines specialists.
- **Custom embedded skills** — fabric-tmdl, fabric-pipelines and fabric-cli-policy.
- **Cloned skill sources** — microsoft/skills-for-fabric and data-goblin/power-bi-agentic-development.
- **CLI standardisation** — `fab`-first with `az` fallback, optional resilient CLI install, and the CLI-FUNCTIONALITIES.md deep dive.
- **Workspace scaffolding** — `.github/` structure, Copilot instructions, `AGENTS.md`, VS Code settings/tasks, Git init and prerequisite checks.

### Known limitations

- Windows-only setup; no automated tests yet; the pipeline skill is manually maintained; depends on open-source repos; the Fabric extension is installed separately (the installer checks and warns).
