# Payload.Tests.ps1
# -------------------------------------------------------------------
# The organization the installer reproduces is the generated ORG PAYLOAD region: committed sources of one qualified
# organization commit, recorded in tools/payload-manifest.json by tools/Sync-OrganizationPayload.ps1. These tests
# need no access to the organization source repository (they run in CI):
#   - the region decodes to exactly the recorded bytes and hashes, file by file;
#   - region and payload manifest agree (commit, identities, counts, region hash, per-file hashes);
#   - only allowlisted paths are embedded; generated agents, evidence, machine-local and vendor files are not;
#   - the decoder is independent of the installer's own line endings;
#   - a damaged payload stops the installer before it writes anything.
# The equivalence of the payload with the qualified organization (54/54 agents byte-identical when regenerated with
# the qualified environment) is proven by the sync tool at packaging time and recorded in the payload manifest.

BeforeAll {
    . (Join-Path $PSScriptRoot 'Manifest.Helpers.ps1')
    $script:Repo = Split-Path -Parent $PSScriptRoot
    $script:Installer = Get-InstallerPath
    $script:Payload = Get-OrgPayload
    $script:Manifest = [IO.File]::ReadAllText((Join-Path $script:Repo 'tools\payload-manifest.json')) | ConvertFrom-Json
    . (Get-InstallerFunctionLoader 'ConvertFrom-OrgPayloadText', 'Get-BytesSha256Hex', 'Get-ContentIntegrity')
    function Get-Sha([byte[]]$b) { Get-BytesSha256Hex $b }
    $script:Base = Join-Path ([IO.Path]::GetTempPath()) ('faw-payload-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $script:Base -Force | Out-Null
}
AfterAll { if (Test-Path -LiteralPath $script:Base) { Remove-Item -LiteralPath $script:Base -Recurse -Force -ErrorAction SilentlyContinue } }

Describe 'The embedded organization payload' {

    It 'is pinned to the qualified organization identity' {
        $s = $script:Payload.source
        $s.commit | Should -Be '0dd6c8476b33ac11fce3bdf62a636fab9680912d'
        $s.configuration | Should -Be 'O-12F46E66'
        $s.contract | Should -Be 'R-00C74C8E'
        $s.fingerprintV3 | Should -Be '02b430266ded9ecb'
        $s.skillsetV3 | Should -Be 'b2faf4de6da00f93'
        $s.agents | Should -Be 54
        $s.capabilities | Should -Be 48
        $s.files | Should -Be 151
        @($script:Payload.files.Keys).Count | Should -Be 151
    }

    It 'every file decodes to its recorded size and SHA-256' {
        $bad = @()
        foreach ($p in $script:Payload.files.Keys) {
            $e = $script:Payload.files[$p]
            $b = ConvertFrom-OrgPayloadText ([string]$e.text) ([int]$e.bytes) ([int]$e.nl)
            if ($b.Length -ne [int]$e.bytes -or (Get-Sha $b) -ne [string]$e.sha256) { $bad += $p }
        }
        $bad | Should -BeNullOrEmpty
    }

    It 'agrees with tools/payload-manifest.json (commit, identity, counts, region hash, every file)' {
        $m = $script:Manifest
        $m.schema | Should -Be 'faw-payload-manifest/1'
        $m.source.commit | Should -Be $script:Payload.source.commit
        $m.identity.configuration | Should -Be $script:Payload.source.configuration
        $m.identity.fingerprintV3 | Should -Be $script:Payload.source.fingerprintV3
        $m.counts.embedded | Should -Be 151
        $m.counts.transfer | Should -Be 149
        $m.counts.transferMerge | Should -Be 2
        $m.counts.generatedAtInstall | Should -Be 55
        @($m.capabilities).Count | Should -Be 48
        $region = (Get-OrgPayloadRegionText) -replace "`r`n", "`n"
        (Get-Sha ([Text.Encoding]::UTF8.GetBytes($region))) | Should -Be $m.regionSha256
        foreach ($f in $m.files) { $script:Payload.files[$f.path].sha256 | Should -Be $f.payloadSha256 -Because $f.path }
        @($m.files | Where-Object { $_.transform }).path | Should -Be @('.gitignore')
        @($m.files | Where-Object { -not $_.transform -and $_.sourceSha256Lf -ne $_.payloadSha256 }).Count | Should -Be 0 -Because 'every other file is the committed blob, byte for byte'
    }

    It 'the packaging-time equivalence check reproduced the qualified organization' {
        $g = $script:Manifest.generation
        $g.performed | Should -BeTrue
        $g.agentsCompared | Should -Be 54
        $g.agentsByteIdentical | Should -Be 54
        @($g.differing).Count | Should -Be 0
        $g.configuration | Should -Be 'O-12F46E66'
        $g.checkExit | Should -Be 0
    }

    It 'embeds only allowlisted organization paths' {
        foreach ($p in $script:Payload.files.Keys) {
            $ok = ($p -in @('.github/copilot-instructions.md', 'AGENTS.md', '.gitignore', '.gitattributes')) -or $p.StartsWith('.github/agent-org/') -or $p.StartsWith('.github/skills/') -or $p.StartsWith('.github/agent-docs/')
            $ok | Should -BeTrue -Because $p
            $p | Should -Not -Match '^(_acceptance/|\.github/agents/|\.github/agent-org/generated/|\.github/agent-docs/local/|\.github/hooks/|\.vscode/|\.mcp\.json$|skills-for-fabric/|power-bi-agentic-development/)'
        }
        @($script:Payload.files.Keys | Where-Object { $_ -like '.github/agent-org/roles/*.md' }).Count | Should -Be 54
        @($script:Payload.files.Keys | Where-Object { $_ -like '.github/skills/*/SKILL.md' }).Count | Should -Be 11
        @($script:Payload.files.Keys | Where-Object { $_ -like '.github/agent-org/tests/*.ps1' }).Count | Should -Be 7
        @($script:Payload.files.Keys | Where-Object { $_ -like '.github/agent-org/runtime/*.ps1' }) | Should -Contain '.github/agent-org/runtime/jsonc-edit.ps1'
        foreach ($lib in @('jsonc-edit.ps1', 'mcp-config.ps1', 'copilot-folder-trust-config.ps1', 'governance-evidence.ps1')) { $script:Payload.files.Contains(".github/agent-org/runtime/$lib") | Should -BeTrue -Because "$lib is an organization runtime library" }
        $script:Payload.files.Contains('.github/agent-org/tests/Test-FolderTrust.ps1') | Should -BeTrue
        $script:Payload.files.Contains('.github/agent-org/tools/Grant-CopilotFolderTrust.ps1') | Should -BeTrue
        $script:Payload.files.Contains('.github/agent-org/runtime/copilot-folder-trust.mjs') | Should -BeTrue
    }

    It 'the merged .gitignore drops the engineering-only rule and ignores the machine-local files' {
        $g = Get-OrgPayloadFileText '.gitignore'
        $g | Should -Not -Match '_acceptance'
        $g | Should -Match '(?m)^/\.mcp\.json$'
        $g | Should -Match '(?m)^\.github/hooks/fabric-governance\.json$'
        $g | Should -Match '(?m)^\.github/agent-docs/local/$'
    }

    It 'the installer stays ASCII-only and parses' {
        @([IO.File]::ReadAllBytes($script:Installer) | Where-Object { $_ -gt 127 }).Count | Should -Be 0
        $errors = $null
        [void][Management.Automation.Language.Parser]::ParseFile($script:Installer, [ref]$null, [ref]$errors)
        @($errors).Count | Should -Be 0
    }
}

Describe 'The payload decoder' {

    It 'restores ASCII and percent-encoded UTF-8 lines, empty files and both final-newline forms' {
        $u = New-Object Text.UTF8Encoding($false)
        $u.GetString((ConvertFrom-OrgPayloadText "|a`n|b" 3 0)) | Should -Be "a`nb"
        $u.GetString((ConvertFrom-OrgPayloadText "|a`n|b" 4 1)) | Should -Be "a`nb`n"
        (ConvertFrom-OrgPayloadText '' 0 0).Length | Should -Be 0
        $u.GetString((ConvertFrom-OrgPayloadText '|' 1 1)) | Should -Be "`n"
        $u.GetString((ConvertFrom-OrgPayloadText '~x %25 %E2%80%94 y' 9 0)) | Should -Be ("x % " + [char]0x2014 + ' y')
        { ConvertFrom-OrgPayloadText 'no prefix' 9 0 } | Should -Throw
    }

    It 'gives the same bytes when the installer itself has CRLF line ends' {
        $crlf = Join-Path $script:Base 'installer-crlf.ps1'
        [IO.File]::WriteAllText($crlf, ([IO.File]::ReadAllText($script:Installer) -replace "`r?`n", "`r`n"))
        $p2 = Get-OrgPayload $crlf
        foreach ($k in @('.github/agent-org/organization.json', '.github/skills/fabric-pipelines/references/reliability-monitoring.md', '.github/agent-docs/Pbiviz-Alm.ps1')) {
            $e = $p2.files[$k]
            (Get-Sha (ConvertFrom-OrgPayloadText ([string]$e.text) ([int]$e.bytes) ([int]$e.nl))) | Should -Be $script:Payload.files[$k].sha256
        }
    }
}

Describe 'A damaged payload stops the installer before it writes anything' {

    It 'one changed payload character: exit 1, no organization file written' {
        $copy = Join-Path $script:Base 'installer-tampered.ps1'
        $t = [IO.File]::ReadAllText($script:Installer)
        $i = $t.IndexOf("`n|", $t.IndexOf("`$orgPayload['.github/agent-org/organization.json']"))
        $t = $t.Substring(0, $i + 2) + 'X' + $t.Substring($i + 3)
        [IO.File]::WriteAllText($copy, $t)
        $target = Join-Path $script:Base 'tampered-ws'
        $r = Invoke-InstallerProvision -Target $target -Sandbox $script:Base -InstallerPath $copy
        $r.TimedOut | Should -BeFalse
        $r.ExitCode | Should -Be 1
        $r.Output | Should -Match 'does not match its recorded SHA-256'
        Test-Path -LiteralPath (Join-Path $target '.github\agent-org') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $target '.github\agent-docs\local\installer-backups') | Should -BeFalse
    }
}
