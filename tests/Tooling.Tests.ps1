# Tooling.Tests.ps1
# -------------------------------------------------------------------
# CLI and MCP capability rules, read from the installer and the organization payload and run in-process
# (nothing is installed, started or contacted):
#   * the optional Microsoft-hosted MCP servers (Fabric IQ, Fabric Data Warehouse) are detected by URL in the
#     native .mcp.json (and in a deprecated .vscode/mcp.json), added by setup only on an explicit Yes (type, URL,
#     tools; never a credential), migrated from v0.9.0 only when positively identified, and granted to named
#     agents only (organization.json profiles);
#   * SQL work is classified (S0-S4) before a route is chosen: a SQL tool is not permission;
#   * Tabular Editor 2, Tabular Editor 3 and the te CLI stay three separate products;
#   * detect-only tools are never installed; Project Osmos is never started by the kit.

BeforeAll {
    . "$PSScriptRoot/Manifest.Helpers.ps1"
    $script:Installer = Get-InstallerPath
    $script:Raw = [IO.File]::ReadAllText($script:Installer)
    $script:Ast = [System.Management.Automation.Language.Parser]::ParseFile($script:Installer, [ref]$null, [ref]$null)
    $script:Org = Get-OrgDefinition
    . (Get-InstallerFunctionLoader 'Get-RemoteMcpServers', 'Set-RemoteMcpToolStatus', 'Set-ToolStatus', 'Invoke-RemoteMcpOffer', 'Test-FabricItemId', 'Read-FabricItemId',
        'Read-JsonObjectFile', 'Add-NativeMcpServer', 'Move-LegacyOptionalMcp', 'Write-AtomicText', 'Write-AtomicBytes', 'ConvertFrom-JsonLenient', 'Test-ExplicitYes', 'Read-ExplicitYes')
    $optional = $script:Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$script:OptionalRemoteMcp' }, $true) | Select-Object -First 1
    $optional | Should -Not -BeNullOrEmpty
    $script:OptionalRemoteMcp = Invoke-Expression $optional.Right.Extent.Text
    function Backup-BeforeChange([string]$RelPath) { $script:BackedUp += $RelPath }
    $script:BackedUp = @()
    $script:ToolStatus = [ordered]@{}

    function Get-AgentBlock([string]$Id) { return (Get-OrgRoleText -Id $Id) }
    function Get-IdList([string]$Profile) { return @($script:Org.agents | Where-Object { @($_.profiles) -contains $Profile } | ForEach-Object { [string]$_.id }) }
    function Get-Section([string]$Text, [string]$Heading) {
        $m = [regex]::Match($Text, "(?ms)^## $([regex]::Escape($Heading)).*?(?=^## |\z)")
        $m.Success | Should -BeTrue -Because "section '$Heading' must exist"
        return $m.Value
    }
    function New-Ws([hashtable]$Native, [hashtable]$Legacy) {
        $root = Join-Path ([IO.Path]::GetTempPath()) ('fabric_mcp_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        New-Item -ItemType Directory -Path (Join-Path $root '.vscode') -Force | Out-Null
        if ($Native) { [IO.File]::WriteAllText((Join-Path $root '.mcp.json'), ([ordered]@{ mcpServers = $Native } | ConvertTo-Json -Depth 6)) }
        if ($Legacy) { [IO.File]::WriteAllText((Join-Path $root '.vscode\mcp.json'), ([ordered]@{ servers = $Legacy } | ConvertTo-Json -Depth 6)) }
        $script:Roots += $root
        return $root
    }
    $script:Roots = @()
    $script:Policy = (Get-OrgPayloadFileText '.github/skills/fabric-cli-policy/SKILL.md') -replace "`r`n", "`n"
    $script:Sql = Get-Section $script:Policy 'SQL work - permission class first, then the route'
    # Synthetic identifiers only (one repeated digit).
    $script:Ws = '11111111-1111-1111-1111-111111111111'
    $script:Item = '22222222-2222-2222-2222-222222222222'
    $script:IqUrl = 'https://fabriciq.svc.cloud.microsoft/v1/mcp/fabriciq'
    $script:DwGlobal = 'https://api.fabric.microsoft.com/v1/mcp/dataPlane/sqlEndpoint'
    $script:DwItem = "https://api.fabric.microsoft.com/v1/mcp/dataPlane/workspaces/$($script:Ws)/items/$($script:Item)/sqlEndpoint"
}
AfterAll { foreach ($r in $script:Roots) { Remove-Item -LiteralPath $r -Recurse -Force -ErrorAction SilentlyContinue } }

Describe 'Remote MCP servers are detected by URL, not assumed (TOOL-01, TOOL-02)' {

    It 'reports both as not configured when there is no MCP file or no server' {
        foreach ($root in @((New-Ws $null $null), (New-Ws @{} @{}))) {
            $r = @(Get-RemoteMcpServers $root)
            @($r | ForEach-Object { $_.Key }) | Should -Be @('fabricIqMcp', 'fabricDataWarehouseMcp')
            foreach ($x in $r) { $x.Configured | Should -BeFalse; @($x.ServerKeys).Count | Should -Be 0 }
        }
    }

    It 'finds Fabric IQ on the public and the private-link endpoint, in .mcp.json or the deprecated file' {
        foreach ($url in $script:IqUrl, 'https://api.fabric.microsoft.com/v1/mcp/fabriciq', "$($script:IqUrl)/") {
            $iq = @(Get-RemoteMcpServers (New-Ws @{ FabricIQ = @{ type = 'http'; url = $url } } $null)) | Where-Object { $_.Key -eq 'fabricIqMcp' }
            $iq.Configured | Should -BeTrue -Because $url
            $iq.Release | Should -Be 'generally available'
            $iq.Access | Should -Be 'read-only'
        }
        $legacy = @(Get-RemoteMcpServers (New-Ws $null @{ FabricIQ = @{ type = 'http'; url = $script:IqUrl } })) | Where-Object { $_.Key -eq 'fabricIqMcp' }
        @($legacy.Where) | Should -Be @('FabricIQ (.vscode/mcp.json)')
    }

    It 'tells the global Fabric Data Warehouse endpoint from an item-scoped one' {
        $dw = @(Get-RemoteMcpServers (New-Ws ([ordered]@{ 'fabric-dw-global' = @{ type = 'http'; url = $script:DwGlobal }; 'fabric-dw-item' = @{ type = 'http'; url = $script:DwItem } }) $null)) | Where-Object { $_.Key -eq 'fabricDataWarehouseMcp' }
        $dw.Configured | Should -BeTrue
        @($dw.ServerKeys | Sort-Object) | Should -Be @('fabric-dw-global', 'fabric-dw-item')
        $dw.Release | Should -Be 'preview'
        $dw.Access | Should -Match 'statements that change data'
    }

    It 'NEGATIVE CONTROL: <Name> is not taken for a known server' -TestCases @(
        @{ Name = 'another host with the same path'; Url = 'https://example.invalid/v1/mcp/fabriciq' },
        @{ Name = 'plain http'; Url = 'http://fabriciq.svc.cloud.microsoft/v1/mcp/fabriciq' },
        @{ Name = 'a longer path'; Url = 'https://fabriciq.svc.cloud.microsoft/v1/mcp/fabriciq/extra' },
        @{ Name = 'a host that only ends like the real one'; Url = 'https://api.fabric.microsoft.com.example.invalid/v1/mcp/dataPlane/sqlEndpoint' },
        @{ Name = 'the Microsoft Learn server'; Url = 'https://learn.microsoft.com/api/mcp' },
        @{ Name = 'an item-scoped path with an extra segment'; Url = 'https://api.fabric.microsoft.com/v1/mcp/dataPlane/workspaces/a/b/items/c/sqlEndpoint' },
        @{ Name = 'an empty url'; Url = '' }
    ) {
        param($Name, $Url)
        foreach ($x in @(Get-RemoteMcpServers (New-Ws @{ FabricIQ = @{ type = 'http'; url = $Url }; 'fabric-dw-global' = @{ type = 'http'; url = $Url } } $null))) { $x.Configured | Should -BeFalse -Because $Name }
    }

    It 'records them in tool-status as configured-only, never as callable' {
        $script:ToolStatus = [ordered]@{}
        Set-RemoteMcpToolStatus (New-Ws @{ FabricIQ = @{ type = 'http'; url = $script:IqUrl } } $null)
        $script:ToolStatus.fabricIqMcp.found | Should -BeTrue
        $script:ToolStatus.fabricIqMcp.category | Should -Be 'mcp-remote'
        $script:ToolStatus.fabricIqMcp.mcpToolsCallable | Should -Match '^unknown'
        $script:ToolStatus.fabricDataWarehouseMcp.found | Should -BeFalse
    }
}

Describe 'Optional configuration: only on an explicit Yes, in .mcp.json, never a credential' {

    It 'adds nothing when every question is declined or unanswered' {
        $root = New-Ws $null $null
        function Read-Host { return '' }
        $r = @(Invoke-RemoteMcpOffer -Root $root)
        @($r | Where-Object { $_.Changed }).Count | Should -Be 0
        Test-Path -LiteralPath (Join-Path $root '.mcp.json') | Should -BeFalse
    }

    It 'adds Fabric IQ under the key the organization expects, with all tools and no header' {
        $root = New-Ws @{ myServer = @{ type = 'stdio'; command = 'x'; tools = @('*') } } $null
        $script:answers = [System.Collections.Generic.Queue[string]]::new(); foreach ($a in 'y', 'n') { $script:answers.Enqueue($a) }
        function Read-Host { if ($script:answers.Count) { return $script:answers.Dequeue() }; return '' }
        $r = @(Invoke-RemoteMcpOffer -Root $root)
        ($r | Where-Object { $_.Server -eq 'fabricIqMcp' }).Changed | Should -BeTrue
        $cfg = [IO.File]::ReadAllText((Join-Path $root '.mcp.json')) | ConvertFrom-Json
        $cfg.mcpServers.FabricIQ.url | Should -Be $script:IqUrl
        @($cfg.mcpServers.FabricIQ.tools) | Should -Be @('*')
        @($cfg.mcpServers.FabricIQ.PSObject.Properties.Name | Sort-Object) | Should -Be @('tools', 'type', 'url')
        $cfg.mcpServers.myServer.command | Should -Be 'x' -Because 'existing entries are kept'
    }

    It 'configures the Warehouse server item-scoped by default; the global endpoint needs a second explicit Yes' {
        $root = New-Ws $null $null
        $script:answers = [System.Collections.Generic.Queue[string]]::new(); foreach ($a in 'n', 'y', 'i', $script:Ws, $script:Item) { $script:answers.Enqueue($a) }
        function Read-Host { if ($script:answers.Count) { return $script:answers.Dequeue() }; return '' }
        $null = Invoke-RemoteMcpOffer -Root $root
        $cfg = [IO.File]::ReadAllText((Join-Path $root '.mcp.json')) | ConvertFrom-Json
        $cfg.mcpServers.'fabric-dw-item'.url | Should -Be $script:DwItem
        $root2 = New-Ws $null $null
        $script:answers = [System.Collections.Generic.Queue[string]]::new(); foreach ($a in 'n', 'y', 'g', 'n') { $script:answers.Enqueue($a) }
        $null = Invoke-RemoteMcpOffer -Root $root2
        Test-Path -LiteralPath (Join-Path $root2 '.mcp.json') | Should -BeFalse -Because 'the global endpoint was not confirmed'
    }

    It 'refuses a taken name and an unreadable file, and changes nothing' {
        $root = New-Ws @{ FabricIQ = @{ type = 'stdio'; command = 'mine' } } $null
        Add-NativeMcpServer $root 'FabricIQ' $script:IqUrl | Should -Match '^refused: a server named'
        ([IO.File]::ReadAllText((Join-Path $root '.mcp.json')) | ConvertFrom-Json).mcpServers.FabricIQ.command | Should -Be 'mine'
        [IO.File]::WriteAllText((Join-Path $root '.mcp.json'), '{ broken')
        Add-NativeMcpServer $root 'FabricIQ' $script:IqUrl | Should -Match '^refused: \.mcp\.json could not be read'
        [IO.File]::ReadAllText((Join-Path $root '.mcp.json')) | Should -Be '{ broken'
    }

    It 'adds the entry as one member in place: comments and every other entry keep their bytes (JSONC)' {
        $root = New-Ws $null $null
        $p = Join-Path $root '.mcp.json'
        $before = "{`n  // my servers`n  `"mcpServers`": {`n    `"mine`": { `"type`": `"stdio`", `"command`": `"my-tool`" } // keep`n  }`n}`n"
        [IO.File]::WriteAllText($p, $before)
        Add-NativeMcpServer $root 'FabricIQ' $script:IqUrl | Should -Be 'added FabricIQ'
        $after = [IO.File]::ReadAllText($p)
        $after | Should -Match '// my servers'
        $after | Should -Match (([regex]::Escape('"mine": { "type": "stdio", "command": "my-tool" }')) + ',? // keep')
        (ConvertFrom-FawJsonc $after).mcpServers.FabricIQ.url | Should -Be $script:IqUrl
    }

    It 'an endpoint that is already configured (also disabled, under another name) is never duplicated' {
        $root = New-Ws @{ myIq = [ordered]@{ type = 'http'; url = $script:IqUrl; disabled = $true } } $null
        $before = [IO.File]::ReadAllText((Join-Path $root '.mcp.json'))
        Add-NativeMcpServer $root 'FabricIQ' $script:IqUrl | Should -Match "^already configured as 'myIq' \(disabled"
        [IO.File]::ReadAllText((Join-Path $root '.mcp.json')) | Should -Be $before
    }

    It 'never writes a credential, header or token' {
        foreach ($name in 'Invoke-RemoteMcpOffer', 'Add-NativeMcpServer', 'Move-LegacyOptionalMcp') {
            $fn = ($script:Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name }, $false) | Select-Object -First 1).Extent.Text
            $fn | Should -Not -Match '(?i)authorization|Bearer|access_?token|client_?secret' -Because $name
        }
    }

    It 'asks through the fail-closed consent helper only' {
        $fn = ($script:Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Invoke-RemoteMcpOffer' }, $false) | Select-Object -First 1).Extent.Text
        $fn | Should -Match ([regex]::Escape("Read-ExplicitYes '  Configure Fabric IQ MCP? (Y/N)'"))
        $fn | Should -Match ([regex]::Escape("Read-ExplicitYes '  Configure Fabric Data Warehouse MCP? (Y/N)'"))
        $fn | Should -Match ([regex]::Escape("Read-ExplicitYes '  Confirm the GLOBAL endpoint"))
        $fn | Should -Not -Match 'Read-DefaultYes'
        $fn | Should -Match 'Nothing is installed'
    }

    It 'the offer runs only outside the non-interactive provisioning mode' {
        $script:Raw | Should -Match ([regex]::Escape('if (-not $EmitAgentsTo) { $null = Invoke-RemoteMcpOffer -Root $rootPath }'))
    }
}

