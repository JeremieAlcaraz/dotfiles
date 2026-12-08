# git filter-repo --commit-callback body: (commit, metadata)
# Public identity on every commit, and overlay files (README, LICENSE…) added at the root.
import json, os
cfg = json.load(open(os.environ["SHOWCASE_RUNTIME"]))
name, email = cfg["author_name"].encode(), cfg["author_email"].encode()
commit.author_name = commit.committer_name = name
commit.author_email = commit.committer_email = email
def add_overlay():
    for path, (sha, mode) in cfg["overlay"].items():
        commit.file_changes.append(FileChange(b"M", path.encode(), sha.encode(), mode.encode()))
sub = cfg.get("subdirectory")
if sub:
    # file_info_callback only sees modifications: map deletions here (inside the folder: strip
    # the prefix, outside: drop), so the commit keeps only changes to the published folder.
    pre, kept = (sub + "/").encode(), []
    for fc in commit.file_changes:
        if fc.type == b"D":
            if not fc.filename.startswith(pre):
                continue
            fc.filename = fc.filename[len(pre):]
            if fc.filename.decode("utf-8", "surrogateescape") in cfg["overlay"]:
                continue
        kept.append(fc)
    commit.file_changes = kept
    # Most commits of the big repo don't touch the folder and get pruned: put the overlay
    # in the first commit that keeps a file, so no empty root commit is published.
    done = os.environ["SHOWCASE_RUNTIME"] + ".overlay-done"
    if commit.file_changes and not os.path.exists(done):
        add_overlay(); open(done, "w").close()
elif not commit.parents:
    add_overlay()
