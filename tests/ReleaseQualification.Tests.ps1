# ReleaseQualification.Tests.ps1
# -------------------------------------------------------------------
# Official house-skill folders are qualified against the release manifest the installer embeds, never against the
# organization's own provenance record. Through the installer's non-interactive provisioning mode (-EmitAgentsTo) on
# disposable workspaces under TEMP:
#   a file you add to an official house skill stops setup before any change and is never deleted, moved or adopted |
#   hidden and system files are neither enumerated nor required | the generator's refusal of house-skill files it never
#   recorded is resolved with -AdoptHouseSkillFiles only when every named skill equals the release exactly (including a
#   provenance written before per-file tracking) | a house-skill file a release retires is removed only after a verified
#   backup, and a changed one needs authorization | Installer Health reports release qualification apart from the
#   organization record | personal agents and skills are preserved byte for byte throughout.

BeforeAll {
    . (Join-Path $PSScriptRoot 'Manifest.Helpers.ps1')
    $script:Installer = Get-InstallerPath
    $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $script:Base = Join-Path ([IO.Path]::GetTempPath()) ('faw-rq-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $script:W = Join-Path $script:Base 'ws'
    New-Item -ItemType Directory -Path (Join-Path $script:W '.github\agents'), (Join-Path $script:W '.github\skills\my-notes') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $script:W '.github\agents\999-rogue.agent.md'), "---`nname: 'rogue'`ndescription: mine`n---`nMy personal agent.`n")
    [IO.File]::WriteAllText((Join-Path $script:W '.github\skills\my-notes\SKILL.md'), "---`nname: my-notes`ndescription: mine`n---`nNotes.`n")
    $script:PersonalPaths = @('.github\agents\999-rogue.agent.md', '.github\skills\my-notes\SKILL.md')
    function Get-PersonalHashes { $o = [ordered]@{}; foreach ($p in $script:PersonalPaths) { $o[$p] = (Get-FileHash -LiteralPath (Join-Path $script:W $p) -Algorithm SHA256).Hash }; $o }
    function Get-OrgSnapshot { $o = [ordered]@{}; foreach ($d in '.github\agents', '.github\skills', '.github\agent-org\generated') { foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $script:W $d) -Recurse -File -Force -ErrorAction SilentlyContinue | Sort-Object FullName)) { $o[$f.FullName.Substring($script:W.Length)] = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash } }; $o }
    function Get-Json([string]$Path) { [IO.File]::ReadAllText($Path) | ConvertFrom-Json }
    function Invoke-Health { $r = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$script:Installer`" -VerifyRoot `"$script:W`" -Json" -Environment @{ VSCODE_EXTENSIONS = (Join-Path $script:Base 'ext'); COPILOT_HOME = (Join-Path $script:Base 'copilot-home') } -TimeoutSec 300; [pscustomobject]@{ code = $r.ExitCode; json = ($r.Output | ConvertFrom-Json) } }
    function Get-LfSha([byte[]]$Bytes) { $t = (New-Object Text.UTF8Encoding($false)).GetString($Bytes) -replace "`r`n", "`n"; $s = [Security.Cryptography.SHA256]::Create(); try { ([BitConverter]::ToString($s.ComputeHash((New-Object Text.UTF8Encoding($false)).GetBytes($t)))).Replace('-', '') } finally { $s.Dispose() } }
    # Rewrites provenance.json the way an earlier release would have left it, and records the result in the installed
    # manifest (an upgrade from that release, not a change of yours).
    function Set-PriorProvenance([scriptblock]$Edit) {
        $pp = Join-Path $script:W '.github\agent-org\generated\provenance.json'
        $pv = Get-Json $pp
        & $Edit $pv
        $text = (($pv | ConvertTo-Json -Depth 12) -replace "`r`n", "`n")
        [IO.File]::WriteAllText($pp, $text, (New-Object Text.UTF8Encoding($false)))
        Set-ManifestEntry '.github/agent-org/generated/provenance.json' (Get-LfSha ([IO.File]::ReadAllBytes($pp))) 'generated'
    }
    function Set-ManifestEntry([string]$Rel, [string]$Sha, [string]$Source) {
        $mp = Join-Path $script:W '.github\agent-docs\installed-manifest.json'
        $m = Get-Json $mp
        $files = @($m.files | Where-Object { $_.path -ne $Rel }) + @([pscustomobject]@{ path = $Rel; kind = 'text'; eol = 'lf'; sha256 = $Sha; source = $Source })
        $m.files = $files
        [IO.File]::WriteAllText($mp, ($m | ConvertTo-Json -Depth 8))
    }
    $script:First = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base
    . (Join-Path $script:W '.github\agent-org\runtime\ownership.ps1')
    $script:PersonalBefore = Get-PersonalHashes
    $script:Tmdl = Join-Path $script:W '.github\skills\fabric-tmdl'
}
AfterAll {
    if ($script:Base -and (Test-Path -LiteralPath $script:Base)) {
        Get-ChildItem -LiteralPath $script:Base -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
        Remove-Item -LiteralPath $script:Base -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Release qualification of official house skills' {
    It 'a clean installation is QUALIFIED against the release manifest, and the organization record is reported apart from it' {
        $script:First.ExitCode | Should -Be 0 -Because (($script:First.Output -split "`n" | Select-Object -Last 15) -join "`n")
        $h = Invoke-Health
        $h.json.release.state | Should -Be 'QUALIFIED'
        $h.json.dimensions.release | Should -Be 'QUALIFIED'
        @($h.json.release.added) | Should -BeNullOrEmpty
        $h.json.release.unchanged | Should -Be $h.json.release.official
        $h.json.organizationRecord.houseSkillRecord | Should -Be 'per file'
        $h.json.organizationRecord.meaning | Should -Match 'not release qualification'
        @($h.json.integrity.personalSkills) | Should -Be @('my-notes')
    }

    It 'a file you added to an official house skill stops setup before any change (exit 4); it is kept, never adopted' {
        $f = Join-Path $script:Tmdl 'references\my-own-note.md'
        [IO.File]::WriteAllText($f, "My TMDL note.`n")
        $mine = (Get-FileHash -LiteralPath $f).Hash
        $before = Get-OrgSnapshot
        try {
            $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base -Arguments '-Repair'
            $r.ExitCode | Should -Be 4 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
            $r.Output | Should -Match '\.github/skills/fabric-tmdl/references/my-own-note\.md - ADDED'
            $r.Output | Should -Match 'personal skill folder of your own'
            $r.Output | Should -Match 'nothing was changed'
            (Get-FileHash -LiteralPath $f).Hash | Should -Be $mine
            $after = Get-OrgSnapshot
            foreach ($k in $before.Keys) { $after[$k] | Should -Be $before[$k] -Because "$k is unchanged" }
            $h = Invoke-Health
            $h.code | Should -Be 1
            $h.json.release.state | Should -Be 'NOT QUALIFIED'
            @($h.json.release.added) | Should -Be @('.github/skills/fabric-tmdl/references/my-own-note.md')
            $h.json.status | Should -Match '^NOT READY'
            ([IO.File]::ReadAllText((Join-Path $script:W '.github\agent-org\generated\provenance.json'))) | Should -Not -Match 'my-own-note'
        } finally { Remove-Item -LiteralPath $f -Force }
    }

    It 'hidden and system files in an official house skill are neither enumerated, recorded nor required' {
        $ini = Join-Path $script:Tmdl 'desktop.ini'; $thumbs = Join-Path $script:Tmdl 'references\Thumbs.db'
        [IO.File]::WriteAllText($ini, "[.ShellClassInfo]`n"); [IO.File]::WriteAllText($thumbs, 'thumbs')
        (Get-Item -LiteralPath $ini -Force).Attributes = 'Hidden, System'; (Get-Item -LiteralPath $thumbs -Force).Attributes = 'Hidden'
        $h0 = (Get-FileHash -LiteralPath $ini).Hash
        try {
            $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base
            $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
            (Get-FileHash -LiteralPath $ini).Hash | Should -Be $h0
            Test-Path -LiteralPath $thumbs | Should -BeTrue
            $pv = Get-Json (Join-Path $script:W '.github\agent-org\generated\provenance.json')
            @($pv.officialSkillFiles.'fabric-tmdl'.PSObject.Properties.Name) | Should -Not -Contain 'desktop.ini'
            (Invoke-Health).json.release.state | Should -Be 'QUALIFIED'
        } finally { foreach ($x in $ini, $thumbs) { (Get-Item -LiteralPath $x -Force).Attributes = 'Normal'; Remove-Item -LiteralPath $x -Force } }
    }

    It 'a release file the previous organization record does not hold is recorded only because it equals the release (EXTRA)' {
        Set-PriorProvenance {
            param($pv)
            $files = [ordered]@{}; foreach ($p in $pv.officialSkillFiles.'fabric-tmdl'.PSObject.Properties) { if ($p.Name -ne 'references/validation.md') { $files[$p.Name] = [string]$p.Value } }
            $pv.officialSkillFiles.'fabric-tmdl' = [pscustomobject]$files
            $pv.officialSkills.'fabric-tmdl' = Get-FawSkillShaFromFiles $files
        }
        $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match 'House skills recorded as this release ships them \(fabric-tmdl\)'
        $m = Get-Json (Join-Path $script:W '.github\agent-docs\installed-manifest.json')
        (@($m.houseSkillsRecordedFromRelease) -join "`n") | Should -Match 'ADOPTED house skill file fabric-tmdl/references/validation\.md'
        $pv = Get-Json (Join-Path $script:W '.github\agent-org\generated\provenance.json')
        @($pv.officialSkillFiles.'fabric-tmdl'.PSObject.Properties.Name) | Should -Contain 'references/validation.md'
        (Invoke-Health).json.release.state | Should -Be 'QUALIFIED'
    }

    It 'a provenance written before per-file tracking (UNVERIFIABLE) is re-recorded only when the folder equals the release' {
        Set-PriorProvenance {
            param($pv)
            $pv.PSObject.Properties.Remove('officialSkillFiles')
            $pv.officialSkills.'fabric-tmdl' = ('A' * 64)
        }
        $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match 'House skills recorded as this release ships them \(fabric-tmdl\)'
        $pv = Get-Json (Join-Path $script:W '.github\agent-org\generated\provenance.json')
        $pv.officialSkillFiles | Should -Not -BeNullOrEmpty
        $pv.officialSkills.'fabric-tmdl' | Should -Not -Be ('A' * 64)
        (Invoke-Health).json.release.state | Should -Be 'QUALIFIED'
    }

    It 'a house-skill file the release retired is removed after a verified backup when unchanged' {
        $rel = '.github/skills/fabric-tmdl/references/retired-old.md'
        $f = Join-Path $script:W ($rel -replace '/', '\')
        [IO.File]::WriteAllText($f, "Shipped by an earlier release.`n")
        $h = (Get-FileHash -LiteralPath $f).Hash
        Set-ManifestEntry $rel (Get-LfSha ([IO.File]::ReadAllBytes($f))) 'payload'
        $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match ([regex]::Escape("Retired house-skill file of an earlier release: $rel"))
        Test-Path -LiteralPath $f | Should -BeFalse
        $m = Get-Json (Join-Path $script:W '.github\agent-docs\installed-manifest.json')
        @($m.retiredSkillFiles) | Should -Contain $rel
        $bk = Join-Path $script:W ".github\agent-docs\local\installer-backups\$($m.backupId)\files\$($rel -replace '/', '\')"
        (Get-FileHash -LiteralPath $bk).Hash | Should -Be $h
    }

    It 'a retired house-skill file you changed needs authorization; -Repair removes it after a verified backup' {
        $rel = '.github/skills/fabric-tmdl/references/retired-changed.md'
        $f = Join-Path $script:W ($rel -replace '/', '\')
        [IO.File]::WriteAllText($f, "Shipped by an earlier release, then edited by you.`n")
        $mine = (Get-FileHash -LiteralPath $f).Hash
        Set-ManifestEntry $rel ('B' * 64) 'payload'
        $declined = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base
        $declined.ExitCode | Should -Be 3 -Because (($declined.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $declined.Output | Should -Match 'no longer part of this release, and you changed them'
        (Get-FileHash -LiteralPath $f).Hash | Should -Be $mine
        $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base -Arguments '-Repair'
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        Test-Path -LiteralPath $f | Should -BeFalse
        $m = Get-Json (Join-Path $script:W '.github\agent-docs\installed-manifest.json')
        $rec = @($m.replacedOfficial | Where-Object { $_.path -eq $rel })
        $rec.Count | Should -Be 1
        (Get-FileHash -LiteralPath (Join-Path $script:W ($rec[0].backup -replace '/', '\'))).Hash | Should -Be $mine
        $r.Output | Should -Match ([regex]::Escape($rec[0].backup))
    }

    It 'a junction inside an official house skill stops setup before any change (exit 4); its target is untouched' {
        $target = Join-Path $script:Base 'junction-target'
        New-Item -ItemType Directory -Path $target -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $target 'outside.md'), "outside`n")
        $j = Join-Path $script:Tmdl 'references\linked'
        New-Item -ItemType Junction -Path $j -Target $target | Out-Null
        try {
            $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base
            $r.ExitCode | Should -Be 4 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
            $r.Output | Should -Match '\.github/skills/fabric-tmdl/references/linked - UNSUPPORTED'
            [IO.File]::ReadAllText((Join-Path $target 'outside.md')) | Should -Be "outside`n"
        } finally { [IO.Directory]::Delete($j) }
    }

    It 'a present generated file that no installation recorded is counted as unverified, never as unchanged' {
        $mp = Join-Path $script:W '.github\agent-docs\installed-manifest.json'
        $orig = [IO.File]::ReadAllBytes($mp)
        try {
            $m = Get-Json $mp
            $m.files = @($m.files | Where-Object { $_.path -ne '.github/agents/013-tmdl.agent.md' })
            [IO.File]::WriteAllText($mp, ($m | ConvertTo-Json -Depth 8))
            $h = Invoke-Health
            $h.code | Should -Be 1
            @($h.json.release.unverified) | Should -Be @('.github/agents/013-tmdl.agent.md')
            @($h.json.release.notRecorded) | Should -Contain '.github/agents/013-tmdl.agent.md'
            $h.json.release.unchanged | Should -Be ($h.json.release.official - 1)
            ($h.json.release.unchanged + @($h.json.release.modified).Count + @($h.json.release.missing).Count + @($h.json.release.unverified).Count) | Should -Be $h.json.release.official
            $h.json.release.state | Should -Be 'NOT QUALIFIED'
        } finally { [IO.File]::WriteAllBytes($mp, $orig) }
    }

    It 'an official house-skill folder that cannot be read completely stops setup (exit 4) and is never qualified' {
        $locked = Join-Path $script:Tmdl 'references\locked'
        New-Item -ItemType Directory -Path $locked -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $locked 'inside.md'), "unreadable`n")
        $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
        $rule = New-Object Security.AccessControl.FileSystemAccessRule($sid, 'ListDirectory', 'Deny')
        $acl = Get-Acl -LiteralPath $locked; $acl.AddAccessRule($rule); Set-Acl -LiteralPath $locked -AclObject $acl
        try {
            $before = (Get-FileHash -LiteralPath (Join-Path $script:Tmdl 'SKILL.md')).Hash
            $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base -Arguments '-Repair'
            $r.ExitCode | Should -Be 4 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
            $r.Output | Should -Match '\.github/skills/fabric-tmdl/ - UNREADABLE'
            (Get-FileHash -LiteralPath (Join-Path $script:Tmdl 'SKILL.md')).Hash | Should -Be $before
            $h = Invoke-Health
            $h.code | Should -Be 1
            @($h.json.release.unreadable).Count | Should -BeGreaterThan 0
            $h.json.release.state | Should -Be 'NOT QUALIFIED'
        } finally {
            $acl = Get-Acl -LiteralPath $locked; [void]$acl.RemoveAccessRule($rule); Set-Acl -LiteralPath $locked -AclObject $acl
            Remove-Item -LiteralPath $locked -Recurse -Force
        }
        (Invoke-Health).json.release.state | Should -Be 'QUALIFIED' -Because 'the readable folder is qualified again (control)'
    }

    It 'a damaged official file that an installation recorded is repaired after a verified backup' {
        $rel = '.github/skills/fabric-tmdl/references/sources.md'
        $f = Join-Path $script:W ($rel -replace '/', '\')
        [IO.File]::WriteAllBytes($f, [byte[]]@())
        $r = Invoke-InstallerProvision -Target $script:W -Sandbox $script:Base
        $r.ExitCode | Should -Be 0 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        $r.Output | Should -Match 'Organization sources: 0 written, 0 updated, \d+ unchanged, 1 repaired'
        [IO.File]::ReadAllText($f) | Should -Be (Get-OrgPayloadFileText $rel)
        $m = Get-Json (Join-Path $script:W '.github\agent-docs\installed-manifest.json')
        $bm = Get-Json (Join-Path $script:W ".github\agent-docs\local\installer-backups\$($m.backupId)\backup-manifest.json")
        @($bm.entries | Where-Object { $_.path -eq $rel -and $_.existed }).Count | Should -Be 1
    }

    It 'personal agents and skills are byte-identical after every run above' {
        $now = Get-PersonalHashes
        foreach ($k in $script:PersonalBefore.Keys) { $now[$k] | Should -Be $script:PersonalBefore[$k] -Because "$k is yours" }
        $m = Get-Json (Join-Path $script:W '.github\agent-docs\installed-manifest.json')
        @($m.files | Where-Object { $_.path -match '999-rogue|my-notes' }) | Should -BeNullOrEmpty
    }
}

Describe 'Ownership comes before repair: a damaged-looking file of yours is never repaired' {
    It 'unrecorded empty, UTF-16 and NUL-byte files at official house-skill paths stop a fresh installation (exit 4) and stay as they are' {
        $ws = Join-Path $script:Base 'fresh'
        $files = [ordered]@{
            '.github\skills\fabric-tmdl\SKILL.md'       = [byte[]]@()
            '.github\skills\fabric-pipelines\SKILL.md'  = [Text.Encoding]::Unicode.GetBytes("---`nname: my notes`n---`n")
            '.github\skills\fabric-cli-policy\SKILL.md' = [byte[]](65, 0, 66, 10)
        }
        foreach ($k in $files.Keys) { $f = Join-Path $ws $k; New-Item -ItemType Directory -Path (Split-Path $f -Parent) -Force | Out-Null; [IO.File]::WriteAllBytes($f, $files[$k]) }
        $r = Invoke-InstallerProvision -Target $ws -Sandbox $script:Base -Arguments '-Repair'
        $r.ExitCode | Should -Be 4 -Because (($r.Output -split "`n" | Select-Object -Last 12) -join "`n")
        foreach ($k in $files.Keys) {
            $r.Output | Should -Match ([regex]::Escape((Split-Path ($k -replace '\\', '/') -Parent).Replace('\', '/') + '/ - COLLISION'))
            [IO.File]::ReadAllBytes((Join-Path $ws $k)) | Should -Be $files[$k] -Because "$k is yours"
        }
        Test-Path -LiteralPath (Join-Path $ws '.github\agent-org\generated\provenance.json') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $ws '.github\agent-docs\local\installer-backups') | Should -BeFalse -Because 'nothing was changed, so nothing was backed up'
    }

    Context 'the decision for one managed file' {
        BeforeAll {
            . (Get-InstallerFunctionLoader 'Get-ManagedFileDecision', 'Test-CorruptText')
            $script:D = Join-Path $script:Base 'decision'
            New-Item -ItemType Directory -Path $script:D -Force | Out-Null
            [IO.File]::WriteAllBytes((Join-Path $script:D 'empty.md'), [byte[]]@())
            [IO.File]::WriteAllBytes((Join-Path $script:D 'utf16.md'), [Text.Encoding]::Unicode.GetBytes('mine'))
            [IO.File]::WriteAllBytes((Join-Path $script:D 'nulbytes.md'), [byte[]](65, 0, 66))
            [IO.File]::WriteAllText((Join-Path $script:D 'edited.md'), "my edit`n")
            $script:Rec = [pscustomobject]@{ kind = 'text'; sha256 = ('E' * 64); source = 'payload' }
        }
        It 'an unrecorded <Name> file is a conflict (never repair), with or without -Repair' -TestCases @(@{ Name = 'empty.md' }, @{ Name = 'utf16.md' }, @{ Name = 'nulbytes.md' }) {
            param($Name)
            Get-ManagedFileDecision (Join-Path $script:D $Name) ('A' * 64) $null $false | Should -Be 'modified-keep'
            Get-ManagedFileDecision (Join-Path $script:D $Name) ('A' * 64) $null $true | Should -Be 'modified-replace'
        }
        It 'a recorded damaged <Name> file is repaired' -TestCases @(@{ Name = 'empty.md' }, @{ Name = 'utf16.md' }, @{ Name = 'nulbytes.md' }) {
            param($Name)
            Get-ManagedFileDecision (Join-Path $script:D $Name) ('A' * 64) $script:Rec $false | Should -Be 'repair'
        }
        It 'a recorded file you edited stays a conflict that needs consent' {
            Get-ManagedFileDecision (Join-Path $script:D 'edited.md') ('A' * 64) $script:Rec $false | Should -Be 'modified-keep'
        }
    }
}

Describe 'Reparse points: only positively identified cloud-sync placeholders are accepted' {
    BeforeAll {
        . (Get-InstallerFunctionLoader 'Get-ReparseKind')
        $script:R = Join-Path $script:Base 'reparse'
        New-Item -ItemType Directory -Path (Join-Path $script:R 'target') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $script:R 'plain.txt'), 'x')
        New-Item -ItemType Junction -Path (Join-Path $script:R 'junction') -Target (Join-Path $script:R 'target') | Out-Null
    }
    AfterAll { if (Test-Path -LiteralPath (Join-Path $script:R 'junction')) { [IO.Directory]::Delete((Join-Path $script:R 'junction')) } }

    It 'tag <Tag> is a cloud placeholder: <Expected>' -TestCases @(
        @{ Tag = 0x9000001AL; Expected = $true }, @{ Tag = 0x9000601AL; Expected = $true }, @{ Tag = 0x9000F01AL; Expected = $true }
        @{ Tag = 0xA0000003L; Expected = $false }, @{ Tag = 0xA000000CL; Expected = $false }, @{ Tag = 0x80000013L; Expected = $false }
        @{ Tag = 0x80000021L; Expected = $false }, @{ Tag = 0x9000001BL; Expected = $false }, @{ Tag = 0L; Expected = $false }
    ) {
        param($Tag, $Expected)
        Test-CloudPlaceholderTag $Tag | Should -Be $Expected
    }
    It 'a plain file is no reparse point; a junction is a junction (tag IO_REPARSE_TAG_MOUNT_POINT read from the entry)' {
        Get-ReparseKind (Join-Path $script:R 'plain.txt') | Should -BeNullOrEmpty
        Get-ReparseTag (Join-Path $script:R 'plain.txt') | Should -Be 0
        Get-ReparseKind (Join-Path $script:R 'junction') | Should -Be 'junction'
        Get-ReparseTag (Join-Path $script:R 'junction') | Should -Be 0xA0000003L
    }
    It 'a reparse point whose tag is not a cloud tag is refused, never taken for a placeholder' {
        # The junction stands in for "a reparse point"; its link facts are removed so only the tag decides.
        Mock Get-Item { [pscustomobject]@{ LinkType = $null; Target = @() } }
        Mock Get-ReparseTag { 0x80000013L }
        Get-ReparseKind (Join-Path $script:R 'junction') | Should -Be 'reparse point'
        Mock Get-ReparseTag { $null }
        Get-ReparseKind (Join-Path $script:R 'junction') | Should -Be 'reparse point' -Because 'an unreadable tag is not evidence of a placeholder'
        Mock Get-ReparseTag { 0x9000601AL }
        Get-ReparseKind (Join-Path $script:R 'junction') | Should -Be 'placeholder'
    }
    It 'an existing OneDrive file on this machine is classified as a placeholder (read-only metadata check; skipped without OneDrive)' {
        $roots = @(Get-ChildItem env: | Where-Object { $_.Name -like 'OneDrive*' } | ForEach-Object Value | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique)
        $item = $null
        foreach ($root in $roots) { $item = Get-ChildItem -LiteralPath $root -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint -and -not $_.LinkType } | Select-Object -First 1; if ($item) { break } }
        if (-not $item) { Set-ItResult -Skipped -Because 'no OneDrive folder with cloud files on this machine'; return }
        Get-ReparseKind $item.FullName | Should -Be 'placeholder'
    }
}

Describe 'The release check behind -AdoptHouseSkillFiles' {
    BeforeAll {
        . (Get-InstallerFunctionLoader 'Get-SkillReleaseDifference' -WithRuntime)
        $script:S = Join-Path $script:Base 'unit'
        $sk = Join-Path $script:S '.github\skills\s1'
        New-Item -ItemType Directory -Path (Join-Path $sk 'references') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $sk 'SKILL.md'), "---`nname: s1`n---`nBody.`n")
        [IO.File]::WriteAllText((Join-Path $sk 'references\a.md'), "A`n")
        $u = New-Object Text.UTF8Encoding($false)
        $sha = { param($t) $s = [Security.Cryptography.SHA256]::Create(); try { ([BitConverter]::ToString($s.ComputeHash($u.GetBytes($t)))).Replace('-', '') } finally { $s.Dispose() } }
        $script:payloadFiles = @{ '.github/skills/s1/SKILL.md' = [pscustomobject]@{ sha256 = (& $sha "---`nname: s1`n---`nBody.`n") }; '.github/skills/s1/references/a.md' = [pscustomobject]@{ sha256 = (& $sha "A`n") } }
        $script:Sk = $sk
    }
    It 'equal to the release: no difference (hidden files are not counted)' {
        $payloadFiles = $script:payloadFiles
        $hid = Join-Path $script:Sk 'desktop.ini'; [IO.File]::WriteAllText($hid, 'x'); (Get-Item -LiteralPath $hid -Force).Attributes = 'Hidden, System'
        try { @(Get-SkillReleaseDifference $script:S 's1') | Should -BeNullOrEmpty } finally { (Get-Item -LiteralPath $hid -Force).Attributes = 'Normal'; Remove-Item -LiteralPath $hid -Force }
    }
    It 'an added, a changed and a missing file are each named' {
        $payloadFiles = $script:payloadFiles
        [IO.File]::WriteAllText((Join-Path $script:Sk 'references\extra.md'), "mine`n")
        [IO.File]::WriteAllText((Join-Path $script:Sk 'references\a.md'), "A changed`n")
        $payloadFiles['.github/skills/s1/references/b.md'] = [pscustomobject]@{ sha256 = ('C' * 64) }
        $d = @(Get-SkillReleaseDifference $script:S 's1')
        $d | Should -Contain 's1/references/extra.md (not in this release)'
        $d | Should -Contain 's1/references/a.md (differs from this release)'
        $d | Should -Contain 's1/references/b.md (missing)'
    }
}
