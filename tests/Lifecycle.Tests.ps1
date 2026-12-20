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
        $m.source.sourceConfiguration | Should -Be 'O-CC4440DB'
        $m.fileCount | Should -Be 203
        @($m.files | Where-Object { $_.source -eq 'payload' }).Count | Should -Be 147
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
        $bm.schema | Should -Be 'faw-installer-backup/3'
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
        $r.Output | Should -Match 'Organization sources: 0 written, 0 updated, 147 unchanged, 0 repaired, 0 replaced with your copy kept, 0 kept'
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
        @{ Case = 'a user agent file in .github/agents'; Seed = { param($r) New-Item -ItemType Directory -Force (Join-Path $r '.github\agents') | Out-Null; [IO.File]::WriteAllText((Join-Path $r '.github\agents\mine.agent.md'), "---`nname: Mine`n---`n") }; Text = 'not part of the organization' }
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

    It 'with -Repair: keeps the user hook, keeps your edits as .user copies and installs the qualified files' -Skip:(-not $script:HasV090) {
        [IO.File]::ReadAllText((Join-Path $script:Up '.github\hooks\my-hook.json')) | Should -Match 'echo hi'
        $skillCopy = @(Get-ChildItem -LiteralPath (Join-Path $script:Up '.github\skills\fabric-tmdl') -Filter 'SKILL.md.user-*')
        $skillCopy.Count | Should -Be 1
        [IO.File]::ReadAllText($skillCopy[0].FullName) | Should -Match 'My own TMDL note\.'
        [IO.File]::ReadAllText((Join-Path $script:Up '.github\skills\fabric-tmdl\SKILL.md')) | Should -Be (Get-OrgPayloadFileText '.github/skills/fabric-tmdl/SKILL.md')
        $agentCopy = @(Get-ChildItem -LiteralPath (Join-Path $script:Up '.github\agents') -Filter '014-dax.agent.md.user-*')
        $agentCopy.Count | Should -Be 1
        [IO.File]::ReadAllText($agentCopy[0].FullName) | Should -Match 'My DAX tweak\.'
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
        $r.Output | Should -Match '1 replaced with your copy kept'
        [IO.File]::ReadAllText((Join-Path $script:Up '.github\agent-org\roles\014-dax.md')) | Should -Be (Get-OrgPayloadFileText '.github/agent-org/roles/014-dax.md')
        $copy = @(Get-ChildItem -LiteralPath (Join-Path $script:Up '.github\agent-org\roles') -Filter '014-dax.md.user-*')
        $copy.Count | Should -Be 1
        [IO.File]::ReadAllText($copy[0].FullName) | Should -Match 'User edit\.'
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
        $r2.Output | Should -Not -Match 'changed agent kept as'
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