Describe 'Migration of the optional entries v0.9.0 wrote into .vscode/mcp.json' {

    It 'moves only an entry that is exactly the one setup wrote, keeps everything else and the file' {
        $root = New-Ws $null ([ordered]@{ FabricIQ = @{ type = 'http'; url = $script:IqUrl }; 'fabric-dw-global' = @{ type = 'http'; url = $script:DwGlobal; headers = @{ x = 'y' } }; mine = @{ type = 'stdio'; command = 'm' } })
        $out = @(Move-LegacyOptionalMcp $root)
        $out | Should -Contain "migrated 'FabricIQ' to .mcp.json (added FabricIQ)"
        @($out | Where-Object { $_ -match "kept in .vscode/mcp.json: 'fabric-dw-global'" }).Count | Should -Be 1 -Because 'an entry with extra fields is not positively the one setup wrote'
        $legacy = [IO.File]::ReadAllText((Join-Path $root '.vscode\mcp.json')) | ConvertFrom-Json
        @($legacy.servers.PSObject.Properties.Name | Sort-Object) | Should -Be @('fabric-dw-global', 'mine')
        ([IO.File]::ReadAllText((Join-Path $root '.mcp.json')) | ConvertFrom-Json).mcpServers.FabricIQ.url | Should -Be $script:IqUrl
    }

    It 'leaves an unreadable deprecated file untouched' {
        $root = New-Ws $null $null
        [IO.File]::WriteAllText((Join-Path $root '.vscode\mcp.json'), "{ `"servers`": { // comment`n }")
        @(Move-LegacyOptionalMcp $root) | Should -Match 'could not be read'
        [IO.File]::ReadAllText((Join-Path $root '.vscode\mcp.json')) | Should -Be "{ `"servers`": { // comment`n }"
    }
}

