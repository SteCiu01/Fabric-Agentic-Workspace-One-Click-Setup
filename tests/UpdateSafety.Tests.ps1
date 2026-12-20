# UpdateSafety.Tests.ps1
# -------------------------------------------------------------------
# Regression guards for the v0.7.1 update-mode hardening: an installer
# re-run must preserve what the user owns (workspace roots/settings,
# JSONC settings, user-authored agents) and only ever purge what it
# shipped itself. Helpers are AST-extracted from the real installer so
# the tests exercise shipped code, not a copy.

BeforeAll {
    . "$PSScriptRoot/Manifest.Helpers.ps1"
    $script:Installer = Get-InstallerPath
    # The installer's functions, with the organization runtime libraries they use (JSONC reading and in-place edits).
    . (Get-InstallerFunctionLoader 'ConvertFrom-JsonLenient', 'Merge-JsonSettings', 'Merge-CodeWorkspace', 'Write-ManagedFile')
    $script:Root = Join-Path ([System.IO.Path]::GetTempPath()) ("fabric_update_" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $script:Root | Out-Null
    $script:Utf8 = New-Object System.Text.UTF8Encoding($false)
}

AfterAll {
    if ($script:Root -and (Test-Path -LiteralPath $script:Root)) {
        Remove-Item -LiteralPath $script:Root -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Describe 'ConvertFrom-JsonLenient (VS Code JSONC is not "malformed")' {

    It 'parses comments and trailing commas the way VS Code does' {
        $jsonc = @"
{
  // user comment
  "editor.fontSize": 14, /* block */
  "url": "https://example.com/not/a/comment",
  "list": [1, 2, 3,],
}
"@
        $o = ConvertFrom-JsonLenient $jsonc
        $o.'editor.fontSize' | Should -Be 14
        $o.url | Should -Be 'https://example.com/not/a/comment' -Because '// inside a string literal is not a comment'
        @($o.list).Count | Should -Be 3
    }

    It 'returns null for genuinely broken JSON' {
        ConvertFrom-JsonLenient '{ "a": ' | Should -BeNullOrEmpty
    }
}

Describe 'Merge-JsonSettings (settings.json survives the installer)' {

    It 'keeps user keys from a JSONC settings file instead of backing it up as malformed' {
        $p = Join-Path $script:Root '.vscode\settings.json'
        New-Item -ItemType Directory -Path (Split-Path $p) -Force | Out-Null
        [IO.File]::WriteAllText($p, "{`n  // mine`n  `"editor.fontSize`": 15,`n}`n", $script:Utf8)
        Merge-JsonSettings $p @{ 'chat.subagents.allowInvocationsFromSubagents' = $true } | Out-Null
        [IO.File]::ReadAllText($p) | Should -Match '// mine' -Because 'the comment is kept'
        $s = ConvertFrom-JsonLenient ([IO.File]::ReadAllText($p))
        $s.'editor.fontSize' | Should -Be 15
        $s.'chat.subagents.allowInvocationsFromSubagents' | Should -BeTrue
        Test-Path "$p.bak" | Should -BeFalse -Because 'JSONC is valid input, not a malformed file'
    }

    It 'adds missing settings in place: comments, order and your own values are kept' {
        $p = Join-Path $script:Root '.vscode\settings-inplace.json'
        [IO.File]::WriteAllText($p, "{`n  // my editor`n  `"task.allowAutomaticTasks`": `"off`",`n  `"search.exclude`": { `"mine/`": true }`n}`n", $script:Utf8)
        $r = Merge-JsonSettings $p @{ 'task.allowAutomaticTasks' = 'on'; 'git.ignoreLimitWarning' = $true; 'search.exclude' = @{ 'skills-for-fabric/' = $true } }
        $r.status | Should -Be 'merged'
        $r.kept | Should -Be @('task.allowAutomaticTasks') -Because 'a value you set is never overwritten'
        $text = [IO.File]::ReadAllText($p)
        $text | Should -Match '// my editor'
        $s = ConvertFrom-JsonLenient $text
        $s.'task.allowAutomaticTasks' | Should -Be 'off'
        $s.'git.ignoreLimitWarning' | Should -BeTrue
        $s.'search.exclude'.'mine/' | Should -BeTrue
        $s.'search.exclude'.'skills-for-fabric/' | Should -BeTrue
    }

    It 'leaves a settings file it cannot read safely exactly as it is (no fresh start, no .bak)' {
        $p = Join-Path $script:Root '.vscode\settings-broken.json'
        [IO.File]::WriteAllText($p, '{ "a": ', $script:Utf8)
        $r = Merge-JsonSettings $p @{ 'git.ignoreLimitWarning' = $true }
        $r.status | Should -Be 'refused'
        [IO.File]::ReadAllText($p) | Should -Be '{ "a": '
        Test-Path "$p.bak" | Should -BeFalse
    }
}

Describe 'Power BI project ignore rules (.pbi): the broad rule an earlier setup wrote is replaced, yours is kept' {
    BeforeAll {
        . (Get-InstallerFunctionLoader 'Merge-OrgGitIgnore', 'Remove-InstallerOwnedPbiRule', 'Add-GitIgnoreRules', 'Write-AtomicText', 'Write-AtomicBytes')
        function Backup-BeforeChange([string]$RelPath) { }
        $script:PayloadIgnore = (Get-OrgPayloadFileText '.gitignore')
        function New-IgnoreWs([string]$Text) {
            $ws = Join-Path $script:Root ('gi-' + [guid]::NewGuid().ToString('N').Substring(0, 6))
            New-Item -ItemType Directory -Path $ws -Force | Out-Null
            if (-not [string]::IsNullOrEmpty($Text)) { [IO.File]::WriteAllText((Join-Path $ws '.gitignore'), $Text) }
            return $ws
        }
        function Test-Ignored([string]$Ws, [string]$Rel) {
            if (-not (Test-Path -LiteralPath (Join-Path $Ws '.git'))) { $null = & git -C $Ws init -q 2>&1 }
            $null = & git -C $Ws check-ignore -q --no-index -- $Rel 2>&1
            return ($LASTEXITCODE -eq 0)
        }
    }

    It 'the payload rules are the two per-machine PBIP files, *.pbicache, and no broad .pbi/ rule' {
        $script:PayloadIgnore | Should -Match '(?m)^\*\*/\.pbi/localSettings\.json$'
        $script:PayloadIgnore | Should -Match '(?m)^\*\*/\.pbi/cache\.abf$'
        $script:PayloadIgnore | Should -Match '(?m)^\*\.pbicache$'
        $script:PayloadIgnore | Should -Not -Match '(?m)^\s*/?(\*\*/)?\.pbi/?\s*$'
        $script:PayloadIgnore | Should -Not -Match '_acceptance'
    }

    It 'an installer-written "# Fabric local cache" block loses only its .pbi/ line; project files under .pbi stay visible' {
        $ws = New-IgnoreWs "node_modules/`r`n`r`n# Fabric local cache`r`n.pbi/`r`n*.pbicache`r`n"
        $r = Merge-OrgGitIgnore $ws $script:PayloadIgnore
        $r.pbiRuleRetired | Should -BeTrue
        $r.userPbiRule | Should -BeFalse
        $text = [IO.File]::ReadAllText((Join-Path $ws '.gitignore'))
        $text | Should -Not -Match '(?m)^\.pbi/\s*$'
        $text | Should -Match '(?m)^node_modules/'
        $text | Should -Match '(?m)^\*\.pbicache'
        Test-Ignored $ws 'Sales.SemanticModel/.pbi/localSettings.json' | Should -BeTrue
        Test-Ignored $ws 'Sales.Report/.pbi/cache.abf' | Should -BeTrue
        Test-Ignored $ws 'Sales.SemanticModel/.pbi/editorSettings.json' | Should -BeFalse -Because 'project content stays visible to Git'
        Test-Ignored $ws 'Sales.Report/.pbi/unappliedChanges.json' | Should -BeFalse
        Test-Ignored $ws 'x.pbicache' | Should -BeTrue
    }

    It 'a .pbi/ rule you wrote yourself is kept and reported, never removed' {
        $ws = New-IgnoreWs "# my rules`r`n.pbi/`r`nbuild/`r`n"
        $r = Merge-OrgGitIgnore $ws $script:PayloadIgnore
        $r.pbiRuleRetired | Should -BeFalse
        $r.userPbiRule | Should -BeTrue
        [IO.File]::ReadAllText((Join-Path $ws '.gitignore')) | Should -Match '(?m)^# my rules\r?\n\.pbi/'
        [IO.File]::ReadAllText((Join-Path $ws '.gitignore')) | Should -Match '(?m)^\*\*/\.pbi/localSettings\.json'
    }

    It 'a "# Fabric local cache" block holding a rule of yours is not taken for the installer''s' {
        $ws = New-IgnoreWs "# Fabric local cache`r`n.pbi/`r`n*.pbicache`r`nmy-cache/`r`n"
        (Merge-OrgGitIgnore $ws $script:PayloadIgnore).pbiRuleRetired | Should -BeFalse
        [IO.File]::ReadAllText((Join-Path $ws '.gitignore')) | Should -Match '(?m)^\.pbi/'
    }

    It 'an existing but empty .gitignore receives the rules (it is not taken as already holding them)' {
        $ws = New-IgnoreWs 'x'; [IO.File]::WriteAllText((Join-Path $ws '.gitignore'), '')
        (Merge-OrgGitIgnore $ws $script:PayloadIgnore).status | Should -Be 'merged'
        [IO.File]::ReadAllText((Join-Path $ws '.gitignore')) | Should -Match '(?m)^\*\*/\.pbi/cache\.abf'
    }

    It 'a re-run is idempotent' {
        $ws = New-IgnoreWs $null
        (Merge-OrgGitIgnore $ws $script:PayloadIgnore).status | Should -Be 'written'
        (Merge-OrgGitIgnore $ws $script:PayloadIgnore).status | Should -Be 'current'
    }
}
Describe 'Merge-CodeWorkspace (session workspace is merged, not rebuilt)' {

    It 'preserves user-added roots and settings from an existing session file' {
        $ws = Join-Path $script:Root 'session.code-workspace'
        $existing = @{
            folders  = @(@{ name = 'Old primary'; path = 'C:/somewhere/primary' }, @{ name = 'My extra root'; path = 'D:/extra' })
            settings = @{ 'editor.rulers' = @(100); 'chat.subagents.allowInvocationsFromSubagents' = $false }
        } | ConvertTo-Json -Depth 5
        [IO.File]::WriteAllText($ws, $existing, $script:Utf8)
        Merge-CodeWorkspace -Path $ws -WorkspaceName 'primary' -PrimaryRootPath 'C:\somewhere\primary'
        Test-Path $ws | Should -BeTrue -Because 'the merge must write back to the file it was given (no $Path shadowing)'
        $w = Get-Content $ws -Raw | ConvertFrom-Json
        @($w.folders).Count | Should -Be 2
        ($w.folders | Where-Object { $_.path -eq 'D:/extra' }).name | Should -Be 'My extra root'
        ($w.folders | Where-Object { $_.path -eq 'C:/somewhere/primary' }).name | Should -Be 'primary' -Because 'the managed primary root is renamed, not duplicated'
        @($w.settings.'editor.rulers')[0] | Should -Be 100
        $w.settings.'chat.subagents.allowInvocationsFromSubagents' | Should -BeFalse -Because 'the retired setting is no longer written; an existing value is kept'
    }

    It 'drops a stale relative "." root when the primary root is absolute' {
        $ws = Join-Path $script:Root 'legacy.code-workspace'
        [IO.File]::WriteAllText($ws, (@{ folders = @(@{ path = '.' }) } | ConvertTo-Json -Depth 5), $script:Utf8)
        Merge-CodeWorkspace -Path $ws -WorkspaceName 'p' -PrimaryRootPath 'C:\p'
        $w = Get-Content $ws -Raw | ConvertFrom-Json
        @($w.folders).Count | Should -Be 1
        $w.folders[0].path | Should -Be 'C:/p'
    }
}

Describe 'Installer source: manifest ownership and purge containment (static)' {

    BeforeAll { $script:Src = (Get-Content -LiteralPath $script:Installer -Raw).Replace((Get-OrgPayloadRegionText), '') }

    It 'rejects parent-directory and absolute paths from a previous manifest before purging' {
        $script:Src | Should -Match ([regex]::Escape('$rel -match ''(^|[\\/])\.\.([\\/]|$)'''))
        $script:Src | Should -Match ([regex]::Escape('$abs.StartsWith($rootCanonical, [StringComparison]::OrdinalIgnoreCase)'))
    }

    It 'stages deletions of retired managed files in update commits' {
        $script:Src | Should -Match ([regex]::Escape('if (-not $exists -and -not $tracked) { continue }'))
        $script:Src | Should -Match ([regex]::Escape('@($purgedPaths)'))
    }

    It 'never deletes the session workspace file before merging it' {
        $block = [regex]::Match($script:Src, '(?s)if \(\$repositoryMapReadable\) \{.*?Merge-CodeWorkspace -Path \$sessionWorkspaceFilePath').Value
        $block | Should -Not -BeNullOrEmpty
        $block | Should -Not -Match 'Remove-Item -LiteralPath \$sessionWorkspaceFilePath'
    }

    It 'keys the session workspace file to the root path (two workspaces never share roots)' {
        $script:Src | Should -Match '\$sessionWorkspaceFilePath = Join-Path \(\[IO\.Path\]::GetTempPath\(\)\) \("\$\(Split-Path \$rootPath -Leaf\)-\$rootKey\.code-workspace"\)'
        $script:Src | Should -Not -Match '\$sessionWorkspaceFilePath = Join-Path \(\[IO\.Path\]::GetTempPath\(\)\) \$workspaceFileName'
    }

    It 'guards vendor refresh with a repository-root and expected-remote check' {
        $script:Src | Should -Match 'rev-parse --show-toplevel'
        $script:Src | Should -Match "'skills-for-fabric'\s+= @\{ remote = 'https://github\.com/microsoft/skills-for-fabric\.git'; approved = '[0-9a-f]{40}' \}"
        $script:Src | Should -Match "'power-bi-agentic-development' = @\{ remote = 'https://github\.com/data-goblin/power-bi-agentic-development\.git'; approved = '[0-9a-f]{40}' \}"
        $script:Src | Should -Match "Update-VendorClone \`"\`$rootPath\\skills-for-fabric\`" 'skills-for-fabric' -ExpectedRemote \`$vendorCatalogs\['skills-for-fabric'\]\.remote"
        $script:Src | Should -Match "Update-VendorClone \`"\`$rootPath\\power-bi-agentic-development\`" 'power-bi-agentic-development' -ExpectedRemote \`$vendorCatalogs\['power-bi-agentic-development'\]\.remote"
        $calls = @([regex]::Matches($script:Src, 'Update-VendorClone ["$][^\r\n]*') | ForEach-Object { $_.Value })
        $calls.Count | Should -Be 3 -Because 'two installer refreshes and the Maintenance refresh'
        foreach ($c in $calls) { $c | Should -Match '-ExpectedRemote \$' -Because 'no refresh call may skip the expected-remote guard' }
    }

    It 'only accepts a winget payload after a normal zero exit' {
        $script:Src | Should -Match ([regex]::Escape('$completedOk = ($exited -and $proc.HasExited -and $proc.ExitCode -eq 0)'))
        $script:Src | Should -Match '(?s)if \(\$completedOk\) \{\s*\$fetched = Get-ChildItem'
    }

    It 'cleans up the previous tool copy only AFTER activation is committed' {
        $m = [regex]::Match($script:Src, '(?s)\$activated = \$true.*?\} catch \{.*?throw\s*\}\s*(.*?)return \$true')
        $m.Success | Should -BeTrue
        $m.Groups[1].Value | Should -Match 'Remove-Item -LiteralPath \$backup' -Because 'backup removal must sit outside the rollback try/catch'
    }
}

Describe 'Final step: a commit only when Git accepts the workspace folder' {

    BeforeAll {
        . (Get-InstallerFunctionLoader 'Test-GitWorkTreeUsable')
        $script:Src9 = Get-Content -LiteralPath $script:Installer -Raw
        $script:Step9 = [regex]::Match($script:Src9, '(?s)Show-Step 9 \$totalSteps "Finishing Up".*?Setup complete!').Value
        $script:GitDir = Join-Path $script:Root 'git guard'
        New-Item -ItemType Directory -Path $script:GitDir | Out-Null
    }

    It 'a folder without its own .git is not usable, and Git is not even asked' {
        $d = Join-Path $script:GitDir 'no repo'
        New-Item -ItemType Directory -Path $d | Out-Null
        function git { $script:GitAsked = $true; $global:LASTEXITCODE = 0; 'true' }
        $script:GitAsked = $false
        Test-GitWorkTreeUsable -Path $d | Should -BeFalse -Because 'after a failed git init the next commands would act on an enclosing repository'
        $script:GitAsked | Should -BeFalse
    }

    It 'no path and a missing folder are not usable' {
        Test-GitWorkTreeUsable -Path '' | Should -BeFalse
        Test-GitWorkTreeUsable -Path (Join-Path $script:GitDir 'does not exist') | Should -BeFalse
    }

    It 'is usable when Git answers true with exit code 0' {
        $d = Join-Path $script:GitDir 'accepted'
        New-Item -ItemType Directory -Path (Join-Path $d '.git') -Force | Out-Null
        function git { $global:LASTEXITCODE = 0; 'true' }
        Test-GitWorkTreeUsable -Path $d | Should -BeTrue
    }

    It 'is not usable when Git refuses the folder: <Name>' -TestCases @(
        @{ Name = 'non-zero exit code'; Exit = 128; Out = '' }
        @{ Name = 'exit code 0 but not a work tree'; Exit = 0; Out = 'false' }
        @{ Name = 'exit code 0 and no answer'; Exit = 0; Out = '' }
    ) {
        param($Name, $Exit, $Out)
        $d = Join-Path $script:GitDir ('refused ' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        New-Item -ItemType Directory -Path (Join-Path $d '.git') -Force | Out-Null
        $script:FakeExit = $Exit; $script:FakeOut = $Out
        function git { $global:LASTEXITCODE = $script:FakeExit; if ($script:FakeOut) { $script:FakeOut } }
        Test-GitWorkTreeUsable -Path $d | Should -BeFalse
    }

    It 'never throws when Git itself fails to run or writes an error' {
        $d = Join-Path $script:GitDir 'throws'
        New-Item -ItemType Directory -Path (Join-Path $d '.git') -Force | Out-Null
        function git { throw 'fatal: detected dubious ownership in repository' }
        { Test-GitWorkTreeUsable -Path $d } | Should -Not -Throw
        Test-GitWorkTreeUsable -Path $d | Should -BeFalse
    }

    It 'real Git: an empty .git folder is not a repository, so nothing would be committed' -Skip:(-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
        $d = Join-Path $script:GitDir 'empty git folder'
        New-Item -ItemType Directory -Path (Join-Path $d '.git') -Force | Out-Null
        Test-GitWorkTreeUsable -Path $d | Should -BeFalse
    }

    It 'real Git: a repository Git has initialised is usable, every time' -Skip:(-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
        $d = Join-Path $script:GitDir 'real repository'
        New-Item -ItemType Directory -Path $d | Out-Null
        & git init -q $d 2>$null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath (Join-Path $d '.git'))) { Set-ItResult -Skipped -Because 'Git could not create a repository under TEMP on this machine'; return }
        foreach ($i in 1..5) { Test-GitWorkTreeUsable -Path $d | Should -BeTrue -Because 'the exit code must be read after Git has finished, not from a pipeline cut short' }
    }

    It 'reads all of Git''s answer before it reads the exit code' {
        $fn = [regex]::Match($script:Src9, '(?s)function Test-GitWorkTreeUsable \{.*?\n\}').Value
        $fn | Should -Not -Match 'Select-Object -First' -Because 'a pipeline stopped early leaves $LASTEXITCODE at -1 for a native command'
    }

    It 'the final step asks before it stages, and reports the skipped commit as a warning' {
        $script:Step9 | Should -Not -BeNullOrEmpty
        $guard = $script:Step9.IndexOf('$gitUsable = Test-GitWorkTreeUsable -Path $rootPath')
        $guard | Should -BeGreaterThan 0
        foreach ($cmd in 'Get-SetupCommitPaths', 'git --literal-pathspecs add --', 'git --literal-pathspecs diff --cached', 'git --literal-pathspecs commit --only', 'git config user.name') {
            $first = $script:Step9.IndexOf($cmd)
            $first | Should -BeGreaterThan $guard -Because "'$cmd' must come after the check that Git accepts the folder"
        }
        $script:Step9 | Should -Match '(?s)if \(-not \$gitUsable\) \{\s*Write-Host "  Warning: Git did not accept this folder as a repository'
        $script:Step9 | Should -Match '\} elseif \(\[string\]::IsNullOrWhiteSpace\(\$gitUser\)' -Because 'everything that stages or commits sits in the branches after the usable check'
    }

    It 'only announces a new repository when git init really created one' {
        $script:Step9 | Should -Match ([regex]::Escape('if (Test-Path -LiteralPath "$rootPath\.git") { Write-Host "  Initialised git repository"'))
    }

    It 'never stages the whole folder, for a new repository as for an existing one' {
        $script:Step9 | Should -Not -Match 'git (--literal-pathspecs )?add -- \.' -Because 'a sweep would commit business files, credentials and local files'
        $script:Step9 | Should -Not -Match '(?m)git commit -m' -Because 'every setup commit is constrained to the declared paths with --only'
    }
}

Describe 'Setup commit staging (real Git)' {
    BeforeAll {
        . (Get-InstallerFunctionLoader 'Get-SetupCommitPaths')
        $script:HasGit = [bool](Get-Command git -CommandType Application -ErrorAction SilentlyContinue)
        $script:SCDir = Join-Path ([IO.Path]::GetTempPath()) ('faw-stage-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        function New-StageRepo([string]$Name) {
            $d = Join-Path $script:SCDir $Name
            New-Item -ItemType Directory -Path $d -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $d 'Q3 forecast.xlsx') -Value 'business'
            Set-Content -LiteralPath (Join-Path $d '.env') -Value 'TOKEN=secret'
            New-Item -ItemType Directory -Path (Join-Path $d '.github\agent-org') -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $d '.github\agent-org\organization.json') -Value '{}'
            Set-Content -LiteralPath (Join-Path $d '[x]b.md') -Value 'glob bait'
            Set-Content -LiteralPath (Join-Path $d '.gitignore') -Value ".vscode/`n"
            New-Item -ItemType Directory -Path (Join-Path $d '.vscode') -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $d '.vscode\tasks.json') -Value '{}'
            & git init -q $d 2>$null
            return $d
        }
    }
    AfterAll { if (Test-Path -LiteralPath $script:SCDir) { Remove-Item -LiteralPath $script:SCDir -Recurse -Force -ErrorAction SilentlyContinue } }

    It 'a new repository: only declared, existing, not-ignored files are selected; business files and credentials are not' {
        if (-not $script:HasGit) { Set-ItResult -Skipped -Because 'git is not installed'; return }
        $d = New-StageRepo 'new'
        Push-Location $d
        try { $p = Get-SetupCommitPaths -DeclaredPaths @('.github/agent-org/organization.json', '.gitignore', '.gitattributes', '.vscode/tasks.json', '../outside.txt', '.git/config') -Root $d } finally { Pop-Location }
        @($p) | Should -Be @('.github/agent-org/organization.json', '.gitignore')
    }

    It 'a declared name with glob characters selects only that literal file' {
        if (-not $script:HasGit) { Set-ItResult -Skipped -Because 'git is not installed'; return }
        $d = New-StageRepo 'glob'
        Set-Content -LiteralPath (Join-Path $d 'xb.md') -Value 'must not be staged'
        Push-Location $d
        try {
            $p = Get-SetupCommitPaths -DeclaredPaths @('[x]b.md') -Root $d
            & git --literal-pathspecs add -- @p 2>$null | Out-Null
            $staged = @(& git diff --cached --name-only 2>$null)
        } finally { Pop-Location }
        $staged | Should -Be @('[x]b.md')
    }

    It 'a retired file that is still tracked is selected so its deletion is committed' {
        if (-not $script:HasGit) { Set-ItResult -Skipped -Because 'git is not installed'; return }
        $d = New-StageRepo 'retired'
        Push-Location $d
        try {
            & git add -- .gitignore 2>$null; & git -c user.name=t -c user.email=t@t commit -q -m base 2>$null
            New-Item -ItemType Directory -Path (Join-Path $d '.github\agent-docs') -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $d '.github\agent-docs\old.md') -Value 'x'
            & git add -- .github/agent-docs/old.md 2>$null; & git -c user.name=t -c user.email=t@t commit -q -m old 2>$null
            Remove-Item -LiteralPath (Join-Path $d '.github\agent-docs\old.md')
            $p = Get-SetupCommitPaths -DeclaredPaths @('.github/agent-docs/old.md') -Root $d
        } finally { Pop-Location }
        @($p) | Should -Be @('.github/agent-docs/old.md')
    }
}
