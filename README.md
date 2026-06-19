# Skill Vetting — Hermes Agent Skill

Automatically vet external AI agent skills with [NVIDIA SkillSpector](https://github.com/NVIDIA/skillspector) before installation. Scan for vulnerabilities, gate on risk score, maintain a catalog of vetted external skills, and run weekly re-audits.

## What it does

- **Scan-before-install enforcement** — any time the agent goes to install an external skill, it automatically runs SkillSpector first
- **64 vulnerability patterns** across 16 categories (static analysis)
- **Risk gating** — auto-proceed on low scores, require approval on medium, refuse on high
- **External skill marketplace catalog** — 5 marketplaces mapped (SkillsLLM, mcpservers.org, VoltAgent, +2 more)
- **Weekly audit cron** — re-scans all installed skills, alerts on new findings
- **Vetting log** — every scan logged to JSONL for audit trail

## Install

### 1. Install SkillSpector first

```bash
git clone https://github.com/NVIDIA/skillspector.git ~/skillspector
cd ~/skillspector
uv venv .venv --python 3.12 && source .venv/bin/activate
make install

# Make available system-wide
cat > /usr/local/bin/skillspector << 'EOF'
#!/bin/bash
exec ~/skillspector/.venv/bin/skillspector "$@"
EOF
chmod +x /usr/local/bin/skillspector
```

### 2. Install this skill

```bash
hermes skills install https://github.com/_markstreeter/skill-vetting/SKILL.md
```

Or clone manually:
```bash
git clone https://github.com/_markstreeter/skill-vetting.git ~/.hermes/skills/security/skill-vetting
```

### 3. (Optional) Set up weekly audit cron

```bash
hermes cron create "0 12 * * 1" \
  --prompt "Run the SkillSpector periodic audit: bash ~/.hermes/skills/security/skill-vetting/scripts/audit_all.sh" \
  --skill skill-vetting \
  --toolsets terminal
```

## Requirements

- [Hermes Agent](https://github.com/NousResearch/hermes-agent)
- [NVIDIA SkillSpector](https://github.com/NVIDIA/skillspector)
- Python 3.12+

## License

MIT
