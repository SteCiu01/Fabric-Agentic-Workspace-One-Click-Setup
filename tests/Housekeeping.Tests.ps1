# Housekeeping.Tests.ps1
# -------------------------------------------------------------------
# Agent working files and workspace housekeeping. Loads the shipped helper from its single
# source (the organization payload embedded in the installer) and runs it
# against throwaway workspaces under TEMP:
#   - task folders: unique, short, marked; closing removes only named files inside them;
#   - preview: every class (safe, ambiguous, secret-flagged, protected) on a prepared tree,
#     read-only except for its own report, possible secrets by pattern class and never by value;
#   - execute: token-gated, re-checks every file, moves (never deletes), idempotent, undoable;
#   - purge: second token, only files Execute recorded, one by one;
#   - Windows paths with spaces and longer than 260 characters;
#   - the installer side: tree created without touching existing content, ignore rules,
#     agent contracts and the Maintenance Preview/Execute split.
# Each safety rule has a negative control (a tampered plan, a wrong token, a changed file).

BeforeAll {
    . "$PSScriptRoot/Manifest.Helpers.ps1"
    $script:Installer = Get-InstallerPath
    $script:InstallerText = [IO.File]::ReadAllText($script:Installer)
    $script:Utf8 = New-Object System.Text.UTF8Encoding($false)
    $script:Base = Join-Path ([IO.Path]::GetTempPath()) ('fabric_hk_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $script:Base | Out-Null

    # v0.10.0: the helper is an organization payload file.
    $script:HelperSource = Get-OrgPayloadFileText '.github/agent-docs/Agent-Workspace.ps1'
    $script:Helper = Join-Path $script:Base 'kit\.github\agent-docs\Agent-Workspace.ps1'
    New-Item -ItemType Directory -Path (Split-Path $script:Helper -Parent) -Force | Out-Null
    [IO.File]::WriteAllText($script:Helper, $script:HelperSource, $script:Utf8)
    . $script:Helper
    $script:AwsName = Get-AwsFolderName

    $script:SavedGitEnv = @{}
    foreach ($n in 'GIT_AUTHOR_NAME', 'GIT_AUTHOR_EMAIL', 'GIT_COMMITTER_NAME', 'GIT_COMMITTER_EMAIL') { $script:SavedGitEnv[$n] = [Environment]::GetEnvironmentVariable($n, 'Process') }
    $env:GIT_AUTHOR_NAME = 'test'; $env:GIT_AUTHOR_EMAIL = 't@t'; $env:GIT_COMMITTER_NAME = 'test'; $env:GIT_COMMITTER_EMAIL = 't@t'

    # Fake secrets are assembled at run time so this file holds nothing that looks like one.
    $script:FakeJwtTail = 'c' * 24
    $script:FakeJwt = 'eyJ' + ('a' * 20) + '.eyJ' + ('b' * 20) + '.' + $script:FakeJwtTail
    $script:FakeBearer = 'Z' * 48

    function Set-HkFile([string]$FilePath, [string]$Text = 'x', [int]$AgeDays = 0, [switch]$Unicode) {
        New-Item -ItemType Directory -Path (Split-Path $FilePath -Parent) -Force | Out-Null
        if ($Unicode) { [IO.File]::WriteAllText($FilePath, $Text, [Text.Encoding]::Unicode) } else { [IO.File]::WriteAllText($FilePath, $Text, $script:Utf8) }
        if ($AgeDays -gt 0) { (Get-Item -LiteralPath $FilePath).LastWriteTimeUtc = (Get-Date).ToUniversalTime().AddDays(-$AgeDays) }
    }
    function Set-HkMarker([string]$Task, [hashtable]$Set) {
        $p = Join-Path $Task '.task.json'
        $marker = [IO.File]::ReadAllText($p) | ConvertFrom-Json
        foreach ($k in $Set.Keys) { $marker | Add-Member -NotePropertyName $k -NotePropertyValue $Set[$k] -Force }
        [IO.File]::WriteAllText($p, ($marker | ConvertTo-Json -Depth 5), $script:Utf8)
    }
    function Get-HkOldTicks { return (Get-Date).ToUniversalTime().AddDays(-30).Ticks }
    # Every file under a folder with its size: the before/after evidence of "nothing changed".
    function Get-HkListing([string]$Folder) {
        return @(Get-ChildItem -LiteralPath $Folder -Recurse -Force -File -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch '\\\.git\\' } | Sort-Object FullName | ForEach-Object { "$($_.FullName.Substring($Folder.Length))|$($_.Length)" })
    }
    # A workspace with one of everything. The root name has a space on purpose.
    function New-HkScenario([switch]$NoGit) {
        $root = Join-Path $script:Base ('ws ' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        New-Item -ItemType Directory -Path $root | Out-Null
        $aws = Join-Path $root $script:AwsName
        $legacy = Join-Path $root 'scripts'
        Set-HkFile (Join-Path $legacy 'tracked.ps1') 'a user script under version control' -AgeDays 40
        if (-not $NoGit) {
            & git -C $root init -q 2>$null
            & git -C $root add -- scripts/tracked.ps1 2>$null
            & git -C $root commit -q -m 'user commit' 2>$null
        }
        Set-HkFile (Join-Path $legacy 'agent013-probe-20250101-101010.ps1') 'old scratch' -AgeDays 40
        Set-HkFile (Join-Path $legacy 'agent013-probe-20250101-101010.out.txt') 'old capture' -AgeDays 40
        Set-HkFile (Join-Path $legacy ('agent014-check-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.ps1')) 'fresh scratch'
        Set-HkFile (Join-Path $legacy 'random.py') 'unknown origin' -AgeDays 40

        $outside = Join-Path $script:Base ('outside ' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        Set-HkFile (Join-Path $outside 'outside.txt') 'must never be listed or moved'

        $t1 = New-AgentTaskFolder -WorkspaceRoot $root -Project 'Sales Report' -Topic 'refresh check'
        Set-HkFile (Join-Path $t1 'a.ps1') 'probe'
        Set-HkFile (Join-Path $t1 'a.out.txt') 'capture'
        Set-HkFile (Join-Path $t1 'sub\b.txt') 'intermediate'
        Set-HkFile (Join-Path $t1 'model-backup\def.tmdl') 'recovery copy'
        Set-HkFile (Join-Path $t1 'token-dump.out.txt') ("header`n" + $script:FakeJwt + "`nfooter")
        Set-HkFile (Join-Path $t1 'capture.txt') ('Authorization: Bearer ' + $script:FakeBearer) -Unicode
        & cmd /c mklink /J (Join-Path $t1 'link') $outside 2>&1 | Out-Null
        Close-AgentTaskFolder -Path $t1 | Out-Null
        Set-HkMarker $t1 @{ closedUtcTicks = (Get-HkOldTicks) }

        $t2 = New-AgentTaskFolder -WorkspaceRoot $root -Project 'Sales Report' -Topic 'recent'
        Set-HkFile (Join-Path $t2 'r.txt') 'closed yesterday'
        Close-AgentTaskFolder -Path $t2 | Out-Null

        $t3 = New-AgentTaskFolder -WorkspaceRoot $root -Project 'Sales Report' -Topic 'running'
        Set-HkFile (Join-Path $t3 'o.txt') 'in use' -AgeDays 40

        Set-HkFile (Join-Path $aws 'Sales Report\tasks\manual-folder\m.txt') 'no marker' -AgeDays 40

        $t5 = New-AgentTaskFolder -WorkspaceRoot $root -Project 'Sales Report' -Topic 'throwaway'
        Set-HkFile (Join-Path $t5 'x.ps1') 'probe'
        Set-HkFile (Join-Path $t5 'deep\y.txt') 'intermediate'
        Close-AgentTaskFolder -Path $t5 | Out-Null
        Set-HkMarker $t5 @{ closedUtcTicks = (Get-HkOldTicks) }

        Set-HkFile (Join-Path $aws 'Sales Report\scripts\tool.ps1') 'reusable' -AgeDays 40
        Set-HkFile (Join-Path $aws 'Sales Report\_archive\old.txt') 'kept on purpose' -AgeDays 40
        Set-HkFile (Join-Path $aws '_shared-tools\shared.ps1') 'reusable' -AgeDays 40
        Set-HkFile (Join-Path $aws 'Sales Report\loose.txt') 'outside a task' -AgeDays 40
        Set-HkFile (Join-Path $aws 'stray.log') 'outside a project' -AgeDays 40
        return [pscustomobject]@{ Root = $root; Aws = $aws; Legacy = $legacy; Outside = $outside; T1 = $t1; T2 = $t2; T3 = $t3; T5 = $t5 }
    }
    function Get-HkClass($Plan, [string]$Suffix) { return [string](@($Plan.entries | Where-Object { $_.path -like "*$Suffix" }) | Select-Object -First 1).class }
    function Read-HkPlan([string]$Root, [string]$PlanId) { return ([IO.File]::ReadAllText((Join-Path $Root "$script:AwsName\_housekeeping\preview-$PlanId.json")) | ConvertFrom-Json) }
}

AfterAll {
    foreach ($n in $script:SavedGitEnv.Keys) { [Environment]::SetEnvironmentVariable($n, $script:SavedGitEnv[$n], 'Process') }
    if ($script:Base -and (Test-Path -LiteralPath $script:Base)) {
        # Junctions first (rmdir removes the link, not its target), then the tree.
        Get-ChildItem -LiteralPath $script:Base -Recurse -Force -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint } | ForEach-Object { & cmd /c rmdir "$($_.FullName)" 2>&1 | Out-Null }
        & cmd /c rmdir /s /q "\\?\$($script:Base)" 2>&1 | Out-Null
    }
}

Describe 'Task folders (HK-01, HK-03, HK-06)' {

    BeforeAll {
        $script:TaskRoot = Join-Path $script:Base 'task root with spaces'
        New-Item -ItemType Directory -Path $script:TaskRoot | Out-Null
    }

    It 'creates the project tree and a uniquely named, open task folder' {
        $one = New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project 'Finance Model' -Topic 'Measure audit'
        $two = New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project 'Finance Model' -Topic 'Measure audit'
        $one | Should -Not -Be $two -Because 'two sessions on the same topic must never share a folder'
        foreach ($sub in 'scripts', 'tasks', '_archive') { Test-Path -LiteralPath (Join-Path $script:TaskRoot "$script:AwsName\Finance Model\$sub") -PathType Container | Should -BeTrue }
        (Split-Path $one -Leaf) | Should -Match ('^' + (Get-Date -Format 'yyyy-MM-dd') + '-measure-audit-[0-9a-f]{6}$')
        (Split-Path (Split-Path $one -Parent) -Leaf) | Should -Be 'tasks'
        $marker = [IO.File]::ReadAllText((Join-Path $one '.task.json')) | ConvertFrom-Json
        $marker.status | Should -Be 'open'
        $marker.project | Should -Be 'Finance Model'
        [long]$marker.createdUtcTicks | Should -BeGreaterThan 0
    }

    It 'keeps names short and plain, whatever it is given' {
        $task = New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project 'My Report: Sales/2026? <draft> and a very long tail that goes on and on' -Topic 'A topic that is far too long to be a folder name / with: bad chars'
        $rel = $task.Substring($script:TaskRoot.Length + 1)
        $rel | Should -Not -Match '[:*?"<>|]'
        ($rel -split '\\')[1].Length | Should -BeLessOrEqual 40
        (($rel -split '\\')[3] -replace '^\d{4}-\d{2}-\d{2}-', '' -replace '-[0-9a-f]{6}$', '').Length | Should -BeLessOrEqual 24
        $rel.Length | Should -BeLessOrEqual 120 -Because 'the folder must leave room under the Windows path limit'
    }

    It 'refuses a missing project name and reserved names' {
        { New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project '' -Topic 'x' } | Should -Throw
        { New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project '_housekeeping' -Topic 'x' } | Should -Throw
        { New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project '???' -Topic 'x' } | Should -Throw
    }

    It 'closing removes exactly the named files inside the task folder and nothing else' {
        $task = New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project 'Finance Model' -Topic 'close'
        foreach ($f in 'probe 1.ps1', 'probe 1.out.txt', 'probe 2.out.txt', 'evidence.md', 'sub\inner.txt', 'sub\keep.txt') { Set-HkFile (Join-Path $task $f) }
        $neighbour = Join-Path (Split-Path $task -Parent) 'neighbour.txt'
        Set-HkFile $neighbour 'belongs to nobody in particular'
        $r = Close-AgentTaskFolder -Path $task -Remove @('probe 1.ps1', '*.out.txt', 'sub/inner.txt', '..\neighbour.txt', $neighbour, '*\keep.txt', '.task.json', 'missing.txt', 'sub') -Kept 'evidence.md for the reviewer'
        $r.Status | Should -Be 'closed'
        (@($r.Removed) | Sort-Object) | Should -Be @('probe 1.out.txt', 'probe 1.ps1', 'probe 2.out.txt', 'sub\inner.txt')
        @($r.Refused).Count | Should -Be 6 -Because 'a parent path, an absolute path, a folder wildcard, the marker, a missing file and a folder are all refused'
        Test-Path -LiteralPath $neighbour | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $task 'evidence.md') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $task 'sub\keep.txt') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $task 'sub') -PathType Container | Should -BeTrue -Because 'folders are never removed'
        $marker = [IO.File]::ReadAllText((Join-Path $task '.task.json')) | ConvertFrom-Json
        $marker.status | Should -Be 'closed'
        $marker.kept | Should -Be 'evidence.md for the reviewer'
        [long]$marker.closedUtcTicks | Should -BeGreaterThan 0
    }

    It 'a wildcard with a three-letter extension does not reach longer extensions (deliverables stay)' {
        $task = New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project 'Finance Model' -Topic 'extensions'
        foreach ($f in 'temp.xls', 'report.xlsx', 'run.ps1', 'helper.ps1xml', 'notes [draft].txt', 'notes d.txt') { Set-HkFile (Join-Path $task $f) }
        $r = Close-AgentTaskFolder -Path $task -Remove @('*.xls', '*.ps1', 'notes [draft].txt')
        (@($r.Removed) | Sort-Object) | Should -Be @('notes [draft].txt', 'run.ps1', 'temp.xls')
        Test-Path -LiteralPath (Join-Path $task 'report.xlsx') | Should -BeTrue -Because '.NET GetFiles("*.xls") also returns .xlsx files'
        Test-Path -LiteralPath (Join-Path $task 'helper.ps1xml') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $task 'notes d.txt') | Should -BeTrue -Because 'square brackets in a file name are literal, not a character range'
    }

    It 'refuses to close a folder that is not one of its task folders' {
        $plain = Join-Path $script:TaskRoot 'not a task'
        Set-HkFile (Join-Path $plain 'file.txt')
        { Close-AgentTaskFolder -Path $plain -Remove @('file.txt') } | Should -Throw
        Test-Path -LiteralPath (Join-Path $plain 'file.txt') | Should -BeTrue
        $noMarker = Join-Path $script:TaskRoot "$script:AwsName\Finance Model\tasks\hand-made"
        Set-HkFile (Join-Path $noMarker 'file.txt')
        { Close-AgentTaskFolder -Path $noMarker -Remove @('file.txt') } | Should -Throw
        Test-Path -LiteralPath (Join-Path $noMarker 'file.txt') | Should -BeTrue
    }

    It 'removes a file whose path is longer than 260 characters' {
        $task = New-AgentTaskFolder -WorkspaceRoot $script:TaskRoot -Project 'Finance Model' -Topic 'long'
        $relDir = (1..6 | ForEach-Object { 'a folder with spaces ' + $_ + ' ' + ('n' * 28) }) -join '\'
        $long = '\\?\' + $task + '\' + $relDir
        [void][IO.Directory]::CreateDirectory($long)
        [IO.File]::WriteAllText("$long\long capture.out.txt", 'x')
        ("$task\$relDir\long capture.out.txt").Length | Should -BeGreaterThan 300
        $r = Close-AgentTaskFolder -Path $task -Remove @("$relDir\long capture.out.txt")
        @($r.Removed).Count | Should -Be 1
        [IO.File]::Exists("$long\long capture.out.txt") | Should -BeFalse
    }
}

