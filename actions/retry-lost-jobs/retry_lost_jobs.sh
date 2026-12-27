#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Runs the lost jobs of a completed workflow run again. GitHub cancels a job that gets no runner after some time in
# the queue. Such a job has no runner and no result, and the full run then has the result "failure".
#
# Environment:
#   GH_TOKEN           A token with "actions: write".
#   GITHUB_REPOSITORY  The repository of the run (owner/name).
#   RUN_ID             The completed workflow run.
#   MAX_ATTEMPTS       The largest number of attempts of the run, with the first one.
#   DRY_RUN            "true" shows the decision and starts nothing.
set -euo pipefail

# Writes a line to the log and to the summary of the job.
#   $1: the text
report() {
  echo "$1" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
}

# Prints the names of the jobs of the last attempt that did not pass, one name on each line.
#   $1: "lost" for the jobs that got no runner, "failed" for all the others
jobs_not_passed() {
  gh api "$run_path/jobs?per_page=100" --jq '
    def lost: .conclusion == "cancelled" and (.runner_id // 0) == 0;
    .jobs[]
    | select(.conclusion != "success" and .conclusion != "skipped")
    | select(lost == ('"\"$1\""' == "lost"))
    | .name'
}

run_path="repos/$GITHUB_REPOSITORY/actions/runs/$RUN_ID"
IFS=$'\t' read -r conclusion attempt workflow event branch < <(
  gh api "$run_path" --jq '[.conclusion, .run_attempt, .workflow_id, .event, .head_branch] | @tsv')

# A run that a person or a newer push cancelled has the result "cancelled". It must stay cancelled.
if [ "$conclusion" != failure ]; then
  report "The result of run $RUN_ID is \"$conclusion\". Nothing to run again."
  exit 0
fi

failed="$(jobs_not_passed failed)"
if [ -n "$failed" ]; then
  report "Run $RUN_ID has jobs that failed, so a person must look at it: ${failed//$'\n'/, }."
  exit 0
fi
lost="$(jobs_not_passed lost)"
if [ -z "$lost" ]; then
  report "Run $RUN_ID has no lost jobs."
  exit 0
fi

if [ "$attempt" -ge "$MAX_ATTEMPTS" ]; then
  report "Run $RUN_ID got no runner in $attempt attempts, so it does not run again: ${lost//$'\n'/, }."
  exit 0
fi

# The runs of a branch share a concurrency group. An old run that starts again can replace a newer run that waits.
newest="$(gh api -X GET "repos/$GITHUB_REPOSITORY/actions/workflows/$workflow/runs" \
  -f branch="$branch" -f per_page=100 --jq '.workflow_runs[] | "\(.id) \(.event)"' |
  awk -v pr="$([ "$event" = pull_request ] && echo 1 || echo 0)" \
    '(($2 == "pull_request") == pr) && $1 > max { max = $1 } END { printf "%d", max }')"
if [ "$newest" -gt "$RUN_ID" ]; then
  report "Run $newest is newer than run $RUN_ID on $branch. The old run does not run again."
  exit 0
fi

if [ "${DRY_RUN:-false}" != true ]; then
  gh api -X POST "$run_path/rerun-failed-jobs" > /dev/null
fi
report "Attempt $((attempt + 1)) of run $RUN_ID starts, because these jobs got no runner: ${lost//$'\n'/, }."
