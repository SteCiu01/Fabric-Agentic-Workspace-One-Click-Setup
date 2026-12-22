# Lifecycle.Tests.ps1
# -------------------------------------------------------------------
# The installed-product lifecycle on real files, through the installer's non-interactive provisioning mode
# (-EmitAgentsTo: payload, generation, native MCP, validation, governance hook, schema-2 manifest; no prerequisites,
# cloning, trust grant, Git or VS Code). Isolated: no VS Code extension is visible, the Copilot runtime home is a
# temporary folder, nothing outside TEMP is read or written.
#   clean install | upgrade from the output of the actual v0.9.0 installer (tag history) with user data |
#   ownership and malformed-configuration preflight | rerun idempotency | user modification kept |
#   authorised repair | interrupted run resumed | rollback to the previous configuration and governance
# Upgrade cases need the v0.9.0 commit in the local Git history (CI checks out the full history).

BeforeDiscovery {
    $script:HasV090 = $false
    try { $null = & git -C (Split-Path -Parent $PSScriptRoot) cat-file -e 'a46da8c:fabric-agentic-installer/Setup-FabricAgenticWorkspace.ps1' 2>$null; $script:HasV090 = ($LASTEXITCODE -eq 0) } catch { }
}

BeforeAll {
    . (Join-Path $PSScriptRoot 'Manifest.Helpers.ps1')
    $script:Repo = Split-Path -Parent $PSScriptRoot
    $script:Installer = Get-InstallerPath
    $script:Base = Join-Path ([IO.Path]::GetTempPath()) ('faw-life-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $script:Base -Force | Out-Null
    $script:Utf8 = New-Object Text.UTF8Encoding($false)
    $script:V090Commit = 'a46da8c'
    $script:HasV090 = $false
    try { $null = & git -C $script:Repo cat-file -e "$($script:V090Commit):fabric-agentic-installer/Setup-FabricAgenticWorkspace.ps1" 2>$null; $script:HasV090 = ($LASTEXITCODE -eq 0) } catch { }
    function Get-Snapshot([string]$Root) {
        $m = [ordered]@{}
        foreach ($f in Get-ChildItem -LiteralPath $Root -Recurse -File -Force | Where-Object { $_.FullName -notmatch '\\installer-backups\\' } | Sort-Object FullName) { $m[$f.FullName.Substring($Root.Length)] = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash }
        return $m
    }
    function Get-Json([string]$Path) { return ([IO.File]::ReadAllText($Path) | ConvertFrom-Json) }
    function Get-BackupIds([string]$Root) { return @(Get-ChildItem -LiteralPath (Join-Path $Root '.github\agent-docs\local\installer-backups') -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d{8}-\d{6}(-[0-9a-f]{6})?$' } | Sort-Object Name | ForEach-Object Name) }
    function New-V090Workspace([string]$Target) {
        $v09 = Join-Path $script:Base 'v090-installer.ps1'
        if (-not (Test-Path -LiteralPath $v09)) {
            $bytes = & git -C $script:Repo show "$($script:V090Commit):fabric-agentic-installer/Setup-FabricAgenticWorkspace.ps1"
            [IO.File]::WriteAllText($v09, (($bytes -join "`r`n") + "`r`n"))
        }
        $r = Invoke-InstallerProvision -Target $Target -Sandbox $script:Base -InstallerPath $v09
        $r.ExitCode | Should -Be 0 -Because "the v0.9.0 installer provisions its own output ($($r.Output | Select-Object -Last 1))"
    }
    $script:Payload = Get-OrgPayload
}
AfterAll { if (Test-Path -LiteralPath $script:Base) { Remove-Item -LiteralPath $script:Base -Recurse -Force -ErrorAction SilentlyContinue } }

Describe 'Clean installation' {
    BeforeAll {
        $script:Clean = Join-Path $script:Base 'clean'
        $script:CleanRun = Invoke-InstallerProvision -Target $script:Clean -Sandbox $script:Base
    }

    It 'completes, generates the 54 agents and validates them (drift 0, 0 FAIL)' {
        $script:CleanRun.TimedOut | Should -BeFalse
        $script:CleanRun.ExitCode | Should -Be 0 -Because (($script:CleanRun.Output -split "`n" | Select-Object -Last 15) -join "`n")
        $script:CleanRun.Output | Should -Match 'Agents generated: 54 of 54'
        $script:CleanRun.Output | Should -Match 'Generation drift: 0 \| organization validator \(with the candidate binding\): 0 FAIL'
        $orgFiles = @((Get-Json (Join-Path $script:Clean '.github\agent-org\organization.json')).agents | ForEach-Object file)
        @(Get-ChildItem -LiteralPath (Join-Path $script:Clean '.github\agents') -Filter '*.agent.md' | ForEach-Object Name | Sort-Object) | Should -Be @($orgFiles | Sort-Object)
    }

    It 'writes every organization source byte-identical to the payload' {
        . (Get-InstallerFunctionLoader 'Get-BytesSha256Hex')
        foreach ($p in $script:Payload.files.Keys) {
            if ($script:Payload.files[$p].class -ne 'TRANSFER') { continue }
            (Get-BytesSha256Hex ([IO.File]::ReadAllBytes((Join-Path $script:Clean ($p -replace '/', '\'))))) | Should -Be $script:Payload.files[$p].sha256 -Because $p
        }
    }

    It 'records a schema-2 manifest last, after a staged run whose phases all completed' {
        $m = Get-Json (Join-Path $script:Clean '.github\agent-docs\installed-manifest.json')
        $m.schemaVersion | Should -Be 2
        $m.productVersion | Should -Be '0.10.0'
        $m.source.payloadCommit | Should -Be $script:Payload.source.commit
        $m.source.sourceConfiguration | Should -Be 'O-931F0145'
        $m.fileCount | Should -Be 206
        @($m.files | Where-Object { $_.source -eq 'payload' }).Count | Should -Be 150
        @($m.files | Where-Object { $_.source -eq 'generated' }).Count | Should -Be 55
        @($m.files | Where-Object { $_.kind -ne 'text' }).Count | Should -Be 0
        $s = Get-Json (Join-Path $script:Clean '.github\agent-docs\local\install-state.json')
        $s.status | Should -Be 'completed'
        @($s.phases.PSObject.Properties.Name) | Should -Be @('backup', 'payload', 'generated', 'binding-inspected', 'binding-candidate', 'validated', 'activated', 'manifested')
    }

    It 'configures the native .mcp.json with exact tools and no deprecated settings' {
        $mcp = Get-Json (Join-Path $script:Clean '.mcp.json')
        @($mcp.mcpServers.PSObject.Properties.Name | Sort-Object) | Should -Be @('fabric-readonly', 'microsoftDocs')
        @($mcp.mcpServers.'fabric-readonly'.tools).Count | Should -Be 42
        @($mcp.mcpServers.microsoftDocs.tools).Count | Should -Be 3
        foreach ($s in $mcp.mcpServers.PSObject.Properties) { @($s.Value.tools) | Should -Not -Contain '*' }
        Test-Path -LiteralPath (Join-Path $script:Clean '.vscode\mcp.json') | Should -BeFalse
        $settings = [IO.File]::ReadAllText((Join-Path $script:Clean '.vscode\settings.json'))
        $settings | Should -Not -Match 'chat\.agentSkillsLocations|chat\.subagents\.allowInvocationsFromSubagents'
    }

    It 'activates the governance hook only after validation, in the canonical binding' {
        $h = Get-Json (Join-Path $script:Clean '.github\hooks\fabric-governance.json')
        @($h.hooks.PSObject.Properties.Name | Sort-Object) | Should -Be @('preToolUse', 'sessionStart', 'userPromptSubmitted')
        $script:CleanRun.Output.IndexOf('Generation drift: 0') | Should -BeLessThan $script:CleanRun.Output.IndexOf('Governance: GOVERNANCE hook=installed')
        $script:CleanRun.Output | Should -Match 'mode=enforce'
    }

    It 'keeps its backup machine-local, git-ignored and outside the agent working files' {
        $ids = @(Get-BackupIds $script:Clean)
        $ids.Count | Should -Be 1
        $bm = Get-Json (Join-Path $script:Clean ".github\agent-docs\local\installer-backups\$($ids[0])\backup-manifest.json")
        $bm.schema | Should -Be 'faw-installer-backup/4'
        $bm.workspace | Should -Be ([IO.Path]::GetFullPath($script:Clean).TrimEnd('\')) -Because 'a set is bound to its workspace'
        $bm.status | Should -Be 'complete' -Because 'the run that wrote it completed'
        $s = Get-Json (Join-Path $script:Clean '.github\agent-docs\local\install-state.json')
        $s.outcome | Should -Match '^completed'
        [IO.File]::ReadAllText((Join-Path $script:Clean '.gitignore')) | Should -Match '(?m)^\.github/agent-docs/local/$'
        $acl = (& icacls.exe (Join-Path $script:Clean ".github\agent-docs\local\installer-backups\$($ids[0])")) -join "`n"
        $acl | Should -Not -Match '(?i)\\Users:|Everyone:|Authenticated Users:' -Because 'only the current user and SYSTEM can read the backup'
    }

    It 'reports honest readiness: folder trust missing is ACTION REQUIRED, never READY' {
        $script:CleanRun.Output | Should -Match 'Runtime folder trust: NOT TRUSTED'
        $script:CleanRun.Output | Should -Match 'Status\s+: ACTION REQUIRED \(Copilot runtime folder trust: NOT TRUSTED'
        $script:CleanRun.Output | Should -Match 'NOT AVAILABLE \(folder not trusted\)'
    }

    It 'a rerun is idempotent: every source unchanged, agents byte-identical' {
        $before = Get-Snapshot (Join-Path $script:Clean '.github\agents')
        $r = Invoke-InstallerProvision -Target $script:Clean -Sandbox $script:Base
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Match 'Organization sources: 0 written, 0 updated, 150 unchanged, 0 repaired, 0 replaced with your copy kept in the backup, 0 kept'
        (Get-Snapshot (Join-Path $script:Clean '.github\agents')) | ConvertTo-Json | Should -Be ($before | ConvertTo-Json)
    }

    It 'Installer Health (-VerifyRoot) passes on the installed product and detects a tampered managed file' {
        $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $envs = @{ VSCODE_EXTENSIONS = (Join-Path $script:Base 'ext'); COPILOT_HOME = (Join-Path $script:Base 'copilot-home') }
        $ok = Invoke-BoundedChild -FilePath $ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"$script:Clean`"" -Environment $envs -TimeoutSec 300
        $ok.ExitCode | Should -Be 3 -Because 'integrity verified, but not operationally ready (folder trust): an integrity success is never READY'
        $ok.Output | Should -Match 'modified 0 \| missing 0'
        $ok.Output | Should -Match 'integrity VERIFIED \| readiness ACTION REQUIRED'
        $f = Join-Path $script:Clean '.github\agent-org\policy\route-policy.json'
        $orig = [IO.File]::ReadAllBytes($f)
        try {
            [IO.File]::WriteAllText($f, ([IO.File]::ReadAllText($f) + ' '))
            $bad = Invoke-BoundedChild -FilePath $ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"$script:Clean`"" -Environment $envs -TimeoutSec 300
            $bad.ExitCode | Should -Be 1
            $bad.Output | Should -Match 'Status\s+: NOT READY'
            $bad.Output | Should -Match 'Verification scripts: not run' -Because 'a modified organization file stops its scripts from being executed'
            $bad.Output | Should -Match 'modified: \.github/agent-org/policy/route-policy\.json'
        } finally { [IO.File]::WriteAllBytes($f, $orig) }
    }

    It 'line endings do not matter: a CRLF copy of a text file has the same recorded integrity' {
        . (Get-InstallerFunctionLoader 'Get-ContentIntegrity', 'Get-BytesSha256Hex')
        $lf = [IO.File]::ReadAllBytes((Join-Path $script:Clean '.github\agent-org\README.md'))
        $crlf = [Text.Encoding]::UTF8.GetBytes(([Text.Encoding]::UTF8.GetString($lf) -replace "`n", "`r`n"))
        (Get-ContentIntegrity $crlf).sha256 | Should -Be (Get-ContentIntegrity $lf).sha256
        (Get-ContentIntegrity $crlf).eol | Should -Be 'crlf'
        (Get-ContentIntegrity $crlf).rawSha256 | Should -Not -Be (Get-ContentIntegrity $lf).rawSha256
    }
}

Describe 'Preflight: ambiguous ownership and malformed configuration stop setup before any change' {

    It '<Case>' -TestCases @(
        @{ Case = 'a user .mcp.json entry with a managed name'; Seed = { param($r) [IO.File]::WriteAllText((Join-Path $r '.mcp.json'), '{"mcpServers":{"fabric-readonly":{"type":"stdio","command":"my-own"}}}') }; Text = "your entry 'fabric-readonly' uses a name the organization manages" }
        @{ Case = 'a legacy .vscode/mcp.json entry with a managed name that an earlier setup did not write'; Seed = { param($r) New-Item -ItemType Directory -Force (Join-Path $r '.vscode') | Out-Null; [IO.File]::WriteAllText((Join-Path $r '.vscode\mcp.json'), '{"servers":{"microsoftDocs":{"type":"http","url":"https://example.invalid/mcp"}}}') }; Text = "the entry 'microsoftDocs' uses a name the organization manages" }
        @{ Case = 'an unreadable .mcp.json'; Seed = { param($r) [IO.File]::WriteAllText((Join-Path $r '.mcp.json'), '{ not json') }; Text = '\.mcp\.json cannot be read safely' }
        @{ Case = 'a .vscode/mcp.json with a syntax error'; Seed = { param($r) New-Item -ItemType Directory -Force (Join-Path $r '.vscode') | Out-Null; [IO.File]::WriteAllText((Join-Path $r '.vscode\mcp.json'), '{ "servers": { ') }; Text = '\.vscode/mcp\.json cannot be read safely' }
    ) {
        param($Case, $Seed, $Text)
        $ws = Join-Path $script:Base ('pre-' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        New-Item -ItemType Directory -Path $ws -Force | Out-Null
        & $Seed $ws
        $before = Get-Snapshot $ws
        $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
        $r.ExitCode | Should -Be 3
        $r.Output | Should -Match $Text
        $r.Output | Should -Match 'nothing was changed'
        $after = Get-Snapshot $ws
        foreach ($k in $before.Keys) { $after[$k] | Should -Be $before[$k] -Because "$k is unchanged" }
        Test-Path -LiteralPath (Join-Path $ws '.github\agent-org') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $ws '.github\agent-docs\local\installer-backups') | Should -BeFalse
    }
}

Describe 'Mandatory migration coverage' {
    It 'the actual v0.9.0 baseline is available, so the upgrade cases run instead of being skipped' {
        # Only an explicit, recorded opt-out (FAW_ALLOW_MISSING_V090=1) may run this file without the baseline.
        if (-not $script:HasV090 -and $env:FAW_ALLOW_MISSING_V090 -eq '1') { Set-ItResult -Skipped -Because 'FAW_ALLOW_MISSING_V090=1: migration coverage explicitly waived for this run'; return }
        $script:HasV090 | Should -BeTrue -Because "the upgrade cases need commit $($script:V090Commit) (clone with full history, e.g. fetch-depth: 0)"
    }
}

Describe 'Upgrade from the output of the actual v0.9.0 installer' {
    BeforeAll {
        $script:Up = Join-Path $script:Base 'upgrade'
        if (-not $script:HasV090) { return }
        New-V090Workspace $script:Up
        # User data an upgrade must keep: an own MCP server, an own hook, edits to a managed skill and agent.
        [IO.File]::WriteAllText((Join-Path $script:Up '.vscode\mcp.json'), "{`n  `"servers`": {`n    `"microsoftDocs`": { `"type`": `"http`", `"url`": `"https://learn.microsoft.com/api/mcp`" },`n    `"FabricIQ`": { `"type`": `"http`", `"url`": `"https://fabriciq.svc.cloud.microsoft/v1/mcp/fabriciq`" },`n    `"myServer`": { `"type`": `"stdio`", `"command`": `"my-tool`" }`n  }`n}`n", $script:Utf8)
        New-Item -ItemType Directory -Force (Join-Path $script:Up '.github\hooks') | Out-Null
        [IO.File]::WriteAllText((Join-Path $script:Up '.github\hooks\my-hook.json'), '{"version":1,"hooks":{"sessionStart":[{"type":"command","powershell":"echo hi"}]}}', $script:Utf8)
        Add-Content -LiteralPath (Join-Path $script:Up '.github\skills\fabric-tmdl\SKILL.md') -Value 'My own TMDL note.'
        Add-Content -LiteralPath (Join-Path $script:Up '.github\agents\014-dax.agent.md') -Value 'My DAX tweak.'
        $script:V090Snapshot = Get-Snapshot $script:Up
        # An upgrade alone never authorizes replacing your changes: without consent it stops before any change
        # (a changed generated agent cannot be kept beside a valid organization); -Repair is the authorization.
        $script:UpNoConsent = Invoke-InstallerProvision -Target $script:Up -Sandbox $script:Base
        $script:AfterNoConsent = Get-Snapshot $script:Up
        $script:UpRun = Invoke-InstallerProvision -Target $script:Up -Sandbox $script:Base -Arguments '-Repair'
        $script:UpgradeBackup = @(Get-BackupIds $script:Up)[-1]
    }

    It 'without consent the upgrade stops before any change and names the conflicts' -Skip:(-not $script:HasV090) {
        $script:UpNoConsent.ExitCode | Should -Be 3 -Because (($script:UpNoConsent.Output -split "`n" | Select-Object -Last 15) -join "`n")
        $script:UpNoConsent.Output | Should -Match 'ONE DECISION ABOUT YOUR FILES'
        $script:UpNoConsent.Output | Should -Match '\.github/skills/fabric-tmdl/SKILL\.md'
        $script:UpNoConsent.Output | Should -Match '\.github/agents/014-dax\.agent\.md \(changed after the last installation\)'
        $script:UpNoConsent.Output | Should -Match 'nothing was changed'
        foreach ($k in $script:V090Snapshot.Keys) { $script:AfterNoConsent[$k] | Should -Be $script:V090Snapshot[$k] -Because "$k is unchanged" }
        @($script:AfterNoConsent.Keys | Where-Object { -not $script:V090Snapshot.Contains($_) }) | Should -BeNullOrEmpty
    }

    It 'the starting point is real v0.9.0 output (schema-1 manifest, retired settings, editor-format MCP file)' -Skip:(-not $script:HasV090) {
        $script:V090Snapshot.Contains('\.github\agent-docs\installed-manifest.json') | Should -BeTrue
        $script:V090Snapshot.Contains('\.vscode\settings.json') | Should -BeTrue
    }

    It 'completes and validates' -Skip:(-not $script:HasV090) {
        $script:UpRun.ExitCode | Should -Be 0 -Because (($script:UpRun.Output -split "`n" | Select-Object -Last 15) -join "`n")
        $script:UpRun.Output | Should -Match 'Upgrading from v0\.9\.0 \(installed manifest schema 1\)'
        $script:UpRun.Output | Should -Match 'Generation drift: 0 \| organization validator \(with the candidate binding\): 0 FAIL'
        (Get-Json (Join-Path $script:Up '.github\agent-docs\installed-manifest.json')).schemaVersion | Should -Be 2
    }

    It 'migrates only the positively identified organization MCP entries and keeps the user entry and file' -Skip:(-not $script:HasV090) {
        $mcp = Get-Json (Join-Path $script:Up '.mcp.json')
        @($mcp.mcpServers.PSObject.Properties.Name | Sort-Object) | Should -Be @('FabricIQ', 'fabric-readonly', 'microsoftDocs')
        $mcp.mcpServers.FabricIQ.url | Should -Be 'https://fabriciq.svc.cloud.microsoft/v1/mcp/fabriciq'
        $legacy = Get-Json (Join-Path $script:Up '.vscode\mcp.json')
        @($legacy.servers.PSObject.Properties.Name) | Should -Be @('myServer')
        $legacy.servers.myServer.command | Should -Be 'my-tool'
        @(Get-ChildItem -LiteralPath (Join-Path $script:Up '.github\agent-docs\local') -Filter 'mcp.json*.bak-*' -File).Count | Should -Be 0 -Because 'the MCP configuration is backed up once, not duplicated'
    }

    It 'with -Repair: keeps the user hook, keeps your edits in the verified backup set and installs the qualified files' -Skip:(-not $script:HasV090) {
        [IO.File]::ReadAllText((Join-Path $script:Up '.github\hooks\my-hook.json')) | Should -Match 'echo hi'
        [IO.File]::ReadAllText((Join-Path $script:Up '.github\skills\fabric-tmdl\SKILL.md')) | Should -Be (Get-OrgPayloadFileText '.github/skills/fabric-tmdl/SKILL.md')
        @(Get-ChildItem -LiteralPath (Join-Path $script:Up '.github\skills\fabric-tmdl') -Filter '*.user-*' -Recurse).Count | Should -Be 0 -Because 'a copy inside an official skill folder would change that skill'
        $m = Get-Json (Join-Path $script:Up '.github\agent-docs\installed-manifest.json')
        $set = Join-Path $script:Up ".github\agent-docs\local\installer-backups\$script:UpgradeBackup"
        foreach ($c in @(@{ p = '.github/skills/fabric-tmdl/SKILL.md'; t = 'My own TMDL note\.' }, @{ p = '.github/agents/014-dax.agent.md'; t = 'My DAX tweak\.' })) {
            $rec = @($m.replacedOfficial | Where-Object { $_.path -eq $c.p })
            $rec.Count | Should -Be 1 -Because "$($c.p) is recorded as replaced"
            $rec[0].backup | Should -Be ".github/agent-docs/local/installer-backups/$script:UpgradeBackup/files/$($c.p)"
            [IO.File]::ReadAllText((Join-Path $set ('files\' + ($c.p -replace '/', '\')))) | Should -Match $c.t
        }
        $script:UpRun.Output | Should -Match 'your previous version of \.github/skills/fabric-tmdl/SKILL\.md is kept in the backup'
        (Get-Json (Join-Path $script:Up '.github\agent-docs\tool-status.json')).officialContentBackup.backupSet | Should -Be $script:UpgradeBackup
    }

    It 'does not write the retired settings and does not remove the values v0.9.0 wrote' -Skip:(-not $script:HasV090) {
        $script:UpRun.Output | Should -Match 'Kept as they are \(written by an earlier release, no longer used, harmless\): chat\.agentSkillsLocations, chat\.subagents\.allowInvocationsFromSubagents'
        Test-Path -LiteralPath (Join-Path $script:Up '.github\agent-docs\guardrail-status.json') | Should -BeFalse
    }

    It 'a user edit of an organization source on a same-version rerun is kept and reported, never overwritten' -Skip:(-not $script:HasV090) {
        $role = Join-Path $script:Up '.github\agent-org\roles\014-dax.md'
        Add-Content -LiteralPath $role -Value 'User edit.'
        $r = Invoke-InstallerProvision -Target $script:Up -Sandbox $script:Base
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Match '1 kept as you changed them'
        [IO.File]::ReadAllText($role) | Should -Match 'User edit\.'
        $r.Output | Should -Match 'Status\s+: NOT READY'
        (Get-Json (Join-Path $script:Up '.github\agent-docs\installed-manifest.json')).userModifiedKept | Should -Be @('.github/agent-org/roles/014-dax.md')
    }

    It 'an authorised repair restores the qualified source and keeps the user version next to it' -Skip:(-not $script:HasV090) {
        $r = Invoke-InstallerProvision -Target $script:Up -Sandbox $script:Base -Arguments '-Repair'
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Match '1 replaced with your copy kept in the backup'
        [IO.File]::ReadAllText((Join-Path $script:Up '.github\agent-org\roles\014-dax.md')) | Should -Be (Get-OrgPayloadFileText '.github/agent-org/roles/014-dax.md')
        $rec = @((Get-Json (Join-Path $script:Up '.github\agent-docs\installed-manifest.json')).replacedOfficial | Where-Object { $_.path -eq '.github/agent-org/roles/014-dax.md' })
        $rec.Count | Should -Be 1
        [IO.File]::ReadAllText((Join-Path $script:Up ($rec[0].backup -replace '/', '\'))) | Should -Match 'User edit\.'
    }

    It 'an interrupted run is resumed by the next run, which keeps the first backup as the rollback point' -Skip:(-not $script:HasV090) {
        $r1 = Invoke-InstallerProvision -Target $script:Up -Sandbox $script:Base -Environment @{ FABRIC_AGENTIC_TEST_FAULT = 'generated' }
        $r1.ExitCode | Should -Be 1
        $r1.Output | Should -Match "test fault injected after phase 'generated'"
        $s1 = Get-Json (Join-Path $script:Up '.github\agent-docs\local\install-state.json')
        $s1.status | Should -Be 'failed'
        $r2 = Invoke-InstallerProvision -Target $script:Up -Sandbox $script:Base
        $r2.ExitCode | Should -Be 0
        $r2.Output | Should -Match "did not complete \(last phase 'generated', failed\)"
        $s2 = Get-Json (Join-Path $script:Up '.github\agent-docs\local\install-state.json')
        $s2.status | Should -Be 'completed'
        $s2.backupId | Should -Be $s1.backupId
        $s2.resumedFrom | Should -Be 'generated'
    }

    It 'rollback of the upgrade run restores the v0.9.0 configuration and governance' -Skip:(-not $script:HasV090) {
        $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        # Undo the later runs first (newest first), then the upgrade itself.
        foreach ($id in @(Get-BackupIds $script:Up | Sort-Object -Descending)) {
            $r = Invoke-BoundedChild -FilePath $ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -Rollback `"$script:Up`" -BackupId $id" -TimeoutSec 300
            $r.ExitCode | Should -Be 0 -Because $r.Output
            if ($id -eq $script:UpgradeBackup) { break }
        }
        $now = Get-Snapshot $script:Up
        foreach ($k in $script:V090Snapshot.Keys) { $now[$k] | Should -Be $script:V090Snapshot[$k] -Because "$k is back to its v0.9.0 state" }
        # The rollback state record is the one file a rollback adds by design (its persistent outcome).
        @($now.Keys | Where-Object { -not $script:V090Snapshot.Contains($_) -and $_ -ne '\.github\agent-docs\local\rollback-state.json' }) | Should -BeNullOrEmpty -Because 'files the runs created are removed again (backups and rollback copies are kept under installer-backups)'
        (Get-Json (Join-Path $script:Up '.github\agent-docs\local\rollback-state.json')).status | Should -Be 'completed'
        Test-Path -LiteralPath (Join-Path $script:Up '.mcp.json') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:Up '.github\hooks\fabric-governance.json') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:Up '.github\agent-org') | Should -BeFalse
        (Get-Json (Join-Path $script:Up '.github\agent-docs\installed-manifest.json')).schemaVersion | Should -Be 1
    }
}

Describe 'Backup sets and resume records are trusted only inside the workspace' {
    BeforeAll { $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe' }

    It 'a backup set with a path that leaves the workspace is not applied at all' {
        $ws = Join-Path $script:Base 'rb\ws'
        $set = Join-Path $ws '.github\agent-docs\local\installer-backups\20000101-000000'
        New-Item -ItemType Directory -Path (Join-Path $set 'files\.github') -Force | Out-Null
        $outsideDel = Join-Path $script:Base 'outside-del.txt'; [IO.File]::WriteAllText($outsideDel, 'keep me')
        $outsideWrite = Join-Path $script:Base 'outside-write.txt'
        [IO.File]::WriteAllText((Join-Path $set 'files\.github\inside.txt'), 'restored')
        New-Item -ItemType Directory -Path (Join-Path $ws '.github') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $ws '.github\inside.txt'), 'current')
        $entries = @(
            [ordered]@{ path = '..\..\outside-write.txt'; existed = $true; rawSha256 = $null }
            [ordered]@{ path = '../../outside-del.txt'; existed = $false; rawSha256 = $null }
            [ordered]@{ path = 'C:\Windows\x.txt'; existed = $false; rawSha256 = $null }
            [ordered]@{ path = '.github/inside.txt'; existed = $true; rawSha256 = $null }
        )
        [IO.File]::WriteAllText((Join-Path $set 'backup-manifest.json'), ([ordered]@{ schema = 'faw-installer-backup/1'; id = '20000101-000000'; entries = $entries } | ConvertTo-Json -Depth 4))
        $r = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$script:Installer`" -Rollback `"$ws`" -BackupId 20000101-000000" -TimeoutSec 300
        $r.ExitCode | Should -Be 1 -Because $r.Output
        $r.Output | Should -Match 'refused: unsafe path in the set'
        [IO.File]::ReadAllText($outsideDel) | Should -Be 'keep me'
        Test-Path -LiteralPath $outsideWrite | Should -BeFalse
        $r.Output | Should -Match 'No file was restored or removed'
        [IO.File]::ReadAllText((Join-Path $ws '.github\inside.txt')) | Should -Be 'current' -Because 'an altered set is not applied at all'
    }

    It 'a resume record naming a backup folder outside the workspace is not used' {
        $ws = Join-Path $script:Base 'resume'
        (Invoke-InstallerProvision -Target $ws -Sandbox $script:Base).ExitCode | Should -Be 0
        $state = Join-Path $ws '.github\agent-docs\local\install-state.json'
        [IO.File]::WriteAllText($state, '{ "schema": "faw-install-state/1", "status": "failed", "phase": "generated", "backupId": "..\\..\\..\\..\\..\\escape" }')
        $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 10) -join "`n")
        $r.Output | Should -Match "backup id .* is not valid; a new backup set is used"
        Test-Path -LiteralPath (Join-Path $script:Base 'escape') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path (Split-Path $ws -Parent) 'escape') | Should -BeFalse
        (Get-Json $state).backupId | Should -Match '^\d{8}-\d{6}-[0-9a-f]{6}$'
    }
}

Describe 'Readiness and resume edge cases' {
    BeforeAll { $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe' }

    It 'a trusted workspace without Node.js is ACTION REQUIRED, never READY (the MCP launchers cannot start)' {
        $ws = Join-Path $script:Base 'nonode'
        (Invoke-InstallerProvision -Target $ws -Sandbox $script:Base).ExitCode | Should -Be 0
        $cp = Join-Path $script:Base 'nonode-home'; New-Item -ItemType Directory -Path $cp -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $cp 'config.json'), ('{ "trustedFolders": ["' + $ws.Replace('\', '\\') + '"] }'))
        $nodeDirs = @(Get-Command node -All -ErrorAction SilentlyContinue | ForEach-Object { (Split-Path $_.Source -Parent).TrimEnd('\').ToLowerInvariant() })
        $path = (@($env:PATH -split ';' | Where-Object { $_ -and ($nodeDirs -notcontains $_.TrimEnd('\').ToLowerInvariant()) }) -join ';')
        $r = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$script:Installer`" -VerifyRoot `"$ws`"" -Environment @{ COPILOT_HOME = $cp; PATH = $path } -TimeoutSec 300
        $r.Output | Should -Match 'Status\s+: ACTION REQUIRED \(Node\.js missing' -Because $r.Output
        $r.Output | Should -Not -Match 'Status\s+: READY'
    }

    It 'a resumed upgrade does not keep the interrupted run''s own generated agents as user copies' -Skip:(-not $script:HasV090) {
        $ws = Join-Path $script:Base 'resume-upgrade'
        New-V090Workspace $ws
        $r1 = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base -Environment @{ FABRIC_AGENTIC_TEST_FAULT = 'generated' }
        $r1.ExitCode | Should -Be 1
        $before = @(Get-ChildItem -LiteralPath (Join-Path $ws '.github\agents') -Filter '*.user-*' -File -ErrorAction SilentlyContinue).Count
        $r2 = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
        $r2.ExitCode | Should -Be 0 -Because (($r2.Output -split "`n" | Select-Object -Last 10) -join "`n")
        @(Get-ChildItem -LiteralPath (Join-Path $ws '.github\agents') -Filter '*.user-*' -File -ErrorAction SilentlyContinue).Count | Should -Be $before
        $r2.Output | Should -Not -Match 'your changed agent is kept in the backup'
    }
}

Describe 'A moved workspace is repaired by running setup again' {
    It 're-binds the governance hook to the new folder and validates' {
        $old = Join-Path $script:Base 'move-src'
        (Invoke-InstallerProvision -Target $old -Sandbox $script:Base).ExitCode | Should -Be 0
        $new = Join-Path $script:Base 'move dst'
        Move-Item -LiteralPath $old -Destination $new
        $r = Invoke-InstallerProvision -Target $new -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match 'Generation drift: 0 \| organization validator \(with the candidate binding\): 0 FAIL'
        $hook = [IO.File]::ReadAllText((Join-Path $new '.github\hooks\fabric-governance.json'))
        $hook.Contains('move-src') | Should -BeFalse -Because 'the hook names the folder it now lives in'
        $hook.Contains('move dst') | Should -BeTrue
        @(Get-ChildItem -LiteralPath (Join-Path $new '.github\hooks') -Filter '*.validating' -File -ErrorAction SilentlyContinue).Count | Should -Be 0
    }
}

Describe 'Rollback validates the whole backup set before any change; application failures leave a recovery record' {
    BeforeAll {
        $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        function New-RollbackFixture([string]$Name) {
            $ws = Join-Path $script:Base $Name
            $id = '20000101-000000-abcdef'
            $set = Join-Path $ws ".github\agent-docs\local\installer-backups\$id"
            New-Item -ItemType Directory -Path (Join-Path $set 'files\.github'), (Join-Path $ws '.github') -Force | Out-Null
            $entries = @()
            foreach ($n in 'a', 'b', 'c') {
                [IO.File]::WriteAllText((Join-Path $set "files\.github\$n.txt"), "original $n")
                [IO.File]::WriteAllText((Join-Path $ws ".github\$n.txt"), "current $n")
                $entries += [ordered]@{ path = ".github/$n.txt"; existed = $true; rawSha256 = (Get-FileHash -LiteralPath (Join-Path $set "files\.github\$n.txt") -Algorithm SHA256).Hash }
            }
            [IO.File]::WriteAllText((Join-Path $set 'backup-manifest.json'), ([ordered]@{ schema = 'faw-installer-backup/2'; id = $id; entries = $entries } | ConvertTo-Json -Depth 4))
            return [pscustomobject]@{ ws = $ws; set = $set; id = $id }
        }
        function Invoke-Rollback($Fx) { Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$script:Installer`" -Rollback `"$($Fx.ws)`" -BackupId $($Fx.id)" -TimeoutSec 300 }
        function Get-Current($Fx) { @('a', 'b', 'c' | ForEach-Object { [IO.File]::ReadAllText((Join-Path $Fx.ws ".github\$_.txt")) }) }
    }

    It 'a set whose LAST entry lost its copy is refused before the first entry is restored' {
        $fx = New-RollbackFixture 'rb-missing'
        Remove-Item -LiteralPath (Join-Path $fx.set 'files\.github\c.txt')
        $r = Invoke-Rollback $fx
        $r.ExitCode | Should -Be 1 -Because $r.Output
        $r.Output | Should -Match 'the backup copy of \.github/c\.txt is missing'
        $r.Output | Should -Match 'No file was restored or removed'
        Get-Current $fx | Should -Be @('current a', 'current b', 'current c')
    }

    It 'a set with a corrupted copy (hash mismatch) is refused before any change' {
        $fx = New-RollbackFixture 'rb-corrupt'
        [IO.File]::WriteAllText((Join-Path $fx.set 'files\.github\b.txt'), 'tampered')
        $r = Invoke-Rollback $fx
        $r.ExitCode | Should -Be 1
        $r.Output | Should -Match 'the backup copy of \.github/b\.txt does not match its recorded SHA-256'
        Get-Current $fx | Should -Be @('current a', 'current b', 'current c')
    }

    It 'a set with a duplicate path or a copy without a recorded hash is refused' {
        $fx = New-RollbackFixture 'rb-dup'
        $m = Get-Json (Join-Path $fx.set 'backup-manifest.json')
        $entries = @($m.entries) + @([ordered]@{ path = '.github/A.txt'; existed = $true; rawSha256 = $m.entries[0].rawSha256 }, [ordered]@{ path = '.github/d.txt'; existed = $true; rawSha256 = $null })
        [IO.File]::WriteAllText((Join-Path $fx.set 'backup-manifest.json'), ([ordered]@{ schema = 'faw-installer-backup/2'; id = $fx.id; entries = $entries } | ConvertTo-Json -Depth 4))
        $r = Invoke-Rollback $fx
        $r.ExitCode | Should -Be 1
        $r.Output | Should -Match 'duplicate entry: \.github/A\.txt'
        $r.Output | Should -Match 'entry \.github/d\.txt has no recorded SHA-256'
        Get-Current $fx | Should -Be @('current a', 'current b', 'current c')
    }

    It 'a file Windows will not replace stops the rollback with a non-zero result and a recovery record; a second run finishes it' {
        $fx = New-RollbackFixture 'rb-locked'
        # Readable (so it can be secured first) but not replaceable: Windows refuses the restore of this one file.
        $lock = [IO.File]::Open((Join-Path $fx.ws '.github\b.txt'), 'Open', 'Read', 'Read')
        try {
            $r = Invoke-Rollback $fx
            $r.ExitCode | Should -Be 1 -Because $r.Output
            $r.Output | Should -Match 'ROLLBACK FAILED'
            $rec = @(Get-ChildItem -LiteralPath (Split-Path $fx.set -Parent) -Recurse -Filter 'rollback-recovery.json')
            $rec.Count | Should -Be 1
            $j = Get-Json $rec[0].FullName
            $j.status | Should -Be 'failed'
            $j.failed.operation | Should -Match 'b\.txt'
            @($j.done) | Should -Contain 'restore .github/a.txt'
            @($j.pending) | Should -Contain 'restore .github/c.txt'
        } finally { $lock.Dispose() }
        $r2 = Invoke-Rollback $fx
        $r2.ExitCode | Should -Be 0 -Because $r2.Output
        Get-Current $fx | Should -Be @('original a', 'original b', 'original c')
    }
}

Describe 'Filesystem containment: junctions are refused, their targets stay unchanged' {
    BeforeAll {
        $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        function New-Junction([string]$Link, [string]$Target) { $null = & cmd.exe /c mklink /J "$Link" "$Target" 2>&1; return (Test-Path -LiteralPath $Link) }
    }

    It 'a managed folder that is a junction stops setup before any change' {
        $ws = Join-Path $script:Base 'junction-ws'; $outside = Join-Path $script:Base 'junction-outside'
        New-Item -ItemType Directory -Path (Join-Path $ws '.github'), $outside -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $outside 'keep.txt'), 'outside')
        if (-not (New-Junction (Join-Path $ws '.github\skills') $outside)) { Set-ItResult -Skipped -Because 'junctions cannot be created here (environment-blocked)'; return }
        $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
        $r.ExitCode | Should -Be 3 -Because (($r.Output -split "`n" | Select-Object -Last 8) -join "`n")
        $r.Output | Should -Match '\.github/skills is a junction'
        @(Get-ChildItem -LiteralPath $outside -Recurse -Force).Count | Should -Be 1 -Because 'nothing was written through the junction'
        Test-Path -LiteralPath (Join-Path $ws '.github\agent-org') | Should -BeFalse
    }

    It 'a backup set entry whose workspace path runs through a junction is refused; the target is unchanged' {
        $ws = Join-Path $script:Base 'junction-rb'; $outside = Join-Path $script:Base 'junction-rb-outside'
        $id = '20000101-000000-abcdef'
        $set = Join-Path $ws ".github\agent-docs\local\installer-backups\$id"
        New-Item -ItemType Directory -Path (Join-Path $set 'files\.github\linked'), $outside -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $outside 'x.txt'), 'outside')
        [IO.File]::WriteAllText((Join-Path $set 'files\.github\linked\x.txt'), 'from backup')
        if (-not (New-Junction (Join-Path $ws '.github\linked') $outside)) { Set-ItResult -Skipped -Because 'junctions cannot be created here (environment-blocked)'; return }
        $e = [ordered]@{ path = '.github/linked/x.txt'; existed = $true; rawSha256 = (Get-FileHash -LiteralPath (Join-Path $set 'files\.github\linked\x.txt') -Algorithm SHA256).Hash }
        [IO.File]::WriteAllText((Join-Path $set 'backup-manifest.json'), ([ordered]@{ schema = 'faw-installer-backup/2'; id = $id; entries = @($e) } | ConvertTo-Json -Depth 4))
        $r = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$script:Installer`" -Rollback `"$ws`" -BackupId $id" -TimeoutSec 300
        $r.ExitCode | Should -Be 1 -Because $r.Output
        $r.Output | Should -Match 'is a junction'
        [IO.File]::ReadAllText((Join-Path $outside 'x.txt')) | Should -Be 'outside'
    }
}

Describe 'Installer Health integrity: complete inventory, trusted scripts, machine-readable result' {
    BeforeAll {
        $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $script:H = Join-Path $script:Base 'health'
        (Invoke-InstallerProvision -Target $script:H -Sandbox $script:Base).ExitCode | Should -Be 0
        $script:HEnv = @{ VSCODE_EXTENSIONS = (Join-Path $script:Base 'ext'); COPILOT_HOME = (Join-Path $script:Base 'copilot-home') }
        function Invoke-Health([string]$Extra = '') { Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"$script:H`" $Extra" -Environment $script:HEnv -TimeoutSec 300 }
    }

    It '-Json prints the three dimensions with the same exit code' {
        $r = Invoke-Health '-Json'
        $r.ExitCode | Should -Be 3
        $j = $r.Output | ConvertFrom-Json
        $j.schema | Should -Be 'faw-installer-health/1'
        $j.dimensions.integrity | Should -Be 'VERIFIED'
        $j.dimensions.readiness | Should -Be 'ACTION REQUIRED'
        $j.integrity.identity | Should -Be 'MATCH'
        $j.governance.execution | Should -Be 'DEMONSTRATED'
        $j.mcp.runtimeAvailabilityObserved | Should -Match 'not observed'
        $j.exitCode | Should -Be 3
    }

    It 'a manifest cannot certify a reduced inventory of its own' {
        $mp = Join-Path $script:H '.github\agent-docs\installed-manifest.json'
        $orig = [IO.File]::ReadAllBytes($mp)
        try {
            $m = Get-Json $mp
            $m.files = @($m.files | Where-Object { $_.path -notlike '.github/agent-org/policy/*' })
            [IO.File]::WriteAllText($mp, ($m | ConvertTo-Json -Depth 6))
            $r = Invoke-Health
            $r.ExitCode | Should -Be 1 -Because $r.Output
            $r.Output | Should -Match 'Status\s+: NOT READY \(the installed manifest omits'
        } finally { [IO.File]::WriteAllBytes($mp, $orig) }
    }

    It 'a modified verification script is never executed' {
        $gen = Join-Path $script:H '.github\agent-org\tools\Build-AgentOrganization.ps1'
        $marker = Join-Path $script:Base 'health-marker.txt'
        $orig = [IO.File]::ReadAllBytes($gen)
        try {
            [IO.File]::WriteAllText($gen, "[IO.File]::WriteAllText('$marker', 'executed')`n" + [Text.Encoding]::UTF8.GetString($orig))
            $r = Invoke-Health
            $r.ExitCode | Should -Be 1
            $r.Output | Should -Match 'generation drift NOT RUN'
            Test-Path -LiteralPath $marker | Should -BeFalse -Because 'scripts that differ from the embedded payload are not run'
        } finally { [IO.File]::WriteAllBytes($gen, $orig) }
    }

    It 'MCP readiness is evaluated from the current .mcp.json content (I-90 .. I-97)' {
        $mcp = Join-Path $script:H '.mcp.json'
        $envRec = Join-Path $script:H '.github\agent-docs\local\agent-org-environment.json'
        $origMcp = [IO.File]::ReadAllBytes($mcp); $origEnv = [IO.File]::ReadAllBytes($envRec); $stamp = (Get-Item -LiteralPath $mcp).LastWriteTimeUtc
        $mcpActions = { param($j) @(@($j.actions) | Where-Object { $_ -match 'MCP|mcp\.json' }) }
        try {
            # I-90 valid: every required binding valid now, nothing stale, no MCP action; never READY from the installer alone
            $j = (Invoke-Health '-Json').Output | ConvertFrom-Json
            $j.mcp.fileState | Should -Be 'present'
            @($j.mcp.configurationValid).Count | Should -BeGreaterThan 0
            @(& $mcpActions $j) | Should -BeNullOrEmpty
            $j.status | Should -Not -Be 'READY' -Because 'folder trust is not granted in the sandbox (I-97: other NOT READY causes stay visible)'
            # I-95 a change of your own entries only: a note, not an action
            $doc = [IO.File]::ReadAllText($mcp) | ConvertFrom-Json
            $doc.mcpServers | Add-Member -NotePropertyName 'my-own' -NotePropertyValue ([pscustomobject]@{ type = 'stdio'; command = 'my-tool' })
            [IO.File]::WriteAllText($mcp, ($doc | ConvertTo-Json -Depth 8))
            $j = (Invoke-Health '-Json').Output | ConvertFrom-Json
            @(& $mcpActions $j) | Should -BeNullOrEmpty
            $j.mcp.contentChangedSinceDetection | Should -BeTrue
            # I-93 + I-94 a managed binding changed with the timestamp left as it was: not valid and STALE
            $doc = [Text.Encoding]::UTF8.GetString($origMcp) | ConvertFrom-Json
            $key = @($doc.mcpServers.PSObject.Properties | Where-Object { $_.Value.type -eq 'http' } | Select-Object -First 1)[0].Name
            $doc.mcpServers.$key.url = 'https://example.invalid/mcp'
            [IO.File]::WriteAllText($mcp, ($doc | ConvertTo-Json -Depth 8)); (Get-Item -LiteralPath $mcp).LastWriteTimeUtc = $stamp
            $j = (Invoke-Health '-Json').Output | ConvertFrom-Json
            @($j.mcp.configurationInvalid) -join ' ' | Should -Match ([regex]::Escape($key))
            @($j.mcp.stale) -join ' ' | Should -Match ([regex]::Escape($key))
            @(& $mcpActions $j) -join ' ' | Should -Match 'STALE'
            # I-92 malformed
            [IO.File]::WriteAllText($mcp, '{ "mcpServers": { ')
            $j = (Invoke-Health '-Json').Output | ConvertFrom-Json
            $j.mcp.fileState | Should -Be 'malformed'
            @(& $mcpActions $j) -join ' ' | Should -Match 'cannot be read'
            # I-91 removed
            Remove-Item -LiteralPath $mcp
            $r = Invoke-Health '-Json'; $j = $r.Output | ConvertFrom-Json
            $j.mcp.fileState | Should -Be 'absent'
            @(& $mcpActions $j) -join ' ' | Should -Match '\.mcp\.json is missing'
            $r.ExitCode | Should -Be 3
            # I-96 recorded-vs-current mismatch: the file is unchanged, the record of the last detection is not
            [IO.File]::WriteAllBytes($mcp, $origMcp)
            $e = [Text.Encoding]::UTF8.GetString($origEnv) | ConvertFrom-Json
            $srv = @($e.servers.PSObject.Properties | Where-Object { $_.Value.configurationState -eq 'valid' } | Select-Object -First 1)[0]
            $srv.Value.configurationState = 'absent'
            [IO.File]::WriteAllText($envRec, ($e | ConvertTo-Json -Depth 10))
            $j = (Invoke-Health '-Json').Output | ConvertFrom-Json
            @($j.mcp.stale).Count | Should -BeGreaterThan 0
            @(& $mcpActions $j) -join ' ' | Should -Match 'STALE'
        } finally { [IO.File]::WriteAllBytes($mcp, $origMcp); [IO.File]::WriteAllBytes($envRec, $origEnv) }
    }

    It 'GOV-04: the qualified session-event reader and ownership library are delivered, and the hook fails closed without them' {
        foreach ($rel in '.github/agent-org/runtime/session-events.ps1', '.github/agent-org/runtime/ownership.ps1', '.github/agent-org/runtime/governance-hook.ps1', '.github/agent-org/runtime/authorization.ps1') {
            (Get-FileHash -LiteralPath (Join-Path $script:H ($rel -replace '/', '\')) -Algorithm SHA256).Hash | Should -Be $script:Payload.files[$rel].sha256 -Because "$rel is the qualified version"
        }
        $script:Payload.files['.github/agent-org/runtime/governance-hook.ps1'].sha256 | Should -Match '^EA7EE7F0'
        $script:Payload.files['.github/agent-org/runtime/authorization.ps1'].sha256 | Should -Match '^23BFAF5B'
        $m = Get-Json (Join-Path $script:H '.github\agent-docs\installed-manifest.json')
        @($m.files | Where-Object { $_.path -in @('.github/agent-org/runtime/session-events.ps1', '.github/agent-org/runtime/ownership.ps1') }).Count | Should -Be 2
        (Get-Json (Join-Path $script:H '.github\agent-docs\local\governance-execution.json')).status | Should -Be 'DEMONSTRATED'
        $se = Join-Path $script:H '.github\agent-org\runtime\session-events.ps1'
        $orig = [IO.File]::ReadAllBytes($se)
        $tool = Join-Path $script:H '.github\agent-org\tools\Install-GovernanceHooks.ps1'
        try {
            Remove-Item -LiteralPath $se
            $v = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$tool`" -WorkspaceRoot `"$script:H`" -Verify" -Environment $script:HEnv -TimeoutSec 300
            $v.ExitCode | Should -Not -Be 0
            $v.Output | Should -Match 'GOVERNANCE-EXECUTION NOT DEMONSTRATED'
            $v.Output | Should -Match 'expected allow, got (block|deny)' -Because 'without the reader the hook denies; it never allows'
            $j = (Invoke-Health '-Json').Output | ConvertFrom-Json
            $j.status | Should -Match '^NOT READY'
            @($j.integrity.missing) | Should -Contain '.github/agent-org/runtime/session-events.ps1'
        } finally {
            [IO.File]::WriteAllBytes($se, $orig)
            $v = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$tool`" -WorkspaceRoot `"$script:H`" -Verify" -Environment $script:HEnv -TimeoutSec 300
        }
        $v.Output | Should -Match 'GOVERNANCE-EXECUTION DEMONSTRATED'
    }

    It 'an unexpected error in -Json mode is still one JSON document, without a prompt' {
        $r = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"C:\bad|path`" -Json" -Environment $script:HEnv -TimeoutSec 120
        $r.TimedOut | Should -BeFalse -Because 'no prompt waits for input'
        $r.ExitCode | Should -Be 1
        $j = $r.Output | ConvertFrom-Json
        $j.status | Should -Be 'ERROR'
        $j.exitCode | Should -Be 1
    }
}

Describe 'Governance activation: the active binding is replaced only by a validated candidate' {
    BeforeAll {
        $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $script:G0 = Join-Path $script:Base 'gov-src'
        (Invoke-InstallerProvision -Target $script:G0 -Sandbox $script:Base).ExitCode | Should -Be 0
        $script:G = Join-Path $script:Base 'gov moved'
        Move-Item -LiteralPath $script:G0 -Destination $script:G
        $script:Hook = Join-Path $script:G '.github\hooks\fabric-governance.json'
        $script:OldHook = (Get-FileHash -LiteralPath $script:Hook -Algorithm SHA256).Hash
    }

    It 'an interruption at <Phase> keeps the previous binding and is resumed by the next run' -TestCases @(
        @{ Phase = 'binding-inspected'; Mode = '' }
        @{ Phase = 'binding-candidate'; Mode = 'kill' }
        @{ Phase = 'validated'; Mode = '' }
    ) {
        param($Phase, $Mode)
        $envs = @{ FABRIC_AGENTIC_TEST_FAULT = $Phase }; if ($Mode) { $envs['FABRIC_AGENTIC_TEST_FAULT_MODE'] = $Mode }
        $r = Invoke-InstallerProvision -Target $script:G -Sandbox $script:Base -Environment $envs
        $r.ExitCode | Should -Not -Be 0
        (Get-FileHash -LiteralPath $script:Hook -Algorithm SHA256).Hash | Should -Be $script:OldHook -Because 'the active binding is untouched before activation'
        $s = Get-Json (Join-Path $script:G '.github\agent-docs\local\install-state.json')
        $s.status | Should -Be $(if ($Mode -eq 'kill') { 'running' } else { 'failed' }) -Because 'an abrupt end leaves the run recorded as incomplete (no trap needed)'
        $s.phase | Should -Be $Phase
        $h = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"$script:G`"" -Environment @{ COPILOT_HOME = (Join-Path $script:Base 'copilot-home') } -TimeoutSec 300
        $h.ExitCode | Should -Be 1
        $h.Output | Should -Match 'the last installation did not complete'
    }

    It 'the next run completes: the binding names the new folder and execution is demonstrated' {
        $r = Invoke-InstallerProvision -Target $script:G -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match 'did not complete \(last phase'
        $r.Output | Should -Match 'Registered-command verification: GOVERNANCE-EXECUTION DEMONSTRATED'
        [IO.File]::ReadAllText($script:Hook).Contains('gov moved') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:G '.github\agent-docs\local\governance-candidate') | Should -BeFalse
    }
}

Describe 'Your files and concurrent runs' {
    It 'your own .vscode/tasks.json is kept (no consent in a non-interactive run) and reported' {
        $ws = Join-Path $script:Base 'tasks-ws'
        New-Item -ItemType Directory -Path (Join-Path $ws '.vscode') -Force | Out-Null
        $mine = "{`n  // mine`n  `"version`": `"2.0.0`", `"tasks`": [ { `"label`": `"build`", `"type`": `"shell`", `"command`": `"make`" } ]`n}`n"
        [IO.File]::WriteAllText((Join-Path $ws '.vscode\tasks.json'), $mine)
        $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match 'Kept as it is \(yours\): \.vscode/tasks\.json'
        [IO.File]::ReadAllText((Join-Path $ws '.vscode\tasks.json')) | Should -Be $mine
        (Get-Json (Join-Path $ws '.github\agent-docs\installed-manifest.json')).tasksFile | Should -Be 'yours (kept)'
    }

    It 'MCP files with comments (JSONC) are accepted: your legacy file is kept byte for byte, your .mcp.json comment survives' {
        $ws = Join-Path $script:Base 'jsonc-mcp'
        New-Item -ItemType Directory -Path (Join-Path $ws '.vscode') -Force | Out-Null
        $legacy = "{`n  // mine`n  `"servers`": {`n    `"myServer`": { `"type`": `"stdio`", `"command`": `"my-tool`" }`n  }`n}`n"
        [IO.File]::WriteAllText((Join-Path $ws '.vscode\mcp.json'), $legacy)
        [IO.File]::WriteAllText((Join-Path $ws '.mcp.json'), "{`n  // my native servers`n  `"mcpServers`": {`n    `"mine`": { `"type`": `"stdio`", `"command`": `"my-tool`" }`n  }`n}`n")
        $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        [IO.File]::ReadAllText((Join-Path $ws '.vscode\mcp.json')) | Should -Be $legacy
        $native = [IO.File]::ReadAllText((Join-Path $ws '.mcp.json'))
        $native | Should -Match '// my native servers'
        $native | Should -Match '"mine"'
        $native | Should -Match '"fabric-readonly"'
    }

    It 'a second installation of the same workspace stops while the first holds the lock' {
        $ws = Join-Path $script:Base 'locked-ws'
        New-Item -ItemType Directory -Path (Join-Path $ws '.github\agent-docs\local') -Force | Out-Null
        $fs = New-Object IO.FileStream((Join-Path $ws '.github\agent-docs\local\install.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
        try {
            $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
            $r.ExitCode | Should -Be 3 -Because (($r.Output -split "`n" | Select-Object -Last 8) -join "`n")
            $r.Output | Should -Match 'Another installation or rollback is running'
            Test-Path -LiteralPath (Join-Path $ws '.github\agent-org') | Should -BeFalse
        } finally { $fs.Dispose() }
    }

    It 'an interrupted run whose backup set was damaged is not resumed from that set (kept, new set started)' {
        $ws = Join-Path $script:Base 'damaged-resume'
        (Invoke-InstallerProvision -Target $ws -Sandbox $script:Base -Environment @{ FABRIC_AGENTIC_TEST_FAULT = 'payload' }).ExitCode | Should -Be 1
        $s = Get-Json (Join-Path $ws '.github\agent-docs\local\install-state.json')
        $set = Join-Path $ws ".github\agent-docs\local\installer-backups\$($s.backupId)"
        $bm = Get-Json (Join-Path $set 'backup-manifest.json')
        $bm.entries = @($bm.entries) + @([ordered]@{ path = '.github/ghost.txt'; existed = $true; rawSha256 = ('A' * 64) })
        [IO.File]::WriteAllText((Join-Path $set 'backup-manifest.json'), ($bm | ConvertTo-Json -Depth 5))
        $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match "backup set $($s.backupId) is not usable"
        (Get-Json (Join-Path $ws '.github\agent-docs\local\install-state.json')).backupId | Should -Not -Be $s.backupId
        Test-Path -LiteralPath $set | Should -BeTrue -Because 'the damaged set is kept as it is'
    }
}

Describe 'Ownership: personal content is preserved, collisions stop, official content is replaced after a backup (I-10 .. I-89, I-R1 .. I-R4)' {
    BeforeAll {
        $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $script:Own = Join-Path $script:Base 'own'
        $agents = Join-Path $script:Own '.github\agents'; $skills = Join-Path $script:Own '.github\skills'
        New-Item -ItemType Directory -Path $agents, (Join-Path $skills 'my-notes'), (Join-Path $skills 'odd') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $agents '999-rogue.agent.md'), "---`nname: 'rogue'`ndescription: mine`n---`nMy personal agent.`n")
        [IO.File]::WriteAllText((Join-Path $skills 'my-notes\SKILL.md'), "---`nname: my-notes`ndescription: mine`n---`nNotes.`n")
        [IO.File]::WriteAllText((Join-Path $skills 'odd\SKILL.md'), "No frontmatter at all.`n")
        $script:PersonalPaths = @('.github\agents\999-rogue.agent.md', '.github\skills\my-notes\SKILL.md', '.github\skills\odd\SKILL.md')
        function Get-PersonalHashes { $o = [ordered]@{}; foreach ($p in $script:PersonalPaths) { $o[$p] = (Get-FileHash -LiteralPath (Join-Path $script:Own $p) -Algorithm SHA256).Hash }; $o }
        # Every file in .github/agents, generated/provenance.json and .github/skills, as the handoff prescribes.
        function Get-OrgSnapshot { $o = [ordered]@{}; foreach ($d in '.github\agents', '.github\skills', '.github\agent-org\generated') { foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $script:Own $d) -Recurse -File -ErrorAction SilentlyContinue | Sort-Object FullName)) { $o[$f.FullName.Substring($script:Own.Length)] = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash } }; $o }
        function Assert-SameSnapshot($Before, $After) { foreach ($k in $Before.Keys) { $After[$k] | Should -Be $Before[$k] -Because "$k is unchanged" }; @($After.Keys | Where-Object { -not $Before.Contains($_) }) | Should -BeNullOrEmpty }
        $script:PersonalBefore = Get-PersonalHashes
        $script:OwnRun = Invoke-InstallerProvision -Target $script:Own -Sandbox $script:Base
    }

    It 'I-10 / I-86 / I-88: personal agents and skills are preserved byte for byte, listed separately, never counted or recorded' {
        $script:OwnRun.ExitCode | Should -Be 0 -Because (($script:OwnRun.Output -split "`n" | Select-Object -Last 15) -join "`n")
        $script:OwnRun.Output | Should -Match 'Agents generated: 54 of 54'
        $script:OwnRun.Output | Should -Match 'agent: \.github/agents/999-rogue\.agent\.md'
        $script:OwnRun.Output | Should -Match 'Note: \.github/skills/odd/'
        $now = Get-PersonalHashes
        foreach ($k in $script:PersonalBefore.Keys) { $now[$k] | Should -Be $script:PersonalBefore[$k] -Because "$k is yours" }
        $m = Get-Json (Join-Path $script:Own '.github\agent-docs\installed-manifest.json')
        @($m.files | Where-Object { $_.path -match '999-rogue|my-notes|/odd/' }) | Should -BeNullOrEmpty
        @($m.personal.agents) | Should -Be @('999-rogue.agent.md')
        @($m.personal.skills) | Should -Be @('my-notes')
        $prov = Get-Json (Join-Path $script:Own '.github\agent-org\generated\provenance.json')
        @($prov.agents).Count | Should -Be 54
        ([IO.File]::ReadAllText((Join-Path $script:Own '.github\agent-org\generated\provenance.json'))) | Should -Not -Match 'rogue'
        Test-Path -LiteralPath (Join-Path $script:Own '.github\agents-preserved') | Should -BeFalse -Because 'personal agents are never moved'
        $j = (Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"$script:Own`" -Json" -TimeoutSec 300).Output | ConvertFrom-Json
        $j.integrity.agents | Should -Be 54
        $j.integrity.houseSkills | Should -Be 11
        @($j.integrity.personalAgents) | Should -Be @('999-rogue.agent.md')
        @($j.integrity.ownershipProblems) | Should -BeNullOrEmpty
        $j.status | Should -Not -Match '^NOT READY'
    }

    It '<Case>: stops before any change with exit 4, names the conflict and keeps your file' -TestCases @(
        @{ Case = 'I-82 personal agent with an official name'; Rel = '.github\agents\998-my-dax.agent.md'; Text = "---`nname: '  dax agent '`n---`nMine.`n"; Expect = 'COLLISION' }
        @{ Case = 'I-83 agent without a name'; Rel = '.github\agents\997-noname.agent.md'; Text = "No frontmatter.`n"; Expect = 'AMBIGUOUS' }
        @{ Case = 'I-84 orphan copy of a generated agent'; Rel = '.github\agents\996-old-dax.agent.md'; Text = $null; Expect = 'COLLISION' }
        @{ Case = 'I-87 personal skill with an official skill name'; Rel = '.github\skills\my-tmdl\SKILL.md'; Text = "---`nname: 'Fabric-TMDL'`n---`nMine.`n"; Expect = 'COLLISION' }
    ) {
        param($Case, $Rel, $Text, $Expect)
        $f = Join-Path $script:Own $Rel
        New-Item -ItemType Directory -Path (Split-Path $f -Parent) -Force | Out-Null
        if ($null -eq $Text) { Copy-Item -LiteralPath (Join-Path $script:Own '.github\agents\014-dax.agent.md') -Destination $f } else { [IO.File]::WriteAllText($f, $Text) }
        $mine = (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash
        $before = Get-OrgSnapshot
        try {
            $r = Invoke-InstallerProvision -Target $script:Own -Sandbox $script:Base
            $r.ExitCode | Should -Be 4 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
            $r.Output | Should -Match 'OWNERSHIP CONFLICT'
            $r.Output | Should -Match $Expect
            $r.Output | Should -Match ([regex]::Escape(($Rel -replace '\\', '/').Replace('/SKILL.md', '/')))
            $r.Output | Should -Match 'nothing was changed'
            (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash | Should -Be $mine
            Assert-SameSnapshot $before (Get-OrgSnapshot)
        } finally { Remove-Item -LiteralPath $f -Force; if ($Rel -like '*my-tmdl*') { Remove-Item -LiteralPath (Split-Path $f -Parent) -Force } }
    }

    It 'I-85a: a fresh install over a file of yours at an official agent path stops, keeps it and creates no provenance' {
        $ws = Join-Path $script:Base 'own-85a'
        New-Item -ItemType Directory -Path (Join-Path $ws '.github\agents') -Force | Out-Null
        $f = Join-Path $ws '.github\agents\021-report-planning-ux.agent.md'
        [IO.File]::WriteAllText($f, "---`nname: my planner`n---`nMine.`n")
        $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base
        $r.ExitCode | Should -Be 4 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match '\.github/agents/021-report-planning-ux\.agent\.md - COLLISION'
        [IO.File]::ReadAllText($f) | Should -Be "---`nname: my planner`n---`nMine.`n"
        Test-Path -LiteralPath (Join-Path $ws '.github\agent-org\generated\provenance.json') | Should -BeFalse
    }

    It 'I-85b / I-89: a changed official agent or house skill stops without authorization; -Repair backs it up and restores the qualified version' {
        $agent = Join-Path $script:Own '.github\agents\021-report-planning-ux.agent.md'
        $skill = Join-Path $script:Own '.github\skills\fabric-tmdl\SKILL.md'
        [IO.File]::WriteAllText($agent, "---`nname: hand replaced`n---`nMy replacement.`n")
        Add-Content -LiteralPath $skill -Value 'My own TMDL note.'
        $agentMine = (Get-FileHash -LiteralPath $agent).Hash; $skillMine = (Get-FileHash -LiteralPath $skill).Hash
        $declined = Invoke-InstallerProvision -Target $script:Own -Sandbox $script:Base
        $declined.ExitCode | Should -Be 3 -Because (($declined.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $declined.Output | Should -Match '\.github/agents/021-report-planning-ux\.agent\.md'
        $declined.Output | Should -Match '\.github/skills/fabric-tmdl/SKILL\.md'
        (Get-FileHash -LiteralPath $agent).Hash | Should -Be $agentMine
        (Get-FileHash -LiteralPath $skill).Hash | Should -Be $skillMine
        $script:RepairRun = Invoke-InstallerProvision -Target $script:Own -Sandbox $script:Base -Arguments '-Repair'
        $script:RepairRun.ExitCode | Should -Be 0 -Because (($script:RepairRun.Output -split "`n" | Select-Object -Last 12) -join "`n")
        [IO.File]::ReadAllText($skill) | Should -Be (Get-OrgPayloadFileText '.github/skills/fabric-tmdl/SKILL.md')
        [IO.File]::ReadAllText($agent) | Should -Match 'GENERATED by \.github/agent-org/tools/Build-AgentOrganization\.ps1'
        $m = Get-Json (Join-Path $script:Own '.github\agent-docs\installed-manifest.json')
        foreach ($c in @(@{ p = '.github/agents/021-report-planning-ux.agent.md'; h = $agentMine }, @{ p = '.github/skills/fabric-tmdl/SKILL.md'; h = $skillMine })) {
            $rec = @($m.replacedOfficial | Where-Object { $_.path -eq $c.p })
            $rec.Count | Should -Be 1
            (Get-FileHash -LiteralPath (Join-Path $script:Own ($rec[0].backup -replace '/', '\'))).Hash | Should -Be $c.h -Because 'the verified backup holds your version'
            $script:RepairRun.Output | Should -Match ([regex]::Escape($rec[0].backup))
        }
        $now = Get-PersonalHashes
        foreach ($k in $script:PersonalBefore.Keys) { $now[$k] | Should -Be $script:PersonalBefore[$k] -Because "$k is yours" }
    }

    It 'I-R1 / I-R2 / I-R3: a missing official agent and house skill are restored; a recorded retired agent is removed after its backup' {
        Remove-Item -LiteralPath (Join-Path $script:Own '.github\agents\013-tmdl.agent.md')
        Remove-Item -LiteralPath (Join-Path $script:Own '.github\skills\fabric-pipelines') -Recurse
        $retired = Join-Path $script:Own '.github\agents\097-retired.agent.md'
        Copy-Item -LiteralPath (Join-Path $script:Own '.github\agents\014-dax.agent.md') -Destination $retired
        $mp = Join-Path $script:Own '.github\agent-docs\installed-manifest.json'
        $m = Get-Json $mp
        $m.files = @($m.files) + @([pscustomobject]@{ path = '.github/agents/097-retired.agent.md'; kind = 'text'; eol = 'lf'; sha256 = (Get-FileHash -LiteralPath $retired).Hash; source = 'generated' })
        [IO.File]::WriteAllText($mp, ($m | ConvertTo-Json -Depth 6))
        $r = Invoke-InstallerProvision -Target $script:Own -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        Test-Path -LiteralPath (Join-Path $script:Own '.github\agents\013-tmdl.agent.md') | Should -BeTrue
        foreach ($rel in @($script:Payload.files.Keys | Where-Object { $_ -like '.github/skills/fabric-pipelines/*' })) { [IO.File]::ReadAllText((Join-Path $script:Own ($rel -replace '/', '\'))) | Should -Be (Get-OrgPayloadFileText $rel) }
        Test-Path -LiteralPath $retired | Should -BeFalse
        $r.Output | Should -Match 'Retired agent file of an earlier release: \.github/agents/097-retired\.agent\.md'
        $m2 = Get-Json $mp
        @($m2.retiredAgents) | Should -Contain '.github/agents/097-retired.agent.md'
        $set = Join-Path $script:Own ".github\agent-docs\local\installer-backups\$($m2.backupId)"
        Test-Path -LiteralPath (Join-Path $set 'files\.github\agents\097-retired.agent.md') | Should -BeTrue
    }

    It 'I-R4: a second run right after a successful one changes no organization file and no personal file' {
        $prov = Join-Path $script:Own '.github\agent-org\generated\provenance.json'
        $provBody = { ([IO.File]::ReadAllText($prov)) -replace '"(generatedAt|detectedAt)":\s*"[^"]*"', '' }
        $before = Get-OrgSnapshot; $provBefore = & $provBody
        $r = Invoke-InstallerProvision -Target $script:Own -Sandbox $script:Base
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Match 'Organization sources: 0 written, 0 updated, \d+ unchanged, 0 repaired, 0 replaced'
        # provenance.json records the time of each generation and environment detection; everything else in it is unchanged
        (& $provBody) | Should -Be $provBefore
        $after = Get-OrgSnapshot; $k = '\.github\agent-org\generated\provenance.json'; $before.Remove($k); $after.Remove($k)
        Assert-SameSnapshot $before $after
    }

    It 'a rollback never touches personal agents and skills' {
        $id = @(Get-BackupIds $script:Own)[-1]
        $r = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -Rollback `"$script:Own`" -BackupId $id" -TimeoutSec 300
        $r.ExitCode | Should -Be 0 -Because $r.Output
        $now = Get-PersonalHashes
        foreach ($k in $script:PersonalBefore.Keys) { $now[$k] | Should -Be $script:PersonalBefore[$k] -Because "$k is yours" }
        foreach ($sd in Get-ChildItem -LiteralPath (Join-Path $script:Own '.github\agent-docs\local\installer-backups') -Directory) {
            @(Get-ChildItem -LiteralPath $sd.FullName -Recurse -File | Where-Object { $_.FullName -match '999-rogue|my-notes|\\odd\\' }) | Should -BeNullOrEmpty -Because 'personal content is never backed up'
        }
    }
}

Describe 'Rollback recovery is bound to its backup set; Health reports it even without an installed manifest' {
    BeforeAll {
        $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        . (Get-InstallerFunctionLoader 'Get-BackupInventoryDigest')
        function New-Set4([string]$Ws, [string]$Id, [string]$Workspace = $Ws, [string]$Status = 'complete') {
            $set = Join-Path $Ws ".github\agent-docs\local\installer-backups\$Id"
            New-Item -ItemType Directory -Path (Join-Path $set 'files\.github'), (Join-Path $Ws '.github') -Force | Out-Null
            $entries = @()
            foreach ($n in 'a', 'b') {
                [IO.File]::WriteAllText((Join-Path $set "files\.github\$n.txt"), "$Id $n")
                if (-not (Test-Path -LiteralPath (Join-Path $Ws ".github\$n.txt"))) { [IO.File]::WriteAllText((Join-Path $Ws ".github\$n.txt"), "current $n") }
                $entries += [pscustomobject]@{ path = ".github/$n.txt"; existed = $true; rawSha256 = (Get-FileHash -LiteralPath (Join-Path $set "files\.github\$n.txt") -Algorithm SHA256).Hash; bytes = 1 }
            }
            $doc = [ordered]@{ schema = 'faw-installer-backup/4'; id = $Id; productVersion = '0.10.0'; workspace = [IO.Path]::GetFullPath($Workspace).TrimEnd('\'); status = $Status; inventory = [ordered]@{ entries = $entries.Count; sha256 = (Get-BackupInventoryDigest $entries) }; note = 'test'; entries = $entries }
            [IO.File]::WriteAllText((Join-Path $set 'backup-manifest.json'), ($doc | ConvertTo-Json -Depth 5))
            return $set
        }
        function Invoke-Rb([string]$Ws, [string]$Id) { $a = "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -Rollback `"$Ws`""; if ($Id) { $a += " -BackupId $Id" }; Invoke-BoundedChild -FilePath $script:Ps -Arguments $a -TimeoutSec 300 }
    }

    It 'a backup inventory that lost an entry, a copy no entry lists, or a set of another workspace is refused before any change' {
        $ws = Join-Path $script:Base 'rb4-inv'
        $set = New-Set4 $ws '20000101-000000-aaaaaa'
        $m = Get-Json (Join-Path $set 'backup-manifest.json'); $m.entries = @($m.entries | Select-Object -First 1)
        [IO.File]::WriteAllText((Join-Path $set 'backup-manifest.json'), ($m | ConvertTo-Json -Depth 5))
        $r = Invoke-Rb $ws '20000101-000000-aaaaaa'
        $r.ExitCode | Should -Be 1; $r.Output | Should -Match 'does not match its recorded digest'
        $ws2 = Join-Path $script:Base 'rb4-stray'
        $set2 = New-Set4 $ws2 '20000101-000000-bbbbbb'
        [IO.File]::WriteAllText((Join-Path $set2 'files\.github\extra.txt'), 'x')
        $r = Invoke-Rb $ws2 '20000101-000000-bbbbbb'
        $r.ExitCode | Should -Be 1; $r.Output | Should -Match 'no inventory entry'
        $ws3 = Join-Path $script:Base 'rb4-other'
        $null = New-Set4 $ws3 '20000101-000000-cccccc' -Workspace (Join-Path $script:Base 'somewhere-else')
        $r = Invoke-Rb $ws3 '20000101-000000-cccccc'
        $r.ExitCode | Should -Be 1; $r.Output | Should -Match 'belongs to the workspace'
        foreach ($w in $ws, $ws2, $ws3) { [IO.File]::ReadAllText((Join-Path $w '.github\a.txt')) | Should -Be 'current a' }
    }

    It 'an interrupted rollback is completed on its own set; another set is refused; Health reports it without an installed manifest' {
        $ws = Join-Path $script:Base 'rb4-bind'
        $null = New-Set4 $ws '20000101-000000-aaaaaa'
        $null = New-Set4 $ws '20000102-000000-bbbbbb'
        $lock = [IO.File]::Open((Join-Path $ws '.github\b.txt'), 'Open', 'Read', 'Read')
        try { $r = Invoke-Rb $ws '20000101-000000-aaaaaa'; $r.ExitCode | Should -Be 1 -Because $r.Output } finally { $lock.Dispose() }
        $state = Join-Path $ws '.github\agent-docs\local\rollback-state.json'
        $s1 = Get-Json $state
        $s1.status | Should -Be 'failed'; $s1.backupSet | Should -Be '20000101-000000-aaaaaa'
        $h = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"$ws`" -Json" -TimeoutSec 300
        $h.ExitCode | Should -Be 1 -Because $h.Output
        $hj = $h.Output | ConvertFrom-Json
        $hj.status | Should -Match '^NOT READY \(a rollback of backup set 20000101-000000-aaaaaa did not complete'
        $hj.installedManifest | Should -Be 'absent'
        $other = Invoke-Rb $ws '20000102-000000-bbbbbb'
        $other.ExitCode | Should -Be 1
        $other.Output | Should -Match 'did not complete'
        (Get-Json $state).backupSet | Should -Be '20000101-000000-aaaaaa' -Because 'the record is never re-attributed'
        [IO.File]::ReadAllText((Join-Path $ws '.github\a.txt')) | Should -Be '20000101-000000-aaaaaa a' -Because 'set B was not applied'
        $resume = Invoke-Rb $ws $null
        $resume.ExitCode | Should -Be 0 -Because $resume.Output
        $resume.Output | Should -Match 'Completing the rollback of backup set 20000101-000000-aaaaaa'
        $s2 = Get-Json $state
        $s2.status | Should -Be 'completed'; $s2.verified | Should -BeTrue
        @($s2.attempts).Count | Should -Be 1
        $s2.attempts[0].status | Should -Be 'failed'
        [IO.File]::ReadAllText((Join-Path $ws '.github\b.txt')) | Should -Be '20000101-000000-aaaaaa b'
        Remove-Item -LiteralPath $state
        $h2 = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"$ws`" -Json" -TimeoutSec 300
        $h2.ExitCode | Should -Be 2 -Because 'a completed recovery journal is not evidence of an incomplete rollback'
    }
}