Describe 'Housekeeping preview classifies and changes nothing (Maintenance Preview)' {

    BeforeAll {
        $script:P = New-HkScenario
        $script:Before = Get-HkListing $script:P.Root
        $script:Preview = Get-AgentWorkspacePreview -WorkspaceRoot $script:P.Root -RetentionDays 14
        $script:Plan = $script:Preview.Plan
        $script:PlanText = [IO.File]::ReadAllText($script:Preview.PlanFile)
        $script:After = Get-HkListing $script:P.Root
    }

    It 'writes only its own report' {
        $new = @($script:After | Where-Object { $script:Before -notcontains $_ })
        $gone = @($script:Before | Where-Object { $script:After -notcontains $_ })
        $gone | Should -BeNullOrEmpty
        $new.Count | Should -Be 1
        $new[0] | Should -Match ([regex]::Escape("\$script:AwsName\_housekeeping\preview-$($script:Plan.planId).json"))
        $script:Plan.gitStateKnown | Should -BeTrue
    }

    # v0.10.0 organization rule: a closed task's file is Safe only as a scratch file or a verified duplicate; any other
    # file of a closed task (backups included) is Ambiguous and needs the user's confirmation.
    It 'classifies <Suffix> as <Class>' -TestCases @(
        @{ Suffix = '-refresh-check-*/a.ps1'; Class = 'Ambiguous' }
        @{ Suffix = '-refresh-check-*/a.out.txt'; Class = 'Ambiguous' }
        @{ Suffix = '-refresh-check-*/sub/b.txt'; Class = 'Ambiguous' }
        @{ Suffix = '-throwaway-*/x.ps1'; Class = 'Ambiguous' }
        @{ Suffix = '-throwaway-*/deep/y.txt'; Class = 'Ambiguous' }
        @{ Suffix = 'scripts/agent013-probe-20250101-101010.ps1'; Class = 'Safe' }
        @{ Suffix = 'scripts/agent013-probe-20250101-101010.out.txt'; Class = 'Safe' }
        @{ Suffix = 'scripts/random.py'; Class = 'Ambiguous' }
        @{ Suffix = 'Sales Report/loose.txt'; Class = 'Ambiguous' }
        @{ Suffix = '/stray.log'; Class = 'Ambiguous' }
        @{ Suffix = '/token-dump.out.txt'; Class = 'SecretFlagged' }
        @{ Suffix = '/capture.txt'; Class = 'SecretFlagged' }
        @{ Suffix = '/model-backup/def.tmdl'; Class = 'Ambiguous' }
    ) {
        Get-HkClass $script:Plan $Suffix | Should -Be $Class
    }

    It 'never lists a protected file as a candidate: <Suffix>' -TestCases @(
        @{ Suffix = 'scripts/tracked.ps1' }
        @{ Suffix = 'scripts/agent014-check-*.ps1' }
        @{ Suffix = '-recent-*/r.txt' }
        @{ Suffix = '-running-*/o.txt' }
        @{ Suffix = '/manual-folder/m.txt' }
        @{ Suffix = 'Sales Report/scripts/tool.ps1' }
        @{ Suffix = '/_archive/old.txt' }
        @{ Suffix = '/_shared-tools/shared.ps1' }
        @{ Suffix = '/.task.json' }
        @{ Suffix = '/outside.txt' }
    ) {
        @($script:Plan.entries | Where-Object { $_.path -like "*$Suffix" }) | Should -BeNullOrEmpty
    }

    It 'does not follow a link out of the workspace' {
        $script:PlanText | Should -Not -Match 'outside\.txt'
        Test-Path -LiteralPath (Join-Path $script:P.Outside 'outside.txt') | Should -BeTrue
    }

    It 'reports possible secrets by pattern class and never by value, also in a UTF-16 capture' {
        $jwt = @($script:Plan.entries | Where-Object { $_.path -like '*/token-dump.out.txt' })[0]
        @($jwt.secret) | Should -Contain 'jwt'
        @($jwt.secret) | Should -Contain 'file-name'
        $bearer = @($script:Plan.entries | Where-Object { $_.path -like '*/capture.txt' })[0]
        @($bearer.secret) | Should -Be @('bearer-token')
        $script:PlanText | Should -Not -Match ([regex]::Escape($script:FakeJwtTail))
        $script:PlanText | Should -Not -Match ([regex]::Escape($script:FakeBearer))
    }

    It 'classifies nothing as safe when the Git state cannot be read' {
        $s = New-HkScenario
        # A broken repository: Git cannot say what is tracked.
        [IO.File]::WriteAllText((Join-Path $s.Root '.git\HEAD'), 'not a ref')
        $plan = (Get-AgentWorkspacePreview -WorkspaceRoot $s.Root).Plan
        $plan.gitStateKnown | Should -BeFalse
        $plan.summary.safe.files | Should -Be 0
        Get-HkClass $plan 'scripts/agent013-probe-20250101-101010.ps1' | Should -Be 'Ambiguous'
    }

    It 'treats a workspace that is not a repository as having no tracked files' {
        $s = New-HkScenario -NoGit
        $plan = (Get-AgentWorkspacePreview -WorkspaceRoot $s.Root).Plan
        $plan.gitStateKnown | Should -BeTrue
        Get-HkClass $plan 'scripts/agent013-probe-20250101-101010.ps1' | Should -Be 'Safe'
        Get-HkClass $plan 'scripts/tracked.ps1' | Should -Be 'Ambiguous' -Because 'without Git it is a file of unknown origin, still never safe'
    }
}

