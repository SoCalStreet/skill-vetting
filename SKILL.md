---
name: skill-vetting
description: Automatically vet external AI agent skills with SkillSpector before installation. Scan for vulnerabilities, gate on risk score, and maintain a catalog of vetted external skills. Load this skill whenever installing, evaluating, or searching for external skills.
version: 1.0.0
author: "@_markstreeter"
license: MIT
---

# Skill Vetting Pipeline

## CRITICAL RULE
**Never install an external skill (from GitHub, a marketplace, or any external source) without first scanning it with SkillSpector.** This is non-negotiable. Always run the scan, show the user the risk assessment, and get explicit approval before proceeding with installation.

## Prerequisites

### Install SkillSpector

```bash
git clone https://github.com/NVIDIA/skillspector.git ~/skillspector
cd ~/skillspector
uv venv .venv --python 3.12 && source .venv/bin/activate
make install
```

Then make it available system-wide:
```bash
cat > /usr/local/bin/skillspector << 'EOF'
#!/bin/bash
exec ~/skillspector/.venv/bin/skillspector "$@"
EOF
chmod +x /usr/local/bin/skillspector
```

Verify: `skillspector --version` should print `SkillSpector v2.2+`

**Python 3.12+ required.** If your system Python is older, install 3.12+ alongside it.

### Initialize Skill Vetting Directory

On first use, the agent should create these paths if they don't exist:

```bash
SKILL_DIR="$HOME/.hermes/skills/security/skill-vetting"
mkdir -p "$SKILL_DIR/scripts"
touch "$SKILL_DIR/vetting-log.jsonl"
```

The catalog and audit script live alongside this SKILL.md in the skill directory.

## Tool: SkillSpector

### Quick Scan (static only, fast, free)
```bash
skillspector scan /path/to/SKILL.md --no-llm --format json
```

### Full Scan (with LLM semantic analysis)
Set provider to any OpenAI-compatible endpoint:
```bash
export SKILLSPECTOR_PROVIDER=openai
export OPENAI_API_KEY=your-key
export OPENAI_BASE_URL=https://your-endpoint/v1
export SKILLSPECTOR_MODEL=your-model
skillspector scan /path/to/SKILL.md --format json
```

### Scanning a GitHub repo before install
```bash
skillspector scan https://github.com/user/skill-repo --no-llm --format json
```

### Risk Thresholds

| Score | Severity | Action |
|-------|----------|--------|
| 0-9 | LOW | Safe to install — proceed |
| 10-24 | LOW | Safe but review issues — inform user |
| 25-49 | MEDIUM | CAUTION — show user full findings, require explicit approval |
| 50-74 | MEDIUM | CAUTION — show user, recommend manual review of all scripts |
| 75-100 | HIGH | DO NOT INSTALL — show user why, suggest alternatives |

## Installation Workflow

When installing an external skill:

1. **Scan first**: Run `skillspector scan <source> --no-llm --format json`
2. **Report**: Show the user the risk score, severity, and any issues found
3. **Gate**: If score ≥ 25, require explicit user approval. If ≥ 75, refuse and suggest alternatives.
4. **Install**: Copy to `~/.hermes/skills/<category>/<name>/`
5. **Re-scan installed**: Run scan on the installed path to confirm
6. **Log**: Append to `~/.hermes/skills/security/skill-vetting/vetting-log.jsonl`

### Log Format (one JSON object per line)
```json
{"timestamp": "2026-06-19T18:00:00Z", "skill": "name", "action": "pre-install|post-install|periodic", "score": 10, "severity": "LOW", "issues": [...]}
```

## External Skill Marketplaces

### Primary Sources (query these when user asks for skills)

| Marketplace | URL | Scale | Notes |
|---|---|---|---|
| **SkillsLLM** | https://skillsllm.com/ | 3,100+ | Security-vetted, searchable by category |
| **mcpservers.org** | https://mcpservers.org/agent-skills | 1,900+ | By author (Microsoft, Anthropic, OpenAI, etc.) |
| **VoltAgent awesome-agent-skills** | https://github.com/VoltAgent/awesome-agent-skills | 1,400+ | Hand-picked, official team skills |
| **awesome-skills.com** | https://awesome-skills.com/ | 750+ | Cybersecurity focused |
| **alirezarezvani/claude-skills** | https://github.com/alirezarezvani/claude-skills | Large | Community library, multi-agent |

### How to Search

1. **By category**: Browse the marketplace pages (web_extract or browser)
2. **By GitHub**: `web_search` for `site:github.com SKILL.md <topic>`
3. **By marketplace**: `web_search` for `site:skillsllm.com <topic>`
4. **By author**: Check mcpservers.org/agent-skills/author/<author> for official skills

### Vetting Catalog

The vetted skills database lives at:
`~/.hermes/skills/security/skill-vetting/catalog.json`

Structure:
```json
{
  "skills": [
    {
      "name": "skill-name",
      "source": "github.com/user/repo",
      "marketplace": "skillsllm",
      "category": "development",
      "description": "What it does",
      "scan_score": 5,
      "scan_severity": "LOW",
      "scan_date": "2026-06-19",
      "scan_issues": 0,
      "vetted": true,
      "installed": false,
      "notes": ""
    }
  ]
}
```

## Periodic Audit

A cron job should run weekly to re-scan all installed skills at `~/.hermes/skills/`. Any new findings (score increases, new issues) are reported to the user.

The audit script is at: `~/.hermes/skills/security/skill-vetting/scripts/audit_all.sh`

## Hermes Cron Setup (for the skill author)

```bash
# Create the weekly audit cron via Hermes CLI or the cronjob tool:
hermes cron create "0 12 * * 1" --prompt "Run the SkillSpector periodic audit: bash ~/.hermes/skills/security/skill-vetting/scripts/audit_all.sh" --skill skill-vetting --toolsets terminal
```

Or via the Hermes cronjob tool (in-session):
- Schedule: `0 12 * * 1` (every Monday 12:00 UTC)
- Skills: `skill-vetting`
- Toolsets: `terminal`
- Deliver: `origin` (back to your chat)
