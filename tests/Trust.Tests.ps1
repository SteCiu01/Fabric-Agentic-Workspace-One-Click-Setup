# Trust.Tests.ps1
# -------------------------------------------------------------------
# Copilot runtime folder trust onboarding and runtime compatibility (owner consent, RECERTIFY).
# Every case uses a private COPILOT_HOME in TEMP: the real trust record of this machine is never read for a
# decision or written. The canonical owner-consent tool is exercised for its refusals only (redirected input,
# non-workspace roots, drive and profile roots); a grant needs the owner's typed YES at a console and is part of
# the clean-profile product acceptance, not of this suite.

BeforeDiscovery {
    . (Join-Path $PSScriptRoot 'Manifest.Helpers.ps1')
    . (Get-InstallerFunctionLoader 'Get-CopilotRuntimeInstalls')
    $script:HasRuntime = [bool](@(Get-CopilotRuntimeInstalls | Where-Object { $_.sdk }).Count) -and [bool](Get-Command node -ErrorAction SilentlyContinue)
}

BeforeAll {
    . (Join-Path $PSScriptRoot 'Manifest.Helpers.ps1')
    $script:Base = Join-Path ([IO.Path]::GetTempPath()) ('faw-trust-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $script:Base -Force | Out-Null
    $script:Root = Join-Path $script:Base 'ws'
    Export-OrgPayloadFiles -Root $script:Root -Paths @('.github/agent-org/organization.json', '.github/agent-org/policy/session-contract.json', '.github/agent-org/tools/Grant-CopilotFolderTrust.ps1', '.github/agent-org/runtime/copilot-folder-trust.mjs')
    . (Get-InstallerFunctionLoader 'Get-CopilotFolderTrustState', 'Get-RuntimeQualification', 'Invoke-TrustOnboarding', 'Get-CopilotRuntimeInstalls')
    $script:SavedHome = $env:COPILOT_HOME; $script:SavedAllow = $env:COPILOT_ALLOW_ALL
    function Set-TrustConfig([string]$Json) {
        $h = Join-Path $script:Base ('home-' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        New-Item -ItemType Directory -Path $h -Force | Out-Null
        if ($null -ne $Json) { [IO.File]::WriteAllText((Join-Path $h 'config.json'), $Json) }
        $env:COPILOT_HOME = $h
        return $h
    }
    $script:Installs = @(Get-CopilotRuntimeInstalls)
}
AfterAll {
    $env:COPILOT_HOME = $script:SavedHome; $env:COPILOT_ALLOW_ALL = $script:SavedAllow
    if (Test-Path -LiteralPath $script:Base) { Remove-Item -LiteralPath $script:Base -Recurse -Force -ErrorAction SilentlyContinue }
}

Describe 'Folder trust state (read-only)' {
    AfterEach { $env:COPILOT_ALLOW_ALL = $null }

    It '<Case> -> <State>' -TestCases @(
        @{ Case = 'exactly the root'; Json = 'ROOT'; State = 'TRUSTED' }
        @{ Case = 'the root in other letter case with a trailing slash'; Json = 'ROOTCASE'; State = 'TRUSTED' }
        @{ Case = 'a parent folder'; Json = 'PARENT'; State = 'TRUSTED THROUGH A PARENT' }
        @{ Case = 'another folder'; Json = 'OTHER'; State = 'NOT TRUSTED' }
        @{ Case = 'no configuration yet'; Json = $null; State = 'NOT TRUSTED' }
        @{ Case = 'an unreadable configuration'; Json = '{ not json'; State = 'UNKNOWN' }
        @{ Case = 'a configuration with comments'; Json = 'COMMENT'; State = 'TRUSTED' }
        @{ Case = 'a sibling folder whose name is a prefix of the root name'; Json = 'PREFIX'; State = 'NOT TRUSTED' }
    ) {
        param($Case, $Json, $State)
        $esc = { param($p) $p.Replace('\', '\\') }
        $doc = switch ($Json) {
            'ROOT' { '{ "trustedFolders": ["' + (& $esc $script:Root) + '"] }' }
            'ROOTCASE' { '{ "trustedFolders": ["' + (& $esc ($script:Root.ToUpperInvariant() + '\')) + '"] }' }
            'PARENT' { '{ "trustedFolders": ["' + (& $esc $script:Base) + '"] }' }
            'OTHER' { '{ "trustedFolders": ["' + (& $esc (Join-Path $script:Base 'elsewhere')) + '"] }' }
            'PREFIX' { '{ "trustedFolders": ["' + (& $esc $script:Root.Substring(0, $script:Root.Length - 1)) + '"] }' }
            'COMMENT' { "{`n  // set by the owner`n  `"trustedFolders`": [`"" + (& $esc $script:Root) + "`"]`n}" }
            default { $Json }
        }
        Set-TrustConfig $doc | Out-Null
        (Get-CopilotFolderTrustState $script:Root).state | Should -Be $State
    }

    It 'COPILOT_ALLOW_ALL is reported as ALLOW-ALL (broader than the workspace), not as trusted' {
        Set-TrustConfig $null | Out-Null
        $env:COPILOT_ALLOW_ALL = 'true'
        (Get-CopilotFolderTrustState $script:Root).state | Should -Be 'ALLOW-ALL'
    }
}

Describe 'Trust onboarding decisions (never automatic)' {
    BeforeAll {
        $script:Marker = Join-Path $script:Base 'grant-tool-ran.txt'
        # A stand-in for the canonical tool: it only records that it was started. The real tool is tested below.
        $script:Fake = Join-Path $script:Base 'fake-ws'
        New-Item -ItemType Directory -Path (Join-Path $script:Fake '.github\agent-org\tools') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $script:Fake '.github\agent-org\tools\Grant-CopilotFolderTrust.ps1'), "[IO.File]::WriteAllText('$($script:Marker)', 'ran'); exit 0")
        $script:Qualified = [pscustomobject]@{ status = 'QUALIFIED'; detail = 'qualified' }
    }
    BeforeEach { Remove-Item -LiteralPath $script:Marker -ErrorAction SilentlyContinue; Set-TrustConfig $null | Out-Null }

    It 'an already trusted root is not asked again' {
        Set-TrustConfig ('{ "trustedFolders": ["' + $script:Fake.Replace('\', '\\') + '"] }') | Out-Null
        function Read-ExplicitYes { throw 'must not ask' }
        $r = Invoke-TrustOnboarding $script:Fake $script:Qualified
        $r.offered | Should -BeFalse
        $r.after | Should -Be 'TRUSTED'
        Test-Path -LiteralPath $script:Marker | Should -BeFalse
    }

    It 'a declined confirmation grants nothing and starts no tool' {
        function Read-ExplicitYes { return $false }
        $r = Invoke-TrustOnboarding $script:Fake $script:Qualified
        $r.offered | Should -BeTrue
        $r.granted | Should -BeFalse
        $r.detail | Should -Be 'declined by the owner'
        Test-Path -LiteralPath $script:Marker | Should -BeFalse
    }

    It 'an unqualified runtime is RECERTIFY: not offered, nothing started' {
        function Read-ExplicitYes { throw 'must not ask' }
        $r = Invoke-TrustOnboarding $script:Fake ([pscustomobject]@{ status = 'RECERTIFY'; detail = 'runtime 9.9.9 not qualified' })
        $r.offered | Should -BeFalse
        $r.detail | Should -Match 'RECERTIFY'
        Test-Path -LiteralPath $script:Marker | Should -BeFalse
    }

    It 'a parent-folder trust is reported and left alone' {
        Set-TrustConfig ('{ "trustedFolders": ["' + $script:Base.Replace('\', '\\') + '"] }') | Out-Null
        function Read-ExplicitYes { throw 'must not ask' }
        $r = Invoke-TrustOnboarding $script:Fake $script:Qualified
        $r.after | Should -Be 'TRUSTED THROUGH A PARENT'
        $r.offered | Should -BeFalse
    }

    It 'an accepted confirmation starts the owner tool; without its typed YES nothing is recorded' {
        function Read-ExplicitYes { return $true }
        $r = Invoke-TrustOnboarding $script:Fake $script:Qualified
        Test-Path -LiteralPath $script:Marker | Should -BeTrue -Because 'the canonical tool is started in the console'
        $r.granted | Should -BeFalse -Because 'the trust record of the private home did not change'
        $r.after | Should -Be 'NOT TRUSTED'
    }
    It 'without Node.js the trust step is not offered and nothing is started' {
        function Read-ExplicitYes { throw 'must not ask' }
        function Get-Command { [CmdletBinding()] param([Parameter(Position = 0)]$Name) if ($Name -eq 'node') { return $null }; Microsoft.PowerShell.Core\Get-Command $Name }
        $r = Invoke-TrustOnboarding $script:Fake $script:Qualified
        $r.offered | Should -BeFalse
        $r.detail | Should -Match 'Node\.js'
        Test-Path -LiteralPath $script:Marker | Should -BeFalse
    }
}

Describe 'Runtime qualification (RECERTIFY, never a silent downgrade)' {

    It 'the qualified runtime list comes from the canonical session contract' {
        $q = Get-RuntimeQualification $script:Root @([pscustomobject]@{ host = '1.131.0'; runtime = '1.0.73'; running = $true })
        $q.status | Should -Be 'QUALIFIED'
        $q.hostRecorded | Should -BeTrue
        $u = Get-RuntimeQualification $script:Root @([pscustomobject]@{ host = '1.200.0'; runtime = '1.9.0'; running = $false })
        $u.status | Should -Be 'RECERTIFY'
        $u.detail | Should -Match 'not demonstrated'
        (Get-RuntimeQualification $script:Root @()).status | Should -Be 'UNKNOWN'
    }

    It 'the installed VS Code builds are detected without an assumed path (informational)' {
        foreach ($i in $script:Installs) { $i.runtime | Should -Match '^\d+\.\d+\.\d+'; $i.host | Should -Match '^\d+\.\d+\.\d+' }
    }

    It 'a VS Code installed outside the standard folders is found through the code command on PATH' {
        $fake = Join-Path $script:Base 'custom vscode'
        $rt = Join-Path $fake 'resources\app\node_modules.asar.unpacked\@github\copilot-win32-x64'
        New-Item -ItemType Directory -Path $rt, (Join-Path $fake 'bin') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $fake 'bin\code.cmd'), '@echo off')
        [IO.File]::WriteAllText((Join-Path $fake 'resources\app\product.json'), '{ "version": "9.8.7" }')
        [IO.File]::WriteAllText((Join-Path $rt 'package.json'), '{ "version": "9.9.9" }')
        $saved = @{ PATH = $env:PATH; LOCALAPPDATA = $env:LOCALAPPDATA; ProgramFiles = $env:ProgramFiles }
        try {
            $empty = Join-Path $script:Base 'no-standard-install'; New-Item -ItemType Directory -Path $empty -Force | Out-Null
            $env:LOCALAPPDATA = $empty; $env:ProgramFiles = $empty; $env:PATH = (Join-Path $fake 'bin') + ';' + $saved.PATH
            $hit = @(Get-CopilotRuntimeInstalls | Where-Object { $_.runtime -eq '9.9.9' })
            $hit.Count | Should -Be 1
            $hit[0].host | Should -Be '9.8.7'
            (Get-RuntimeQualification $script:Root $hit).status | Should -Be 'RECERTIFY'
        } finally { $env:PATH = $saved.PATH; $env:LOCALAPPDATA = $saved.LOCALAPPDATA; $env:ProgramFiles = $saved.ProgramFiles }
    }
}

Describe 'The canonical owner-consent tool refuses unsafe use (private Copilot home)' {
    BeforeAll {
        $script:Tool = Join-Path $script:Root '.github\agent-org\tools\Grant-CopilotFolderTrust.ps1'
        $script:Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $script:ToolHome = Join-Path $script:Base 'tool-home'
        New-Item -ItemType Directory -Path $script:ToolHome -Force | Out-Null
    }

    It 'refuses a folder that is not a workspace root, a drive root and the profile root' {
        foreach ($target in @((Join-Path $script:Base 'not-a-workspace'), 'C:\\', $env:USERPROFILE)) {
            New-Item -ItemType Directory -Path (Join-Path $script:Base 'not-a-workspace') -Force | Out-Null
            $r = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$script:Tool`" -WorkspaceRoot `"$target`"" -Environment @{ COPILOT_HOME = $script:ToolHome } -TimeoutSec 120
            $r.ExitCode | Should -Be 2 -Because "$target must be refused ($($r.Output))"
            $r.Output | Should -Match 'REFUSED'
        }
        Test-Path -LiteralPath (Join-Path $script:ToolHome 'config.json') | Should -BeFalse
    }

    It '-Check reports NOT trusted and the grant refuses redirected input (an agent shell)' -Skip:(-not $script:HasRuntime) {
        $chk = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$script:Tool`" -WorkspaceRoot `"$script:Root`" -Check" -Environment @{ COPILOT_HOME = $script:ToolHome } -TimeoutSec 180
        $chk.ExitCode | Should -Be 1 -Because $chk.Output
        $chk.Output | Should -Match 'CHECK only: not trusted'
        $grant = Invoke-BoundedChild -FilePath $script:Ps -Arguments "-NoProfile -ExecutionPolicy RemoteSigned -File `"$script:Tool`" -WorkspaceRoot `"$script:Root`"" -StdinText "YES`r`n" -Environment @{ COPILOT_HOME = $script:ToolHome } -TimeoutSec 180
        $grant.ExitCode | Should -Be 5 -Because $grant.Output
        $grant.Output | Should -Match 'REFUSED: granting needs the owner at an interactive console'
        $cfg = Join-Path $script:ToolHome 'config.json'
        if (Test-Path -LiteralPath $cfg) { [IO.File]::ReadAllText($cfg) | Should -Not -Match [regex]::Escape($script:Root.Replace('\', '\\')) }
    }
}