Describe 'Housekeeping execute is token-gated, re-checks, moves and can be undone (Maintenance Execute)' {

    BeforeAll {
        $script:E = New-HkScenario
        $script:EPlan = (Get-AgentWorkspacePreview -WorkspaceRoot $script:E.Root).Plan
        $script:EId = $script:EPlan.planId
        $script:EQuarantine = Join-Path $script:E.Root "$script:AwsName\_housekeeping\quarantine\$($script:EId)"
        $script:EStart = Get-HkListing $script:E.Root
    }

    It 'does nothing without a token of this plan' -TestCases @(
        @{ Tokens = @() }
        @{ Tokens = @('APPROVED:HOUSEKEEPING') }
        @{ Tokens = @('APPROVED:HOUSEKEEPING:20200101-000000-abcdef') }
        @{ Tokens = @('approved:housekeeping:PLANID') }
        @{ Tokens = @('APPROVED:HOUSEKEEPING-PURGE:PLANID') }
        @{ Tokens = @('APPROVED:HOUSEKEEPING-AMBIGUOUS:PLANID:99:1') }
    ) {
        $given = @($Tokens | ForEach-Object { $_ -replace 'PLANID', $script:EId })
        $r = Invoke-AgentWorkspaceCleanup -WorkspaceRoot $script:E.Root -PlanId $script:EId -Approval $given
        $r.status | Should -Be 'NEEDS APPROVAL'
        @($r.moved).Count | Should -Be 0
        (Get-HkListing $script:E.Root) | Should -Be $script:EStart
    }

    It 'moves a secret-flagged file only when that file is named' {
        $entry = @($script:EPlan.entries | Where-Object { $_.path -like '*/token-dump.out.txt' })[0]
        $r = Invoke-AgentWorkspaceCleanup -WorkspaceRoot $script:E.Root -PlanId $script:EId -Approval @("APPROVED:HOUSEKEEPING-SECRET:$($script:EId):$($entry.id)")
        @($r.moved).Count | Should -Be 1
        Test-Path -LiteralPath (Join-Path $script:E.T1 'token-dump.out.txt') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:E.T1 'capture.txt') | Should -BeTrue -Because 'the other flagged file was not named'
    }

    It 'NEGATIVE CONTROL: a tampered plan cannot make it move a protected file or a path outside the area' {
        $s = New-HkScenario
        $plan = (Get-AgentWorkspacePreview -WorkspaceRoot $s.Root).Plan
        $file = Join-Path $s.Root "$script:AwsName\_housekeeping\preview-$($plan.planId).json"
        $json = [IO.File]::ReadAllText($file) | ConvertFrom-Json
        $forge = {
            param([string]$Rel, [string]$Full)
            $fi = Get-Item -LiteralPath $Full
            [pscustomobject]@{ id = 900 + @($json.entries).Count; path = $Rel; class = 'Safe'; reason = 'forged'; bytes = $fi.Length; modifiedUtcTicks = $fi.LastWriteTimeUtc.Ticks; secret = @() }
        }
        $outsideRel = '../' + (Split-Path $s.Outside -Leaf) + '/outside.txt'
        $t3Rel = ($s.T3.Substring($s.Root.Length + 1) -replace '\\', '/') + '/o.txt'
        $json.entries = @($json.entries) + @(
            (& $forge 'scripts/tracked.ps1' (Join-Path $s.Legacy 'tracked.ps1')),
            (& $forge $t3Rel (Join-Path $s.T3 'o.txt')),
            (& $forge "$script:AwsName/Sales Report/scripts/tool.ps1" (Join-Path $s.Aws 'Sales Report\scripts\tool.ps1')),
            (& $forge $outsideRel (Join-Path $s.Outside 'outside.txt')),
            (& $forge "$script:AwsName/_housekeeping/preview-$($plan.planId).json" $file)
        )
        [IO.File]::WriteAllText($file, ($json | ConvertTo-Json -Depth 8), $script:Utf8)
        $r = Invoke-AgentWorkspaceCleanup -WorkspaceRoot $s.Root -PlanId $plan.planId -Approval @($plan.tokens.safe)
        $r.status | Should -Be 'DONE'
        $why = @($r.skipped | Where-Object { $_.reason -match 'forged|now classified|outside the housekeeping area' -or $_.id -ge 900 } | ForEach-Object { $_.reason })
        @($r.skipped | Where-Object { $_.id -ge 900 }).Count | Should -Be 5
        @($why | Where-Object { $_ -match 'now classified Protected' }).Count | Should -Be 3
        @($why | Where-Object { $_ -match 'outside the housekeeping area' }).Count | Should -Be 2
        foreach ($p in (Join-Path $s.Legacy 'tracked.ps1'), (Join-Path $s.T3 'o.txt'), (Join-Path $s.Aws 'Sales Report\scripts\tool.ps1'), (Join-Path $s.Outside 'outside.txt'), $file) { Test-Path -LiteralPath $p | Should -BeTrue }
    }

    It 'refuses a preview older than seven days and an unknown plan id' {
        $s = New-HkScenario -NoGit
        $plan = (Get-AgentWorkspacePreview -WorkspaceRoot $s.Root).Plan
        $file = Join-Path $s.Root "$script:AwsName\_housekeeping\preview-$($plan.planId).json"
        $json = [IO.File]::ReadAllText($file) | ConvertFrom-Json
        $json.createdUtcTicks = (Get-Date).ToUniversalTime().AddDays(-8).Ticks
        [IO.File]::WriteAllText($file, ($json | ConvertTo-Json -Depth 8), $script:Utf8)
        $r = Invoke-AgentWorkspaceCleanup -WorkspaceRoot $s.Root -PlanId $plan.planId -Approval @($plan.tokens.safe)
        $r.status | Should -Be 'FAILED'
        $r.message | Should -Match 'older than 7 days'
        (Invoke-AgentWorkspaceCleanup -WorkspaceRoot $s.Root -PlanId '..\..\x' -Approval @('APPROVED:HOUSEKEEPING:..\..\x')).status | Should -Be 'FAILED'
        Test-Path -LiteralPath (Join-Path $s.Legacy 'agent013-probe-20250101-101010.ps1') | Should -BeTrue
    }
}

