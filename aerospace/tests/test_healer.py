"""Isolated regressions: no real launchctl/open/kill or user runtime changes."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "aerospace-login-healer.sh"


class HealerTests(unittest.TestCase):
    def run_case(self, body):
        with tempfile.TemporaryDirectory() as tmp:
            code = f'''
source "{SCRIPT}"
LOCK_DIR="$TEST_TMP/lock"
AEROSPACE_CLI=/usr/bin/true
TIMEOUT_BIN=/usr/bin/true
active_profile() {{ printf aerospace; }}
sleep() {{ :; }}
# Safety tripwires, in addition to function mocks below.
launchctl() {{ echo UNEXPECTED_LAUNCH; return 99; }}
probe() {{ echo "probe:$*"; return 99; }}
aerospace_ready() {{ return 1; }}
running() {{ return 0; }}
start_missing() {{ echo "START:$1"; }}
sync_sketchybar() {{ echo SYNC; }}
{body}
'''
            result = subprocess.run(
                ["/bin/bash", "-c", code], text=True, capture_output=True,
                env={**os.environ, "TEST_TMP": tmp}, timeout=5,
            )
            self.assertNotIn("UNEXPECTED_LAUNCH", result.stdout)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            return result.stdout

    def test_healthy_no_mutation(self):
        self.assertEqual(self.run_case('aerospace_ready() { return 0; }; main'), '')

    def test_transient_failure_recovers_without_launch(self):
        out = self.run_case('n=0; aerospace_ready() { n=$((n+1)); [[ $n -ge 2 ]]; }; main')
        self.assertIn('attempt 2', out)
        self.assertIn('SYNC', out)
        self.assertNotIn('START:', out)

    def test_persistent_failure_preserves_running_wm(self):
        out = self.run_case('main')
        self.assertIn('preserving workspace', out)
        self.assertNotIn('START:', out)
        self.assertNotIn('SYNC', out)

    def test_missing_wm_started_once(self):
        out = self.run_case('''
running() { return 1; }
n=0; aerospace_ready() { n=$((n+1)); [[ $n -ge 4 ]]; }
main
''')
        self.assertEqual(out.count('START:AeroSpace'), 1)
        self.assertIn('SYNC', out)

    def test_missing_wm_recovery_is_bounded(self):
        out = self.run_case('running() { return 1; }; main && exit 90; :')
        self.assertEqual(out.count('START:AeroSpace'), 1)
        self.assertIn('bounded recovery', out)

    def test_profile_skipped(self):
        self.assertEqual(self.run_case('active_profile() { printf paperwm; }; main'), '')

    def test_no_timeout_fails_closed(self):
        out = self.run_case('TIMEOUT_BIN=""; main')
        self.assertIn('no recovery performed', out)
        self.assertNotIn('START:', out)

    def test_lock_prevents_concurrent_run(self):
        self.assertEqual(self.run_case('mkdir "$LOCK_DIR"; main'), '')

    def test_real_start_function_does_not_launch_running_process(self):
        out = self.run_case(f'source "{SCRIPT}"; running() {{ return 0; }}; start_missing AeroSpace test')
        self.assertIn('not launching', out)
        self.assertNotIn('probe:', out)

    def test_registered_job_uses_only_non_destructive_kickstart(self):
        out = self.run_case(f'''
source "{SCRIPT}"
running() {{ return 1; }}
probe() {{ echo "CALL:$*"; return 0; }}
start_missing AeroSpace test
''')
        self.assertIn('CALL:launchctl kickstart gui/', out)
        self.assertNotIn('kickstart -k', out)
        self.assertNotIn('/usr/bin/open', out)

    def test_job_lookup_timeout_does_not_fallback(self):
        out = self.run_case(f'''
source "{SCRIPT}"
running() {{ return 1; }}
probe() {{ echo "CALL:$*"; return 124; }}
start_missing AeroSpace test && exit 90
:
''')
        self.assertNotIn('/usr/bin/open', out)
        self.assertNotIn('kickstart', out)

    def test_missing_job_uses_launchservices_only(self):
        out = self.run_case(f'''
source "{SCRIPT}"
running() {{ return 1; }}
probe() {{ echo "CALL:$*"; if [[ "$2" == print ]]; then return 113; fi; return 0; }}
start_missing AeroSpace test
''')
        self.assertEqual(out.count('CALL:/usr/bin/open'), 1)
        self.assertNotIn('kickstart', out)

    def test_sync_running_bar_only_triggers_event(self):
        out = self.run_case(f'''
source "{SCRIPT}"
running() {{ return 0; }}
probe() {{ echo "CALL:$*"; PROBE_OUTPUT=1; return 0; }}
sync_sketchybar
''')
        self.assertIn('--trigger aerospace_workspace_change FOCUSED_WORKSPACE=1 FOCUSED_DISPLAY=1', out)
        self.assertNotIn('--reload', out)
        self.assertNotIn('kickstart', out)

    def test_unresponsive_bar_is_not_restarted(self):
        out = self.run_case(f'''
source "{SCRIPT}"
running() {{ return 0; }}
probe() {{ echo "CALL:$*"; return 124; }}
sync_sketchybar && exit 90
:
''')
        self.assertIn('--query bar', out)
        self.assertNotIn('--reload', out)
        self.assertNotIn('kickstart', out)

    def test_startup_hook_retries_without_reload(self):
        helper = SCRIPT.parent / 'reload-sketchybar-when-ready.sh'
        out = self.run_case(f'''
source "{helper}"
active_profile() {{ printf aerospace; }}
TIMEOUT_BIN=/usr/bin/true
n=0; aerospace_ready() {{ n=$((n+1)); [[ $n -ge 2 ]]; }}
sync_sketchybar() {{ echo SYNC; }}
startup_sync
''')
        self.assertEqual(out.strip(), 'SYNC')

    def test_startup_hook_has_bounded_retries(self):
        helper = SCRIPT.parent / 'reload-sketchybar-when-ready.sh'
        out = self.run_case(f'''
source "{helper}"
active_profile() {{ printf aerospace; }}
TIMEOUT_BIN=/usr/bin/true
n=0; aerospace_ready() {{ n=$((n+1)); return 1; }}
startup_sync
[[ $n == 6 ]]
''')
        self.assertIn('startup bar sync deferred', out)
        self.assertNotIn('SYNC', out)

    def test_real_timeout_terminates_only_test_client(self):
        # Exercise the real timeout implementation against an isolated child,
        # including a child that ignores TERM. Short deadlines keep tests fast.
        for child, expected in [('exec sleep 30', 124), ('trap "" TERM; exec sleep 30', 137)]:
            with self.subTest(child=child):
                out = self.run_case(f'''
source "{SCRIPT}"
REAL_TIMEOUT="$TIMEOUT_BIN"
[[ -n "$REAL_TIMEOUT" ]]
TIMEOUT_BIN="$TEST_TMP/timeout"
printf '#!/bin/bash\\nshift 3\\nexec "%s" -k 0.1 0.1 "$@"\\n' "$REAL_TIMEOUT" > "$TIMEOUT_BIN"
chmod +x "$TIMEOUT_BIN"
probe /bin/bash -c '{child}' && exit 90
:
''')
                self.assertIn('rc={}'.format(expected), out)

    def test_probe_logs_exit_and_error(self):
        out = self.run_case(f'''
source "{SCRIPT}"
TIMEOUT_BIN="$TEST_TMP/timeout"
printf '#!/bin/bash\\nshift 3\\nexec "$@"\\n' > "$TIMEOUT_BIN"
chmod +x "$TIMEOUT_BIN"
probe /bin/bash -c 'echo diagnostic >&2; exit 42' && exit 90
:
''')
        self.assertIn('rc=42', out)
        self.assertIn('diagnostic', out)


if __name__ == '__main__':
    unittest.main()
