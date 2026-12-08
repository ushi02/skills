#!/usr/bin/env bash
# Send an instruction plus local files to the DeepSeek API; print or save the reply.
#
# usage: ask-deepseek.sh [-m MODEL] [-f FILE]... [-o OUT] [-s SYSTEM] "instruction"
#        ask-deepseek.sh -l            # list models available to your key
#
#   -m  model (default: $DELEGATE_DEEPSEEK_MODEL, else deepseek-flash)
#   -f  file to include; repeatable. PDFs go through pdftotext.
#   -o  write the reply here instead of stdout
#   -s  optional system prompt
#
# The API key comes from $DEEPSEEK_API_KEY, else from the file
# ~/.config/delegate/deepseek_key (keep it chmod 600, never commit it).
# DELEGATE_DEEPSEEK_URL overrides the base URL (default https://api.deepseek.com).
set -euo pipefail

model="${DELEGATE_DEEPSEEK_MODEL:-deepseek-flash}" out="" system="" list=false
files=()
while getopts "m:f:o:s:lh" opt; do
  case "$opt" in
    m) model="$OPTARG" ;;
    f) files+=("$OPTARG") ;;
    o) out="$OPTARG" ;;
    s) system="$OPTARG" ;;
    l) list=true ;;
    *) sed -n '2,15p' "$0"; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
instruction="${1:-}"

key="${DEEPSEEK_API_KEY:-}"
keyfile="$HOME/.config/delegate/deepseek_key"
if [ -z "$key" ] && [ -r "$keyfile" ]; then
  key="$(tr -d '[:space:]' < "$keyfile")"
fi
if [ -z "$key" ]; then
  echo "no API key: set DEEPSEEK_API_KEY or write it to $keyfile" >&2
  exit 2
fi
url="${DELEGATE_DEEPSEEK_URL:-https://api.deepseek.com}"

# Pass the key through a header file so it never shows up in `ps`.
hdr="$(mktemp)"
trap 'rm -f "$hdr"' EXIT
chmod 600 "$hdr"
printf 'Authorization: Bearer %s\nContent-Type: application/json\n' "$key" > "$hdr"

if $list; then
  curl -sS --max-time 30 -H @"$hdr" "$url/models" |
    python3 -I -c 'import json,sys; d=json.load(sys.stdin); [print(m["id"]) for m in d.get("data",[])] or sys.exit(json.dumps(d))'
  exit
fi

if [ -z "$instruction" ]; then
  sed -n '2,15p' "$0" >&2
  exit 2
fi

payload="$(python3 -I - "$model" "$instruction" "$system" ${files[@]+"${files[@]}"} <<'PY'
import json, subprocess, sys
model, instruction, system, *files = sys.argv[1:]
parts = []
for path in files:
    if path.lower().endswith(".pdf"):
        text = subprocess.run(["pdftotext", "-layout", path, "-"],
                              check=True, capture_output=True, text=True).stdout
    else:
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
    parts.append(f"===== FILE: {path} =====\n{text}")
content = instruction if not parts else instruction + "\n\n" + "\n\n".join(parts)
messages = ([{"role": "system", "content": system}] if system else []) + \
           [{"role": "user", "content": content}]
print(json.dumps({"model": model, "messages": messages, "stream": False}))
PY
)"

raw="$(printf '%s' "$payload" | curl -sS --max-time 1800 -H @"$hdr" "$url/chat/completions" -d @-)"

reply="$(printf '%s' "$raw" | python3 -I -c '
import json, sys
data = json.load(sys.stdin)
if "error" in data:
    sys.exit("deepseek error: " + json.dumps(data["error"], ensure_ascii=False))
print(data["choices"][0]["message"]["content"].strip())
')"

if [ -n "$out" ]; then
  printf '%s\n' "$reply" > "$out"
else
  printf '%s\n' "$reply"
fi