Describe 'Restore and purge (recovery is restore-from-quarantine)' {

    BeforeAll {
        $script:R = New-HkScenario
        $script:RStart = Get-HkListing $script:R.Root
        $script:RPlan = (Get-AgentWorkspacePreview -WorkspaceRoot $script:R.Root).Plan
        $script:RId = $script:RPlan.planId
        $script:RExec = Invoke-AgentWorkspaceCleanup -WorkspaceRoot $script:R.Root -PlanId $script:RId -Approval @($script:RPlan.tokens.safe)
        $script:RQuarantine = Join-Path $script:R.Root "$script:AwsName\_housekeeping\quarantine\$($script:RId)"
    }

    It 'restore never overwrites a file that reappeared' {
        $s = New-HkScenario -NoGit
        $plan = (Get-AgentWorkspacePreview -WorkspaceRoot $s.Root).Plan
        $null = Invoke-AgentWorkspaceCleanup -WorkspaceRoot $s.Root -PlanId $plan.planId -Approval @($plan.tokens.safe)
        Set-HkFile (Join-Path $s.Legacy 'agent013-probe-20250101-101010.ps1') 'written again meanwhile'
        $r = Restore-AgentWorkspaceQuarantine -WorkspaceRoot $s.Root -PlanId $plan.planId
        (@($r.skipped) -join ' ') | Should -Match 'agent013-probe-20250101-101010\.ps1: a file is already there'
        [IO.File]::ReadAllText((Join-Path $s.Legacy 'agent013-probe-20250101-101010.ps1')) | Should -Be 'written again meanwhile'
        Test-Path -LiteralPath (Join-Path $s.Root "$script:AwsName\_housekeeping\quarantine\$($plan.planId)\scripts\agent013-probe-20250101-101010.ps1") | Should -BeTrue
    }

    It 'purge needs its own token and deletes only what Execute recorded, one file at a time' {
        $s = New-HkScenario -NoGit
        $plan = (Get-AgentWorkspacePreview -WorkspaceRoot $s.Root).Plan
        $id = $plan.planId
        $null = Invoke-AgentWorkspaceCleanup -WorkspaceRoot $s.Root -PlanId $id -Approval @($plan.tokens.safe)
        $q = Join-Path $s.Root "$script:AwsName\_housekeeping\quarantine\$id"
        Set-HkFile (Join-Path $q 'placed by someone else\unknown.txt') 'not in the execute log'
        $count = @(Get-ChildItem -LiteralPath $q -Recurse -File -Force).Count
        foreach ($bad in @(), @($plan.tokens.safe), @("APPROVED:HOUSEKEEPING-PURGE:20200101-000000-abcdef")) {
            (Remove-AgentWorkspaceQuarantine -WorkspaceRoot $s.Root -PlanId $id -Approval $bad).status | Should -Be 'NEEDS APPROVAL'
            @(Get-ChildItem -LiteralPath $q -Recurse -File -Force).Count | Should -Be $count
        }
        $r = Remove-AgentWorkspaceQuarantine -WorkspaceRoot $s.Root -PlanId $id -Approval @("APPROVED:HOUSEKEEPING-PURGE:$id")
        $r.status | Should -Be 'DONE'
        $r.purged | Should -Be ($count - 1)
        (@($r.left) -join ' ') | Should -Match 'unknown\.txt: not recorded by Execute, left in place'
        @(Get-ChildItem -LiteralPath $q -Recurse -File -Force | ForEach-Object { $_.Name }) | Should -Be @('unknown.txt')
    }
}

