#!/usr/bin/env bash
# Send an instruction plus local files to an Ollama model; print or save the reply.
#
# usage: ask-ollama.sh -m MODEL [-f FILE]... [-o OUT] [-t] [-c NUM_CTX] "instruction"
#        ask-ollama.sh -m MODEL -T SRC:DST -f FILE... [-o OUT]
#
#   -m  model name (see: curl $DELEGATE_OLLAMA_URL/api/tags)
#   -f  file to include; repeatable. PDFs go through pdftotext.
#   -o  write the reply here instead of stdout
#   -t  enable thinking mode
#   -c  context length (default 32768)
#   -T  translation mode for PLaMo-style translate models, e.g. -T Chinese:Japanese.
#       Sends the files' text in the model's raw format; no instruction needed.
#
# env:
#   DELEGATE_OLLAMA_URL  Ollama base URL (default http://localhost:11434)
#   DELEGATE_OLLAMA_SSH  optional ssh host to hop through when the URL is only
#                        reachable from there
set -euo pipefail

model="" out="" think=false ctx=32768 trans=""
files=()
while getopts "m:f:o:tc:T:h" opt; do
  case "$opt" in
    m) model="$OPTARG" ;;
    f) files+=("$OPTARG") ;;
    o) out="$OPTARG" ;;
    t) think=true ;;
    c) ctx="$OPTARG" ;;
    T) trans="$OPTARG" ;;
    *) sed -n '2,21p' "$0"; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
instruction="${1:-}"

if [ -z "$model" ] || { [ -z "$instruction" ] && [ -z "$trans" ]; }; then
  sed -n '2,21p' "$0" >&2
  exit 2
fi

url="${DELEGATE_OLLAMA_URL:-http://localhost:11434}"

payload="$(python3 -I - "$model" "$instruction" "$think" "$ctx" "$trans" ${files[@]+"${files[@]}"} <<'PY'
import json, subprocess, sys
model, instruction, think, ctx, trans, *files = sys.argv[1:]
parts = []
for path in files:
    if path.lower().endswith(".pdf"):
        text = subprocess.run(["pdftotext", "-layout", path, "-"],
                              check=True, capture_output=True, text=True).stdout
    else:
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
    parts.append((path, text))
if trans:
    src, dst = trans.split(":", 1)
    body = "\n\n".join(t.strip() for _, t in parts)
    print(json.dumps({
        "model": model,
        "prompt": f"<|plamo:op|>dataset\ntranslation\n<|plamo:op|>input lang={src}\n"
                  f"{body}\n<|plamo:op|>output lang={dst}\n",
        "raw": True,
        "stream": False,
        "options": {"num_ctx": int(ctx), "stop": ["<|plamo:op|>"]},
    }))
    sys.exit()
joined = "\n\n".join(f"===== FILE: {p} =====\n{t}" for p, t in parts)
prompt = instruction if not parts else instruction + "\n\n" + joined
print(json.dumps({
    "model": model,
    "prompt": prompt,
    "stream": False,
    "think": think == "true",
    "options": {"num_ctx": int(ctx)},
}))
PY
)"

if [ -n "${DELEGATE_OLLAMA_SSH:-}" ]; then
  raw="$(printf '%s' "$payload" | ssh "$DELEGATE_OLLAMA_SSH" "curl -sS --max-time 1800 '$url/api/generate' -d @-")"
else
  raw="$(printf '%s' "$payload" | curl -sS --max-time 1800 "$url/api/generate" -d @-)"
fi

reply="$(printf '%s' "$raw" | python3 -I -c '
import json, sys
data = json.load(sys.stdin)
if "error" in data:
    sys.exit("ollama error: " + data["error"])
print(data["response"].strip())
')"

if [ -n "$out" ]; then
  printf '%s\n' "$reply" > "$out"
else
  printf '%s\n' "$reply"
fi
