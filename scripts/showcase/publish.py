#!/usr/bin/env python3
"""Publish a filtered, public "showcase" copy of a private Gitea repo to GitHub.

One-way and declarative: everything comes from the source repo's committed
`.showcase/` folder. The full history is replayed with git filter-repo:

  .showcase/showcase.toml   target repo, branch, public identity, options
  .showcase/allowlist.txt   paths to publish ("-path" removes a sub-path)
  .showcase/scrub.txt       "regex ==> replacement" applied to files and commit messages
  .showcase/forbid.txt      regexes that must not appear anywhere in the published history
  .showcase/allow.txt       regexes of known-safe matches to ignore in that scan
  .showcase/overlay/        files that replace their source version (README, LICENSE…)
  .showcase/gitleaks.toml   optional gitleaks config extending the defaults (known false positives)

One repo can feed several showcases: each extra one lives in its own folder
(e.g. `.showcase/fff-image/`, passed with --config) and can set
`subdirectory = "path/in/repo"` to publish only that folder, as the new root.
Its allowlist, overlay and scrub paths are then relative to that folder.

Same input always gives the same commits, so a new source commit is a plain
fast-forward on GitHub. Changing the .showcase config rewrites history and needs --force.

Usage: publish.py [REPO] [--config DIR] [--push] [--force] [--keep DIR]
"""
import argparse, json, os, re, shutil, subprocess, sys, tempfile, tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEFAULT_FORBID = [
    r"/Users/[A-Za-z]", r"(?<![A-Za-z0-9._%+-])[A-Za-z0-9._%+-]+@gmail\.com", r"\.ts\.net\b",
    r"\b100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.\d+\.\d+\b", r"\b192\.168\.\d+\.\d+\b",
    r"-----BEGIN [A-Z ]*PRIVATE KEY-----",
]


def run(*cmd, cwd=None, check=True, capture=False, env=None):
    r = subprocess.run(cmd, cwd=cwd, check=False, text=True, env=env,
                       stdout=subprocess.PIPE if capture else None, stderr=subprocess.PIPE if capture else None)
    if check and r.returncode != 0:
        sys.exit(f"❌ {' '.join(cmd[:3])}… failed\n{(r.stderr or '')[-800:]}")
    return r


def lines(path):
    if not path.exists():
        return []
    return [l.rstrip("\n") for l in path.read_text().splitlines() if l.strip() and not l.lstrip().startswith("#")]


def load_config(repo, config=".showcase"):
    sc = repo / config
    if not (sc / "showcase.toml").exists():
        sys.exit(f"❌ {sc}/showcase.toml not found")
    cfg = tomllib.loads((sc / "showcase.toml").read_text())
    allow = lines(sc / "allowlist.txt")
    scrub = []
    for l in lines(sc / "scrub.txt"):
        m = re.match(r"^(.*?) ==>(?: (.*))?$", l)
        if not m:
            sys.exit(f"❌ bad scrub rule: {l}")
        scrub.append((m.group(1), m.group(2) or ""))
    return sc, {
        "github": cfg["github"], "branch": cfg.get("branch", "main"),
        "author_name": cfg["author_name"], "author_email": cfg["author_email"],
        "description": cfg.get("description", ""),
        "subdirectory": cfg.get("subdirectory", "").strip("/"),
        "include": [l for l in allow if not l.startswith("-")],
        "exclude": [l[1:] for l in allow if l.startswith("-")] + [".showcase"],
        "drop_patterns": cfg.get("drop_patterns", []),
        "dotbot_files": cfg.get("dotbot_files", []),
        # Unpublished content: under these paths, drop every file version matching a pattern
        "content_filter_paths": cfg.get("content_filter_paths", []),
        "content_filter_patterns": cfg.get("content_filter_patterns", []),
        "scrub": scrub,
        "forbid": DEFAULT_FORBID + lines(sc / "forbid.txt"),
        "allow": lines(sc / "allow.txt"),
        "gitleaks_config": str(sc / "gitleaks.toml") if (sc / "gitleaks.toml").exists() else None,
    }