Describe 'Grants of the optional servers follow the organization definition' {

    It 'Fabric IQ (read-only) is granted to 038 and 043 only' {
        @(Get-IdList 'fabric-iq.optional' | Sort-Object) | Should -Be @('fabric-intelligence-ontology-agent', 'monitoring-catalog-operations-agent')
    }

    It 'the write-capable Warehouse server is granted to the Warehouse worker alone' {
        @(Get-IdList 'fabric-dw.optional') | Should -Be @('warehouse-sql-agent')
        ($script:Org.agents | Where-Object { $_.id -eq 'warehouse-sql-agent' }).class | Should -Be 'worker'
    }

    It 'the agents that may not edit files still cannot: 043 and 063 have no edit profile' {
        foreach ($id in 'monitoring-catalog-operations-agent', 'sql-odbc-data-access-agent') { @(($script:Org.agents | Where-Object { $_.id -eq $id }).profiles) | Should -Not -Contain 'core.edit' -Because $id }
    }
}

Describe 'SQL work: the permission class comes before the route (TOOL-03)' {

    It 'defines the five classes S0 to S4 in order' {
        @([regex]::Matches($script:Sql, '(?m)^\| \*\*(S\d) ') | ForEach-Object { $_.Groups[1].Value }) | Should -Be @('S0', 'S1', 'S2', 'S3', 'S4')
    }

    It 'a tool is never permission, and an unclassifiable statement is treated as a change' {
        $script:Sql | Should -Match 'It is never permission to run it'
        $script:Sql | Should -Match 'A statement you cannot classify is S3\. A batch takes the class of its highest statement'
    }

    It 'changes to data or schema need a script the user saw and the approval token' {
        $row = @($script:Sql -split "`n" | Where-Object { $_ -match '^\| \*\*S3 ' })[0]
        foreach ($verb in 'INSERT', 'UPDATE', 'DELETE', 'MERGE', 'CREATE', 'ALTER', 'DROP', 'TRUNCATE') { $row | Should -Match "``$verb``" }
        $row | Should -Match '033 \(Warehouse\), 034 \(SQL database\)'
        $row | Should -Match 'the script shown to the user and the approval token in the WORK ORDER'
        $row | Should -Match 'Destructive statements need their own `APPROVED:<ACTION>:<object>`'
    }

    It 'shows the token for a change, says which statements are destructive, and how an approval names the MCP route' {
        $script:Sql | Should -Match ([regex]::Escape('`APPROVED:INSERT:dbo.Stage`'))
        $script:Sql | Should -Match '`DELETE`, `TRUNCATE`, `DROP` and an `UPDATE` or `MERGE` that\s+overwrites existing rows are destructive: one token per object, never covered by another\s+approval'
        $script:Sql | Should -Match 'To name the route, the approval request you return quotes the server and the tool name\s+exactly as listed'
    }

    It 'administration is not SQL work, and read-only roles stop at S2' {
        (@($script:Sql -split "`n" | Where-Object { $_ -match '^\| \*\*S4 ' })[0]) | Should -Match 'the 040 team \| its own approval; never a side effect of SQL work'
        $script:Sql | Should -Match 'Read-only roles \(043, 063 for analysis\) stop at S2 whatever tool is present'
    }

    It 'orders the routes: sqlcmd, then the Fabric Data Warehouse MCP, then alternates, then definition work' {
        $i1 = $script:Sql.IndexOf('1. **`sqlcmd -G`**'); $i2 = $script:Sql.IndexOf('2. **Fabric Data Warehouse MCP** when it is configured, callable in this session')
        $i3 = $script:Sql.IndexOf('3. **Alternates**'); $i4 = $script:Sql.IndexOf('4. **Otherwise S0**')
        $i1 | Should -BeGreaterThan 0
        $i2 | Should -BeGreaterThan $i1
        $i3 | Should -BeGreaterThan $i2
        $i4 | Should -BeGreaterThan $i3
        $script:Sql | Should -Match 'S3 always runs from a script file'
        $script:Sql | Should -Match 'so the class rules above apply unchanged'
        $script:Sql | Should -Match 'for S3 only when route 1 is impossible and the approval names this route'
        $script:Sql | Should -Match '`az` only supplies a token for a non-Fabric audience; it is not a SQL route by itself'
    }

    It '033 and 034 classify first and need the token for a change; 063 and 043 never change data' {
        foreach ($id in 'warehouse-sql-agent', 'sql-database-agent') {
            $b = Get-AgentBlock $id
            $b | Should -Match 'Classify every statement first \(fabric-cli-policy, SQL work\)'
            $b | Should -Match 'with the approval token in your WORK ORDER'
            $b | Should -Match 'Treating a SQL tool being present as permission to change data'
        }
        (Get-AgentBlock 'warehouse-sql-agent') | Should -Match 'tool-status `fabricDataWarehouseMcp\.configured` alone is not enough'
        (Get-AgentBlock 'warehouse-sql-agent') | Should -Match 'S3 goes through it only when sqlcmd is impossible and the approval names that route'
        (Get-AgentBlock 'sql-odbc-data-access-agent') | Should -Match 'Your SQL stops at class S2'
        (Get-AgentBlock 'sql-odbc-data-access-agent') | Should -Match 'Running a statement that changes data or schema'
        (Get-AgentBlock 'monitoring-catalog-operations-agent') | Should -Match 'SQL stays at class S1 for you'
        foreach ($id in 'sql-database-agent', 'sql-odbc-data-access-agent') { (Get-AgentBlock $id) | Should -Match 'You hold no grant for the Fabric Data Warehouse MCP' }
    }

    It 'the Warehouse MCP tool is discovered at the step that needs it: no tool name is written into the kit' {
        # Neither the published name nor the name the endpoints listed may be relied on anywhere in what the installer writes.
        $script:Raw | Should -Not -Match '(?i)executeSQL|execute_query' -Because 'a hardcoded tool name is the defect'
        $script:Sql | Should -Match '\*\*Discover the tool, never assume it\.\*\*'
        $script:Sql | Should -Match 'read the tools that server lists in\s+this session \(its `tools/list` answer; in VS Code, your tool list for that server\)'
        $script:Sql | Should -Match 'call\s+only a listed tool whose description and input schema say it runs a T-SQL statement'
        $script:Sql | Should -Match 'A name\s+from documentation, a skill or an earlier session is not evidence'
    }

    It 'a missing, renamed or ambiguous Warehouse MCP tool is reported, never guessed' {
        $script:Sql | Should -Match 'No such tool listed: the route is not callable\. Say so and take route 3'
        $script:Sql | Should -Match 'More than one candidate, or a tool whose purpose is unclear: return NEEDS INPUT with the\s+names and descriptions you saw\. Do not pick one, and do not try them in turn'
        $b = Get-AgentBlock 'warehouse-sql-agent'
        $b | Should -Match 'Its tool is discovered, never assumed: read what that server lists at this step and call only a listed tool whose description says it runs a T-SQL statement'
        $b | Should -Match 'none listed means the route is not callable, and more than one candidate or an unclear one is NEEDS INPUT with the names you saw'
        $b | Should -Match 'the tool name as the server listed it'
        $b | Should -Match 'Calling a Fabric Data Warehouse MCP tool by a name you remember or read somewhere instead of one the server listed in this session'
    }

    It 'discovery changes neither the grant nor the classes: 033 alone, by server, S3 still by approval' {
        @(Get-IdList 'fabric-dw.optional') | Should -Be @('warehouse-sql-agent')
        # The grant names the server, so a renamed tool needs no new grant and no agent gains one.
        @((Get-RemoteMcpServers (New-Ws $null $null) | Where-Object { $_.Key -eq 'fabricDataWarehouseMcp' }).ExpectedKeys) | Should -Be @('fabric-dw-item', 'fabric-dw-global')
        $script:Sql | Should -Match 'so the class rules above apply unchanged'
        $script:Sql | Should -Match 'for S3 only when route 1 is impossible and the approval names this route'
    }
}

