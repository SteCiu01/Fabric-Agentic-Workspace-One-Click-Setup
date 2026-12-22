# AiReadiness.Tests.ps1
# -------------------------------------------------------------------
# The in-house Semantic Model AI Readiness skill (fabric-ai-readiness) and its routing.
# Everything is read from the organization payload embedded in the installer (the single
# source of house skills and agent knowledge); nothing is generated, installed or contacted.
#
# What these tests protect:
#   * the skill exists, is shipped in the payload and is listed where agents and users look;
#   * agents may change model metadata, only DRAFT Prep data for AI content, and never
#     touch the settings that belong to a person;
#   * a check is never reported at a higher validation level than it was run
#     (offline means files only);
#   * only the semantic-model team is routed to the skill.

BeforeAll {
    . "$PSScriptRoot/Manifest.Helpers.ps1"
    $script:Raw = [IO.File]::ReadAllText((Get-InstallerPath))
    $script:Skill = (Get-OrgPayloadFileText '.github/skills/fabric-ai-readiness/SKILL.md') -replace "`r`n", "`n"

    # One markdown table row by its first cell, and one "## n. Title" section.
    function Get-SkillRow([string]$FirstCell) {
        $line = @($script:Skill -split "`n" | Where-Object { $_ -match ('^\|\s*\*\*' + [regex]::Escape($FirstCell)) }) | Select-Object -First 1
        return [string]$line
    }
    function Get-SkillSection([string]$Number) {
        $mm = [regex]::Match($script:Skill, "(?ms)^## $Number\. .*?(?=^## \d+\. |\z)")
        return $mm.Value
    }
    # v0.10.0: an agent's guidance is its canonical role file in the organization payload.
    function Get-AgentBlock([string]$Id) { return (Get-OrgRoleText -Id $Id) }
    $script:Org = Get-OrgDefinition
    $script:Ref = 'fabric-ai-readiness'
}

Describe 'House skill fabric-ai-readiness: present and managed' {

    It 'is one of the house skills the installer provisions, with its references' {
        $files = @((Get-OrgPayload).files.Keys | Where-Object { $_ -like '.github/skills/fabric-ai-readiness/*' } | Sort-Object)
        $files | Should -Contain '.github/skills/fabric-ai-readiness/SKILL.md'
        @($files | Where-Object { $_ -like '*/references/*.md' }).Count | Should -Be 4
    }

    It 'has valid frontmatter: its own name and a "Use when" description with the trigger words' {
        $script:Skill | Should -Match '(?s)\A---\nname: fabric-ai-readiness\ndescription: "Use when: [^\n]+"\n---\n'
        $desc = [regex]::Match($script:Skill, '(?m)^description: "(.*)"$').Groups[1].Value
        foreach ($word in 'Copilot', 'data agents', 'AI instructions', 'AI data schema', 'verified answers', 'Approved for Copilot', 'validation ladder') { $desc | Should -Match ([regex]::Escape($word)) }
    }

    It 'is listed where agents and users look (copilot-instructions, AGENTS.md)' {
        ((Get-OrgPayloadFileText '.github/copilot-instructions.md') + (Get-OrgPayloadFileText 'AGENTS.md')) | Should -Match 'fabric-ai-readiness'
    }

    It 'defers to the TMDL house style instead of restating it' {
        $script:Skill | Should -Match 'House style for TMDL and DAX stays in `fabric-tmdl`; this skill never overrides it'
    }
}

