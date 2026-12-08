# git filter-repo --file-info-callback body.
# Signature: (filename, mode, blob_id, value) -> (filename, mode, blob_id)
# Keeps only allowlisted paths, swaps overlay files, scrubs text, prunes the Dotbot map.
# With "subdirectory" set, only that folder is kept and becomes the new root.
if "cfg" not in value.data:
    import json, os, re
    cfg = json.load(open(os.environ["SHOWCASE_RUNTIME"]))
    value.data["cfg"] = cfg
    value.data["rules"] = [(re.compile(p.encode()), r.encode()) for p, r in cfg["scrub"]]
    value.data["drop"] = [re.compile(p) for p in cfg["drop_patterns"]]
    value.data["unpublished"] = [re.compile(p.encode()) for p in cfg.get("content_filter_patterns", [])]

    def allowed(path):
        if any(r.search(path) for r in value.data["drop"]):
            return False
        if any(path == x or path.startswith(x + "/") for x in cfg["exclude"]):
            return False
        return any(path == x or path.startswith(x + "/") for x in cfg["include"])
    value.data["allowed"] = allowed

    def scrub(data):
        for pat, rep in value.data["rules"]:
            data = pat.sub(rep, data)
        return data
    value.data["scrub"] = scrub

    def prune_dotbot(text):
        # Keep "    ~/target: source" entries (and their indented options) only if source is published.
        out, lines, i = [], text.split("\n"), 0
        while i < len(lines):
            line = lines[i]
            m = re.match(r'^    ("?~[^:]*"?):\s*(\S.*)?$', line)
            if m:
                block, j = [line], i + 1
                while j < len(lines) and lines[j].startswith("      "):
                    block.append(lines[j]); j += 1
                src = (m.group(2) or "").strip()
                if not src:
                    for b in block[1:]:
                        pm = re.match(r"^\s+path:\s*(\S+)", b)
                        if pm:
                            src = pm.group(1)
                if src and not src.startswith("~") and allowed(src):
                    out += block
                i = j
                continue
            out.append(line); i += 1
        text = "\n".join(out)
        return re.sub(r"\n- shell:\n(?: {4,}.*\n?)*", "\n", text)
    value.data["prune_dotbot"] = prune_dotbot

cfg = value.data["cfg"]
path = filename.decode("utf-8", "surrogateescape")
sub = cfg.get("subdirectory")
if sub:
    if not path.startswith(sub + "/"):
        return (None, mode, blob_id)
    path = path[len(sub) + 1:]
    filename = path.encode("utf-8", "surrogateescape")

if path in cfg["overlay"]:          # replaced by the overlay version added in the root commit
    return (None, mode, blob_id)
if not value.data["allowed"](path):
    return (None, mode, blob_id)
if mode == b"160000":                      # submodule pointer: never published
    return (None, mode, blob_id)
if blob_id is None:                        # deletion: keep as is
    return (filename, mode, blob_id)

data = value.get_contents_by_identifier(blob_id)
if data is None or value.is_binary(data):
    return (filename, mode, blob_id)
if any(path.startswith(x + "/") for x in cfg.get("content_filter_paths", [])) and \
        any(r.search(data) for r in value.data["unpublished"]):
    return (None, mode, blob_id)            # draft or archived content version: never published
new = value.data["scrub"](data)
if path in cfg["dotbot_files"]:
    new = value.data["prune_dotbot"](new.decode("utf-8", "surrogateescape")).encode("utf-8", "surrogateescape")
if new != data:
    blob_id = value.insert_file_with_contents(new)
return (filename, mode, blob_id)