Describe 'Windows paths: spaces and more than 260 characters (HK-08)' {

    It 'flags a possible secret in a file with a non-ASCII name and still never shows the value' {
        $name = 'Schl' + [char]0x00FC + 'ssel ' + [char]0x5BC6 + [char]0x94A5 + '.out.txt'
        $root = Join-Path $script:Base 'unicode secret ws'
        New-Item -ItemType Directory -Path $root | Out-Null
        $task = New-AgentTaskFolder -WorkspaceRoot $root -Project 'P' -Topic 'secret'
        Set-HkFile (Join-Path $task $name) ("x`n" + $script:FakeJwt + "`n")
        Close-AgentTaskFolder -Path $task | Out-Null
        Set-HkMarker $task @{ closedUtcTicks = (Get-HkOldTicks) }
        $plan = (Get-AgentWorkspacePreview -WorkspaceRoot $root).Plan
        $entry = @($plan.entries | Where-Object { $_.path.EndsWith('/' + $name) })
        $entry.Count | Should -Be 1
        $entry[0].class | Should -Be 'SecretFlagged'
        $planText = [IO.File]::ReadAllText((Join-Path $root "$script:AwsName\_housekeeping\preview-$($plan.planId).json"))
        $planText | Should -Not -Match ([regex]::Escape($script:FakeJwtTail))
        ($plan | ConvertTo-Json -Depth 10) | Should -Not -Match ([regex]::Escape($script:FakeJwtTail))
    }
}

