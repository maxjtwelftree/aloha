#!/usr/bin/env bash

# Exit on error, undefined variable, or error in pipeline
set -euo pipefail

#====================
# Configuration
#====================
WEBHOOK_URL="https://hooks.slack.com/services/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"

# Directories & files (update paths if repo layout changes)
WORKSPACE_DIR="/workspace"
LOG_DIR="$WORKSPACE_DIR/logs"
REPORT_DIR="$WORKSPACE_DIR/reports"
LOG_FILE="$LOG_DIR/baseline.log"
REPORT_FILE="$REPORT_DIR/baseline_results.md"
ACT_DIR="$HOME/Projects/Research/Aloha/ACT"

TRAIN_CMD="python train.py --config configs/aloha_baseline.yaml --output_dir outputs/baseline"

#====================
# Helper functions
#====================
slack_notify() {
  local message="$1"
  # Post message silently; ignore errors so script continues even if Slack is down
  curl -s -X POST -H 'Content-type: application/json' \
       --data "{\"text\":\"${message//\"/\\\"}\"}" \
       "$WEBHOOK_URL" >/dev/null || true
}

#====================
# Setup
#====================
mkdir -p "$LOG_DIR" "$REPORT_DIR"

{
  echo "===================="
  echo "Starting baseline training: $(date)"
  echo "Hostname: $(hostname)"
  echo "Workspace: $WORKSPACE_DIR"
  echo "Log file: $LOG_FILE"
  echo "Report file: $REPORT_FILE"
  echo "===================="
} | tee -a "$LOG_FILE"

slack_notify ":rocket: Baseline training started on $(hostname) at $(date)"

#====================
# Clone ACT repo if required
#====================
if [[ ! -d "$ACT_DIR" ]]; then
  echo "Cloning ACT repository to $ACT_DIR" | tee -a "$LOG_FILE"
  mkdir -p "$(dirname \"$ACT_DIR\")"
  git clone https://github.com/tonyzhaozh/act "$ACT_DIR" 2>&1 | tee -a "$LOG_FILE"
else
  echo "ACT repository already exists at $ACT_DIR" | tee -a "$LOG_FILE"
fi

#====================
# Run training
#====================
cd "$ACT_DIR"

echo "Running training command: $TRAIN_CMD" | tee -a "$LOG_FILE"

# Execute training; capture exit code of python process (not tee)
set +e  # allow script to continue after training even if it fails
$TRAIN_CMD 2>&1 | tee -a "$LOG_FILE"
EXIT_CODE=${PIPESTATUS[0]}
set -e  # restore strict mode for rest of script

#====================
# Post-processing & reporting
#====================
if [[ $EXIT_CODE -eq 0 ]]; then
  RESULT_MSG="✅ Baseline training completed successfully at $(date)"
else
  RESULT_MSG="❌ Baseline training FAILED (exit code $EXIT_CODE) at $(date)"
fi

echo "$RESULT_MSG" | tee -a "$LOG_FILE"

# Write (or overwrite) report
{
  echo "# Baseline Training Results"
  echo ""
  echo "$RESULT_MSG"
  echo ""
  echo "* Training command: \
  \`$TRAIN_CMD\`"
  echo "* Output directory: $ACT_DIR/outputs/baseline"
  echo "* Log file: $LOG_FILE"
} > "$REPORT_FILE"

echo "Report written to $REPORT_FILE" | tee -a "$LOG_FILE"

#====================
# Slack notification
#====================
slack_notify "$RESULT_MSG"
slack_notify "📄 Report generated at $REPORT_FILE"

#====================
# End of script
#====================