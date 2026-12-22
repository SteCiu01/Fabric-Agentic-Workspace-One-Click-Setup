# Test suite

These [Pester](https://pester.dev) tests check the installer
(`fabric-agentic-installer/Setup-FabricAgenticWorkspace.ps1`): the organization payload embedded
in it, what it provisions, migrates, repairs and rolls back, its questions and consent rules, the
helpers it ships and the documents of this repository. They run offline and install nothing.

- [Run the tests](#run-the-tests)
- [Test files](#test-files)
- [How the tests start the installer](#how-the-tests-start-the-installer)
- [The organization suites](#the-organization-suites)
- [Retired suites](#retired-suites)
- [Shared helpers and fixtures](#shared-helpers-and-fixtures)
- [Add a regression test](#add-a-regression-test)
- [What these tests do not cover](#what-these-tests-do-not-cover)

## Run the tests

**Locally, one file per process.** Run each test file in its own Windows PowerShell 5.1
process, from the repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "Import-Module Pester; Invoke-Pester -Path '.\tests\Payload.Tests.ps1' -Output Detailed"
```

**The whole folder in PowerShell 7**, as the first CI job does:

```powershell
pwsh -NoProfile -Command "Import-Module Pester -MinimumVersion 5.5.0; Invoke-Pester -Path '.\tests' -Output Detailed"
```

PowerShell 7 may not be installed on your machine; the per-file Windows PowerShell 5.1 runs above
and `Run-Tests.bat` need only Windows PowerShell.

`Run-Tests.bat` in this folder runs every test file in its own Windows PowerShell 5.1 process
(`-ExecutionPolicy RemoteSigned`), as the second CI job does. It ends with `RESULT: PASSED - no test failed ...`, or
`RESULT: FAILED` when a test failed or a run did not start, and its exit code is 0 only when no
test in any file failed.

**One test or one group**, by a name filter:

```powershell
$cfg = New-PesterConfiguration
$cfg.Run.Path = '.\tests\PBIVIZ.Alm.Tests.ps1'
$cfg.Filter.FullName = 'Build isolation*'     # any Describe or It name, wildcards allowed
$cfg.Output.Verbosity = 'Detailed'
Invoke-Pester -Configuration $cfg
```

Expect no failed test. `PBIVIZ.Alm.Tests.ps1` is the longest file.

### Requirements

- Windows PowerShell 5.1 (the installer's runtime) or PowerShell 7; Pester 5 (CI installs 5.5.0
  or later).
- Git 2.28 or later. Several files create repositories under TEMP.
- **The full Git history.** The upgrade tests in `Lifecycle.Tests.ps1` provision the output of the
  actual v0.9.0 installer from its commit. Without that commit, the test *Mandatory migration
  coverage* fails, so the upgrade cases are never skipped silently. Set `FAW_ALLOW_MISSING_V090=1`
  only to waive that coverage on purpose for one run.
- Node.js on PATH for the PBIVIZ build tests (the stand-in CLI is a Node script).
- No administrator rights, no network and no real remote. What a test creates, it creates under
  TEMP and removes afterwards.
- PowerShell must be able to start `powershell.exe` and Git must accept repositories it creates
  under TEMP. Where endpoint policy blocks either, the tests that need it fail for that reason;
  run them from an ordinary terminal.

### Skipped tests

A test skips itself when its precondition is missing. Pester counts it as skipped, not failed.

- `Lifecycle.Tests.ps1`: the upgrade cases need the v0.9.0 commit in the local history; without it
  *Mandatory migration coverage* fails unless `FAW_ALLOW_MISSING_V090=1` waives it. The junction
  cases are skipped as environment-blocked where junctions cannot be created.
- `Consent.Tests.ps1`: the PowerShell 7 end-of-input case needs `pwsh`.
- `BusinessRepo.Tests.ps1`: the precondition case is skipped where Git already checks out paths
  beyond 260 characters without `core.longpaths`.
- `UpdateSafety.Tests.ps1`: cases that need real Git, or a repository under TEMP.
- `ReleaseQualification.Tests.ps1`: the OneDrive classification case, on a machine without a
  OneDrive folder that holds cloud files.

### Continuous integration

GitHub Actions (`.github/workflows/validate.yml`) runs on `windows-latest` with Pester 5.5.0 or
later, on every push and pull request that touches the installer, `tools/`, the tests, the
documents it lists or the maintainer tooling in `.github/`. It has two jobs: the whole folder in
PowerShell 7, and each test file in its own Windows PowerShell 5.1 process, as `Run-Tests.bat`
does. Both check out the full history (`fetch-depth: 0`) and publish the counts as a job summary.

## Test files

| File | What it guards |
|------|----------------|
| `Payload.Tests.ps1` | The embedded organization payload: it decodes to exactly the recorded bytes and hashes, agrees with `tools/payload-manifest.json`, embeds only allowlisted paths, does not depend on the installer's line endings, and a damaged payload stops the installer before it writes anything. |
| `Lifecycle.Tests.ps1` | The installed product on real files: clean install (54 agents generated and validated, native `.mcp.json`, governance hook after validation, schema-2 manifest last, honest readiness), preflight stops, re-run idempotency, Installer Health (never READY without Node.js; the complete inventory is checked against the embedded payload, a modified verification script is never run, `-Json`), mandatory migration coverage, upgrade from the real v0.9.0 output (stops without consent at the one decision, `-Repair` authorizes it), kept user edits, repair, an interrupted run resumed, governance interruptions at `binding-inspected`, `binding-candidate` (an abrupt end) and `validated` completed by the next run, rollback (recorded as completed in its rollback state), rollback prevalidation (a missing or corrupted later entry, duplicates), backup sets that record their workspace and whether their run completed, a rollback recovery record on a locked file, junction refusal by setup and rollback, your own `tasks.json` kept, a JSONC legacy MCP file kept byte for byte, a second run stopped by the lock, a damaged resume set replaced by a new one, a moved workspace repaired by running setup again, and backup sets and resume records trusted only inside the workspace. Ownership: personal agents and skills preserved byte for byte, listed and never counted, recorded, backed up or rolled back; collisions (an official name, an agent without a name, an orphan generated file, a personal skill with an official name, a file of yours at an official path) stop with exit code 4 and change nothing; a changed official agent or house skill stops without consent and is backed up and restored with `-Repair`; a missing official agent or house skill is restored; a recorded retired agent is removed after its backup; a second run changes no organization file. MCP readiness from the current `.mcp.json` content: valid, your own entry changed, a managed binding changed with the timestamp kept (STALE), malformed, removed, and a recorded-versus-current mismatch. The session event log reader and the ownership library are installed as this release ships them; without the reader the hook denies and Health reports NOT READY. `-Json` on an unexpected error. Backup inventory digest, a copy no entry lists, a set of another workspace, and an interrupted rollback completed on its own set while another set is refused, reported by Health without an installed manifest. |
| `ReleaseQualification.Tests.ps1` | Official house skills are checked against the release the installer carries, not against the organization's own record: a clean installation is QUALIFIED and Health reports the organization record apart; a file you add to a house-skill folder, or a junction inside one, stops setup with exit code 4 before any change and is kept; hidden and system files are ignored; files the organization's earlier record does not hold (also a record written before per-file tracking) are recorded only when the whole folder equals the release; a retired house-skill file is removed after a verified backup, and a changed one only with authorization; personal agents and skills stay byte-identical. A present generated file that no installation recorded is counted as unverified, never as unchanged; a house-skill folder that cannot be read completely stops setup (exit code 4) and is not qualified. Ownership before repair: a damaged file an installation recorded is repaired after a verified backup, while unrecorded empty, UTF-16 or NUL-byte files at official house-skill paths stop setup and stay as they are. Reparse points: cloud placeholder tags are accepted and other tags refused, a junction is refused, and an existing OneDrive file on the test machine is classified from its metadata only (skipped without OneDrive). The release check behind `-AdoptHouseSkillFiles` names each added, changed or missing file. |
| `Trust.Tests.ps1` | Copilot runtime folder trust: the trust state is read only (a sibling folder whose name is a prefix of the root does not count). Onboarding: already trusted, inherited through a parent, a malformed configuration, **DEFERRED** while a runtime runs with nothing started, the owner tool started once (a declined `YES` grants nothing), exit 7 recorded as deferred, a success without the exact entry not counted, no Node.js or qualification gate, a modified trust tool never started. Runtime qualification: QUALIFIED, COMPATIBLE, RECERTIFY, UNKNOWN (none found or ambiguous), and the running build decides. A VS Code installed outside the standard folders is found through the `code` command on PATH, and the owner tool refuses unsafe roots, reports with `-Check` and refuses redirected input, without a runtime or Node.js. Uses a private Copilot home only. |
| `Consent.Tests.ps1` | Only a typed Yes installs or updates software; an unanswered question does not. |
| `Step1Prompts.Tests.ps1` | The Step 1 folder questions handle every answer, and a prompt test cannot install anything. |
| `PythonDetection.Tests.ps1` | Python and the optional CLIs are detected without a hang or a needless reinstall. |
| `SetupHonesty.Tests.ps1` | The installer reports skipped steps, Git refusals and broken tools as what they are. |
| `UpdateSafety.Tests.ps1` | A re-run keeps what the user owns and removes only what setup shipped: `.vscode/settings.json` is merged in place with your comments and values kept, an unreadable one is left untouched, JSONC files are read leniently, and the Power BI ignore rules replace only the installer's broad `.pbi/` rule (checked with `git check-ignore` on representative paths), also in an empty `.gitignore`. The setup commit, with real Git, selects only the files setup installs (never business files, credentials or a name read as a glob) and commits the deletion of a retired managed file. It holds only what the run changed (never personal agents and skills or kept files), leaves out a `.gitignore` with uncommitted edits of yours, in a new repository leaves your pre-existing `.gitignore` and `.gitattributes` out of the first commit (checked in the committed tree) and commits the ones setup created, skips the commit when you already staged one of its files (your index unchanged), leaves a change you staged on another path staged and out of the commit, reports no changes, a refused commit (index restored) and an unqualified installation for what they are. |
| `BusinessRepo.Tests.ps1` | Business repository branches are mirrored as worktrees, also with paths beyond 260 characters. |
| `VendorClone.Tests.ps1` | Refreshing a vendor skill clone brings it to upstream and touches no other repository. |
| `SkillCompat.Tests.ps1` | An upstream change that breaks a skill path the agents read holds the whole catalog at a compatible commit; covers the installer preflight, the maintenance refresh and the shipped `Skill-Compat.ps1`. |
| `SessionStatus.Tests.ps1` | The shipped status script reports the workspace correctly and offline, including the honest MCP and trust lines. |
| `Tooling.Tests.ps1` | MCP and CLI rules: the optional Fabric IQ and Data Warehouse servers are detected by URL, added only on an explicit Yes as one entry inserted in place (never a duplicate endpoint), migrated from v0.9.0 only when positively identified, and granted to named agents only; SQL permission classes; the three Tabular Editor products stay separate; detect-only tools are never installed. |
| `AiReadiness.Tests.ps1` | The `fabric-ai-readiness` skill separates what agents change, draft and leave to a person, and only the semantic model team is routed to it. |
| `Housekeeping.Tests.ps1` | The working-files helper previews, moves and restores files without losing one; every safety rule has a negative control. |
| `Pipeline.Tests.ps1` | The offline pipeline check blocks unsafe definitions and never claims more than it checked; the `fabric-pipelines` skill shares its contract. |
| `PBIVIZ.Install.Tests.ps1` | The installer sets up the PBIVIZ folder and its Level 1 repository without damaging an existing folder or repository. |
| `PBIVIZ.Alm.Tests.ps1` | The adoption, promotion, release and build safeguards of the PBIVIZ Git helper. |
| `Version.Tests.ps1` | Version numbers, documents, quoted questions, switches and launchers agree with the installer; this file must name every test file. |
| `Neutrality.Tests.ps1` | No text file of the repository identifies a machine, tenant, person or organisation. |
| `DocReview.Tests.ps1` | The maintainer documentation hook records a review only when one took place, and the policy and legal documents hold the text their owner approved. |

The helpers the installer ships (`Pbiviz-Alm.ps1`, `Agent-Workspace.ps1`,
`Test-PipelineDefinition.ps1`, `Get-SessionStatus.ps1`, `Skill-Compat.ps1`) and the house skills
are organization files: the tests read them from the payload, so they test the bytes that ship.

## How the tests start the installer

Two kinds of test start the real installer as a child process. Neither can install anything.

- *Provisioning tests* use `Invoke-InstallerProvision`, which passes `-EmitAgentsTo <folder>`. The
  installer writes the payload, generates and validates the agents, writes `.mcp.json`, activates
  the governance hook and writes the manifest, with no prerequisite check, install, clone, trust
  grant, Git commit or VS Code launch. The child gets an empty extension folder and a private
  Copilot home under TEMP. Some tests then run `-VerifyRoot` on that output.
- *Prompt tests* (`Step1Prompts` and the Step 1 part of `PBIVIZ.Install`) use
  `Invoke-InstallerPromptCheck`, which passes `-StopAfterStep1`. Three safeguards apply:
  1. The installer exits **by itself** at the end of Step 1, before the prerequisite step.
  2. Before every launch the helper parses the script and **refuses to start it** unless
     everything reachable before that exit is on a short allow-list.
     `Step1Prompts.Tests.ps1` proves the refusal with unsafe variants of the script.
  3. Every optional install is behind a question that only a typed Yes passes, and the child's
     input is closed.

  The child also gets a throwaway `USERPROFILE` and a PATH with tripwire stand-ins for
  `winget`, `pip`, `python`, `code`, `git`, `npm` and other commands; the tests assert that none
  was called.

Never add a test that runs the installer without one of these switches. Other files load
installer functions in-process from the parsed script and start no installer.

## The organization suites

The organization ships seven suites of its own in `.github/agent-org/tests/`: organization,
governance hook, authorization, folder trust, housekeeping classifier, MCP integrations and
pipeline validator.
They are not part of this folder. Run them from an installed workspace:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<folder>\Setup-FabricAgenticWorkspace.ps1" -VerifyRoot "<workspace>" -Full
```

They are local simulations with synthetic fixtures, not runtime qualification: they do not show
that a Copilot session behaves the same way.

## Retired suites

v0.10.0 retired `Manifest`, `Hierarchy`, `Tools`, `Tools.LeastPrivilege`, `Generated` and
`SkillMap`. They tested the embedded agent manifest and the generator of v0.9.0, which no longer
exist; `schema/` and the `agent-baseline.json` fixture went with them. Generation and grants are
now checked by the organization's validator (run by setup and by Installer Health) and by
`Lifecycle.Tests.ps1`.

## Shared helpers and fixtures

`Manifest.Helpers.ps1` is not a test; most test files load it. It locates the installer, decodes
the payload (`Get-OrgPayload`, `Get-OrgPayloadFileText`), loads installer functions from the
parsed script with `Get-InstallerFunctionLoader` (together with the containment and side-effect
helpers they use and, when needed, the organization runtime libraries from the payload), builds
the skill-catalog fixture and starts the installer only through `Invoke-InstallerProvision` and
`Invoke-InstallerPromptCheck`.

`tests/fixtures/` holds recorded input:

- `pipelines/` (`inventory.json`, `refresh-v080.json`, `valid-api.json`): synthetic definitions
  and an inventory for `Pipeline.Tests.ps1`.
- `skill-catalog.snapshot.json`: committed evidence recorded from a workspace whose two vendor
  clones are at the commits this release supports (paths and commits only, no upstream text).
  Refresh it on purpose and review the diff; never refresh it to make a run green.

## Add a regression test

Reproduce the failure first, in the file that owns the code:

- PBIVIZ helper behaviour: `PBIVIZ.Alm.Tests.ps1`. Build fixtures with `New-TRepo`, `New-TVisual`,
  `Save-TAll` and `Install-TFakeTools -Mode <mode>`; for Level 3 use `New-TL3` and
  `Invoke-TPromotion`. The helper is an organization file: change it in the organization source
  ([CONTRIBUTING](../CONTRIBUTING.md#the-organization-payload)).
- Installer functions: load them from the parsed installer (see `PythonDetection.Tests.ps1`).
- Provisioning, upgrade, repair or rollback: `Lifecycle.Tests.ps1`.

Keep the test offline and under TEMP, restore what you change, and never weaken an existing
assertion to make a run green.

## What these tests do not cover

- **A real installation.** No test runs the installer end to end against a real Fabric or
  VS Code environment: no network, no tool installs.
- **The Copilot runtime.** No test starts a Copilot session, grants folder trust (that needs the
  owner's typed `YES` at a console) or shows that the governance hook, approvals and delegation
  behave in a live session.
- **How well an agent behaves.** The tests check structure, grants and safety rules, not the
  quality of a prompt.
- **Remote services.** No test starts, signs in to or calls a remote MCP server, applies *Prep
  data for AI* content in Power BI or asks Copilot a question.
- **The real PBIVIZ toolchain.** Builds use a stand-in Node script for the project-local
  `pbiviz` CLI, not the real `powerbi-visuals-tools`.
- **A workspace in a synced folder.** No test installs, upgrades or repairs a workspace inside a
  OneDrive-synced folder.
