#requires -Version 5.1
<#
.SYNOPSIS
    Maintainer tool: synchronizes the organization payload embedded in the installer from one committed,
    qualified organization source (commit-pinned, transfer-manifest driven).

.DESCRIPTION
    Reads committed blobs only (git cat-file), never a working tree, so core.autocrlf and local edits cannot change
    a byte. Every file must be listed in the transfer manifest of the SAME commit, match its blob id and hashes, sit
    inside the explicit allowlist below and pass the hygiene scan. The result replaces only the generated region
    "#region ORG PAYLOAD" of fabric-agentic-installer/Setup-FabricAgenticWorkspace.ps1 and writes
    tools/payload-manifest.json (an attributable record of what was embedded and from where).

    Not shipped and not needed by users: the distributed installer embeds the payload and never reads the
    organization source repository.

    -Source           path of the organization source repository (maintainer machine only; never recorded)
    -Commit           the qualified commit to embed (must equal the transfer manifest's source commit)
    -TransferManifest the transfer manifest produced for that commit (JSON). Accepted schemas: faw-transfer-manifest/1
                      (source.commit, files[]) and fabric-draft2-transfer-manifest/1, fabric-draft3-transfer-manifest/1,
                      fabric-draft4-transfer-manifest/1, fabric-draft5-transfer-manifest/1 (pinnedCommit, manifest[],
                      counts.byClass; also pinnedTree, equivalentToAccepted, reconciliationIssues, personalExcluded).
                      Any other schema stops the sync (exit 2).
    -Expect*          identities the commit must reproduce; a mismatch stops the sync
    -CapabilityRegister the qualified capability register (read-only reference): its capability ids and names are
                      recorded and must number -ExpectCapabilities and be qualified at -Commit. The latest qualification
                      record wins: b3a, then b7ac and b7ar (per-capability worktreeFingerprint), then d5r (per-capability
                      category and open gates, reconciled on reconciliationD5R.candidateState.inventory.fingerprint).
                      Each capability's current category and open gates are recorded as they stand; none is upgraded.
    -CapabilityGapNote when a capability is not qualified at -Commit (its latest record names another tree, or its d5r
                      category is not Implemented, Deterministically tested or Demonstrated live, or it has an open gate),
                      record that gap with this explanation in the payload manifest instead of refusing (the gap stays visible)
    -VerifyGeneration regenerate the agents from the payload in a sandbox with the source's environment record and
                      compare them byte for byte with the agents committed at -Commit (organization equivalence)
    -PrivateTerm      extra words that must not reach a distributed file (for example the names of private engineering
                      workspaces); given at run time on the maintainer machine, never stored in this repository
    -Check            recompute everything and compare with the installer region and payload manifest; writes nothing
    exit 0 = done (or no drift), 1 = drift or verification failure, 2 = input error
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$Commit,
    [Parameter(Mandatory)][string]$TransferManifest,
    [string]$ExpectFingerprintV3 = '',
    [string]$ExpectSkillsetV3 = '',
    [string]$ExpectConfiguration = '',
    [string]$ExpectContract = '',
    [int]$ExpectAgents = 54,
    [int]$ExpectCapabilities = 48,
    [string]$CapabilityRegister = '',
    [string]$CapabilityGapNote = '',
    [switch]$VerifyGeneration,
    [string[]]$PrivateTerm = @(),
    [switch]$Check
)
$ErrorActionPreference = 'Stop'
$Repo = Split-Path -Parent $PSScriptRoot
$Installer = Join-Path $Repo 'fabric-agentic-installer\Setup-FabricAgenticWorkspace.ps1'
$PayloadManifestPath = Join-Path $PSScriptRoot 'payload-manifest.json'
$Utf8 = New-Object Text.UTF8Encoding($false)
$Utf8Strict = New-Object Text.UTF8Encoding($false, $true)
$RegionStart = '#region ORG PAYLOAD'
$RegionEnd = '#endregion ORG PAYLOAD'

