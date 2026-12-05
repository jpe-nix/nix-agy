#!/usr/bin/env bash

set +e +u

emit_decision() {
  local decision="$1"
  local reason="${2:-}"

  if [[ -n $reason ]]; then
    jq -cn --arg decision "$decision" --arg reason "$reason" '{ decision: $decision, reason: $reason }'
  else
    jq -cn --arg decision "$decision" '{ decision: $decision }'
  fi
  exit 0
}

if [[ $# -ne 1 ]] || ! jq -e 'type == "object"' "$1" >/dev/null 2>&1; then
  emit_decision ask "Agent guard configuration is unavailable."
fi

config_path="$1"
input="$(</dev/stdin)"

if ! jq -e 'type == "object" and (.toolCall | type == "object") and (.toolCall.name | type == "string")' <<<"$input" >/dev/null 2>&1; then
  emit_decision ask "Agent guard cannot parse this tool call."
fi

tool_name="$(jq -r '.toolCall.name' <<<"$input" 2>/dev/null)"
swarm_policy="$(jq -r '.swarmPolicy // "allow"' "$config_path" 2>/dev/null)"
prevent_model_escalation="$(jq -r '.preventModelEscalation // false' "$config_path" 2>/dev/null)"
model_ranks_json="$(jq -c '.modelRanks // []' "$config_path" 2>/dev/null)"
model_name="$(jq -r '.modelName // empty' <<<"$input" 2>/dev/null)"

case "$tool_name" in
swarm | teamwork | invoke_subagent | define_subagent | run_workflow | run_command)
  if ! jq -e '.toolCall.args | type == "object"' <<<"$input" >/dev/null 2>&1; then
    if [[ $tool_name == run_command ]]; then
      emit_decision ask "Agent guard cannot inspect the shell command arguments."
    fi
    emit_decision deny "Agent guard cannot inspect the tool call arguments."
  fi
  if [[ -z $model_name ]]; then
    if [[ $tool_name == run_command ]]; then
      emit_decision ask "Agent guard needs the calling model before checking a shell command."
    fi
    emit_decision deny "Agent guard needs the calling model before checking this tool call."
  fi
  ;;
*)
  emit_decision allow
  ;;
esac

model_ranks=()
while IFS= read -r rank; do
  model_ranks+=("$rank")
done < <(jq -r '.modelRanks[]?' "$config_path" 2>/dev/null)

