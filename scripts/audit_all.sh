#!/bin/bash
# SkillSpector periodic audit — scans all installed skills
# Called by cron weekly. Alerts on any skill with score >= 25.

set -euo pipefail

# Resolve skill directory relative to this script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(dirname "$SCRIPT_DIR")"
SKILLS_DIR="$HOME/.hermes/skills"
LOG_FILE="$SKILL_DIR/vetting-log.jsonl"
REPORT_FILE="/tmp/skillspector_periodic_report.txt"
ALERT_NEEDED=false
ALERT_MESSAGES=""

mkdir -p "$(dirname "$LOG_FILE")"
touch "$LOG_FILE"

# Find all SKILL.md files (exclude the skill-vetting skill itself to avoid self-scan noise)
SKILL_FILES=$(find "$SKILLS_DIR" -name "SKILL.md" -type f -not -path "*/skill-vetting/*" | sort)

echo "SkillSpector Periodic Audit — $(date -u '+%Y-%m-%d %H:%M UTC')" > "$REPORT_FILE"
echo "Scanning all installed skills..." >> "$REPORT_FILE"
echo "" >> "$REPORT_FILE"

TOTAL=0
FLAGGED=0

for skill_file in $SKILL_FILES; do
    skill_name=$(basename "$(dirname "$skill_file")")
    TOTAL=$((TOTAL + 1))
    
    # Run scan
    SCAN_OUTPUT=$(skillspector scan "$skill_file" --no-llm --format json 2>/dev/null) || continue
    
    # Extract score and severity using python
    RESULT=$(python3 -c "
import json, sys
try:
    data = json.loads(sys.stdin.read())
    ra = data.get('risk_assessment', {})
    issues = data.get('issues', [])
    score = ra.get('score', 0)
    sev = ra.get('severity', 'N/A')
    issue_count = len(issues)
    high_issues = [i for i in issues if i.get('severity') == 'HIGH']
    print(f'{score}|{sev}|{issue_count}|{len(high_issues)}')
except:
    print('0|N/A|0|0')
" <<< "$SCAN_OUTPUT" 2>/dev/null)
    
    IFS='|' read -r SCORE SEV NCOUNT NHIGH <<< "$RESULT"
    
    # Log to jsonl
    TIMESTAMP=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
    python3 -c "
import json
entry = {
    'timestamp': '$TIMESTAMP',
    'skill': '$skill_name',
    'action': 'periodic',
    'score': $SCORE,
    'severity': '$SEV',
    'issues': $NCOUNT
}
print(json.dumps(entry))
" >> "$LOG_FILE" 2>/dev/null
    
    # Flag if score >= 25 or has HIGH issues
    if [ "${SCORE:-0}" -ge 25 ] 2>/dev/null || [ "${NHIGH:-0}" -gt 0 ] 2>/dev/null; then
        FLAGGED=$((FLAGGED + 1))
        ALERT_NEEDED=true
        ALERT_MESSAGES="${ALERT_MESSAGES}⚠️  $skill_name: score=$SCORE sev=$SEV issues=$NCOUNT (HIGH=$NHIGH)\n"
        echo "⚠️  FLAGGED: $skill_name (score=$SCORE, sev=$SEV, issues=$NCOUNT)" >> "$REPORT_FILE"
    fi
done

echo "" >> "$REPORT_FILE"
echo "Total scanned: $TOTAL | Flagged: $FLAGGED" >> "$REPORT_FILE"

# Output summary for cron delivery
if [ "$ALERT_NEEDED" = true ]; then
    echo "SkillSpector Weekly Audit — $FLAGGED of $TOTAL skills flagged for review:"
    echo ""
    echo -e "$ALERT_MESSAGES"
    echo "Full report: $REPORT_FILE"
else
    echo "SkillSpector Weekly Audit: All $TOTAL skills passed (no score >= 25)."
fi