# Explicit allowlist: the only places a payload file may come from. Anything else in the manifest stops the sync.
$AllowExact = @('.github/copilot-instructions.md', 'AGENTS.md', '.gitignore', '.gitattributes')
$AllowPrefix = @('.github/agent-org/', '.github/skills/', '.github/agent-docs/')
# Never embedded, whatever a manifest says: generated or machine-local output, evidence, vendor repositories, agents.
$DenyPattern = '(?i)^(_acceptance/|\.github/agents/|\.github/agent-org/generated/|\.github/agent-docs/local/|\.github/hooks/|\.vscode/|\.mcp\.json$|skills-for-fabric/|power-bi-agentic-development/|0 - )'
# Hygiene: identifiers of machines, people, tenants or private evidence must not reach a distributed file.
$HygieneRules = [ordered]@{
    'user-profile path'     = '(?i)[a-z]:[\\/]+users[\\/]+(?!<|%|\$|\{|you\b|user\b|username\b|name\b|public\b|default\b|ABCDEF)[a-z0-9._-]{2,}'
    'qualification record'  = '(?i)_acceptance|\bDEV-0\d|\bCHM-\d|\bIQP-\d|\bOD-0\d'
    'synced drive'          = '(?i)onedrive - '
    # A synthetic placeholder starts with one hex digit repeated eight times (00000000-..., aaaaaaaa-0000-4000-...).
    'non-placeholder GUID'  = '(?i)\b(?!([0-9a-f])\1{7}-)[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b'
}
$i = 0
foreach ($term in @($PrivateTerm | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })) { $i++; $HygieneRules["private term $i"] = '(?i)' + [regex]::Escape($term) }
# Narrow, recorded exceptions: one file, one rule, one exact matched token. Each is listed in the payload manifest.
$HygieneExceptions = @(
    [ordered]@{ path = '.github/agent-org/tests/Test-GovernanceHook.ps1'; rule = 'qualification record'; value = '_acceptance'; reason = 'synthetic in-workspace non-task folder name in the T1 hook regression cases (hook decisions only; nothing is written there)' }
)
$hygieneExceptionHits = @{}

function Get-Sha256Hex([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($Bytes))).Replace('-', '') } finally { $sha.Dispose() }
}
function Invoke-GitBytes([string[]]$GitArgs) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = 'git'
    $quoted = @('-C', $Source) + $GitArgs | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }
    $psi.Arguments = $quoted -join ' '
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
    $p = [Diagnostics.Process]::Start($psi)
    $ms = New-Object IO.MemoryStream
    $errTask = $p.StandardError.ReadToEndAsync()
    $p.StandardOutput.BaseStream.CopyTo($ms)
    $p.WaitForExit()
    if ($p.ExitCode -ne 0) { throw "git $($GitArgs -join ' ') failed: $($errTask.Result.Trim())" }
    return , $ms.ToArray()
}
function Invoke-GitText([string[]]$GitArgs) { return $Utf8.GetString((Invoke-GitBytes $GitArgs)) }
function Get-Fingerprint([hashtable]$Entries) {
    $sorted = [string[]]@($Entries.Keys); [Array]::Sort($sorted, [StringComparer]::Ordinal)
    $sb = New-Object Text.StringBuilder
    foreach ($k in $sorted) { [void]$sb.Append("${k}:$($Entries[$k])`n") }
    return (Get-Sha256Hex ($Utf8.GetBytes($sb.ToString()))).Substring(0, 16).ToLowerInvariant()
}
# One payload line: '|' + text for ASCII lines, '~' + percent-encoded UTF-8 for lines with other characters
# (the installer stays ASCII-only and the text stays readable and scannable).
function ConvertTo-PayloadLine([string]$Line) {
    if ($Line -notmatch '[^\x00-\x7F]') { return '|' + $Line }
    $sb = New-Object Text.StringBuilder
    foreach ($b in $Utf8.GetBytes($Line)) { if ($b -ge 0x80 -or $b -eq 0x25) { [void]$sb.Append(('%{0:X2}' -f $b)) } else { [void]$sb.Append([char]$b) } }
    return '~' + $sb.ToString()
}
function Get-FinalText([string]$Path, [string]$Text) {
    if ($Path -ne '.gitignore') { return [pscustomobject]@{ text = $Text; transform = $null } }
    # The engineering-only ignore rule (and its heading) is never merged into user workspaces.
    $out = [regex]::Replace($Text, '(?m)^# Acceptance-test evidence[^\n]*\n/_acceptance/\n\n?', '')
    if ($out -match '_acceptance') { throw '.gitignore: the engineering-only _acceptance rule could not be stripped' }
    return [pscustomobject]@{ text = $out; transform = 'engineering-only _acceptance rule removed' }
}

