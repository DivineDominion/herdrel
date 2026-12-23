#!/usr/bin/env bash
# Capture isolated overview states. Run from the repository root.
set -euo pipefail
mode=${1:?usage: test/visual.sh tty OUTPUT [-L /absolute/path ...]}
out=${2:?missing new output directory}
shift 2
[[ $mode == tty ]] || exit 2
command -v tmux >/dev/null
mkdir -m 700 "$out"
out=$(cd "$out" && pwd)
echo "Visual artifacts: $out"
work=$(mktemp -d /tmp/herdrel-ui.XXXXXXXX)
unset ALTERNATE_EDITOR HC_SOCKET HC_SCOPE HC_TERMINAL_ID HC_TERMINAL_SOCKET TMUX EMACS_SERVER_FILE
export HC_SESSION="herdrel-ui-$$" HERDREL_VISUAL_SOCKET="$work/emacs"
export XDG_RUNTIME_DIR="$work/r" XDG_CONFIG_HOME="$work/c" XDG_STATE_HOME="$work/s"
mkdir -m 700 "$work"/{r,c,s}
mux() { tmux -S "$work/tmux" -f /dev/null "$@"; }
client() { "${EMACSCLIENT:-emacsclient}" -s "$HERDREL_VISUAL_SOCKET" -w 3 -e "$1"; }
cleanup() {
  set +e
  mux capture-pane -p >"$out/last.txt"
  client '(with-current-buffer "*Messages*" (princ (buffer-string)))' >"$out/messages.log"
  client '(kill-emacs)' >/dev/null 2>&1
  mux kill-server 2>/dev/null
  rm -rf "$work"
}
trap cleanup EXIT
emacs=("${EMACS:-emacs}" -Q --init-directory="$work" -L "$PWD" "$@" -l "$PWD/test/visual.el")
mux new-session -d -x 120 -y 22 "${emacs[@]}" -nw

capture() {
  local name=$1 width=$2 address=$3 child=$4
  local deadline=$((SECONDS+20))
  while ((SECONDS < deadline)); do
    if [[ -S $HERDREL_VISUAL_SOCKET ]] &&
       [[ $(client "(herdrel-visual-ready $width \"$address\" $child)") == t ]]; then
      mux capture-pane -p >"$out/$name.txt"
      local visible=nil
      if grep -Fq 'file-coordination' "$out/$name.txt"; then visible=t; fi
      if grep -Fq 'Waiting for your answer' "$out/$name.txt" &&
         grep -Fq 'Pinned' "$out/$name.txt" &&
         [[ $visible == "$child" ]]; then
        echo "Captured $name"
        return
      fi
    fi
    sleep 0.1
  done
  client '(with-current-buffer "*herdrel-agents*" (list (frame-width) (herdrel-terminal-at-point) (buffer-substring-no-properties (point-min) (point-max))))' >"$out/timeout.log" || true
  echo "Timed out waiting for $name ($width columns, $address, child=$child)" >&2
  return 1
}
capture wide 120 t3 t
mux send-keys C-p C-p C-p Tab
capture folded 120 t1 nil
mux send-keys Tab C-n C-n C-n g
mux resize-window -x 64
capture narrow 64 t3 t
