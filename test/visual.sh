#!/usr/bin/env bash
# Capture isolated overview states. Run from the repository root.
set -euo pipefail
mode=${1:?usage: test/visual.sh tty|gui OUTPUT [-L /absolute/path ...]}
out=${2:?missing new output directory}
shift 2
case $mode in
  tty) command -v tmux >/dev/null ;;
  gui) command -v peekaboo >/dev/null ;;
  *) echo "Expected tty or gui" >&2; exit 2 ;;
esac
command -v "${EMACSCLIENT:-emacsclient}" >/dev/null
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
  if [[ $mode == tty ]]; then mux capture-pane -p >"$out/last.txt"; fi
  client '(with-current-buffer "*Messages*" (princ (buffer-string)))' >"$out/messages.log"
  client '(kill-emacs)' >/dev/null 2>&1
  if [[ $mode == tty ]]; then
    mux kill-server 2>/dev/null
  elif [[ -n ${gui_pid:-} ]]; then
    kill "$gui_pid" 2>/dev/null
    wait "$gui_pid" 2>/dev/null
  fi
  rm -rf "$work"
}
trap cleanup EXIT
emacs=("${EMACS:-emacs}" -Q --init-directory="$work" -L "$PWD" "$@" -l "$PWD/test/visual.el")
if [[ $mode == tty ]]; then
  mux new-session -d -x 120 -y 22 "${emacs[@]}" -nw
else
  "${emacs[@]}" >"$out/emacs.log" 2>&1 &
  gui_pid=$!
fi

capture() {
  local name=$1 width=$2 address=$3 child=$4
  local deadline=$((SECONDS+20))
  while ((SECONDS < deadline)); do
    if [[ -S $HERDREL_VISUAL_SOCKET ]] &&
       [[ $(client "(herdrel-visual-ready $width \"$address\" $child)") == t ]]; then
      if [[ $name == child ]]; then return 0; fi
      if [[ $mode == gui ]]; then
        local pid
        pid=$(client '(emacs-pid)')
        [[ $pid =~ ^[0-9]+$ ]] || return 1
        peekaboo see --no-remote --timeout 20s --no-elements --pid "$pid" \
          --mode window --path "$out/$name.png" >>"$out/capture.log" 2>&1
        test -s "$out/$name.png"
        echo "Captured $name"
        return
      fi
      mux capture-pane -p >"$out/$name.txt"
      local visible=nil
      if grep -Fq 'file-coordination' "$out/$name.txt"; then visible=t; fi
      if ! grep -Fq 'Waiting for your answer' "$out/$name.txt" &&
         grep -Fq ' Ask' "$out/$name.txt" &&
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
keys() {
  if [[ $mode == tty ]]; then
    mux send-keys "${@/TAB/Tab}"
  else
    client "(with-selected-window (get-buffer-window \"*herdrel-agents*\") (execute-kbd-macro (kbd \"$*\")))" >/dev/null
  fi
}
capture wide 120 t3 t
keys C-p C-p C-p TAB
capture folded 120 t1 nil
keys C-c C-d
# Check the actual selection before navigating back up to the parent.
capture child 120 t2 t
keys C-c C-u C-n C-n C-n g
if [[ $mode == tty ]]; then
  mux resize-window -x 64
else
  client '(set-frame-width nil 64)' >/dev/null
fi
capture narrow 64 t3 t