Describe 'Tabular Editor 2, Tabular Editor 3 and the te CLI are three products (TOOL-09)' {

    BeforeAll {
        $script:ToolCalls = @($script:Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -in @('Invoke-OptionalToolPrompt', 'Resolve-ToolCommand', 'Set-ToolStatus', 'Install-ViaWingetDownload') }, $true))
    }

    It 'Tabular Editor 2 is the only one offered for install, and only by its own executable names' {
        $prompt = @($script:ToolCalls | Where-Object { $_.GetCommandName() -eq 'Invoke-OptionalToolPrompt' -and $_.Extent.Text -match "-Key 'tabularEditor'" })
        $prompt.Count | Should -Be 1
        $prompt[0].Extent.Text | Should -Match ([regex]::Escape("-Aliases @('TabularEditor.exe','TabularEditor2.exe')"))
        $prompt[0].Extent.Text | Should -Not -Match 'TabularEditor3'
        $prompt[0].Extent.Text | Should -Match '-ProbeVersion \$false' -Because 'a GUI application is never started to read its version'
    }

    It 'never downloads or installs Tabular Editor 3 (paid) or the te CLI (preview)' {
        @($script:ToolCalls | Where-Object { $_.GetCommandName() -eq 'Install-ViaWingetDownload' -and $_.Extent.Text -match 'TabularEditor\.TabularEditor\.3' }).Count | Should -Be 0
        @($script:ToolCalls | Where-Object { $_.GetCommandName() -eq 'Invoke-OptionalToolPrompt' -and $_.Extent.Text -match "-Key '(teCli|tabularEditor3)'" }).Count | Should -Be 0
        $script:Raw | Should -Not -Match 'cdn\.tabulareditor\.com'
    }

    It 'Tabular Editor 3 is detected by its own executable and never inferred from Tabular Editor 2' {
        $te3 = @($script:ToolCalls | Where-Object { $_.GetCommandName() -eq 'Resolve-ToolCommand' -and $_.Extent.Text -match 'TabularEditor3' })
        $te3.Count | Should -Be 1
        $te3[0].Extent.Text | Should -Match ([regex]::Escape("-Aliases @('TabularEditor3.exe')"))
        $te3[0].Extent.Text | Should -Not -Match "'TabularEditor\.exe'|'TabularEditor2\.exe'"
        foreach ($root in [regex]::Matches($te3[0].Extent.Text, '"([^"]+)"')) { $root.Groups[1].Value | Should -Match 'Tabular Editor 3$' -Because 'only folders named for Tabular Editor 3 are searched' }
        foreach ($s in @($script:ToolCalls | Where-Object { $_.GetCommandName() -eq 'Set-ToolStatus' -and $_.Extent.Text -match "-Key 'tabularEditor3'" })) {
            $s.Extent.Text | Should -Match "-InstallMode 'detect'"
            $s.Extent.Text | Should -Not -Match '\$hit\b|\$teHit\b' -Because 'its state never comes from another product''s detection'
        }
    }

    It 'the te CLI has its own key, alias and detect-only entries' {
        $te = @($script:ToolCalls | Where-Object { $_.GetCommandName() -eq 'Resolve-ToolCommand' -and $_.Extent.Text -match "-Aliases @\('te'\)" })
        $te.Count | Should -Be 1
        $sets = @($script:ToolCalls | Where-Object { $_.GetCommandName() -eq 'Set-ToolStatus' -and $_.Extent.Text -match "-Key 'teCli'" })
        $sets.Count | Should -Be 2
        foreach ($s in $sets) { $s.Extent.Text | Should -Match "-InstallMode 'detect'" }
    }

    It 'the update review only ever updates Tabular Editor 2 with a Tabular Editor 2 package' {
        $fn = $script:Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Invoke-ToolUpdateCheck' }, $false) | Select-Object -First 1
        $fn.Extent.Text | Should -Match ([regex]::Escape("-WingetId 'TabularEditor.TabularEditor.2'"))
        $fn.Extent.Text | Should -Not -Match 'TabularEditor\.TabularEditor\.3|teCli|tabularEditor3'
    }

    It 'the validation worker uses each tool only when tool-status reports it' {
        (Get-AgentBlock 'semantic-validation-performance-agent') | Should -Match 'If Tabular Editor 2 is found in tool-status and not `environmentBlocked`, run BPA against the model; otherwise report BPA `NOT RUN` with the reason'
        (Get-AgentBlock 'semantic-model-team-lead') | Should -Match 'without them \(tool-status\) the passes are TMDL edits by the owning worker'
    }
}