# ---------------------------------------------------------------- source identity
if (-not (Test-Path -LiteralPath (Join-Path $Source '.git'))) { Write-Error "not a git repository: $Source"; exit 2 }
$full = (Invoke-GitText @('rev-parse', '--verify', "$Commit^{commit}")).Trim()
$tmFull = [IO.Path]::GetFullPath($TransferManifest)
$tm = [IO.File]::ReadAllText($tmFull) | ConvertFrom-Json
# Two manifest formats are accepted and normalised to one record shape:
#   faw-transfer-manifest/1            source.commit, files[] (blobSha1, sha256Raw, sha256Lf, text), summary
#   fabric-draft2-transfer-manifest/1  pinnedCommit, manifest[] (blob, sha256, sha256Lf), counts.byClass, committed
#                                      fingerprint and equivalence to the accepted working tree (also draft3, draft4 and
#                                      draft5; draft4 and later exclude personal agents and skills from the fingerprint:
#                                      none at the pin)
if ($tm.schema -in @('fabric-draft2-transfer-manifest/1', 'fabric-draft3-transfer-manifest/1', 'fabric-draft4-transfer-manifest/1', 'fabric-draft5-transfer-manifest/1')) {
    if ($tm.PSObject.Properties['personalExcluded'] -and @($tm.personalExcluded).Count) { Write-Error 'the transfer manifest excludes personal files at the pinned commit: a distributed payload is built only from a commit without personal content'; exit 2 }
    if ($tm.PSObject.Properties['pinnedTree']) {
        $tree = (Invoke-GitText @('rev-parse', "$Commit^{tree}")).Trim()
        if ([string]$tm.pinnedTree -ne $tree) { Write-Error "the transfer manifest records tree $($tm.pinnedTree), the commit has $tree"; exit 2 }
    }
    if (-not $tm.equivalentToAccepted -or @($tm.reconciliationIssues).Count) { Write-Error 'the transfer manifest is not equivalent to the accepted organization (or records reconciliation issues)'; exit 2 }
    $tm = [pscustomobject]@{
        schema  = [string]$tm.schema
        source  = [pscustomobject]@{ commit = [string]$tm.pinnedCommit; branch = [string]$tm.branch; committedFingerprintV3 = [string]$tm.committedFingerprintV3; skillsetV3 = [string]$tm.skillsetV3 }
        summary = $tm.counts.byClass
        files   = @($tm.manifest | ForEach-Object { [pscustomobject]@{ path = [string]$_.path; class = [string]$_.class; blobSha1 = [string]$_.blob; sha256Raw = [string]$_.sha256; sha256Lf = [string]$_.sha256Lf; text = $true } })
    }
} elseif ($tm.schema -ne 'faw-transfer-manifest/1') { Write-Error "unexpected transfer manifest schema '$($tm.schema)'"; exit 2 }
if ([string]$tm.source.commit -ne $full) { Write-Error "the transfer manifest belongs to $($tm.source.commit), not $full"; exit 2 }
$tmSha = Get-Sha256Hex ([IO.File]::ReadAllBytes($tmFull))

