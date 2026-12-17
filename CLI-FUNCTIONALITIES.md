# CLI Functionalities — Deep Dive

This guide lists the command-line actions that are most useful in this workspace: what each
one does, the command, and an example. It is for anyone who runs these commands in a
terminal or wants to follow what the agents run.

The agents run in GitHub Copilot in VS Code, in the Copilot runtime with Folder isolation. The CLIs in this guide
are tools that the agents, or you, run in a terminal.

- **No optional CLI is required for full-local work.** The Fabric VS Code extension and the agents editing local files
  work without one; Git is the only command-line prerequisite. A CLI adds terminal access to
  the Fabric control plane and data plane.
- **The Fabric CLI (`fab`) is the default.** The Azure CLI (`az`) is the fallback for what
  `fab` does not cover: tokens for non-Fabric audiences, a REST endpoint `fab api` does not
  reach, and Azure resource actions such as pausing a capacity. Neither `fab` nor `az` runs
  T-SQL: that is `sqlcmd`, a separate specialist CLI.
- **Specialist CLIs are opt-in.** `pbir`, Tabular Editor CLI, `pbi-tools`, `sqlcmd`, `gh`
  and `az devops` give individual agents extra reach for reports, semantic models, SQL and ALM.
- **Nothing is installed without your Yes.** The installer asks `Y/N` before it installs a
  CLI, `fab` and `az` included. Only a typed `Y` or `YES` installs; any other answer, or
  none, skips the tool. A **No** is not remembered: a tool that is still missing is offered
  again on the next run. What the installer checks and asks:
  [README, Step 2](README.md#step-2-of-9--checking-prerequisites).
- **Agents check before they call.** An agent reads `.github/agent-docs/tool-status.json`
  (`<key>.found`) before it calls a tool. When the tool is absent, it does one optional live
  re-check and uses the documented fallback where available. Operations without a suitable
  fallback require the missing capability before they can proceed.
- **Approvals.** Where this guide says a command needs an `APPROVED:<ACTION>:<target>` token,
  the agent asks for it on demand: you answer the request with `APPROVE FAW-<n>`, or type the
  literal token yourself. Details:
  [README 2.5](README.md#25-approvals-authorization-and-governance).

The tables are a working set, not a full reference for every Fabric, Power BI, Azure or SQL
command. Command groups and flags change, most often in the newer and preview tools. Confirm
exact syntax with `fab --help`, `fab <group> --help`, a specialist tool's own `--help` or
`-?`, the Azure CLI help, or the official references below.

### How this document is organized

- **Part I — Fabric platform CLIs (`fab` + `az` fallback)**, sections 0–21 and a quick
  reference: commands grouped by workload.
- **Part II — Specialist CLIs**, sections 22–29: one chapter per tool, each owned by
  individual agents. Sections 28 and 29 cover the custom visual toolchain, which the
  installer detects but never installs, and the `Pbiviz-Alm.ps1` script it ships.

The agents take the decision rule (`fab` first, when to fall back) from
`.github/skills/fabric-cli-policy/SKILL.md`; this guide is the human-readable companion to
that skill. Which team uses which tool, and what happens without it:
[README 2.4](README.md#24-optional-clis-and-mcp-servers--what-each-unlocks).

Install:

- **`fab`**: `pip install ms-fabric-cli` (Python 3.10–3.14). Python is offered separately,
  only when you accepted `fab` and no supported Python exists.
- **`az`**: https://aka.ms/installazurecli
- **Specialist CLIs**: the installer prints each tool's provider and purpose before it asks.
  The install is best-effort. Provider links are in each Part II chapter.

Official references:

- Microsoft Fabric CLI: https://github.com/microsoft/fabric-cli
- Microsoft Fabric REST API: https://learn.microsoft.com/en-us/rest/api/fabric/
- Microsoft Fabric Git integration: https://learn.microsoft.com/en-us/fabric/cicd/git-integration/intro-to-git-integration
- Microsoft Fabric Data Factory activity overview: https://learn.microsoft.com/en-us/fabric/data-factory/activity-overview
- Microsoft Fabric VS Code extension: https://marketplace.visualstudio.com/items?itemName=fabric.vscode-fabric
- Azure CLI reference: https://learn.microsoft.com/en-us/cli/azure/
- Tabular Editor CLI: https://docs.tabulareditor.com
- pbi-tools: https://pbi.tools
- `pbir` CLI: data-goblin `power-bi-agentic-development` (`plugins/reports/skills/pbir-cli`)
- GitHub CLI (`gh`): https://cli.github.com/manual/
- Azure DevOps CLI: https://learn.microsoft.com/en-us/azure/devops/cli/

---

## Table of contents

**Part I — Fabric platform CLIs (`fab` + `az` fallback)**

- [0. Authentication & identity](#0-authentication--identity)
- [1. Power BI / semantic model authoring](#1-power-bi--semantic-model-authoring)
- [2. Report development](#2-report-development)
- [3. Notebooks & Spark](#3-notebooks--spark)
- [4. Dataflows & pipelines (orchestration)](#4-dataflows--pipelines-orchestration)
- [5. Tables & OneLake (data plane)](#5-tables--onelake-data-plane)
- [6. Admin & governance](#6-admin--governance)
- [7. Raw REST API access](#7-raw-rest-api-access)
- [8. SQL / TDS query (sqlcmd)](#8-sql--tds-query-sqlcmd)
- [9. Tokens for non-Fabric audiences (az fallback)](#9-tokens-for-non-fabric-audiences-az-fallback)
- [10. Interactive shell & navigation](#10-interactive-shell--navigation)
- [11. Workspace & item lifecycle](#11-workspace--item-lifecycle)
- [12. Lakehouses, warehouses & SQL databases](#12-lakehouses-warehouses--sql-databases)
- [13. Real-Time Intelligence (Eventhouse / KQL / Eventstream)](#13-real-time-intelligence-eventhouse--kql--eventstream)
- [14. Environments, Spark pools & libraries](#14-environments-spark-pools--libraries)
- [15. ALM: Git integration & deployment pipelines](#15-alm-git-integration--deployment-pipelines)
- [16. Domains](#16-domains)
- [17. Connections, gateways & credentials](#17-connections-gateways--credentials)
- [18. ML models & experiments](#18-ml-models--experiments)
- [19. Capacity management](#19-capacity-management)
- [20. Item permissions & sensitivity labels](#20-item-permissions--sensitivity-labels)
- [21. Config & scripting tips](#21-config--scripting-tips)
- [Quick reference: `az rest` → `fab api`](#quick-reference-az-rest--fab-api)

**Part II — Specialist CLIs (opt-in, agent-owned)**

- [22. `pbir` — Power BI report CLI](#22-pbir--power-bi-report-cli)
- [23. Tabular Editor CLI — semantic-model validation & deployment](#23-tabular-editor-cli--semantic-model-validation--deployment)
- [24. `pbi-tools` — PBIX/PBIP source control & build](#24-pbi-tools--pbixpbip-source-control--build)
- [25. `sqlcmd` — T-SQL over the Fabric SQL endpoint](#25-sqlcmd--t-sql-over-the-fabric-sql-endpoint)
- [26. `gh` — GitHub CLI](#26-gh--github-cli)
- [27. `az devops` — Azure DevOps CLI](#27-az-devops--azure-devops-cli)
- [28. `pbiviz` — Power BI custom visual tools](#28-pbiviz--power-bi-custom-visual-tools)
- [29. Git for the PBIVIZ repository — `Pbiviz-Alm.ps1`](#29-git-for-the-pbiviz-repository--pbiviz-almps1)

---

# Part I — Fabric platform CLIs (`fab` + `az` fallback)

Commands are grouped by workload. `fab` is the default for control-plane and data-plane
work; `az` appears only in the fallback cases (sections 0, 7, 9 and 19) and `sqlcmd` for T-SQL (section 8).

## 0. Authentication & identity

| What | Example |
|------|---------|
| Sign in interactively | `fab auth login` |
| Sign in with a service principal | `fab auth login -u <appId> -p <secret> --tenant <tenantId>` |
| Check who you are | `fab auth status` |
| Sign out | `fab auth logout` |
| **Fallback** — Azure login | `az login` |
| **Fallback** — check Azure identity | `az account show --output table` |

> `fab` and `az` keep separate token caches. For Fabric work `fab auth login` is
> enough; run `az login` only for a fallback case.

---

## 1. Power BI / semantic model authoring

Semantic models are authored by editing local TMDL files. The CLI moves models in and
out of the service and triggers refreshes.

| What | Example |
|------|---------|
| List semantic models in a workspace | `fab api workspaces/<wsId>/semanticModels -q "value[].displayName"` |
| Export a semantic model as a PBIP/TMDL definition | `fab export <ws>/<model>.SemanticModel -o ./export` |
| Import / deploy a local model definition | `fab import <ws>/<model>.SemanticModel -i ./model` |
| Get a model's definition payload | `fab api workspaces/<wsId>/semanticModels/<id>/getDefinition --method post` |
| Trigger a dataset refresh | `fab api workspaces/<wsId>/semanticModels/<id>/refreshes --method post` |
| Check refresh history | `fab api workspaces/<wsId>/semanticModels/<id>/refreshes -q "value[0]"` |
| Bind to a gateway / data source | `fab api ... --method post --input gateway-binding.json` |

> For DAX and TMDL editing the agents use the `fabric-tmdl` skill and the data-goblin
> `semantic-models` plugin; no CLI is needed.

---

## 2. Report development

Reports are authored as local PBIR files (data-goblin `reports` skills; `pbir` in
[section 22](#22-pbir--power-bi-report-cli)). `fab` handles deployment and lifecycle.

| What | Example |
|------|---------|
| List reports | `fab api workspaces/<wsId>/reports -q "value[].displayName"` |
| Export a report definition (PBIR) | `fab export <ws>/<report>.Report -o ./export` |
| Import / deploy a report | `fab import <ws>/<report>.Report -i ./report` |
| Rebind a report to another semantic model | `fab api workspaces/<wsId>/reports/<id>/rebind --method post --input rebind.json` |
| Clone a report | `fab api workspaces/<wsId>/reports/<id>/clone --method post --input clone.json` |

---

## 3. Notebooks & Spark

| What | Example |
|------|---------|
| List notebooks | `fab api workspaces/<wsId>/notebooks -q "value[].displayName"` |
| Run a notebook on demand | `fab job run <ws>/<notebook>.Notebook` |
| Run with parameters | `fab job run <ws>/<notebook>.Notebook --input params.json` |
| Check a notebook run status | `fab job run-status <ws>/<notebook>.Notebook --id <jobInstanceId>` |
| Schedule a notebook job | `fab job run-sch <ws>/<notebook>.Notebook --input schedule.json` |
| Export a notebook definition | `fab export <ws>/<notebook>.Notebook -o ./export` |
| Import a notebook | `fab import <ws>/<notebook>.Notebook -i ./notebook` |
| List Spark livy sessions | `fab api workspaces/<wsId>/spark/livySessions -q "value[].state"` |

---

## 4. Dataflows & pipelines (orchestration)

Pipeline JSON is authored locally (the `fabric-pipelines` skill). The CLI triggers
and monitors runs.

| What | Example |
|------|---------|
| List data pipelines | `fab api workspaces/<wsId>/dataPipelines -q "value[].displayName"` |
| Run a pipeline | `fab job run <ws>/<pipeline>.DataPipeline` |
| Run a pipeline with parameters | `fab job run <ws>/<pipeline>.DataPipeline --input params.json` |
| Check pipeline run status | `fab job run-status <ws>/<pipeline>.DataPipeline --id <jobId>` |
| Cancel a running job | `fab job run-cancel <ws>/<item> --id <jobId>` |
| List dataflows (Gen2) | `fab api workspaces/<wsId>/dataflows -q "value[].displayName"` |
| Refresh a dataflow | `fab job run <ws>/<dataflow>.Dataflow` |
| Export a pipeline definition | `fab export <ws>/<pipeline>.DataPipeline -o ./export` |

---

## 5. Tables & OneLake (data plane)

| What | Example |
|------|---------|
| List OneLake files in a lakehouse | `fab ls <ws>/<lakehouse>.Lakehouse/Files` |
| Copy a local file into OneLake | `fab cp ./data.csv <ws>/<lakehouse>.Lakehouse/Files/raw/data.csv` |
| Copy a file out of OneLake | `fab cp <ws>/<lakehouse>.Lakehouse/Files/raw/data.csv ./data.csv` |
| Remove a OneLake file | `fab rm <ws>/<lakehouse>.Lakehouse/Files/raw/old.csv` |
| List delta tables | `fab ls <ws>/<lakehouse>.Lakehouse/Tables` |
| Load a file into a delta table | `fab table load <ws>/<lakehouse>.Lakehouse/Tables/sales --file Files/raw/sales.csv` |
| Optimize a delta table | `fab table optimize <ws>/<lakehouse>.Lakehouse/Tables/sales` |
| Vacuum a delta table | `fab table vacuum <ws>/<lakehouse>.Lakehouse/Tables/sales --retain-hours 168` |
| Inspect a table schema | `fab table schema <ws>/<lakehouse>.Lakehouse/Tables/sales` |
| Create / manage a shortcut | `fab api workspaces/<wsId>/items/<id>/shortcuts --method post --input shortcut.json` |

---

## 6. Admin & governance

| What | Example |
|------|---------|
| List all workspaces you can see | `fab api workspaces -q "value[].displayName"` |
| Get workspace details | `fab api workspaces/<wsId>` |
| List role assignments (RBAC) | `fab api workspaces/<wsId>/roleAssignments -q "value[].{p:principal.displayName,r:role}"` |
| Assign a workspace role | `fab api workspaces/<wsId>/roleAssignments --method post --input role.json` |
| List capacities | `fab api capacities -q "value[].{name:displayName,sku:sku}"` |
| List all items in a workspace | `fab api workspaces/<wsId>/items -q "value[].{name:displayName,type:type}"` |
| Admin: tenant-wide item scan | `fab api admin/workspaces -q "value[].name"` |
| Admin: list tenant settings | `fab api admin/tenantsettings -q "tenantSettings[].settingName"` |
| Get activity / audit events | `fab api admin/activityEvents --method get` |

> Admin endpoints need a Fabric or Power BI admin role. Assigning a workspace to a capacity:
> [section 19](#19-capacity-management).

---

## 7. Raw REST API access

When no higher-level `fab` command covers an endpoint, call it with `fab api`. It handles
authentication and filters the response with JMESPath (`-q`).

| What | Example |
|------|---------|
| GET any Fabric endpoint | `fab api workspaces/<wsId>/items/<id>` |
| POST with a JSON body | `fab api workspaces/<wsId>/items --method post --input item.json` |
| PATCH an item | `fab api workspaces/<wsId>/items/<id> --method patch --input update.json` |
| DELETE an item | `fab api workspaces/<wsId>/items/<id> --method delete` |
| Filter the response | `fab api workspaces -q "value[?type=='Lakehouse'].displayName"` |
| **Fallback** — uncovered endpoint via `az` | `az rest --method get --url https://api.fabric.microsoft.com/v1/<endpoint> --resource https://api.fabric.microsoft.com` |

---

## 8. SQL / TDS query (sqlcmd)

`fab` does not run T-SQL against a SQL endpoint, and neither does `az`. Use `sqlcmd` with
Microsoft Entra authentication (`-G`), or another SQL client:

```
sqlcmd -G -S <endpoint>.datawarehouse.fabric.microsoft.com -d <db> -Q "SELECT TOP 10 * FROM dbo.sales"
```

More `sqlcmd` forms, and the fallback without it:
[section 25](#25-sqlcmd--t-sql-over-the-fabric-sql-endpoint).

**Permission class first, then the route.** An installed SQL tool is a way to run a
statement, never permission to run it. The agents class every statement before they choose a
tool (full rules: `.github/skills/fabric-cli-policy/SKILL.md`):

| Class | What | Needs |
|---|---|---|
| `S0` | Writing or reviewing a script, no connection | nothing |
| `S1` | Metadata read (`INFORMATION_SCHEMA`, `sys` views) | the work order |
| `S2` | Data read (`SELECT`), smallest result that answers the question | the work order |
| `S3` | Data or schema change (`INSERT`, `UPDATE`, `DELETE`, `MERGE`, DDL, `COPY INTO`) | the script shown to you and your approval token; destructive statements need their own |
| `S4` | Administration (permissions, roles, security policies) | the administration team and its own approval; never a side effect of SQL work |

A statement that cannot be classed is treated as `S3`. A batch takes the class of its highest
statement.

**Route** for a Warehouse or SQL analytics endpoint, in this order:

1. **`sqlcmd -G`**, when `tool-status.json` reports `sqlcmd` as found and the endpoint is
   reachable. An `S3` statement always runs from a script file.
2. The **Fabric Data Warehouse MCP server**, used by the Warehouse SQL agent (033) only, when
   the server is configured and callable in the chat session. The server is in preview and
   can change data. For an `S3` statement this route is used only when route 1 is impossible
   and your approval names this route.
3. Documented alternates: a Script activity in a pipeline, a notebook with Spark SQL for
   lakehouse tables (not T-SQL), or the portal SQL editor, run by you.
4. Otherwise the script is returned unrun, with the route that failed.

**Fabric Agentic Workspace names no tool of the Fabric Data Warehouse MCP server.** At route
2, agent 033 reads the tools the server lists in the session. It calls only a listed tool
whose description and input schema say it runs a T-SQL statement.

- None listed: the server is not callable, and route 3 applies.
- Several candidates, or one whose purpose is unclear: the agent returns NEEDS INPUT with the
  names and descriptions it saw.

**MCP servers.** Setup manages the public Microsoft Learn documentation MCP in the workspace-root `.mcp.json`; the Copilot runtime loads that file only for a folder it trusts. MCP integrations accessing a user's Fabric data require the appropriate environment configuration and permissions.
The installer offers to configure the Fabric Data Warehouse MCP server in Step 7 and adds it
to `.mcp.json` (`mcpServers`) only on your explicit Yes: item-scoped (`fabric-dw-item`) by default,
global (`fabric-dw-global`) only when you choose and confirm it. It writes the type and URL
only, never a credential, and never signs in. `tool-status.json` (`fabricDataWarehouseMcp`)
records only whether that file holds an entry: configured is not signed in or callable. Agent
033 receives the server's tools only after Capability Maintenance records them.
Manual setup: [README 2.4](README.md#configure-the-remote-mcp-servers-yourself).

---

## 9. Tokens for non-Fabric audiences (az fallback)

`fab` issues tokens for the Fabric audience. For other Azure audiences, use `az`.

| What | Example |
|------|---------|
| Storage (ADLS / Blob) token | `az account get-access-token --resource https://storage.azure.com` |
| Azure SQL Database token | `az account get-access-token --resource https://database.windows.net` |
| Azure Key Vault token | `az account get-access-token --resource https://vault.azure.net` |
| Generic resource token | `az account get-access-token --resource <audience-uri> -q accessToken -o tsv` |

---

## 10. Interactive shell & navigation

`fab` runs one-shot commands (`fab <command>`) or an interactive shell in which you
navigate workspaces and items like a file system.

| What | Example |
|------|---------|
| Open the interactive shell | `fab` |
| List items at the current level | `fab ls` |
| Change "directory" into a workspace | `fab cd <ws>.Workspace` |
| Show current location | `fab pwd` |
| Inspect an item's properties | `fab get <ws>/<item>.Notebook -q .` |
| Set an item property | `fab set <ws>/<item>.Notebook -q displayName -i "New name"` |
| Open an item in the browser | `fab open <ws>/<item>.Report` |
| Show help for any command | `fab <command> --help` |
| Run a one-shot command from a script | `fab -c "api workspaces -q value[].displayName"` |

---

## 11. Workspace & item lifecycle

| What | Example |
|------|---------|
| Create a workspace | `fab create <name>.Workspace` |
| Create a workspace on a capacity | `fab create <name>.Workspace -P capacityName=<cap>` |
| Create an item (generic) | `fab create <ws>/<item>.Lakehouse` |
| Rename / update an item | `fab set <ws>/<item>.Notebook -q displayName -i "Renamed"` |
| Delete an item | `fab rm <ws>/<item>.Notebook` |
| Delete a workspace | `fab rm <ws>.Workspace` |
| Copy an item between workspaces | `fab cp <src-ws>/<item>.Notebook <dst-ws>/<item>.Notebook` |
| Export any item definition | `fab export <ws>/<item>.<Type> -o ./export` |
| Import any item definition | `fab import <ws>/<item>.<Type> -i ./folder` |

---

## 12. Lakehouses, warehouses & SQL databases

| What | Example |
|------|---------|
| Create a lakehouse | `fab create <ws>/sales.Lakehouse` |
| Create a lakehouse with schemas enabled | `fab create <ws>/sales.Lakehouse -P enableSchemas=true` |
| Create a warehouse | `fab create <ws>/dw.Warehouse` |
| Create a Fabric SQL database | `fab create <ws>/appdb.SQLDatabase` |
| Get a warehouse SQL connection string | `fab get <ws>/dw.Warehouse -q properties.connectionString` |
| List mirrored databases | `fab api workspaces/<wsId>/mirroredDatabases -q "value[].displayName"` |
| Start mirroring | `fab api workspaces/<wsId>/mirroredDatabases/<id>/startMirroring --method post` |
| Get mirroring status | `fab api workspaces/<wsId>/mirroredDatabases/<id>/getMirroringStatus --method post` |

> T-SQL queries against these endpoints run through `sqlcmd`, not `fab` or `az`: see
> [section 8](#8-sql--tds-query-sqlcmd).

---

## 13. Real-Time Intelligence (Eventhouse / KQL / Eventstream)

| What | Example |
|------|---------|
| Create an eventhouse | `fab create <ws>/rt.Eventhouse` |
| List KQL databases | `fab api workspaces/<wsId>/kqlDatabases -q "value[].displayName"` |
| Create a KQL database | `fab create <ws>/telemetry.KQLDatabase` |
| Export a KQL queryset definition | `fab export <ws>/<qs>.KQLQueryset -o ./export` |
| List eventstreams | `fab api workspaces/<wsId>/eventstreams -q "value[].displayName"` |
| Get an eventstream topology | `fab api workspaces/<wsId>/eventstreams/<id>/topology` |
| Pause / resume an eventstream source | `fab api workspaces/<wsId>/eventstreams/<id>/sources/<srcId>/pause --method post` |
| List reflex (Activator) items | `fab api workspaces/<wsId>/reflexes -q "value[].displayName"` |

---

## 14. Environments, Spark pools & libraries

| What | Example |
|------|---------|
| List environments | `fab api workspaces/<wsId>/environments -q "value[].displayName"` |
| Create an environment | `fab create <ws>/spark-env.Environment` |
| Publish an environment | `fab api workspaces/<wsId>/environments/<id>/staging/publish --method post` |
| Get published Spark compute settings | `fab api workspaces/<wsId>/environments/<id>/sparkcompute` |
| Upload a custom library to an environment | `fab api workspaces/<wsId>/environments/<id>/staging/libraries --method post --input lib.json` |
| List custom (workspace) Spark pools | `fab api workspaces/<wsId>/spark/pools -q "value[].name"` |
| Get workspace Spark settings | `fab api workspaces/<wsId>/spark/settings` |

---

## 15. ALM: Git integration & deployment pipelines

| What | Example |
|------|---------|
| Connect a workspace to Git | `fab api workspaces/<wsId>/git/connect --method post --input git.json` |
| Get Git connection status | `fab api workspaces/<wsId>/git/connection` |
| Get incoming/outgoing changes | `fab api workspaces/<wsId>/git/status` |
| Commit workspace changes to Git | `fab api workspaces/<wsId>/git/commitToGit --method post --input commit.json` |
| Update workspace from Git | `fab api workspaces/<wsId>/git/updateFromGit --method post --input update.json` |
| List deployment pipelines | `fab api deploymentPipelines -q "value[].displayName"` |
| Get pipeline stages | `fab api deploymentPipelines/<id>/stages -q "value[].displayName"` |
| Deploy between stages | `fab api deploymentPipelines/<id>/deploy --method post --input deploy.json` |

---

## 16. Domains

| What | Example |
|------|---------|
| List domains | `fab api admin/domains -q "value[].displayName"` |
| Create a domain | `fab api admin/domains --method post --input domain.json` |
| List workspaces in a domain | `fab api admin/domains/<id>/workspaces -q "value[].displayName"` |
| Assign workspaces to a domain | `fab api admin/domains/<id>/assignWorkspaces --method post --input assign.json` |
| Assign domain contributors | `fab api admin/domains/<id>/roleAssignments/bulkAssign --method post --input roles.json` |

---

## 17. Connections, gateways & credentials

| What | Example |
|------|---------|
| List connections | `fab api connections -q "value[].displayName"` |
| Create a connection | `fab api connections --method post --input connection.json` |
| List gateways | `fab api gateways -q "value[].displayName"` |
| Get gateway members | `fab api gateways/<id>/members -q "value[].displayName"` |
| List a connection's role assignments | `fab api connections/<id>/roleAssignments` |
| Delete a connection | `fab api connections/<id> --method delete` |

> Store secrets outside the repo (Key Vault / env vars). Never commit credentials.

---

## 18. ML models & experiments

| What | Example |
|------|---------|
| List ML models | `fab api workspaces/<wsId>/mlModels -q "value[].displayName"` |
| Create an ML model | `fab create <ws>/churn.MLModel` |
| List ML experiments | `fab api workspaces/<wsId>/mlExperiments -q "value[].displayName"` |
| Create an experiment | `fab create <ws>/exp1.MLExperiment` |
| List notebook-backed Spark job definitions | `fab api workspaces/<wsId>/sparkJobDefinitions -q "value[].displayName"` |
| Run a Spark job definition | `fab job run <ws>/<sjd>.SparkJobDefinition` |

---

## 19. Capacity management

Use `fab` to list and assign Fabric capacities. Pausing, resuming and scaling act on the
Azure capacity resource: use `az`.

| What | Example |
|------|---------|
| List Fabric capacities | `fab api capacities -q "value[].{name:displayName,sku:sku,state:state}"` |
| Assign a workspace to a capacity | `fab api workspaces/<wsId>/assignToCapacity --method post --input cap.json` |
| Unassign a workspace from capacity | `fab api workspaces/<wsId>/unassignFromCapacity --method post` |
| **az** — pause a capacity | `az fabric capacity suspend --resource-group <rg> --capacity-name <cap>` |
| **az** — resume a capacity | `az fabric capacity resume --resource-group <rg> --capacity-name <cap>` |
| **az** — scale a capacity SKU | `az fabric capacity update --resource-group <rg> --capacity-name <cap> --sku F4` |

---

## 20. Item permissions & sensitivity labels

| What | Example |
|------|---------|
| Get item role assignments / shares | `fab api workspaces/<wsId>/items/<id>/dataAccessRoles` |
| Apply a sensitivity label (admin) | `fab api admin/items/setLabels --method post --input labels.json` |
| Remove sensitivity labels (admin) | `fab api admin/items/removeLabels --method post --input items.json` |
| Get item tags | `fab api workspaces/<wsId>/items/<id> -q "tags"` |

> Workspace roles: [section 6](#6-admin--governance).

---

## 21. Config & scripting tips

| What | Example |
|------|---------|
| Show/Set CLI config | `fab config get` / `fab config set <key> <value>` |
| Default output to JSON | `fab config set output_format json` |
| Filter any response with JMESPath (`-q`) | see [section 7](#7-raw-rest-api-access) |
| Capture a value into a variable (PowerShell) | `$ws = fab api workspaces -q "value[0].id"` |
| Loop over items in a script | `fab api workspaces -q "value[].id" \| ForEach-Object { fab api "workspaces/$_" }` |
| Avoid prompts in automation | explicit IDs or paths and `--input <file>` |

---

## Quick reference: `az rest` → `fab api`

The same calls with `az rest` and with `fab`. `fab api` needs no `--resource` argument.

| Task | az (old) | fab (preferred) |
|------|----------|-----------------|
| List workspaces | `az rest --method get --resource https://api.fabric.microsoft.com --url https://api.fabric.microsoft.com/v1/workspaces` | `fab api workspaces` |
| Get one item | `az rest --method get --url .../v1/workspaces/<wsId>/items/<id>` | `fab api workspaces/<wsId>/items/<id>` |
| Filter output | `... -q "value[].displayName"` | `fab api workspaces -q "value[].displayName"` |
| Run a notebook job | n/a (raw REST polling) | `fab job run <ws>/<notebook>.Notebook` |
| Check job status | raw REST polling | `fab job run-status <ws>/<item> --id <jobId>` |

> Before they run a `fab` command the agents check `fab --help` and the data-goblin references
> under `power-bi-agentic-development/plugins/fabric-cli/skills/fabric-cli/`.

---

# Part II — Specialist CLIs (opt-in, agent-owned)

The tools below sit **on top of** `fab`/`az`. Each is owned by one team or worker agent, and
none is required for the core local-editing workflow. The install prompt and the
`tool-status.json` check work as described at the top of this guide.

Two exceptions:

- The custom visual toolchain (section 28) is **detected only**: the installer never installs
  Node.js, npm or `pbiviz`.
- Section 29 is a script the installer ships, not a CLI.

---

## 22. `pbir` — Power BI report CLI

Creates, explores, edits, formats, validates and publishes **PBIR** reports (`.pbir`/`.pbip`,
or PBIX with PBIR metadata) from the terminal. A Windows-only bridge drives an open Power BI
Desktop: it reloads the canvas and takes page screenshots.

- **Owner**: 020 Reporting Team Lead, through 022 PBIR Authoring Agent (authoring) and
  026 Report QA & Desktop Verification Agent (validation, Desktop refresh, screenshots).
  055 Power BI ALM Agent does not author or edit reports; it works with `pbi-tools`
  (section 24).
- **tool-status key**: `pbir` (aliases checked: `pbir`, `pbir-cli`).
- **Provider**: data-goblin / Kurt Buhler; see the `reports/skills/pbir-cli` skill in
  `power-bi-agentic-development`.
- **Licence**: the PyPI package `pbir-cli` has a custom **non-commercial** licence. Whether
  your use is covered is a decision for the owner of the workspace. The installer neither
  decides it nor removes the tool.
- **When to use**: any structured report edit, under the PBIR edit policy.

**PBIR edit policy** (`.github/skills/fabric-cli-policy/SKILL.md`, section "Power BI reports
(PBIR) - edit policy"):

1. pbir first.
2. An *unsupported* change (no command and no `pbir set` path) is not a *failed* command. A
   failed command is reported, never routed around.
3. A direct JSON edit is an exception. It needs a written plan, a backup, validation and
   `APPROVED:PBIR-DIRECT-EDIT:<report>`.

| What | Example |
|------|---------|
| Validate after every change | `pbir validate "Sales.Report"` (add `--qa`, `--fields`, or `--all`) |
| Read a property / raw JSON | `pbir get "Sales.Report/Overview.Page/Card.Visual.title.fontSize"` · `pbir cat "Sales.Report"` |
| Set a property (glob + filter) | `pbir set "Sales.Report/**/*.Visual.title.show" --value false -f` |
| New thin report bound to a model | `pbir new report "Sales.Report" -c "Workspace/Model.SemanticModel"` |
| Add a visual | `pbir add visual card "Sales.Report/Overview.Page" --title "Revenue" -d "Values:Sales.Revenue" --y 120` |
| Add a filter / bookmark | `pbir add filter Date Year -r "Sales.Report"` · `pbir add bookmark "Sales.Report" "Q1 View"` |
| Discover data roles for a visual | `pbir add visual --list` · `pbir visuals bind --list-roles` |
| Publish to a Fabric workspace | `pbir publish "Sales.Report" "Workspace.Workspace/Sales.Report" -f` (positional args, **not** `--workspace`) |
| Desktop bridge (Windows only) | `pbir desktop list` → `pbir desktop refresh "Sales.Report"` → `pbir desktop screenshot "Sales.Report/Overview.Page" -o verify.png` |

- **Path syntax** is filesystem-like with required type suffixes
  (`Report.Report/Page.Page/Visual.Visual`). Use a glob (`**/*.Visual`) for bulk operations
  (needs `-f`). **Top-level flags go before the subcommand**: `pbir -q new report ...`, not
  `pbir new report -q`.
- **Fallback when absent**: report work continues only within the PBIR edit policy. A direct
  PBIR JSON edit (guided by the `pbir-format` skill in the `pbip` plugin) needs the approved
  exception plan. Microsoft's CLI below is never used instead of pbir to change a report.
- **Desktop bridge**: `pbir desktop` is Windows-only and needs the Desktop "external tool
  access" preview setting. Without it `pbir desktop list` reports that the local API is not
  reachable. `pbir desktop refresh` reloads PBIP/PBIR definitions, not PBIX, and does not
  reload theme changes.
- **Unsaved changes**: a refresh on an instance with unsaved changes makes Desktop save and
  rewrite the report definition. 026 checks `pbir desktop list` first and stops for your
  decision when the target instance has unsaved changes.
- **Screenshots** go to a new folder under `%TEMP%\fabric-report-qa\`, never into the report
  or the workspace repository.
- **`validate` checks structure, not rendering.** Confirm visually with the Desktop
  screenshot loop or a sandbox `pbir publish`.
- **Microsoft `powerbi-report-author`** (npm `@microsoft/powerbi-report-authoring-cli`) is a
  companion CLI, not an editor: no command changes the pages, visuals, bindings, filters or
  bookmarks of a report (`scaffold` only writes an empty report shell). It is **detect-only**:
  tool-status key `powerbiReportAuthor`, never prompted for or installed by the installer.
  When it is present, agents use it for metadata and formatting lookup (`catalog`,
  `formatting`), a second validation (`validate`), a preview of local PBIR against a published
  model (`preview --host service`) and definition packaging (`pack` / `unpack`). Every fix
  still goes through `pbir`, one tool's failure is never routed around with the other, and
  Desktop reload and screenshots stay with `pbir desktop`.

---

## 23. Tabular Editor CLI — semantic-model validation & deployment

Headless semantic-model operations for CI/CD: Best Practice Analyzer (BPA), C# scripts and
macros, schema validation and deployment through XMLA. The `te` CLI adds diffing, testing,
refresh and VertiPaq analysis.

- **Owner**: 010 Semantic Model Team Lead, through 016 Semantic Validation & Performance Agent.
- **tool-status keys**: three products, three keys, never inferred from each other.
  - `tabularEditor`: Tabular Editor 2 (`TabularEditor.exe`, `TabularEditor2.exe`), the only
    one the installer offers to install.
  - `teCli`: the cross-platform `te` CLI, detected only.
  - `tabularEditor3`: Tabular Editor 3 (`TabularEditor3.exe`, paid), detected only.
- **Provider**: Tabular Editor — https://docs.tabulareditor.com
- **Two command lines**: `TabularEditor.exe` (TE2) is stable, free and Windows-only. `te` is
  cross-platform and in preview, with its own releases.

**`TabularEditor.exe` (TE2):**

| What | Example |
|------|---------|
| Run, waiting for completion | `start /wait TabularEditor.exe "model.bim" -S script.csx` |
| Run BPA, fail build on issues | `start /wait TabularEditor.exe "model.bim" -A rules.json -V` (`-G` for GitHub annotations) |
| Run a C# script | `... -S script.csx` |
| Deploy to a workspace via XMLA | `... -D "Provider=MSOLAP;Data Source=powerbi://...;" "DatabaseName" -O -C -P -R` |
| Emit XMLA/TMSL without deploying | `... -X out.xmla` |

> `TabularEditor.exe` is a WinForms app: always wrap CLI runs in `start /wait` so the
> console waits for the task to finish.

**`te` (cross-platform, preview, no `start /wait` needed):**

| What | Example |
|------|---------|
| Validate / run BPA | `te validate ...` · `te bpa run --fail-on warning` |
| Deploy with fine-grained flags | `te deploy --deploy-roles --deploy-partitions ...` (`--dry-run`, `--xmla <file>`) |
| Run scripts / format DAX | `te script ...` · `te format` |
| Inspect / diff / dependencies | `te ls`, `te find`, `te diff` (exit `2` on difference), `te deps --unused` |
| Refresh / test / VertiPaq | `te refresh --table ...` · `te test run --trx out.trx` · `te vertipaq` |

- **Fallback when absent or not installable**: 016 checks the model by hand, with the
  `fabric-tmdl` post-edit checklist and the top BPA rules of the data-goblin `bpa-rules`
  skill. It does not edit: TMDL and DAX are still authored by 013 and 014. You lose only the
  *automated* headless BPA and VertiPaq run, not the modelling capability.
- **Caveats**: `te` is a preview. Confirm its current status and licence terms in the provider
  documentation before you rely on it. TE3 **desktop** needs a paid licence; running the TE2
  CLI in CI does not. The installer never installs or updates `te` or TE3, and an agent uses
  either only when its own tool-status key reports it as found.
- **Install (Tabular Editor 2 only, after your Yes)**: setup tries an automated portable
  install. If that fails it prints the link (`releases/latest` → `TabularEditor.Portable.zip`,
  unzip to `%LOCALAPPDATA%\Programs\TabularEditor`). Limit: behind a TLS-inspecting proxy the
  download can fail or arrive empty. Download the ZIP yourself, put it in Downloads and re-run
  setup to pick it up, or ask **070 - Capability Maintenance Team Lead**.

---

## 24. `pbi-tools` — PBIX/PBIP source control & build

Extracts a PBIX/PBIT into a source-controllable folder, compiles sources back into a
PBIX/PBIT, converts between serialization formats, and deploys.

- **Owner**: 055 Power BI ALM Agent, for round-tripping legacy PBIX in Git.
- **tool-status key**: `pbiTools` (command `pbi-tools`).
- **Provider**: https://pbi.tools
- **When to use**: round-tripping classic **PBIX** into Git when the source is not already
  PBIP/PBIR. For native PBIP/PBIR reports prefer `pbir` (section 22); for models prefer TMDL
  or Tabular Editor (section 23).

| Action | Example |
|------|---------|
| Inspect running Desktop instances | `pbi-tools info` |
| Extract a PBIX to a source folder | `pbi-tools extract ".\Sales.pbix"` (default TMDL model serialization) |
| Compile sources back to PBIX/PBIT | `pbi-tools compile ".\Sales" -format PBIT` |
| Convert serialization in place | `pbi-tools convert ".\Sales" -modelSerialization Tmdl` |
| Export table data to CSV | `pbi-tools export-data -pbixPath ".\Sales.pbix"` |
| Deploy via a manifest profile | `pbi-tools deploy ".\Sales" <label> -environment Development` |

- **Fallback when absent or not installable**: 055 reports the missing tool and proposes an
  install through Capability Maintenance (070). Native PBIP/PBIR projects need no
  `pbi-tools`: the Fabric VS Code extension and `fab export`/`import` move the definitions,
  and report edits stay with 022 and `pbir` (section 22). You lose only classic-**PBIX**
  round-tripping into Git; native PBIP/PBIR ALM is unaffected.
- **Caveats**: Windows-centric (it talks to Power BI Desktop internals). `compile` to PBIX is
  supported only for "thin" report-only projects; use the **PBIT** format when the project
  contains a data model.
- **Install (after your Yes)**: as for Tabular Editor 2 (section 23), with the same limit. The
  link setup prints is `releases/latest` → `pbi-tools.<version>.zip` (net472 build), unzip to
  `%LOCALAPPDATA%\Programs\pbi-tools`.

---

## 25. `sqlcmd` — T-SQL over the Fabric SQL endpoint

Runs T-SQL against a Fabric Warehouse or Lakehouse SQL analytics endpoint (or Azure SQL),
which `fab` does not do. Permission classes and the route order:
[section 8](#8-sql--tds-query-sqlcmd).

- **Owner**: 033 Warehouse SQL Agent, 034 SQL Database Agent and 063 SQL, ODBC & Data Access
  Agent. 063 reads only: it stops at class `S2`.
- **tool-status key**: `sqlcmd`
- **Provider**: Microsoft — modern `go-sqlcmd` (https://aka.ms/go-sqlcmd)
- **When to use**: any T-SQL query or script against a Fabric SQL endpoint.

| What | Example |
|------|---------|
| Query an endpoint with Entra auth | `sqlcmd -G -S <ep>.datawarehouse.fabric.microsoft.com -d <db> -Q "SELECT TOP 10 * FROM dbo.sales"` |
| Run a SQL script file | `sqlcmd -G -S <ep> -d <db> -i script.sql` |
| CSV-style output | add `-s "," -W` to the query |

- **Fallback when absent**: 033 continues with routes 2 to 4 of
  [section 8](#8-sql--tds-query-sqlcmd). In data-access code (063): Python
  `pyodbc` with an Entra token
  (`conn = pyodbc.connect(connstr, attrs_before={1256: token})`), or any SQL client.
  Get the token with `az account get-access-token --resource https://database.windows.net`.
- **Caveats**: `-G` uses Entra ID authentication. The modern `go-sqlcmd` and the legacy ODBC
  `sqlcmd` differ on some flags; confirm with `sqlcmd -?`.

---

## 26. `gh` — GitHub CLI

Drives GitHub from the terminal: repositories, pull requests, issues, Actions runs, releases
and raw API calls.

- **Owner**: 051 GitHub Source Control Agent.
- **tool-status key**: `gh`
- **Provider**: https://cli.github.com/manual/
- **When to use**: when the repository's remote is GitHub. For Azure DevOps remotes use
  `az devops` (section 27).

| What | Example |
|------|---------|
| Sign in / check status | `gh auth login` · `gh auth status` |
| View / clone a repo | `gh repo view` · `gh repo clone <owner>/<repo>` |
| List / create a PR | `gh pr list` · `gh pr create --base prod --head dev --fill` |
| Check out / review a PR | `gh pr checkout <n>` · `gh pr review --approve` |
| CI status / merge a PR | `gh pr checks <n>` · `gh pr merge <n> --squash` |
| Watch / view Actions runs | `gh run list` · `gh run watch <id>` |
| Create a release | `gh release create v1.0.0 --notes "..."` |
| Raw API call | `gh api repos/<owner>/<repo>/pulls` |

- **Fallback when absent**: plain `git` for branch, commit and push, and the GitHub web UI
  for pull requests and Actions.
- **Caveats**: needs an authenticated session (`gh auth login`) or a `GH_TOKEN` /
  `GITHUB_TOKEN` environment variable. Organisation SSO may need an extra authorization step.

---

## 27. `az devops` — Azure DevOps CLI

Drives Azure DevOps from the terminal: repositories and pull requests, branch policies,
pipelines, boards work items and artifacts.

- **Owner**: 052 Azure DevOps Agent.
- **tool-status key**: `azureDevOpsCliExtension` (command `az devops`).
- **Provider**: https://learn.microsoft.com/en-us/azure/devops/cli/
- **When to use**: when the repository's remote or CI is Azure DevOps. For GitHub remotes use
  `gh` (section 26).

| What | Example |
|------|---------|
| Install the extension | `az extension add --name azure-devops` |
| Set org/project defaults | `az devops configure --defaults organization=https://dev.azure.com/<org> project=<proj>` |
| List / create a PR | `az repos pr list` · `az repos pr create --source-branch dev --target-branch prod` |
| Inspect branch policies | `az repos policy list` |
| Run / list pipelines | `az pipelines run --name <pipeline>` · `az pipelines list` |
| Show build status | `az pipelines build list` |
| Boards work items | `az boards work-item show --id <n>` |

- **Fallback when absent**: plain `git` and the Azure DevOps web UI. Fabric Git integration
  (053 Fabric Git Integration Agent) and Fabric deployment pipelines (054 Deployment &
  Release Agent) still run with `fab`.
- **Caveats**: `az devops` is an extension of `az`. Without `az` the installer skips it and
  `tool-status.json` records the reason `az CLI not installed`. Sign in with `az login` or a
  PAT in `AZURE_DEVOPS_EXT_PAT`.

---

## 28. `pbiviz` — Power BI custom visual tools

Creates, runs, packages and inspects Power BI custom visual SDK projects
(`powerbi-visuals-tools`). Used only inside the optional PBIVIZ folder.

- **Owner**: 080 PBIVIZ Development Team Lead; 082 Developer, 083 Tester and 085 Maintainer
  run it.
- **tool-status keys**: `node`, `npm`, `pbivizCli` (category `pbiviz-toolchain`, detect only).
- **Provider**: https://learn.microsoft.com/power-bi/developer/visuals/
- **When to use**: for `.pbiviz` SDK projects. In-report Deneb, SVG, Python and R visuals
  belong to 024 and need no CLI.

**Rule — detect first, obtain approval before installation or download, prefer the
project-local toolchain, and never silently acquire or execute missing packages.** In a
non-interactive terminal plain `npx <name>` downloads a missing package without asking, so
agents use only the forms below.

| What | Example (run inside the visual folder unless noted) |
|------|---------|
| Detect the project-local CLI (no download) | `Test-Path .\node_modules\.bin\pbiviz.cmd` · `npx --no pbiviz --version` (`--no` refuses to download) |
| Run the project-local CLI | `npx --no pbiviz start` · `npx --no pbiviz package` · `npx --no pbiviz info` |
| Restore the dependencies of an existing visual (downloads) | only after `APPROVED:INSTALL:<visual>`: `npm ci` (lockfile present) |
| New visual (`pbiviz new` downloads the CLI and the template's dependencies) | only after `APPROVED:INSTALL:<visual>`, in the PBIVIZ folder: `npm exec --yes --package=powerbi-visuals-tools@<pinned version> -- pbiviz new <VisualName>` |
| Per-project MCP server | write `<visual>/.mcp.json` with the project-local command below, or ask Capability Maintenance for a workspace-level `pbiviz-<key>` server. `npx --no pbiviz mcp --init` generates `npx -y powerbi-visuals-tools mcp` in `.vscode/mcp.json` instead: never keep that generated command, it would download a missing package |

Project-local `pbiviz` MCP configuration (`<visual>/.mcp.json`, read only when the visual
folder is itself a workspace folder); it starts only the installed package and fails instead
of downloading when it is missing:

```json
{
  "mcpServers": {
    "pbiviz": {
      "type": "stdio",
      "command": "node",
      "args": ["node_modules/powerbi-visuals-tools/bin/pbiviz.js", "mcp"],
      "cwd": ".",
      "tools": ["get_best_practices", "check_vulnerabilities", "prepare_certification", "list_visual_info", "get_available_apis"]
    }
  }
}
```

Workspace-level servers: list the projects in `.github/agent-docs/local/pbiviz-mcp-projects.json`
(git-ignored); setup or Capability Maintenance then adds one `pbiviz-<key>` server per project to
the workspace-root `.mcp.json`. It starts through a launcher that refuses when the project's GUID
does not match or its project-local `powerbi-visuals-tools` is missing, and never uses `npx`.
Without that file, no agent receives PBIVIZ MCP tools.

```json
{ "projects": [ { "key": "<key>", "path": "<path relative to the workspace root>", "guid": "<optional visual GUID>" } ] }
```

`<key>` is lower-case letters, digits and hyphens. The server is in preview, exposes the five
tools above and never builds or packages; trust its results only after `list_visual_info`
returns the expected GUID.

- **Fallback when absent**: Node.js is required to build. Without it agents can still plan,
  review and edit source, and report every build and test step as `NOT RUN`.
- **Caveats**: Node.js 20.19.0+ for current `powerbi-visuals-tools` (each project's
  installed version decides). A global `pbiviz` is not required and is never installed by
  agents. A `pbiviz` MCP server is callable only when its `.mcp.json` is loaded (a trusted
  workspace folder) and the project-local package is installed. Packages are
  imported into reports only from `<Visual>/releases/`.

---

## 29. Git for the PBIVIZ repository — `Pbiviz-Alm.ps1`

Deterministic Git operations for the PBIVIZ repository across the three levels (local,
remote, team). Shipped as `.github/agent-docs/Pbiviz-Alm.ps1`; every Git call goes through
one function with literal pathspecs, UTF-8 output and no prompts.

- **Owner**: 086 PBIVIZ ALM & Release Agent (through 080). 050 keeps Fabric repositories and
  organisation-level GitHub and Azure DevOps administration.
- **Requires**: Windows (Windows PowerShell 5.1 or PowerShell 7); Git 2.28+; a Git identity
  for commits.
- **Load**: `. .\.github\agent-docs\Pbiviz-Alm.ps1`

| What | Function |
|------|----------|
| State and level of the folder | `Get-PbivizRepoState -Root <folder>` · `Get-PbivizStatusLine -Root <folder> -RelativePath <name>` |
| Level 1 initialisation (installer) | `Initialize-PbivizRepository -Root <folder> -FolderWasEmpty` |
| Level 2: adopt a remote, keeping both histories | `Connect-PbivizRemoteHistory -Root <folder> -Remote origin -Branch main -Fetch` |
| Level 3: the current production revision | `Get-PbivizProductionRevision -Root <folder> [-Remote origin] [-Branch PBVIZ_Team_Prod]` |
| Level 3: candidate for one visual | `New-PbivizPromotionCandidate -Root <folder> -Visual <Name> -SourceRef PBVIZ_Team_Dev -TargetRef PBVIZ_Team_Prod [-Allowlist <paths>] [-Remote <name>] [-ProdBranch <branch>]` |
| Level 3: gates G0-G6 | `Test-PbivizPromotionGates -Worktree <candidate> -Visual <Name> -TargetRef PBVIZ_Team_Prod [-Allowlist <the candidate's paths>]` |
| Release build with build evidence | Level 1/2: `Invoke-PbivizBuild -Root <folder> -Visual <Name>` (clean checkout whose HEAD is the source commit) · Level 3: `Invoke-PbivizBuild -Worktree <candidate> -Visual <Name>` · optional `-TimeoutSeconds` (default 900) |
| Release pair (`.pbiviz` + `.release.json`) | Level 1/2: `Add-PbivizRelease -Root <folder> -Visual <Name> -SourceSha <HEAD>` · Level 3: `Add-PbivizRelease -Worktree <candidate> -Visual <Name> -SourceSha <candidate source>` |
| One-time legacy archive of `dist/` packages | `Add-PbivizLegacyArchive -Root <folder> -Visual <Name>` |
| After your PR is merged | `Get-PbivizReleaseProvenance -Root <folder> -Visual <Name> -Version <v> -ProdRef PBVIZ_Team_Prod` · `Test-PbivizReleaseIntegrity -Root <folder> -Visual <Name> -Version <v> -Commit <prod commit>` |
| Clean up a helper worktree | `Remove-PbivizPromotionWorktree -Root <folder> -WorktreeDir <candidate>` (a committed candidate, without force) · an uncommitted candidate only with `-DiscardApproval 'APPROVED:DISCARD-CANDIDATE:<branch>'` |

Optional parameters of `Add-PbivizRelease`:

- `-Tests @{ lint='PASS'; unit='PASS'; host='NOT RUN'; certification='NOT RUN' }`
- `-Review @{ reviewer=...; verdict='APPROVE'; sourceSha=<source commit> }`
- `-PackagePath <path>`, and for an external package
  `-ExternalPackageApproval 'APPROVED:EXTERNAL-PACKAGE:<Name>:<sha256>'` (29.4)
- `-ToolsVersion` / `-NodeVersion`, which only cross-check the build evidence

Pass absolute folder paths (`(Resolve-Path <folder>).ProviderPath`): the helper starts Git and
Node with the path it is given, not with the PowerShell location.

### 29.0 The three levels in practice

The level is derived from the repository (`Get-PbivizRepoState -Root $root`: `main` without a
remote = 1, a remote = 2, `PBVIZ_Team_*` branches = 3), never assumed. 086 runs every step below;
the Git commands are plain Git, the rest are helper functions.

**Level 1 - local repository.**
- Created by the installer (Step 8) with `Initialize-PbivizRepository`: `git init -b main`, a
  repository-local `core.longpaths`, `.gitignore` and `.gitattributes`, and - only for a brand-new
  empty folder with a Git identity - one configuration-only baseline commit. An existing
  repository is reused and never committed to.
- A new visual is created by 082 (`pbiviz new`, section 28, only after `APPROVED:INSTALL:<Name>`).
- Checkpoint - one visual per commit, after checking the Git identity:

```powershell
git -C $root status --short -- 'Bar'
git -C $root add -- 'Bar'
git -C $root diff --cached --name-only       # only Bar/ paths; unstage and stop if another visual appears
git -C $root commit -m 'Bar: first working version (v1.0.0.0)'
```

- Restore: `git -C $root restore --source=<sha> -- Bar` (working tree only) or
  `git -C $root revert <sha>` (a new commit). Releases: 29.2. Level 1 has no off-device copy.

**Level 2 - remote collaboration** (after `APPROVED:CONNECT:<url>`):

```powershell
Test-PbivizRemoteUrl -Url $url               # True only for a GitHub / Azure DevOps repository URL
git -C $root remote add origin $url
$a = Connect-PbivizRemoteHistory -Root $root -Remote origin -Branch main -Fetch
$a.Status, $a.Case, $a.Reason, $a.BackupRef, ($a.ConflictPaths -join ', '), ($a.Collisions -join ', ')
```

| `Case` | Meaning |
|---|---|
| `empty-remote` | Nothing changed. Push `main` only with `APPROVED:PUSH:main`. |
| `up-to-date` · `fast-forward` | Related history. |
| `unrelated-merge` | An independent remote was merged; both root commits are kept. |
| `tracking-checkout` | An empty local repository takes the remote branch. |
| `conflict` | The merge was aborted; HEAD, index, tracked files and untracked/ignored files are exactly as before, and the paths are listed. Resolving them in local files needs `APPROVED:MERGE-LOCAL:<paths>`. |
| `needs-checkpoint` | Commit local files first. |
| `needs-merge-decision` | Diverged history: a merge needs approval. |
| `blocked` | For example a local untracked or ignored file at a path the remote tracks. Move it aside; nothing was changed. |

Before any branch moves, the helper writes a backup ref `refs/pbiviz-backup/connect-<utc>`;
afterwards it asserts that the old local tip is an ancestor of the new one and that no other ref
changed. Tags are never fetched. Daily sync is the same call (one-branch fetch, fast-forward only).

**Level 3 - DEV / (TEST) / PROD** (after `APPROVED:BRANCHES:<repo>`, clean and up-to-date `main`):
`PBVIZ_Team_Dev` at `origin/main`, `PBVIZ_Team_Prod` at the commit the user confirms (or empty),
`PBVIZ_Team_Test` on request; the local checkout switches to Dev and `main` stays untouched. Branch
policies start as a checklist and are applied only with `APPROVED:POLICY:<branch>`. Releases made
before Level 3 reach an empty Prod through an archive-only promotion
(`New-PbivizPromotionCandidate -ArchiveOnly`, gates with `-ArchiveOnly`), which admits validated
releases and labelled legacy history only. Releases: 29.3; with a Test branch: 29.7.

### 29.1 Release classes and the evidence behind them

| Term | Exactly what it means |
|---|---|
| **OFFICIAL RELEASE** | The manifest says `validated: true`, which the helper sets only when all of these hold: the package identity was verified from its content, the helper's build evidence binds those exact bytes to the source commit, lint and unit are recorded as PASS, the `powerbi-visuals-tools` and Node versions are recorded, and an `APPROVE` (or `APPROVE WITH NONBLOCKING NOTES`) review is recorded for the exact source commit. It never implies host testing or any certification. |
| **Recorded attestations** (`tests`, `review`) | The lint/unit/host/certification results and the review verdict are recorded exactly as the caller supplies them (normally 083 and 084 through 086). `Add-PbivizRelease` checks their vocabulary, that the review names the release source commit and that nothing FAILED or was BLOCKED; it does **not** run the tests, read their logs or authenticate the reviewer. A recorded PASS is an attestation by the agent that reported it, not execution evidence produced by the helper. Only the build evidence and the package identity are established by the helper itself. |
| **DEVELOPMENT/TEST CANDIDATE** | `validated: false`, with every missing item listed in `validationGaps`. Allowed at Level 1/2 only; Level 3 never promotes it (`Add-PbivizRelease -Worktree` blocks it before writing, G6 blocks it in the candidate). It is never presented or distributed as a production release. |
| **Verified local build** (`BuildEvidence = VERIFIED`) | The helper's own build record exists for exactly these package bytes: `Invoke-PbivizBuild` ran the visual's project-local CLI on this machine on the source revision. It is what the helper observed here, not a reproducible-build attestation, and it does not vouch for the contents of `node_modules`. |
| **Package identity inspection** (`package.identity = VERIFIED`) | GUID, version and resource read from the `.pbiviz` content (`package.json` and `resources/<guid>.pbiviz.json`) and matched against `pbiviz.json` at the source commit. It says nothing about how or from what the package was built: BUILT is never derived from package metadata. |

A FAIL test result, a `BLOCK` review, an invented `package` result, a review of another commit or a
package built from another commit is BLOCKED; a missing result is a gap, never filled with PASS.

### 29.2 Release workflow - Level 1 and Level 2 (clean checkout)

Preconditions, each checked by the helper (BLOCKED otherwise, nothing written):
- the PBIVIZ repository root, HEAD on a branch (not detached) and equal to the commit you release;
  no uncommitted change, no untracked file in the visual, no `assume-unchanged` / `skip-worktree`
  entry, no ignored file in the visual other than build output;
- the visual's own `powerbi-visuals-tools` is installed in `<Name>/node_modules`. The helper never
  downloads: when it is missing the result is BLOCKED and names `APPROVED:INSTALL:<Name>` - restore
  the locked dependencies (section 28) only after the user gives that token;
- the toolchain preflight passes (29.6): `pbiviz package` must not need to download or change
  dependencies itself;
- `node` is on PATH, `pbiviz.json` has a valid GUID and version at that commit, and
  `<Name>/dist/<guid>.<version>.pbiviz` does not exist yet (a package is never overwritten);
- the version exceeds every archived version of the visual, validated and legacy (checked by
  `Add-PbivizRelease`).

```powershell
. .\.github\agent-docs\Pbiviz-Alm.ps1                    # from the workspace root
$root = (Resolve-Path '<PBIVIZ folder>').ProviderPath
$b = Invoke-PbivizBuild -Root $root -Visual 'Bar'
$b.Status, $b.Reason       # PASS -> $b.PackagePath, $b.Sha256, $b.SourceSha, $b.RecordPath
# 083 reports lint/unit for $b.SourceSha; 084 reviews exactly $b.SourceSha.
$r = Add-PbivizRelease -Root $root -Visual 'Bar' -SourceSha $b.SourceSha `
       -Tests  @{ lint = 'PASS'; unit = 'PASS'; host = 'NOT RUN'; certification = 'NOT RUN' } `
       -Review @{ reviewer = '084 PBIVIZ Reviewer'; verdict = 'APPROVE'; sourceSha = $b.SourceSha
                  reviewedAt = '<UTC time of the verdict>'; reference = '080 WORK RESULT, review of Bar 1.0.0.1' }
$r.Status, $r.Validated, $r.ReleaseClass, $r.BuildEvidence, ($r.ValidationGaps -join '; ')
$r.Staged                  # exactly Bar/releases/<guid>.<version>.pbiviz and .release.json
```

Expected outcomes:
- `Invoke-PbivizBuild` PASS: `dist/<guid>.<version>.pbiviz` exists and the build record
  `<git common dir>/pbiviz-builds/<sha256>.json` (plus the build log) binds those bytes to the
  source commit, its fingerprint, the tools and Node versions and the command
  `node node_modules/powerbi-visuals-tools/bin/pbiviz.js package`. FAILED (no evidence) when the
  build fails, times out, leaves processes running, changes the repository state, or produces no
  package or a package with another identity.
- `Add-PbivizRelease` PASS: the pair is written and staged, `BuildEvidence = VERIFIED`,
  `PackageSource = build output`. With the complete recorded evidence above, `Validated = True` and
  `ReleaseClass = OFFICIAL RELEASE`; with anything missing (for example no review),
  `Validated = False`, `ReleaseClass = DEVELOPMENT/TEST CANDIDATE` and `ValidationGaps` lists it.
  Report the lint, unit and review results as attested by 083 and 084 (29.1).
- Then commit exactly the two staged files (the helper never commits), and check the release
  commit: `Test-PbivizReleaseIntegrity -Root $root -Visual 'Bar' -Version <v> -Commit HEAD`. Report
  an official release only for `Status = PASS`, `Verification = COMPLETE`,
  `ReleaseClass = OFFICIAL RELEASE`.

### 29.3 Release workflow - Level 3 (one visual, Dev to Prod)

```powershell
$c = New-PbivizPromotionCandidate -Root $root -Visual 'Bar' -SourceRef PBVIZ_Team_Dev -TargetRef PBVIZ_Team_Prod
$b = Invoke-PbivizBuild -Worktree $c.Worktree -Visual 'Bar'
$r = Add-PbivizRelease -Worktree $c.Worktree -Visual 'Bar' -SourceSha $c.Source -Tests $tests -Review $review
$g = Test-PbivizPromotionGates -Worktree $c.Worktree -Visual 'Bar' -TargetRef PBVIZ_Team_Prod
$g.Status; $g.Gates | Format-Table Gate, Pass, Detail
```

- `-TargetRef` must name the current production revision. The helper reads it from the remote's
  `PBVIZ_Team_Prod` as the remote answers now (`git ls-remote`: nothing is fetched, no ref is
  written), or from the local branch when the repository has no remote. Any other target is
  BLOCKED with nothing written: `stale target` (the local branch is behind, or the revision is
  not in the clone yet), `invalid target` (another commit) or a revision that could not be
  verified (remote unreachable, branch missing on it, remote not configured). For a stale target,
  fetch that one branch
  (`git -C $root fetch --no-tags origin '+refs/heads/PBVIZ_Team_Prod:refs/remotes/origin/PBVIZ_Team_Prod'`)
  and pass `-TargetRef origin/PBVIZ_Team_Prod` to both calls. `-Remote <name>` (default `origin`)
  and `-ProdBranch <branch>` name another remote or branch; both are stored in the candidate record.
- G0 reads the production revision again: a Prod that moved after the candidate was cut fails G0.
  Cut a new candidate.
- `$tests` / `$review` are the same evidence as in 29.2, for `$c.Source`. Only `validated: true`
  is accepted: an incomplete release is BLOCKED before anything is written.
- Every gate must PASS. Then commit on the release branch (trailer
  `Pbiviz-Release: <visual>@<version>`); push and open the pull request only with
  `APPROVED:PUSH:<branch>` and `APPROVED:PR:<branch>`; merge only with `APPROVED:MERGE:<repo>#<pr>` and every required review
  and check satisfied. After the merge nothing is written to Prod:
  `Get-PbivizReleaseProvenance` derives the Prod commit and `Test-PbivizReleaseIntegrity` re-checks
  the release there. Remove the candidate with `Remove-PbivizPromotionWorktree`.
- Alternative build: build the source commit on the clean Dev checkout (29.2) and pass that
  `dist/` package with `-PackagePath`; it is still a worktree of this repository.

### 29.4 External packages - `APPROVED:EXTERNAL-PACKAGE:<Name>:<sha256>`

A package anywhere other than `<Name>/dist/<guid>.<version>.pbiviz` of a worktree of this
repository (or reached through a junction) is external. `Add-PbivizRelease -PackagePath <file>`
then returns BLOCKED and quotes the exact token for those bytes,
`-ExternalPackageApproval 'APPROVED:EXTERNAL-PACKAGE:Bar:<64-character sha256 of the file>'`. Ask the user; only after
they give that token, re-run with it. The token binds the SHA-256 of the bytes: another file, or
the same file changed, needs a new approval. An approved external package carries build evidence
only when its bytes are identical to a helper build record; otherwise `BuildEvidence = NONE`, it
stays a DEVELOPMENT/TEST CANDIDATE and Level 3 refuses it.

### 29.5 Integrity results - how to report them

| `Status` | `Verification` | `CommitEvidence` / `SourceRevision` | Report as |
|---|---|---|---|
| `PASS` | `COMPLETE` | `VERIFIED` / `VERIFIED` | verified; an official release only if `ReleaseClass = OFFICIAL RELEASE` |
| `PARTIAL` | `COMMIT ONLY` | `VERIFIED` / `NOT AVAILABLE` | "commit evidence verified; source revision not verified" - never as a verified release; fetch the Dev history and re-run |
| `FAILED` | `NONE` | `MISMATCH` (commit or source revision), or no single release manifest at that commit | not a valid release |

COMMIT evidence: fingerprint, shared-file blobs, package hash, size, content claims, build evidence
and validation claim at the given commit. SOURCE-REVISION evidence: the Dev commit named in the
manifest still yields the same fingerprint and shared blobs.

### 29.6 Build supervision, isolation, transactional archiving and G4 limits

- **Toolchain preflight** - before the CLI starts, `Invoke-PbivizBuild` refuses (BLOCKED, nothing
  run or written) every case in which `pbiviz package` would itself download or change
  dependencies. `powerbi-visuals-tools` runs `npm list powerbi-visuals-api`
  on every package and, in the first three cases below, installs that package over the network,
  rewriting `package.json`, `package-lock.json` and `node_modules`. The preflight blocks:
  - `node_modules/powerbi-visuals-api` is missing;
  - `pbiviz.json` has no `apiVersion` (the SDK would take `@latest`);
  - the installed major.minor differs from `apiVersion` (the SDK would take `~<apiVersion>`);
    another patch of the same API major.minor is accepted, as the SDK accepts it;
  - when the visual has a `package-lock.json` (version 2 or 3): a lockfile whose root entry
    disagrees with `package.json` on `powerbi-visuals-tools` / `powerbi-visuals-api` (a different
    range, a declaration on only one side, or no root entry at all), or that locks other versions
    than the installed ones.

  A visual without a lockfile, or with a version-1 lockfile, is built without that cross-check,
  and the build evidence says so. The fix is the user's `APPROVED:INSTALL:<Name>` and `npm ci`,
  or a source commit that corrects `apiVersion` - never a helper workaround.
- **Isolation of the CLI** - the SDK verifies a dev-server certificate under
  `os.homedir()\<certificateFolder>` on every package (through Windows PowerShell) and, when that
  fails, deletes the certificate files and creates a new certificate with
  `pwsh New-SelfSignedCertificate -CertStoreLocation Cert:\CurrentUser\My`. A package needs no TLS
  material, so the helper runs the CLI with:

  | Child setting | Value |
  |---|---|
  | `USERPROFILE` / `HOME` | `<git dir>\pbiviz-build-home\home-<id>\profile`, holding a public-only placeholder PFX (ephemeral key, nothing imported into any store) at the SDK's `certificateFolder` / `pfx` / `passphrase` names |
  | `PATH` | a guard folder with `pwsh.cmd` first (it records the call and fails), then the caller's PATH without folders that hold `pwsh.exe` / `pwsh.com` |
  | `PATHEXT` · `NoDefaultCurrentDirectoryInExePath` | `.CMD` guaranteed · `1`, so a same-named `pwsh.*` in the visual folder never runs before the guard |
  | `npm_config_cache` · `npm_config_offline` · `npm_config_update_notifier` | a disposable cache (npm logs included) · `true` · `false`; `npm_config_userconfig` keeps the caller's user npmrc |
  | `TEMP` / `TMP` | a folder inside the disposable home |

  The guard folder, its marker, `owner.lock`, the npm cache and TEMP sit beside `profile\`. The
  helper only reads `Cert:\CurrentUser\My`; it never deletes a certificate. The caller's
  environment is restored and the home removed in every case.

  BLOCKED before the CLI starts:
  - an SDK certificate setting (`certificateFolder`, `certificate`, `privateKey`, `pfx`,
    `passphrase` in the toolchain's `config.json`) is not a single safe file name, distinct from
    the others, whose resolved path lies directly in the disposable certificate folder;
  - `Cert:\CurrentUser\My` cannot be read (an empty store is fine), because a certificate the SDK
    might add could not be detected.

  FAILED with no evidence:
  - the guard was called, the SDK rejected or regenerated the certificate, or the placeholder
    changed;
  - a new certificate appeared in `Cert:\CurrentUser\My`, or the store could not be read after
    the run;
  - the SDK tried to install a dependency.
- **What isolation does not cover** - it contains the SDK's known side effects; it is not an
  operating-system sandbox. The CLI, ESLint, webpack and every package in `node_modules` run with
  the user's rights and can read or write anything the user can. The SDK's certificate check starts
  Windows PowerShell, which loads the user's PowerShell profile and keeps its own caches under
  `%LOCALAPPDATA%`. Review the dependencies of a visual like any other code you run.
- **Network and approvals** - who may reach the network:

  | Command | Network | Needs |
  |---|---|---|
  | `pbiviz new` (082) and dependency restore (082/085) | yes, npm registry | `APPROVED:INSTALL:<Name>` |
  | `pbiviz package` / `pbiviz start` in a development build (082/083/085) | only when the API package is missing or mismatching - check first, otherwise NOT RUN | `APPROVED:INSTALL:<Name>` for the repair |
  | `Invoke-PbivizBuild` (086) | no: preflight blocks, npm runs offline | - |
  | `Connect-PbivizRemoteHistory -Fetch`, `git fetch` (086) | yes, the Git remote | `APPROVED:CONNECT:<url>` once |
  | `git push`, pull requests, merges, tags (086) | yes, the Git provider | `APPROVED:PUSH:<branch>` / `PR:<branch>` / `MERGE:<repo>#<pr>` / `TAG:<name>` |

  Push, pull request and merge are separate agent actions, each with its own token. The
  helper performs none of them.

- **Timeout and cleanup** - `-TimeoutSeconds` (default 900) bounds the CLI. Disposable homes are
  owned through `owner.lock`, which the running build holds open: the next build removes only homes
  whose lock is free (a finished or killed build) and lockless homes older than 24 hours, never a
  live build's home and never through a link. A linked `pbiviz-build-home` folder is refused.
  After a crash you do nothing: the next build removes the left-over home.
- **Build supervision** - `pbiviz package` runs under process-tree supervision (Windows job
  object): the CLI starts suspended inside the job, stdin is `NUL`, stdout/stderr are drained into
  bounded buffers (4 MB per stream; the excess is counted in the log, not kept). When the CLI exits
  or the timeout expires, every process of its tree still running - detached descendants
  included - is counted and terminated before the call returns, so nothing can write a package
  afterwards (the console host Windows attaches to the CLI is not counted). A timeout, a
  descendant still running after the CLI exited, or output that could not be collected is FAILED
  with no build evidence.
- **Transactional archiving** - `Add-PbivizRelease` and `Add-PbivizLegacyArchive` write each new
  file to a temporary file and rename it into place (never over an existing file), and record
  every folder and file they create. If anything fails after the first write - package, manifest,
  staging or the post-staging candidate check - they unstage what they staged, delete what they
  wrote while it still holds the bytes they wrote, and remove folders they created when empty; the
  reason ends with `rolled back: nothing this call wrote or staged was left behind`. Pre-existing
  releases and user files are never touched. If a written file changed meanwhile it is left in
  place and the result is FAILED with `ROLLBACK INCOMPLETE` naming it. A release file that exists
  but is not tracked is reported (never deleted) for you to inspect.
- **G4 (dependencies stay inside the visual)** - a static analysis of the visual's own code,
  styles and JSON configuration as the PBIVIZ toolchain (webpack 5, ts-loader, less-loader,
  css-loader) resolves them. It is a classification, not a proof that the bundle contains nothing
  from outside the visual.
  - **Reads**: `import` / `export ... from`, side-effect imports, `import()` (template literals
    by their static prefix), `require()`, `require.resolve()`, `require.context()`,
    `import.meta.webpackContext()`, `new URL(<request>, import.meta.url)`, triple-slash
    references, LESS/CSS `@import` and `url()`, and relative or absolute path strings in the
    visual's JSON files (for example `extends`, `baseUrl` and `paths` in `tsconfig.json`, `file:`
    dependencies in `package.json` and the lockfile, paths in `pbiviz.json`).
  - **Blocks**: a request reaching a file outside the visual that is not allowlisted, a folder
    request (context or template) outside the visual, npm workspaces at the repository root, or
    an absolute path.
  - **Fails closed (`analysis incomplete`)**: a computed request, a package the visual's own
    `package.json` / `package-lock.json` does not declare or lock, inline loader syntax,
    `#` subpath imports, an executable `pbiviz.mjs` / `tsconfig.mjs` / `capabilities.mjs`, a
    `node_modules` folder at the repository root, unreadable or oversized files, junctions and
    links.
  - **Limits**: the contents of `node_modules` are not analysed; TypeScript automatic `@types`
    inclusion from folders above the repository, pnpm/Yarn layouts, lockfile version 1 and R
    scripts are not resolved; text inside JSX that looks like a comment can hide a computed
    import from the lexer (static relative requests are still caught by a raw scan).
- **Cleanup** - only helper-created candidates (record, folder and `release/pbiviz/*` branch
  must match) are removed; unexpected staged, unstaged or untracked data and operations in
  progress are refused, with or without approval. The release branch is always kept.
- **Never (helper or agent)** - force (`switch -C`, `checkout -B`, `branch -f`,
  `push --force`), `reset --hard`, `clean -f`, admin/policy bypass, writing to Prod after a
  merge, or editing a file under any `releases/` folder. The one forced operation in the
  helper is discarding an uncommitted, helper-created candidate worktree, and only with
  `APPROVED:DISCARD-CANDIDATE:<branch>`.
- **Results** - every function returns a status (`PASS`, `BLOCKED`, `NEEDS INPUT`,
  `NEEDS CHECKPOINT`, `CONFLICT`, `FAILED`; integrity: also `PARTIAL`; provenance: `DERIVED` /
  `NOT DERIVABLE`) with a reason and evidence; agents report it verbatim.

### 29.7 Test stage - one candidate per release, rejected releases and `test-sync`

With `PBVIZ_Team_Test` the release branch name stays `release/pbiviz/<Name>/<version>`, so there is
**one candidate per visual and version, always cut from the Prod tip** (a second candidate for the
same version is refused). Flow:

1. Create, build, gate and commit the candidate against Prod (29.3); push it (`APPROVED:PUSH`).
2. Pull request 1: the release branch -> `PBVIZ_Team_Test` (`APPROVED:PR`, then `APPROVED:MERGE`).
3. `Test-PbivizReleaseIntegrity` on the Test merge commit; host-test the package from Test's archive.
4. Pull request 2: the **same, unchanged** release branch -> `PBVIZ_Team_Prod`; then provenance and
   integrity on the Prod merge commit (29.5). Only the Prod result makes an OFFICIAL RELEASE
   distributable.

A release rejected in Test is fixed with a new Dev commit and a **new version** - never by editing
the release branch. The rejected pair stays in Test's archive as history and is never promoted.
Test then still holds the rejected source of that visual, so pull request 1 of the next version may
conflict, or merge cleanly yet leave rejected files behind (step 3 then FAILS on the fingerprint).
The rule: on Test, the visual's whole source scope (plus the allowlisted shared files - the
`sharedFiles` paths in this version's `.release.json`) must equal the release branch. 086
reconciles it on a local integration branch, never in the provider's web conflict editor (that
would commit the resolution onto the release branch):

```powershell
$rel = 'release/pbiviz/Bar/1.0.0.3'
git -C $root switch -c 'test-sync/Bar/1.0.0.3' PBVIZ_Team_Test
git -C $root merge --no-ff --no-commit $rel                 # may report conflicts: expected
git -C $root checkout $rel -- Bar                          # plus each allowlisted shared file
# remove every Bar file outside Bar/releases/ that exists only on Test:
$keep  = git -C $root ls-tree -r --name-only $rel -- Bar
$extra = git -C $root ls-files -- Bar | Where-Object { $_ -notlike 'Bar/releases/*' -and $keep -notcontains $_ }
foreach ($p in $extra) { git -C $root rm -q -- $p }
git -C $root diff --name-only --diff-filter=U               # must be empty
git -C $root diff --cached --name-only PBVIZ_Team_Test      # must list Bar/ paths only
git -C $root commit -m "Merge $rel into Test via test-sync/Bar/1.0.0.3"
```

Then push the integration branch and use it for pull request 1 (`APPROVED:PUSH`, `APPROVED:PR`,
`APPROVED:MERGE`). Step 3 must now show `Status = PASS` with the merge commit's fingerprint equal to
the manifest's. **Stop and report** - do not resolve by hand - when a path outside the visual (and its
allowlisted shared files) differs from a clean merge, when an unmerged path remains, or when a
release pair of another version would change: release pairs that exist only on Test stay as they
are (the archive is append-only). Never merge Test into the release branch or into Prod.

This procedure is plain Git (no helper function). Limit: it has been tested with local
branches only, not against a provider's pull-request UI.