Describe 'Three classes of change: what agents edit, draft, and leave to a person' {

    It 'defines exactly the three classes' {
        @([regex]::Matches((Get-SkillSection 2), '(?m)^\| \*\*([A-Z][A-Z -]+)(?: \(draft only\))?\*\* \|') | ForEach-Object { $_.Groups[1].Value }) |
            Should -Be @('AGENT-EDITABLE', 'USER-CONFIGURED', 'HUMAN SETTING')
    }

    It 'model metadata is agent-editable, and the consequential changes need an approval token' {
        $row = Get-SkillRow 'AGENT-EDITABLE'
        foreach ($item in 'descriptions', 'hidden flag', 'data types', 'summarizeBy', 'format strings', 'explicit measures') { $row | Should -Match $item }
        $row | Should -Match 'Renames, hiding, deletions, `IsAvailableInMDX` and role changes need the approval token'
    }

    It 'Prep data for AI content <Item> is draft only: applied by the user, never written by agents' -TestCases @(
        @{ Item = 'AI instructions' }, @{ Item = 'AI data schema' }, @{ Item = 'verified answers' }
    ) {
        param($Item)
        $row = Get-SkillRow 'USER-CONFIGURED'
        $row | Should -Match ([regex]::Escape("**$Item**"))
        $row | Should -Match '015 drafts; the user reviews and applies it in Power BI Desktop or the Power BI service'
        $row | Should -Match 'Agents never write it'
        (Get-SkillRow 'AGENT-EDITABLE') | Should -Not -Match ([regex]::Escape($Item)) -Because "$Item must not appear among the things agents may edit"
    }

    It 'the setting <Item> belongs to a person: agents report it and never change or claim it' -TestCases @(
        @{ Item = 'Q&A enabled on the model' }, @{ Item = 'Approved for Copilot' }, @{ Item = 'tenant and workspace settings' },
        @{ Item = 'show only approved items' }, @{ Item = 'endorsement and sensitivity labels' }
    ) {
        param($Item)
        $row = Get-SkillRow 'HUMAN SETTING'
        $row | Should -Match ([regex]::Escape($Item))
        $row | Should -Match 'never change or claim it'
    }

    It 'treats what already sits in the Copilot folder or the linguistic metadata as the user''s, not as agent-editable' {
        (Get-SkillRow 'USER-CONFIGURED') | Should -Match 'whatever already sits in the model''s `Copilot/` folder or in `linguisticMetadata`'
        (Get-SkillRow 'AGENT-EDITABLE') | Should -Not -Match 'linguisticMetadata|Copilot/'
    }

    It 'the review workflow changes nothing, and the apply workflow is limited to the WORK ORDER' {
        (Get-SkillSection 4) | Should -Match '(?m)^## 4\. Workflow A - readiness review \(changes nothing\)'
        (Get-SkillSection 4) | Should -Match 'No edits in this workflow'
        (Get-SkillSection 4) | Should -Match 'Never invent business meaning'
        (Get-SkillSection 5) | Should -Match 'Apply only AGENT-EDITABLE changes named in the WORK ORDER'
        (Get-SkillSection 5) | Should -Match 'comes back as NEEDS APPROVAL'
        (Get-SkillSection 5) | Should -Match 'record the state of the `Copilot/` folder and the culture files'
    }
}

Describe 'Validation ladder: offline means files only' {

    BeforeAll {
        $script:Ladder = Get-SkillSection 7
        $script:Rows = @{}
        foreach ($level in 'L0 Offline', 'L1 Local tool', 'L2 Live model', 'L3 Power BI Desktop or service') { $script:Rows[$level] = Get-SkillRow $level }
    }

    It 'L0 needs no network, no live model and no Desktop, and holds only file checks' {
        $script:Rows['L0 Offline'] | Should -Match 'Only the files; no network, no live model, no Desktop'
        # Nothing that needs a connection, a sign-in or a person may sit in the offline row.
        foreach ($liveOnly in 'compiles', 'evaluates', 'executeQueries', 'regression', 'role-scoped', 'Copilot answers', 'modeling MCP', 'Approved for Copilot', 'pbir desktop', 'deployment') {
            $script:Rows['L0 Offline'] | Should -Not -Match ([regex]::Escape($liveOnly)) -Because "'$liveOnly' is not an offline check"
        }
    }

    It '016 and the skill agree: a check that was not run is NOT RUN, not a failure and not a pass' {
        $block = Get-AgentBlock 'semantic-validation-performance-agent'
        $block | Should -Match 'A check you could not run is NOT RUN with the reason, never passed and never guessed'
        $block | Should -Match 'with any NOT RUN or FAIL line the overall result is not a pass'
        $block | Should -Not -Match 'FAIL any check you could not run' -Because 'the skill says NOT RUN; two words for one case made the agent choose'
    }
}

Describe 'Security and consumers' {

    It 'asks for a role-scoped check instead of assuming security carries over' {
        (Get-SkillSection 8) | Should -Match 'confirm it for your model with a role-scoped query \(L2\)\s+instead of assuming it'
    }

    It 'role, RLS and OLS changes are never a side effect of an AI readiness pass' {
        (Get-SkillSection 8) | Should -Match 'Role, RLS and OLS changes are never part of an AI readiness pass unless the WORK ORDER carries\s+their approval token'
    }
}

Describe 'Routing: the semantic-model team, and nobody else' {

    It 'exactly 010 (lead), 011 (model architecture, read-only review), 015 (drafts and security) and 016 (validation) pin the skill' {
        $pinning = @($script:Org.agents | Where-Object { @($_.skills.custom) + @($_.skills.preload) -contains 'fabric-ai-readiness' } | ForEach-Object { [string]$_.id })
        @($pinning | Sort-Object) | Should -Be @('model-architecture-agent', 'semantic-model-team-lead', 'semantic-security-ai-metadata-agent', 'semantic-validation-performance-agent')
        foreach ($id in $pinning) { ($script:Org.agents | Where-Object { $_.id -eq $id }).team | Should -Be 'semantic-model' }
    }

    It 'no agent gained a tool for this skill: the semantic team holds no remote data MCP profile' {
        $team = @($script:Org.agents | Where-Object { $_.team -eq 'semantic-model' })
        $team.Count | Should -Be 7
        foreach ($agent in $team) { @($agent.profiles | Where-Object { $_ -match '^(fabric-iq|fabric-dw|sql)' }) | Should -BeNullOrEmpty -Because $agent.name }
    }
}
