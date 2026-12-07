# git filter-repo --commit-callback body: (commit, metadata)
# Public identity on every commit, and overlay files (README, LICENSE…) added at the root.
import json, os
cfg = json.load(open(os.environ["SHOWCASE_RUNTIME"]))
name, email = cfg["author_name"].encode(), cfg["author_email"].encode()
commit.author_name = commit.committer_name = name
commit.author_email = commit.committer_email = email
if not commit.parents:
    for path, (sha, mode) in cfg["overlay"].items():
        commit.file_changes.append(FileChange(b"M", path.encode(), sha.encode(), mode.encode()))