# ---------------------------------------------------------------- fingerprints of the whole commit
$tracked = @((Invoke-GitText @('ls-tree', '-r', '--name-only', '-z', $full)) -split "`0" | Where-Object { $_ })
$v3 = @{}; $skill = @{}
foreach ($p in $tracked) {
    $b = Invoke-GitBytes @('cat-file', 'blob', "${full}:$p")
    $isText = -not ($b -contains [byte]0)
    $n = if ($isText) { $Utf8.GetBytes((($Utf8.GetString($b)) -replace "`r`n", "`n")) } else { $b }
    $h = Get-Sha256Hex $n
    $v3[$p] = $h
    if ($p.StartsWith('.github/skills/')) { $skill[$p] = $h }
}
$fpV3 = Get-Fingerprint $v3; $fpSkill = Get-Fingerprint $skill
$problems = New-Object Collections.Generic.List[string]
if ($ExpectFingerprintV3 -and $fpV3 -ne $ExpectFingerprintV3) { $problems.Add("fingerprint v3 $fpV3 differs from the expected $ExpectFingerprintV3") }
if ($ExpectSkillsetV3 -and $fpSkill -ne $ExpectSkillsetV3) { $problems.Add("skill-set v3 $fpSkill differs from the expected $ExpectSkillsetV3") }
if ($tm.source.PSObject.Properties['committedFingerprintV3'] -and [string]$tm.source.committedFingerprintV3 -ne $fpV3) { $problems.Add("the transfer manifest records fingerprint v3 $($tm.source.committedFingerprintV3), the commit has $fpV3") }
if ($tm.source.PSObject.Properties['skillsetV3'] -and [string]$tm.source.skillsetV3 -ne $fpSkill) { $problems.Add("the transfer manifest records skill-set v3 $($tm.source.skillsetV3), the commit has $fpSkill") }

# ---------------------------------------------------------------- payload files
$selected = @($tm.files | Where-Object { $_.class -in @('TRANSFER', 'TRANSFER-MERGE') })
$generated = @($tm.files | Where-Object { $_.class -eq 'GENERATED-AT-INSTALL' })
if ($null -ne $tm.summary.TRANSFER -and @($selected | Where-Object { $_.class -eq 'TRANSFER' }).Count -ne [int]$tm.summary.TRANSFER) { $problems.Add('TRANSFER count differs from the manifest summary') }
if ($null -ne $tm.summary.'TRANSFER-MERGE' -and @($selected | Where-Object { $_.class -eq 'TRANSFER-MERGE' }).Count -ne [int]$tm.summary.'TRANSFER-MERGE') { $problems.Add('TRANSFER-MERGE count differs from the manifest summary') }
$sortedPaths = [string[]]@($selected | ForEach-Object { [string]$_.path }); [Array]::Sort($sortedPaths, [StringComparer]::Ordinal)
$byPath = @{}; foreach ($f in $selected) { $byPath[[string]$f.path] = $f }
$records = New-Object Collections.Generic.List[object]
$region = New-Object Text.StringBuilder
foreach ($path in $sortedPaths) {
    $f = $byPath[$path]
    if ($path -match $DenyPattern) { $problems.Add("${path}: denied path"); continue }
    if (-not (($AllowExact -ccontains $path) -or @($AllowPrefix | Where-Object { $path.StartsWith($_, [StringComparison]::Ordinal) }).Count)) { $problems.Add("${path}: outside the allowlist"); continue }
    $oid = (Invoke-GitText @('rev-parse', "${full}:$path")).Trim()
    if ($oid -ne [string]$f.blobSha1) { $problems.Add("${path}: blob $oid differs from the manifest $($f.blobSha1)"); continue }
    $raw = Invoke-GitBytes @('cat-file', 'blob', "${full}:$path")
    if ($f.sha256Raw -and (Get-Sha256Hex $raw) -ne [string]$f.sha256Raw) { $problems.Add("${path}: raw SHA-256 differs from the manifest"); continue }
    if (-not $f.text -or ($raw -contains [byte]0)) { $problems.Add("${path}: binary content is not supported in the payload"); continue }
    if ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF) { $problems.Add("${path}: byte order mark"); continue }
    if ($raw -contains [byte]13) { $problems.Add("${path}: carriage return in a committed text blob (LF policy)"); continue }
    try { $text = $Utf8Strict.GetString($raw) } catch { $problems.Add("${path}: not valid UTF-8"); continue }
    $lfSha = Get-Sha256Hex $raw
    if ($f.sha256Lf -and $lfSha -ne [string]$f.sha256Lf) { $problems.Add("${path}: LF SHA-256 differs from the manifest"); continue }
    $final = Get-FinalText $path $text
    foreach ($rule in $HygieneRules.Keys) {
        foreach ($m in [regex]::Matches($final.text, $HygieneRules[$rule])) {
            $ex = @($HygieneExceptions | Where-Object { $_.path -ceq $path -and $_.rule -eq $rule -and $_.value -ceq $m.Value })
            if ($ex.Count) { $hygieneExceptionHits["$path|$rule|$($m.Value)"] = 1 + [int]$hygieneExceptionHits["$path|$rule|$($m.Value)"]; continue }
            $problems.Add("${path}: hygiene ($rule): $($m.Value)")
        }
    }
    $bytes = $Utf8.GetBytes($final.text)
    $nl = $final.text.EndsWith("`n")
    $body = if ($nl) { $final.text.Substring(0, $final.text.Length - 1) } else { $final.text }
    $lines = if ($bytes.Length -eq 0) { @() } else { @($body -split "`n" | ForEach-Object { ConvertTo-PayloadLine $_ }) }
    $payloadSha = Get-Sha256Hex $bytes
    [void]$region.Append("`$orgPayload['$path'] = @{ class = '$($f.class)'; bytes = $($bytes.Length); sha256 = '$payloadSha'; nl = $([int]$nl); text = @'`n")
    if ($lines.Count) { [void]$region.Append(($lines -join "`n")).Append("`n") }
    [void]$region.Append("'@ }`n")
    $records.Add([ordered]@{ path = $path; class = [string]$f.class; blobSha1 = $oid; sourceSha256Lf = $lfSha; payloadSha256 = $payloadSha; bytes = $bytes.Length; transform = $final.transform })
}

