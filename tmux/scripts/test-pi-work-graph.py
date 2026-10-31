#!/usr/bin/env python3
"""Recette isolée de dotfiles#167, sans modèle, secret, réseau ou session durable.

Prérequis : tmux, Pi et l’extension locale pi-work-graph (chemin ajustable).
Lance un vrai client tmux sur PTY et lui envoie Ctrl+A, puis g.
"""
import argparse
import fcntl
import os
from pathlib import Path
import pty
import select
import shlex
import shutil
import signal
import struct
import subprocess
import tempfile
import termios
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tmux", default=shutil.which("tmux"))
    parser.add_argument("--pi", default=shutil.which("pi"))
    parser.add_argument("--check-installed", action="store_true", help="Vérifier aussi le lien installé dans le HOME réel")
    parser.add_argument("--extension", type=Path, default=Path.home() / "c/agents/harness/pi/extensions/pi-work-graph/index.ts")
    args = parser.parse_args()
    assert args.tmux and args.pi and args.extension.is_file(), "tmux, Pi et extension requis"
    tmux_bin = str(Path(args.tmux).absolute())
    config = Path(__file__).resolve().parents[1] / "tmux.conf"
    helper = Path(__file__).resolve().with_name("pi-work-graph.sh")
    repository = config.parent.parent
    destination = "~/.config/tmux/scripts/pi-work-graph.sh"
    manifest = repository / "install.conf.yaml"
    mappings = [line.strip().split(": ", 1)[1] for line in manifest.read_text().splitlines()
                if line.strip().startswith(destination + ": ")]
    assert mappings == ["tmux/scripts/pi-work-graph.sh"], "Lien Dotbot absent ou ambigu"
    installed_source = repository / mappings[0]
    assert installed_source.resolve() == helper
    print("PASS manifeste Dotbot : lien du helper déclaré")
    if args.check_installed:
        installed = Path(destination).expanduser()
        assert installed.is_symlink() and installed.resolve() == helper, "Lien runtime absent ou incorrect"
        assert os.access(installed, os.X_OK), "Helper installé non exécutable"
        print("PASS lien runtime installé et exécutable")
    bindings = [line for line in config.read_text().splitlines() if line.startswith('bind-key "g" ')]
    assert len(bindings) == 1 and "pi-work-graph.sh" in bindings[0]
    master = client = None
    with tempfile.TemporaryDirectory(prefix="tmux-pi-work-graph-") as directory:
        root = Path(directory)
        # Short socket path stays below UNIX socket length limits on macOS.
        socket = str(root / "s")
        tmux = [tmux_bin, "-S", socket]
        env = {"HOME": directory, "PATH": os.environ["PATH"], "TERM": "xterm-256color", "TMUX_BIN": tmux_bin, "SHELL": "/bin/bash"}
        scripts = root / ".config/tmux/scripts"
        scripts.mkdir(parents=True)
        (scripts / helper.name).symlink_to(installed_source)

        def run(*commands):
            try:
                return subprocess.check_output(tmux + list(commands), env=env, text=True, stderr=subprocess.STDOUT)
            except subprocess.CalledProcessError as error:
                raise AssertionError(error.output) from None

        def drain():
            if master is not None:
                while select.select([master], [], [], 0)[0]:
                    try:
                        if not os.read(master, 65536):
                            break
                    except OSError:
                        break

        def wait(predicate, label, timeout=15):
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                drain()
                if predicate():
                    print("PASS", label)
                    return
                time.sleep(0.05)
            raise AssertionError(label)

        def capture(pane):
            return run("capture-pane", "-p", "-t", pane)

        def prefix_g():
            os.write(master, b"\x01g")

        marker = "BROUILLON-167-NE-PAS-ENVOYER"
        panel_marker = "Aucun dépôt Gitea détecté dans ce dossier."
        try:
            command = shlex.join([
                "env", "-i", "HOME=" + directory, "PATH=" + os.environ["PATH"],
                "TERM=tmux-256color", "PI_CODING_AGENT_DIR=" + str(root / "agent"),
                args.pi, "--offline", "--no-extensions", "-e", str(args.extension.resolve()),
                "--no-mcp", "--no-skills", "--no-prompt-templates", "--no-themes",
                "--no-context-files", "--no-session", "--no-tools",
            ])
            run("-f", "/dev/null", "new-session", "-d", "-s", "lab", "-x", "140", "-y", "45", "-c", directory, command)
            pane = run("display-message", "-p", "-t", "lab", "#{pane_id}").strip()
            run("set-option", "-g", "prefix", "C-a")
            run("source-file", "-n", str(config))  # Parse whole config, execute no plugins/hooks.
            binding = root / "binding.conf"
            binding.write_text(bindings[0] + "\n")
            run("source-file", str(binding))
            wait(lambda: "[Extensions]" in capture(pane) and "No models available" in capture(pane), "Pi réel chargé sans identifiants")
            client, master = pty.fork()
            if client == 0:
                os.execve(tmux_bin, tmux + ["attach-session", "-t", "lab"], env)
            fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", 45, 140, 0, 0))
            wait(lambda: bool(run("list-clients", "-F", "#{client_name}").strip()), "client tmux attaché au PTY")
            run("send-keys", "-t", pane, "-l", marker)
            wait(lambda: marker in capture(pane), "brouillon présent avant ouverture")
            prefix_g()
            wait(lambda: panel_marker in capture(pane), "Ctrl+A g ouvre le vrai Work Graph")
            assert marker in capture(pane)
            prefix_g()
            wait(lambda: panel_marker not in capture(pane), "Ctrl+A g ferme Work Graph")
            assert capture(pane).count(marker) == 1
            print("PASS brouillon inchangé, sans soumission")

            # Re-source only our binding: no restart/reload of Pi.
            run("source-file", str(binding))
            prefix_g()
            wait(lambda: panel_marker in capture(pane), "binding rechargé sans reload de Pi")
            run("send-keys", "-t", pane, "Escape")
            wait(lambda: panel_marker not in capture(pane), "Échap ferme le panneau")
            assert marker in capture(pane)

            run("copy-mode", "-t", pane)
            prefix_g()
            time.sleep(0.3)
            drain()
            assert run("display-message", "-p", "-t", pane, "#{pane_in_mode}").strip() == "1"
            run("send-keys", "-t", pane, "-X", "cancel")
            assert marker in capture(pane) and panel_marker not in capture(pane)
            print("PASS mode copie : aucune injection")

            other = run("new-window", "-P", "-F", "#{pane_id}", "-t", "lab", "-c", directory,
                        "exec /bin/bash --noprofile --norc").strip()
            run("select-pane", "-t", other)
            run("send-keys", "-t", other, "-l", "BROUILLON-SHELL-167")
            wait(lambda: "BROUILLON-SHELL-167" in capture(other), "shell non-Pi prêt")
            before = capture(other)
            prefix_g()
            time.sleep(0.4)
            drain()
            assert capture(other) == before
            assert marker in capture(pane) and panel_marker not in capture(pane)
            print("PASS hors Pi : shell et pane Pi inactif inchangés")

            node = shutil.which("node")
            assert node, "node requis pour les gardes de processus"
            # A process called pi in a background job must not qualify the shell.
            run("send-keys", "-t", other, "C-u")
            background = shlex.join([node, "-e", 'process.title="pi"; setInterval(()=>{},1000)']) + " &"
            run("send-keys", "-t", other, "-l", background)
            run("send-keys", "-t", other, "Enter")
            tty = run("display-message", "-p", "-t", other, "#{pane_tty}").strip()

            def background_pi():
                processes = subprocess.check_output(["ps", "-t", tty, "-o", "pgid=,tpgid=,comm="], text=True)
                return any(len(row) >= 3 and row[0] != row[1] and Path(row[2]).name == "pi"
                           for row in (line.split() for line in processes.splitlines()))

            wait(background_pi, "processus nommé pi en arrière-plan")
            run("send-keys", "-t", other, "-l", "BROUILLON-AVEC-PI-BACKGROUND")
            wait(lambda: "BROUILLON-AVEC-PI-BACKGROUND" in capture(other), "brouillon shell avec pi en arrière-plan")
            before = capture(other)
            prefix_g()
            time.sleep(0.4)
            drain()
            assert capture(other) == before
            print("PASS pi en arrière-plan : aucune injection dans le shell")

            # A foreground process named node is not sufficient to identify Pi.
            node_pane = run("new-window", "-P", "-F", "#{pane_id}", "-t", "lab", "-c", directory,
                            shlex.join([node, "-e", "process.stdin.resume(); setInterval(()=>{},1000)"])).strip()
            run("select-pane", "-t", node_pane)
            prefix_g()
            time.sleep(0.4)
            drain()
            assert not capture(node_pane).strip()
            assert marker in capture(pane) and panel_marker not in capture(pane)
            print("PASS autre Node : aucune injection")
            print("Tous les tests isolés ont réussi.")
        finally:
            subprocess.run(tmux + ["kill-server"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if client:
                try:
                    os.kill(client, signal.SIGTERM)
                except ProcessLookupError:
                    pass
                os.waitpid(client, 0)
            if master is not None:
                os.close(master)


if __name__ == "__main__":
    main()