Describe 'Command line, as the agents run it (Windows PowerShell 5.1)' {

    BeforeAll {
        $script:C = New-HkScenario
        # The helper finds the workspace from its own location: install it like the kit does.
        $script:CHelper = Join-Path $script:C.Root '.github\agent-docs\Agent-Workspace.ps1'
        New-Item -ItemType Directory -Path (Split-Path $script:CHelper -Parent) -Force | Out-Null
        [IO.File]::WriteAllText($script:CHelper, $script:HelperSource, $script:Utf8)
        function Invoke-HkCli { $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script:CHelper @args 2>&1 | Out-String; return [pscustomobject]@{ Exit = $LASTEXITCODE; Text = $out } }
    }

    It 'prints the new task folder path and nothing else' {
        $r = Invoke-HkCli -NewTask -Project 'Sales Report' -Topic 'cli check'
        $path = $r.Text.Trim()
        $path | Should -Match ([regex]::Escape((Join-Path $script:C.Aws 'Sales Report\tasks\')) + '\d{4}-\d{2}-\d{2}-cli-check-[0-9a-f]{6}$')
        Test-Path -LiteralPath (Join-Path $path '.task.json') | Should -BeTrue
        Set-HkFile (Join-Path $path 'one.out.txt'); Set-HkFile (Join-Path $path 'two.out.txt'); Set-HkFile (Join-Path $path 'keep.md')
        $c = Invoke-HkCli -CloseTask -Path $path -Remove 'one.out.txt,two.out.txt' -Kept 'keep.md'
        $c.Text | Should -Match 'TASK CLOSED'
        $c.Text | Should -Match 'Removed: 2 file\(s\)'
        @(Get-ChildItem -LiteralPath $path -File -Force | ForEach-Object { $_.Name } | Sort-Object) | Should -Be @('.task.json', 'keep.md')
    }

    It 'has no command that deletes recursively or by wildcard across folders' {
        $code = ($script:HelperSource -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
        $code | Should -Not -Match '(?i)Remove-Item|\brd\b|\brmdir\b|\bdel\b|-Recurse|Directory\]::Delete\([^)]*,\s*\$true'
        $code | Should -Not -Match '(?i)Invoke-Expression|\biex\b|Invoke-WebRequest|Start-Process'
        @([regex]::Matches($code, '\[IO\.File\]::Delete\(')).Count | Should -Be 2 -Because 'files are deleted in two places only: a named file of a closing task, and a purge of recorded files'
    }
}
