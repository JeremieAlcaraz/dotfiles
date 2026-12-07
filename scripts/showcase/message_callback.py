# git filter-repo --message-callback body: (message) -> message
# Same scrub rules as file contents.
import json, os, re
cfg = json.load(open(os.environ["SHOWCASE_RUNTIME"]))
for p, r in cfg["scrub"]:
    message = re.sub(p.encode(), r.encode(), message)
return message.rstrip(b"\n") + b"\n"
