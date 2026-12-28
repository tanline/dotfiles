#!/bin/sh
# Bat-HUD status line — sci-fi mission console × Batcomputer × Pokémon battle screen
#
# ⌖ project/subdir  ⑂ branch ●N/○  ◈ model (effort)  ◔ ctx used%  ⧗ 5h left%  ▤ 7d left%  ◷ T+ session clock  ⛁ ≈US$ cost
#
# Quiet when healthy — extra detail only appears when it matters:
#   ctx tokens (49k/1m)   when context used ≥ 50%
#   7d limit              when < 50% of the weekly limit is left
#   ↻ reset countdowns    when that limit has < 30% left

# ── thresholds ──────────────────────────────────────────────────────
CTX_DETAIL_AT=50   # show token counts once context used reaches this %
WEEK_SHOW_BELOW=50 # show 7d limit once % left drops below this
RESET_SHOW_BELOW=30 # show ↻ countdown once % left drops below this

input=$(cat)

# One jq call; "|" delimiter so empty fields survive.
IFS='|' read -r cwd proj model effort ctx_used ctx_tok ctx_size rl5_used rl5_reset rl7_used rl7_reset dur_ms cost <<EOF
$(printf '%s' "$input" | jq -r '[
  (.workspace.current_dir // .cwd // ""),
  (.workspace.project_dir // ""),
  (.model.display_name // ""),
  ((.effort.level // "") | {medium: "med"}[.] // .),
  (.context_window.used_percentage // ""),
  (.context_window.total_input_tokens // ""),
  (.context_window.context_window_size // ""),
  (.rate_limits.five_hour.used_percentage // ""),
  (.rate_limits.five_hour.resets_at // ""),
  (.rate_limits.seven_day.used_percentage // ""),
  (.rate_limits.seven_day.resets_at // ""),
  (.cost.total_duration_ms // 0),
  (.cost.total_cost_usd // 0)
] | map(tostring) | join("|")')
EOF


# ── palette: dusk purples → rose → red (256-color, tuned for dark backgrounds) ──
c() { printf '\033[38;5;%sm' "$1"; }
R=$(printf '\033[0m'); B=$(printf '\033[1m')
SYM=$(c 97)      # #875faf  muted violet   — item symbols
LABEL=$(c 103)   # #8787af  dusty lavender — labels, (extras), ↻ countdowns
TEXT=$(c 189)    # #d7d7ff  pale lavender  — location
ACCENT=$(c 141)  # #af87ff  medium purple  — branch, model
CALM=$(c 183)    # #d7afff  soft orchid    — healthy values, clock
WARN=$(c 211)    # #ff87af  rose pink      — getting low / uncommitted changes
BAD=$(c 203)     # #ff5f5f  coral red      — critical
COIN=$(c 217)    # #ffafaf  blush          — cost

# Color from a "remaining" percentage: calm > 50, warn > 20, bad otherwise.
level() {
  if [ "$1" -gt 50 ]; then printf '%s' "$CALM"
  elif [ "$1" -gt 20 ]; then printf '%s' "$WARN"
  else printf '%s' "$BAD"; fi
}

# Seconds → "2d04h" / "1h23m" / "45m"
dur() {
  s=$1; [ "$s" -lt 0 ] && s=0
  d=$((s / 86400)); h=$(((s % 86400) / 3600)); m=$(((s % 3600) / 60))
  if [ "$d" -gt 0 ]; then printf '%dd%02dh' "$d" "$h"
  elif [ "$h" -gt 0 ]; then printf '%dh%02dm' "$h" "$m"
  else printf '%dm' "$m"; fi
}

# Token count → "950" / "49k" / "1m" / "1.5m"
tok() {
  awk -v n="$1" 'BEGIN {
    if (n >= 1000000) { s = sprintf("%.1f", n / 1000000); sub(/\.0$/, "", s); print s "m" }
    else if (n >= 1000) printf "%dk\n", (n + 500) / 1000
    else print n
  }'
}

# Append one item: two spaces between items, none at the start or end.
out=""
add() { out="${out:+$out  }$1"; }

now=$(date +%s)

# ── location: project name + path inside it ─────────────────────────
dir=""
if [ -n "$proj" ] && [ "$cwd" = "$proj" ]; then
  dir=$(basename "$proj")
elif [ -n "$proj" ] && [ "${cwd#"$proj"/}" != "$cwd" ]; then
  dir="$(basename "$proj")/${cwd#"$proj"/}"
elif [ -n "$cwd" ]; then
  dir=$(printf '%s' "$cwd" | sed "s|^$HOME|~|")
fi
[ -n "$dir" ] && add "${SYM}⌖${R} ${B}${TEXT}${dir}${R}"

# ── git: branch + number of changed files ───────────────────────────
if [ -n "$cwd" ] && branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null \
         || git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null); then
  changed=$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  if [ "$changed" -gt 0 ]; then state="${WARN}●${changed}${R}"; else state="${LABEL}○${R}"; fi
  add "${SYM}⑂${R} ${ACCENT}${branch}${R} ${state}"
fi

# ── model (effort) ──────────────────────────────────────────────────
if [ -n "$model" ]; then
  item="${SYM}◈${R} ${ACCENT}${model}${R}"
  [ -n "$effort" ] && item="${item} ${LABEL}(${effort})${R}"
  add "$item"
fi

# ── context used (higher = worse) ───────────────────────────────────
if [ -n "$ctx_used" ]; then
  item="${SYM}◔${R} ${LABEL}ctx${R} $(level $((100 - ctx_used)))${ctx_used}%${R}"
  [ "$ctx_used" -ge "$CTX_DETAIL_AT" ] && [ -n "$ctx_tok" ] && [ -n "$ctx_size" ] && \
    item="${item} ${LABEL}($(tok "$ctx_tok")/$(tok "$ctx_size"))${R}"
  [ "$ctx_used" -ge 80 ] && item="${item} ${B}${BAD}⚠ /compact${R}"
  add "$item"
fi

# ── usage limits (shown as % left) ─────────────────────────────────
if [ -n "$rl5_used" ]; then
  left=$((100 - rl5_used))
  item="${SYM}⧗${R} ${LABEL}5h${R} $(level $left)${left}%${R}"
  [ "$left" -lt "$RESET_SHOW_BELOW" ] && [ -n "$rl5_reset" ] && \
    item="${item} ${LABEL}↻$(dur $((rl5_reset - now)))${R}"
  add "$item"
fi

if [ -n "$rl7_used" ]; then
  left=$((100 - rl7_used))
  if [ "$left" -lt "$WEEK_SHOW_BELOW" ]; then
    item="${SYM}▤${R} ${LABEL}7d${R} $(level $left)${left}%${R}"
    [ "$left" -lt "$RESET_SHOW_BELOW" ] && [ -n "$rl7_reset" ] && \
      item="${item} ${LABEL}↻$(dur $((rl7_reset - now)))${R}"
    add "$item"
  fi
fi

# ── session clock and approximate cost ─────────────────────────────
add "${SYM}◷${R} ${CALM}T+$(dur $((dur_ms / 1000)))${R}"
add "${SYM}⛁${R} ${COIN}≈US\$$(printf '%.2f' "$cost")${R}"

printf '%s' "$out"