Describe 'Report tools: pbir stays the house tool; the Microsoft CLI is a detected companion (TOOL-04, TOOL-05)' {

    It 'pbir is offered (never installed unasked) and the Microsoft CLI is only detected' {
        $script:Raw | Should -Match "Invoke-OptionalToolPrompt -Key 'pbir' -Name 'pbir CLI'"
        $script:Raw | Should -Not -Match "Invoke-OptionalToolPrompt -Key 'powerbiReportAuthor'"
        $script:Raw | Should -Not -Match 'npm (i|install)[^\r\n]*powerbi-report-authoring-cli'
    }

    It 'the PBIR edit policy keeps its order and its approval token' {
        $pbir = Get-Section $script:Policy 'Power BI reports (PBIR) - edit policy'
        $pbir | Should -Match '1\. \*\*pbir first\.\*\*'
        $pbir | Should -Match 'Unsupported is not failed'
        $pbir | Should -Match 'APPROVED:PBIR-DIRECT-EDIT:<report>'
        $pbir | Should -Match 'is a companion, not an editor'
        $pbir | Should -Match 'It is never a fallback way to change a report'
    }
}

Describe 'Project Osmos stays behind an explicit request (TOOL-06)' {

    It 'the kit never starts an Osmos task or command by itself' {
        $commands = @($script:Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -match '(?i)osmos' })
        $commands | Should -BeNullOrEmpty
    }

    It 'a run needs the user''s token and Python is only detected for it' {
        (Get-AgentBlock 'data-engineering-team-lead') | Should -Match 'APPROVED:OSMOS-RUN'
        $script:Raw | Should -Match "Set-ToolStatus -Key 'python' -Found \`$true[^\r\n]*\r?\n[^\r\n]*-InstallMode 'detect' -Extra @\{ projectOsmosReady = "
        $script:Raw | Should -Not -Match "Invoke-OptionalToolPrompt -Key 'python'"
    }

    It 'its local sign-in and routing state is ignored by Git and kept out of vendor stashes' {
        (Get-OrgPayloadFileText '.gitignore') | Should -Match '(?m)^\.dataprojects/$'
        $fn = $script:Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Update-VendorClone' }, $false) | Select-Object -First 1
        $text = $fn.Extent.Text
        $exclude = $text.IndexOf("'.git\info\exclude'")
        $stash = $text.IndexOf('stash push')
        $exclude | Should -BeGreaterThan 0
        $stash | Should -BeGreaterThan 0
        $exclude | Should -BeLessThan $stash -Because 'the exclusion is written before anything is stashed'
        $text | Should -Match ([regex]::Escape('".dataprojects/`n"'))
    }
}