# ---------------------------------------------------------------- organization identity from the source commit
$orgDoc = $Utf8.GetString((Invoke-GitBytes @('cat-file', 'blob', "${full}:.github/agent-org/organization.json"))) | ConvertFrom-Json
$agentCount = @($orgDoc.agents).Count
if ($agentCount -ne $ExpectAgents) { $problems.Add("organization.json defines $agentCount agents, expected $ExpectAgents") }
$capabilities = @(); $capabilityGap = $null; $capabilityRecord = $null
if ($CapabilityRegister) {
    $reg = [IO.File]::ReadAllText([IO.Path]::GetFullPath($CapabilityRegister)) | ConvertFrom-Json
    # A capability is qualified at -Commit when its latest qualification names the commit, or names a working tree
    # whose fingerprint v3 equals this commit's (the accepted tree was committed byte for byte).
    # The latest qualification record wins: b3a, then b7ac and b7ar, then d5r.
    # The final reconciliation (d5r) records one category and its open gates per capability, against the candidate
    # inventory named in reconciliationD5R; that fingerprint, not the commit, is where it was reconciled.
    $d5rFp = ''
    if ($reg.PSObject.Properties['reconciliationD5R']) { $d5rFp = [string]$reg.reconciliationD5R.candidateState.inventory.fingerprint }
    $capabilities = @($reg.capabilities | ForEach-Object {
        $at = [string]$_.b3a.checkpoint; $rec = 'b3a'
        foreach ($q in @('b7ac', 'b7ar')) {
            if ($_.PSObject.Properties[$q] -and ([string]$_.$q.worktreeFingerprint) -match '^([0-9a-f]{16})\b') { $at = if ($Matches[1] -eq $fpV3) { $full } else { "worktree $($Matches[1])" }; $rec = $q }
        }
        $category = $null; $gates = @()
        if ($_.PSObject.Properties['d5r'] -and $d5rFp -match '^[0-9a-f]{16}$') {
            # A matching reconciliation fingerprint alone is not qualification: a capability counts as qualified at the
            # commit only when its category is a complete one and it has no open gate; otherwise the gap stays visible.
            $complete = ([string]$_.d5r.category) -in @('Implemented', 'Deterministically tested', 'Demonstrated live') -and -not @($_.d5r.openGates | Where-Object { $_ }).Count
            $at = if ($d5rFp -ne $fpV3) { "worktree $d5rFp" } elseif ($complete) { $full } else { "$full (category $([string]$_.d5r.category), $(@($_.d5r.openGates | Where-Object { $_ }).Count) open gate(s))" }; $rec = 'd5r'
            $category = [string]$_.d5r.category; $gates = @($_.d5r.openGates | ForEach-Object { [string]$_ })
        }
        [ordered]@{ id = [string]$_.id; name = [string]$_.name; qualifiedAt = $at; record = $rec; category = $category; openGates = $gates } })
    $notHere = @($capabilities | Where-Object { $_.qualifiedAt -ne $full })
    if ($notHere.Count) {
        $gapAt = @($notHere | ForEach-Object { $_.qualifiedAt } | Sort-Object -Unique) -join ', '
        if ($CapabilityGapNote) { $capabilityGap = [ordered]@{ capabilities = $notHere.Count; recordedAt = $gapAt; note = $CapabilityGapNote } }
        else { $problems.Add("$($notHere.Count) capabilities are recorded as qualified at $gapAt, not at $full (pass -CapabilityGapNote to record the gap explicitly)") }
    }
    $capabilityRecord = [ordered]@{ sha256 = (Get-Sha256Hex ([IO.File]::ReadAllBytes([IO.Path]::GetFullPath($CapabilityRegister)))); reconciliation = $(if ($d5rFp) { 'reconciliationD5R' } else { 'b7ar' }); reconciledOn = $(if ($d5rFp) { "worktree $d5rFp" } else { $null }); categoryCounts = $(if ($reg.PSObject.Properties['reconciliationD5R']) { $reg.reconciliationD5R.categoryCounts } else { $null }); openItems = $(if ($reg.PSObject.Properties['reconciliationD5R']) { @($reg.reconciliationD5R.openItems.items) } else { @() }) }
    $capabilities = @($capabilities | ForEach-Object { [ordered]@{ id = $_.id; name = $_.name; record = $_.record; category = $_.category; openGates = @($_.openGates) } })
}
$capCount = $capabilities.Count
if ($CapabilityRegister -and $capCount -ne $ExpectCapabilities) { $problems.Add("$capCount capabilities in the register, expected $ExpectCapabilities") }
$roleCount = @($records | Where-Object { $_.path -like '.github/agent-org/roles/*.md' }).Count
if ($roleCount -ne $ExpectAgents) { $problems.Add("$roleCount role files, expected $ExpectAgents") }
$generatedAgents = @($generated | Where-Object { $_.path -like '.github/agents/*.agent.md' }).Count
if ($generatedAgents -ne $ExpectAgents) { $problems.Add("$generatedAgents generated agents in the manifest, expected $ExpectAgents") }
$prov = $Utf8.GetString((Invoke-GitBytes @('cat-file', 'blob', "${full}:.github/agent-org/generated/provenance.json"))) | ConvertFrom-Json
$sourceConfiguration = [string]$prov.configuration; $sourceContract = [string]$prov.contract.revision
if ($ExpectConfiguration -and $sourceConfiguration -ne $ExpectConfiguration) { $problems.Add("source configuration $sourceConfiguration, expected $ExpectConfiguration") }
if ($ExpectContract -and $sourceContract -ne $ExpectContract) { $problems.Add("source contract $sourceContract, expected $ExpectContract") }

