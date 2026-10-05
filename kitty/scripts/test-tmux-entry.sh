#!/usr/bin/env bash
# Tests sur un serveur tmux isolé, jamais le serveur courant ni les sauvegardes.
set -euo pipefail
ENTRY="$(cd "$(dirname "$0")" && pwd)/tmux-entry.sh"
REAL_TMUX="${TEST_TMUX_REAL:-$HOME/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux}"
[[ -x "$REAL_TMUX" ]] || { echo 'Définir TEST_TMUX_REAL vers un binaire tmux.' >&2; exit 1; }
TEST_ROOT="$(mktemp -d /tmp/kitty-entry-test.XXXXXX)"
export TEST_ROOT REAL_TMUX
export TEST_SOCKET="$TEST_ROOT/tmux.sock"
cleanup() {
  "$REAL_TMUX" -S "$TEST_SOCKET" kill-server 2>/dev/null || true
  rm -rf "$TEST_ROOT"
}
trap cleanup EXIT
export HOME="$TEST_ROOT/home with spaces"
export TMUX_BIN="$TEST_ROOT/tmux"
export TMUX_RESTORE_SCRIPT="$TEST_ROOT/restore script.sh"
export TMUX_ASSISTANT_RESTORE_SCRIPT="$TEST_ROOT/no-assistant-restore"
export SHELL=/bin/zsh
export KITTY_TMUX_RESTORE_TIMEOUT_SECONDS=5
unset TMUX KITTY_TMUX_SESSION KITTY_TMUX_PREFERRED_SESSION
mkdir -p "$HOME/.tmux/resurrect"
printf 'set -g default-shell /bin/zsh\nset -g default-command ""\n' > "$HOME/.tmux.conf"
# Simule le contrôle de démarrage de continuum pendant le chargement config.
cat > "$TEST_ROOT/check-continuum.sh" <<'CHECK'
#!/usr/bin/env bash
if [[ "$("$TMUX_BIN" show-options -gqv @continuum-restore-max-delay)" != 0 ]]; then
  printf 'duplicate restore\n' >> "$TEST_ROOT/continuum-duplicate"
fi
CHECK
printf 'run-shell "bash %s/check-continuum.sh"\n' "$TEST_ROOT" >> "$HOME/.tmux.conf"
cat > "$TMUX_BIN" <<'WRAPPER'
#!/usr/bin/env bash
set -eu
if [[ "$1" == attach-session ]]; then
  "$REAL_TMUX" -S "$TEST_SOCKET" has-session -t "$3"
  printf '%s\n' "$*" >> "$TEST_ROOT/attach"
  exit 0
fi
if [[ "$1" == new-session && "${2:-}" == -A ]]; then
  "$REAL_TMUX" -S "$TEST_SOCKET" new-session -Ad -s "$4"
  printf '%s\n' "$*" >> "$TEST_ROOT/attach"
  exit 0
fi
if [[ "$1" == list-sessions && -n "${TEST_RECENT_SESSION:-}" && "${3:-}" == *session_last_attached* ]]; then
  "$REAL_TMUX" -S "$TEST_SOCKET" "$@" | awk -v recent="$TEST_RECENT_SESSION" '
    { name=$0; sub(/^[^ ]* [^ ]* /, "", name); if (name == recent) sub(/^[^ ]*/, "9999999999"); print }'
  exit 0
fi
exec "$REAL_TMUX" -S "$TEST_SOCKET" "$@"
WRAPPER
cat > "$TMUX_RESTORE_SCRIPT" <<'RESTORE'
#!/usr/bin/env bash
printf 'restore\n' >> "$TEST_ROOT/restored"
sleep "${TEST_RESTORE_DELAY:-0}"
if [[ "${TEST_RESTORE_VANISH:-0}" == 1 ]]; then
  "$TMUX_BIN" kill-pane -t "$TMUX_PANE"
fi
if [[ "${TEST_RESTORE_LAYOUT:-0}" == 1 ]]; then
  "$TMUX_BIN" new-session -d -s 'renamed project'
  "$TMUX_BIN" new-session -d -s work
  "$TMUX_BIN" new-session -d -s another-project
fi
exit "${TEST_RESTORE_EXIT_CODE:-0}"
RESTORE
chmod +x "$TMUX_BIN" "$TMUX_RESTORE_SCRIPT"
LOG="$HOME/.tmux/resurrect/kitty-entry.log"
reset_case() {
  "$REAL_TMUX" -S "$TEST_SOCKET" kill-server 2>/dev/null || true
  rm -f "$TEST_ROOT/attach" "$TEST_ROOT/restored" "$TEST_ROOT/continuum-duplicate" "$LOG"
  rm -rf "$HOME/.tmux/resurrect/"kitty-restore-*.lock
  unset TEST_RESTORE_EXIT_CODE TEST_RESTORE_LAYOUT TEST_RESTORE_DELAY TEST_RESTORE_VANISH
  export KITTY_TMUX_RESTORE_TIMEOUT_SECONDS=5
}
start_session() { "$TMUX_BIN" -f "$HOME/.tmux.conf" new-session -d -s "$1"; }
assert_attached() {
  local id
  id="$("$TMUX_BIN" list-sessions -F '#{session_id} #{session_name}' | awk -v name="$1" '{ id=$1; sub(/^[^ ]* /, ""); if ($0 == name) print id }')"
  grep -Fqx "attach-session -t $id" "$TEST_ROOT/attach"
}
assert_no_restore() { [[ ! -e "$TEST_ROOT/restored" ]]; grep -q 'layout restore skipped' "$LOG"; }
assert_no_timeout() { ! grep -q 'restore timeout' "$LOG"; }