def scan_history(work, cfg):
    """Fail if any blob or commit message in the published history matches a forbidden pattern."""
    forbid = [re.compile(p.encode()) for p in cfg["forbid"]]
    allow = [re.compile(p.encode()) for p in cfg["allow"]]
    hits = []

    def check(label, data):
        # Whole-blob search first (fast path): most files match nothing.
        if not any(f.search(data) for f in forbid):
            return
        for ln in data.splitlines():
            if any(a.search(ln) for a in allow):
                continue
            if any(f.search(ln) for f in forbid):
                hits.append(f"{label}: {ln[:160].decode('utf-8', 'replace')}")
                return

    # every blob reachable from the branch, with one path for context
    objs = run("git", "rev-list", "--objects", "--all", cwd=work, capture=True).stdout.splitlines()
    names = {}
    for o in objs:
        sha, _, name = o.partition(" ")
        if name:
            names.setdefault(sha, name)
    p = subprocess.Popen(["git", "cat-file", "--batch"], cwd=work, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    for sha, name in names.items():
        p.stdin.write(sha.encode() + b"\n"); p.stdin.flush()
        header = p.stdout.readline().split()
        size = int(header[2]); data = p.stdout.read(size); p.stdout.read(1)
        if header[1] == b"blob" and b"\0" not in data[:8000]:
            check(name, data)
    p.stdin.close(); p.wait()
    log = run("git", "log", "--all", "--format=%H%n%B%x00", cwd=work, capture=True).stdout.encode()
    for entry in log.split(b"\x00"):
        if entry.strip():
            sha, _, msg = entry.strip().partition(b"\n")
            check(f"commit {sha[:8].decode()}", msg)
    return hits


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("repo", nargs="?", default=".")
    ap.add_argument("--config", default=".showcase", help="config folder, relative to the repo (default: .showcase)")
    ap.add_argument("--push", action="store_true", help="push to GitHub after checks pass")
    ap.add_argument("--force", action="store_true", help="allow rewriting GitHub history (after a .showcase change)")
    ap.add_argument("--keep", metavar="DIR", help="keep the filtered repo in DIR for inspection")
    a = ap.parse_args()

    repo = Path(run("git", "-C", a.repo, "rev-parse", "--show-toplevel", capture=True).stdout.strip())
    sc, cfg = load_config(repo, a.config)
    tmp = Path(tempfile.mkdtemp(prefix="showcase-"))
    work = Path(a.keep).resolve() if a.keep else tmp / "work"
    if work.exists():
        shutil.rmtree(work)
    try:
        sub = f"/{cfg['subdirectory']}" if cfg["subdirectory"] else ""
        print(f"🔁 {repo.name}@{cfg['branch']}{sub} → github.com/{cfg['github']}")
        run("git", "clone", "-q", "--no-local", "--no-tags", "--single-branch", "--branch", cfg["branch"], str(repo), str(work))
        overlay = {}
        for f in sorted((sc / "overlay").rglob("*")) if (sc / "overlay").exists() else []:
            if f.is_file():
                rel = f.relative_to(sc / "overlay").as_posix()
                sha = run("git", "hash-object", "-w", str(f), cwd=work, capture=True).stdout.strip()
                overlay[rel] = (sha, "100755" if os.access(f, os.X_OK) else "100644")
        cfg["overlay"] = overlay
        runtime = tmp / "runtime.json"; runtime.write_text(json.dumps(cfg))
        env = dict(os.environ, SHOWCASE_RUNTIME=str(runtime))
        run("git", "filter-repo", "--force", "--quiet",
            "--file-info-callback", str(HERE / "file_info_callback.py"),
            "--commit-callback", str(HERE / "commit_callback.py"),
            "--message-callback", str(HERE / "message_callback.py"),
            cwd=work, env=env)
        run("git", "reflog", "expire", "--expire=now", "--all", cwd=work)
        run("git", "gc", "-q", "--prune=now", cwd=work)
        n = run("git", "rev-list", "--count", "HEAD", cwd=work, capture=True).stdout.strip()
        files = len(run("git", "ls-files", cwd=work, capture=True).stdout.splitlines())
        print(f"   {n} commits, {files} files at tip")

        print("🔎 gitleaks (full history)")
        if shutil.which("gitleaks"):
            extra = ["--config", cfg["gitleaks_config"]] if cfg.get("gitleaks_config") else []
            r = run("gitleaks", "git", "--no-banner", "--redact", "--log-level", "error", "--log-opts=--all", *extra, str(work), check=False, capture=True)
            if r.returncode != 0:
                sys.exit("❌ gitleaks found secrets in the published history:\n" + (r.stdout + r.stderr)[-1500:])
        else:
            sys.exit("❌ gitleaks is required")
        print("🔎 personal data scan (every file version + every commit message)")
        hits = scan_history(work, cfg)
        if hits:
            print("\n".join("   " + h for h in hits[:40]))
            sys.exit(f"❌ {len(hits)} forbidden match(es). Fix .showcase/scrub.txt or allow.txt, nothing was pushed.")
        print("   ✅ clean")

        if not a.push:
            print("ℹ️  Dry run: nothing pushed (add --push).")
            return
        token = os.environ.get("SHOWCASE_GITHUB_TOKEN") or run("gh", "auth", "token", capture=True).stdout.strip()
        url = f"https://x-access-token:{token}@github.com/{cfg['github']}.git"
        remote = run("git", "ls-remote", url, f"refs/heads/{cfg['branch']}", cwd=work, capture=True, check=False).stdout.split()
        args = ["git", "push", "-q", url, f"HEAD:refs/heads/{cfg['branch']}"]
        if remote:
            old = remote[0]
            ff = run("git", "fetch", "-q", url, cfg["branch"], cwd=work, check=False, capture=True).returncode == 0 and \
                run("git", "merge-base", "--is-ancestor", old, "HEAD", cwd=work, check=False).returncode == 0
            if old == run("git", "rev-parse", "HEAD", cwd=work, capture=True).stdout.strip():
                print("✅ GitHub already up to date"); return
            if not ff:
                if not a.force:
                    sys.exit("❌ GitHub history differs (the .showcase config changed?). Re-run with --force to replace it.")
                args.insert(2, f"--force-with-lease=refs/heads/{cfg['branch']}:{old}")
        r = run(*args, cwd=work, check=False, capture=True)
        if r.returncode != 0:
            sys.exit("❌ push failed: " + r.stderr.replace(token, "***")[-600:])
        print(f"✅ pushed to https://github.com/{cfg['github']}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