parse_model_rank() {
  local model="${1,,}"
  local effort=1
  local normalized=""
  local rank=""
  local rank_index=-1
  local longest=0
  local index=0

  model="${model#"${model%%[![:space:]]*}"}"
  model="${model%"${model##*[![:space:]]}"}"
  normalized="$model"
  normalized="${normalized% (thinking)}"
  normalized="${normalized%-thinking}"

  case "$normalized" in
  *-max)
    effort=4
    normalized="${normalized%-max}"
    ;;
  *-xhigh)
    effort=3
    normalized="${normalized%-xhigh}"
    ;;
  *-high)
    effort=2
    normalized="${normalized%-high}"
    ;;
  *-medium)
    effort=1
    normalized="${normalized%-medium}"
    ;;
  *-low)
    effort=0
    normalized="${normalized%-low}"
    ;;
  esac

  normalized="${normalized% (thinking)}"
  normalized="${normalized%-thinking}"

  for rank in "${model_ranks[@]}"; do
    rank="${rank,,}"
    if [[ $normalized == "$rank" || $normalized == "$rank"-* ]]; then
      if ((${#rank} > longest)); then
        longest="${#rank}"
        rank_index="$index"
      fi
    fi
    ((index += 1))
  done

  if ((rank_index < 0)); then
    rank_index="${#model_ranks[@]}"
    printf '%s:%s:%s\n' "$rank_index" "$effort" 0
    return
  fi

  printf '%s:%s:%s\n' "$rank_index" "$effort" 1
}

rank_is_higher() {
  local candidate_rank="$1"
  local candidate_effort="$2"
  local caller_rank="$3"
  local caller_effort="$4"

  ((candidate_rank > caller_rank || (candidate_rank == caller_rank && candidate_effort > caller_effort)))
}

trim_leading_whitespace() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  printf '%s' "$value"
}

user_request_starts_with() {
  local request="$1"
  local command="$2"

  request="$(trim_leading_whitespace "$request")"
  if [[ $request == "<USER_REQUEST>"* ]]; then
    request="${request#<USER_REQUEST>}"
    request="$(trim_leading_whitespace "$request")"
  fi
  [[ $request =~ ^${command}([[:space:]]|$) ]]
}

transcript_has_user_command() {
  local transcript_path="$1"
  local command="$2"
  local pattern="^${command}([[:space:]]|$)"

  [[ -n $transcript_path ]] || return 1
  if [[ ${transcript_path:0:1} == "~" && ${transcript_path:1:1} == / ]]; then
    transcript_path="${HOME:-}/${transcript_path#~/}"
  fi
  [[ -f $transcript_path ]] || return 1

  # One jq pass keeps long transcripts inside the hook timeout.
  jq -R -n -e --arg pattern "$pattern" '
    any(
      inputs | fromjson? // empty;
      .type == "USER_INPUT" and ([.content // empty | .. | strings] | any(test($pattern)))
    )
  ' "$transcript_path" >/dev/null 2>&1
}

run_command_invokes_agy() {
  local command_line="$1"
  local index=0
  local raw_word=""
  local clean_word=""
  local scan_index=0
  local scan_word=""
  local clean_scan_word=""
  local shell_word=""
  local model_value=""
  local clean_model_value=""
  local model_provided=0
  local caller_rank="$2"
  local caller_effort="$3"
  local caller_known="$4"
  local candidate_rank=0
  local candidate_effort=0
  local candidate_known=0
  local separator=0
  local saw_agy=0
  local -a words=()

  agy_violation_reason=""
  read -r -a words <<<"$command_line"

  for ((index = 0; index < ${#words[@]}; index += 1)); do
    raw_word="${words[$index]}"
    clean_word="$raw_word"
    clean_word="${clean_word#\"}"
    clean_word="${clean_word%\"}"
    clean_word="${clean_word#\'}"
    clean_word="${clean_word%\'}"
    clean_word="${clean_word%;}"
    clean_word="${clean_word%|}"
    clean_word="${clean_word%&}"
    clean_word="${clean_word%)}"
    clean_word="${clean_word#(}"

    [[ ${clean_word##*/} == agy ]] || continue

    separator=0
    case "$raw_word" in
    \;* | \|* | \&* | \(*) separator=1 ;;
    esac

    if ((index == 0 || separator == 1)); then
      saw_agy=1
    else
      scan_index=$((index - 1))
      while ((scan_index >= 0)); do
        scan_word="${words[$scan_index]}"
        clean_scan_word="${scan_word%;}"
        clean_scan_word="${clean_scan_word%|}"
        clean_scan_word="${clean_scan_word%&}"
        clean_scan_word="${clean_scan_word#(}"
        case "$clean_scan_word" in
        -c | -lc | -ec | -xc)
          if ((scan_index > 0)); then
            shell_word="${words[$((scan_index - 1))]}"
            shell_word="${shell_word#\"}"
            shell_word="${shell_word%\"}"
            shell_word="${shell_word#\'}"
            shell_word="${shell_word%\'}"
            shell_word="${shell_word##*/}"
            case "$shell_word" in
            bash | sh | zsh | dash | ksh)
              saw_agy=1
              scan_index=$((scan_index - 2))
              continue
              ;;
            esac
          fi
          ;;
        exec | env | command | sudo | nohup | time | nice | --)
          saw_agy=1
          scan_index=$((scan_index - 1))
          continue
          ;;
        *=*)
          scan_index=$((scan_index - 1))
          continue
          ;;
        *)
          case "$scan_word" in
          \(* | *\; | *\| | *\&)
            saw_agy=1
            ;;
          esac
          ;;
        esac
        break
      done
    fi

    ((saw_agy == 1)) || continue
    saw_agy=0
    model_provided=0
    model_value=""

    for ((scan_index = index + 1; scan_index < ${#words[@]}; scan_index += 1)); do
      scan_word="${words[$scan_index]}"
      clean_scan_word="$scan_word"
      clean_scan_word="${clean_scan_word#\"}"
      clean_scan_word="${clean_scan_word%\"}"
      clean_scan_word="${clean_scan_word#\'}"
      clean_scan_word="${clean_scan_word%\'}"

      case "$scan_word" in
      \;* | \|* | \&*) break ;;
      esac

      case "$clean_scan_word" in
      --model=*)
        model_provided=1
        model_value="${clean_scan_word#--model=}"
        model_value="${model_value%\"}"
        model_value="${model_value%\'}"
        ;;
      -m=*)
        model_provided=1
        model_value="${clean_scan_word#-m=}"
        model_value="${model_value%\"}"
        model_value="${model_value%\'}"
        ;;
      --model | -m)
        model_provided=1
        if ((scan_index + 1 < ${#words[@]})); then
          model_value="${words[$((scan_index + 1))]}"
          model_value="${model_value#\"}"
          model_value="${model_value%\"}"
          model_value="${model_value#\'}"
          model_value="${model_value%\'}"
        else
          model_value=""
        fi
        ;;
      -m?*)
        model_provided=1
        model_value="${clean_scan_word#-m}"
        ;;
      esac
    done

    if ((model_provided == 0)) || [[ -z $model_value ]]; then
      agy_violation_reason="Agent guard blocks agy launches without an explicit --model or -m value."
      return 1
    fi

    clean_model_value="$model_value"
    clean_model_value="${clean_model_value%;}"
    clean_model_value="${clean_model_value%|}"
    clean_model_value="${clean_model_value%&}"

    if [[ $caller_known != 1 ]]; then
      agy_violation_reason="Agent guard cannot safely compare an agy launch with an unknown calling model."
      return 1
    fi

    IFS=: read -r candidate_rank candidate_effort candidate_known <<<"$(parse_model_rank "$clean_model_value")"
    if [[ $candidate_known != 1 ]]; then
      agy_violation_reason="Agent guard blocks unknown agy model '$clean_model_value'."
      return 1
    fi
    if rank_is_higher "$candidate_rank" "$candidate_effort" "$caller_rank" "$caller_effort"; then
      agy_violation_reason="Agent guard blocks agy model '$model_value' because it ranks above the calling model."
      return 1
    fi
  done

  return 0
}

caller_rank=0
caller_effort=0
caller_known=0
IFS=: read -r caller_rank caller_effort caller_known <<<"$(parse_model_rank "$model_name")"

if [[ $tool_name == swarm || $tool_name == teamwork ]]; then
  case "$swarm_policy" in
  deny)
    emit_decision deny "Agent guard swarmPolicy 'deny' blocks $tool_name launches."
    ;;
  explicit-command-only)
    command="/$tool_name"
    last_user_input="$(jq -r '.lastUserInput // ""' <<<"$input" 2>/dev/null)"
    transcript_path="$(jq -r '.transcriptPath // ""' <<<"$input" 2>/dev/null)"
    if ! user_request_starts_with "$last_user_input" "$command" && ! transcript_has_user_command "$transcript_path" "$command"; then
      emit_decision deny "Agent guard swarmPolicy 'explicit-command-only' requires an explicit $command request."
    fi
    ;;
  esac
fi

if [[ $tool_name == run_command ]]; then
  command_line="$(jq -r '.toolCall.args.CommandLine // .toolCall.args.commandLine // .toolCall.args.command // ""' <<<"$input" 2>/dev/null)"
  if [[ $prevent_model_escalation != true ]]; then
    emit_decision allow
  fi
  if ! run_command_invokes_agy "$command_line" "$caller_rank" "$caller_effort" "$caller_known"; then
    emit_decision deny "$agy_violation_reason"
  fi
  emit_decision allow
fi

if [[ $prevent_model_escalation == true ]]; then
  if [[ $caller_known != 1 ]]; then
    emit_decision deny "Agent guard cannot safely compare this tool call with an unknown calling model."
  fi

  candidates_json="$(
    jq -cn --argjson payload "$input" --argjson ranks "$model_ranks_json" -f /dev/stdin 2>/dev/null <<'JQ'
  ($payload.toolCall.args // {}) as $args
  | [
      $args | paths(scalars) as $path
      | { path: $path, value: getpath($path) }
      | select(.value | type == "string")
    ] as $entries
  | [ $entries[].value ] as $texts
  | [
      ($entries[] | select((.path[-1] | tostring | test("model"; "i")) and (.value == "pro" or .value == "flash")) | .value),
      ($entries[] | select((.path[-1] | tostring | test("model"; "i")) and (.value != "inherit")) | .value),
      ($texts[] | match("(?i)(?:^|[^[:alnum:]_])[[:alnum:]_-]*model[[:alnum:]_-]*\\s*[:=]\\s*[\"']?(?<model>[^\"'[:space:],)}]+)"; "g").captures[]? | select(.name == "model") | .string),
      ($texts[] as $text | $ranks[] as $rank
        | select($rank != "pro" and $rank != "flash")
        | select($text | test("(^|[^[:alnum:]_.-])\\Q" + $rank + "\\E(?=$|[-[:space:][:punct:]])"; "i"))
        | $rank)
    ]
  | map(select(ascii_downcase != "inherit"))
  | unique
JQ
  )"

  if [[ -z $candidates_json ]]; then
    emit_decision deny "Agent guard cannot inspect the proposed models in this tool call."
  fi

  while IFS= read -r candidate_json; do
    candidate_model="$(jq -r '.' <<<"$candidate_json" 2>/dev/null)"
    [[ -n $candidate_model ]] || continue
    IFS=: read -r candidate_rank candidate_effort candidate_known <<<"$(parse_model_rank "$candidate_model")"
    if rank_is_higher "$candidate_rank" "$candidate_effort" "$caller_rank" "$caller_effort"; then
      emit_decision deny "Agent guard blocks model '$candidate_model' because it ranks above the calling model."
    fi
  done < <(jq -r '.[] | @json' <<<"$candidates_json" 2>/dev/null)
fi

emit_decision allow