start_session appartment
bash "$ENTRY"
assert_attached appartment
assert_no_restore
echo 'PASS: session existante, sans restauration'

"$TMUX_BIN" rename-session -t '=appartment' 'renamed project'
rm -f "$TEST_ROOT/attach"
KITTY_TMUX_PREFERRED_SESSION=appartment bash "$ENTRY"
assert_attached 'renamed project'
assert_no_restore
echo 'PASS: renommage et préférence disparue, noms avec espaces'

reset_case
start_session work
"$TMUX_BIN" new-session -d -s newly-added
bash "$ENTRY"
assert_attached work
assert_no_restore
echo 'PASS: retour à work et ajout de sessions'

rm -f "$TEST_ROOT/attach"
KITTY_TMUX_PREFERRED_SESSION=newly-added bash "$ENTRY"
assert_attached newly-added
assert_no_restore
echo 'PASS: préférence explicite facultative'

# Injecte uniquement un timestamp récent dans le format de list-sessions;
# les sessions et leurs IDs restent ceux du vrai serveur isolé.
rm -f "$TEST_ROOT/attach"
TEST_RECENT_SESSION=newly-added bash "$ENTRY"
assert_attached newly-added
assert_no_restore
echo 'PASS: sélection selon session_last_attached'

"$TMUX_BIN" kill-session -t '=newly-added'
rm -f "$TEST_ROOT/attach"
KITTY_TMUX_PREFERRED_SESSION=newly-added bash "$ENTRY"
assert_attached work
assert_no_restore
echo 'PASS: préférence supprimée, attachement à une session restante'

for exit_code in 0 7; do
  reset_case
  export TEST_RESTORE_EXIT_CODE="$exit_code"
  start_session __kitty_restore_bootstrap
  bash "$ENTRY"
  grep -q "restore finished status=$exit_code" "$LOG"
  assert_no_timeout
  grep -q '^new-session -A -s main$' "$TEST_ROOT/attach"
  echo "PASS: serveur bootstrap, restauration code=$exit_code sans timeout"
done

reset_case
export TEST_RESTORE_LAYOUT=1
bash "$ENTRY"
for session in 'renamed project' work another-project; do
  "$TMUX_BIN" has-session -t "=$session"
done
if "$TMUX_BIN" has-session -t '=__kitty_restore_bootstrap' 2>/dev/null; then
  echo 'FAIL: bootstrap encore présent après restauration complète' >&2
  exit 1
fi
[[ "$(wc -l < "$TEST_ROOT/restored" | tr -d ' ')" == 1 ]]
assert_no_timeout
# Vérifie qu'aucun lancement suivant ne rejoue le snapshot complet.
bash "$ENTRY"
[[ "$(wc -l < "$TEST_ROOT/restored" | tr -d ' ')" == 1 ]]
[[ ! -e "$TEST_ROOT/continuum-duplicate" ]]
echo 'PASS: restauration complète, bootstrap nettoyé, pas de rejeu ni double continuum'

reset_case
TMUX_RESTORE_SCRIPT="$TEST_ROOT/missing" bash "$ENTRY"
grep -q 'restore skipped: missing executable' "$LOG"
grep -q '^new-session -A -s main$' "$TEST_ROOT/attach"
echo 'PASS: restaurateur absent, session de secours'

reset_case
export TEST_RESTORE_VANISH=1
start_session __kitty_restore_bootstrap
bash "$ENTRY"
assert_no_timeout
grep -q '^new-session -A -s main$' "$TEST_ROOT/attach"
echo 'PASS: fenêtre de restauration disparue, pas de blocage'

reset_case
start_session __kitty_restore_bootstrap
key="$("$TMUX_BIN" display-message -p '#{socket_path}' | cksum | awk '{print $1}')"
mkdir "$HOME/.tmux/resurrect/kitty-restore-$key.lock"
printf '99999999\n' > "$HOME/.tmux/resurrect/kitty-restore-$key.lock/pid"
bash "$ENTRY"
grep -q 'restore finished status=0' "$LOG"
assert_no_timeout
echo 'PASS: verrou abandonné récupéré'

reset_case
export TEST_RESTORE_DELAY=3 TEST_RESTORE_LAYOUT=1
export KITTY_TMUX_RESTORE_TIMEOUT_SECONDS=1
bash "$ENTRY"
grep -q 'restore continues in background' "$LOG"
# La restauration ne doit pas être tuée au timeout.
sleep 4
"$TMUX_BIN" has-session -t '=work'
"$TMUX_BIN" has-session -t '=another-project'
echo 'PASS: timeout borné, restauration continue sans destruction'

reset_case
export TEST_RESTORE_DELAY=2 TEST_RESTORE_LAYOUT=1
start_session __kitty_restore_bootstrap
bash "$ENTRY" & first=$!
sleep 0.2
bash "$ENTRY" & second=$!
wait "$first"
wait "$second"
[[ "$(wc -l < "$TEST_ROOT/restored" | tr -d ' ')" == 1 ]]
"$TMUX_BIN" has-session -t '=work'
echo 'PASS: lancements concurrents, une seule restauration'