# ---------------------------------------------------------------- equivalence: regenerate from the payload in a sandbox
$generation = [ordered]@{ performed = $false }
if ($VerifyGeneration -and $problems.Count -eq 0) {
    $envRecord = Join-Path $Source '.github\agent-docs\local\agent-org-environment.json'
    if (-not (Test-Path -LiteralPath $envRecord)) { $problems.Add('generation check: the source environment record is missing') }
    else {
        $sb = Join-Path ([IO.Path]::GetTempPath()) ('faw-sync-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        try {
            foreach ($r in $records) {
                $dst = Join-Path $sb ($r.path -replace '/', '\')
                [void][IO.Directory]::CreateDirectory((Split-Path $dst))
                [IO.File]::WriteAllBytes($dst, (Invoke-GitBytes @('cat-file', 'blob', "${full}:$($r.path)")))
            }
            $envCopy = Join-Path $sb '.github\agent-docs\local\agent-org-environment.json'
            [void][IO.Directory]::CreateDirectory((Split-Path $envCopy)); Copy-Item -LiteralPath $envRecord -Destination $envCopy
            $gen = Join-Path $sb '.github\agent-org\tools\Build-AgentOrganization.ps1'
            $null = & powershell -NoProfile -ExecutionPolicy RemoteSigned -File $gen -WorkspaceRoot $sb 2>&1 | Out-String
            $genCode = $LASTEXITCODE
            $null = & powershell -NoProfile -ExecutionPolicy RemoteSigned -File $gen -WorkspaceRoot $sb -Check 2>&1 | Out-String
            $chkCode = $LASTEXITCODE
            $same = 0; $diff = @()
            foreach ($g in ($generated | Where-Object { $_.path -like '.github/agents/*.agent.md' })) {
                $want = Invoke-GitBytes @('cat-file', 'blob', "${full}:$($g.path)")
                $gotPath = Join-Path $sb ($g.path -replace '/', '\')
                if ((Test-Path -LiteralPath $gotPath) -and (Get-Sha256Hex $want) -eq (Get-Sha256Hex ([IO.File]::ReadAllBytes($gotPath)))) { $same++ } else { $diff += $g.path }
            }
            $sbProv = [IO.File]::ReadAllText((Join-Path $sb '.github\agent-org\generated\provenance.json')) | ConvertFrom-Json
            $generation = [ordered]@{ performed = $true; environment = 'source environment record (machine-local input, not embedded)'; generatorExit = $genCode; checkExit = $chkCode; agentsByteIdentical = $same; agentsCompared = $generatedAgents; differing = @($diff); configuration = [string]$sbProv.configuration; contract = [string]$sbProv.contract.revision }
            if ($genCode -ne 0 -or $chkCode -ne 0) { $problems.Add("generation check: generator exit $genCode, -Check exit $chkCode") }
            if ($same -ne $generatedAgents) { $problems.Add("generation check: $($diff.Count) agent(s) differ from the committed organization: $($diff -join ', ')") }
            if ($generation.configuration -ne $sourceConfiguration) { $problems.Add("generation check: configuration $($generation.configuration) differs from the source $sourceConfiguration") }
        } finally { if (Test-Path -LiteralPath $sb) { Remove-Item -LiteralPath $sb -Recurse -Force } }
    }
}

if ($problems.Count) { $problems | ForEach-Object { "PROBLEM: $_" }; 'SYNC REFUSED: nothing was written.'; exit 1 }

# ---------------------------------------------------------------- region and manifest
$sourceBlock = @(
    '$orgPayloadSource = [ordered]@{'
    "    commit = '$full'"
    "    branch = '$([string]$tm.source.branch)'"
    "    configuration = '$sourceConfiguration'"
    "    contract = '$sourceContract'"
    "    fingerprintV3 = '$fpV3'"
    "    skillsetV3 = '$fpSkill'"
    "    agents = $agentCount"
    "    capabilities = $capCount"
    "    files = $($records.Count)"
    '}'
    '$orgPayload = [ordered]@{}'
) -join "`n"
$regionText = "$RegionStart (generated by tools/Sync-OrganizationPayload.ps1 from $($full.Substring(0, 7)); do not edit by hand)`n" + $sourceBlock + "`n" + $region.ToString() + $RegionEnd
$regionSha = Get-Sha256Hex ($Utf8.GetBytes($regionText))
$manifest = [ordered]@{}
$manifest['schema'] = 'faw-payload-manifest/1'
$manifest['note'] = 'Attributable record of the organization payload embedded in the installer. Maintainer evidence: the installer does not read this file.'
$manifest['source'] = [ordered]@{ repository = 'organization source repository'; commit = $full; branch = [string]$tm.source.branch; transferManifestSha256 = $tmSha }
$manifest['identity'] = [ordered]@{ configuration = $sourceConfiguration; contract = $sourceContract; fingerprintV3 = $fpV3; fingerprintV3Files = $v3.Count; skillsetV3 = $fpSkill; skillsetV3Files = $skill.Count; agents = $agentCount; capabilities = $capCount }
if ($capabilityRecord) { $manifest['capabilityRegister'] = $capabilityRecord }
$manifest['capabilities'] = $capabilities
if ($capabilityGap) { $manifest['capabilityQualificationGap'] = $capabilityGap }
$manifest['policy'] = 'committed blobs only; explicit allowlist; blob id, raw and LF SHA-256 verified against the transfer manifest; hygiene scan; text only, LF, UTF-8 without BOM'
$manifest['hygieneExceptions'] = @($HygieneExceptions | ForEach-Object { $k = "$($_.path)|$($_.rule)|$($_.value)"; [ordered]@{ path = $_.path; rule = $_.rule; value = $_.value; occurrences = [int]$hygieneExceptionHits[$k]; reason = $_.reason } } | Where-Object { $_.occurrences -gt 0 })
$counts = [ordered]@{}
$counts['embedded'] = $records.Count
$counts['transfer'] = @($records.ToArray() | Where-Object { $_['class'] -eq 'TRANSFER' }).Count
$counts['transferMerge'] = @($records.ToArray() | Where-Object { $_['class'] -eq 'TRANSFER-MERGE' }).Count
$counts['generatedAtInstall'] = $generated.Count
$manifest['counts'] = $counts
$manifest['generation'] = $generation
$manifest['regionSha256'] = $regionSha
$manifest['files'] = $records.ToArray()
$installerText = [IO.File]::ReadAllText($Installer) -replace "`r`n", "`n"
$s = $installerText.IndexOf("`n$RegionStart"); $e = $installerText.IndexOf("`n$RegionEnd")
if ($s -lt 0 -or $e -lt $s -or $installerText.IndexOf("`n$RegionStart", $s + 1) -ge 0) { Write-Error 'the installer must hold exactly one ORG PAYLOAD region'; exit 2 }
$newInstaller = $installerText.Substring(0, $s + 1) + $regionText + $installerText.Substring($e + 1 + $RegionEnd.Length)
if ($newInstaller -match '[^\x00-\x7F]') { Write-Error 'the installer would contain non-ASCII characters'; exit 2 }

if ($Check) {
    $drift = @()
    if ($newInstaller -cne $installerText) { $drift += 'installer ORG PAYLOAD region' }
    $cur = if (Test-Path -LiteralPath $PayloadManifestPath) { [IO.File]::ReadAllText($PayloadManifestPath) | ConvertFrom-Json } else { $null }
    if (-not $cur -or $cur.regionSha256 -ne $regionSha -or $cur.source.commit -ne $full) { $drift += 'tools/payload-manifest.json' }
    if ($drift.Count) { "DRIFT: $($drift -join ', ') (re-run without -Check)"; exit 1 }
    "NO DRIFT: $($records.Count) files from $($full.Substring(0, 7)), region $($regionSha.Substring(0, 12))"
    exit 0
}
if (-not $VerifyGeneration -and (Test-Path -LiteralPath $PayloadManifestPath)) {
    # Keep the recorded generation evidence when the same commit is re-synced without -VerifyGeneration.
    $prev = [IO.File]::ReadAllText($PayloadManifestPath) | ConvertFrom-Json
    if ($prev.source.commit -eq $full -and $prev.generation.performed) { $manifest.generation = $prev.generation }
}
[IO.File]::WriteAllText($Installer, $newInstaller, $Utf8)
[IO.File]::WriteAllText($PayloadManifestPath, ((($manifest | ConvertTo-Json -Depth 6) -replace "`r`n", "`n") + "`n"), $Utf8)
"SYNCED: $($records.Count) files from $full ($sourceConfiguration / $sourceContract), fingerprint v3 $fpV3, skill-set v3 $fpSkill, region $($regionSha.Substring(0, 12))"
if ($manifest.generation.performed) { "GENERATION: $($manifest.generation.agentsByteIdentical)/$($manifest.generation.agentsCompared) agents byte-identical, configuration $($manifest.generation.configuration), -Check exit $($manifest.generation.checkExit)" }
exit 0
