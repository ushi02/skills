# 工人清单与无头命令

2026-12 在 macOS 上试跑过。参数会随版本变：第一次用某个工具先跑 `<命令> --help` 对一遍。

通用约定：

- 每条命令结尾接 `</dev/null`，否则有的工具会等键盘输入卡住。
- `$BRIEF` 是任务说明文件，`$OUT` 是报告文件，都放在工作目录外的临时目录。
- macOS 没有 `timeout` 命令，别用；要限时用工具自带的参数。

## Codex CLI（`codex`）

会自己读文件。只读靠系统沙箱，最可靠。

```bash
# 只读：审代码、查资料、第二意见
codex exec -s read-only --ignore-rules -C <目录> -o "$OUT" "$(cat "$BRIEF")" </dev/null > "$OUT.log" 2>&1
# 动手：在 worktree 里改代码
codex exec -s workspace-write -C <worktree> -o "$OUT" "$(cat "$BRIEF")" </dev/null > "$OUT.log" 2>&1
```

- 一定写 `-s`：本机配置可能把默认改成可写。
- 不在 git 仓库里跑时加 `--skip-git-repo-check`。
- 选模型用 `-m`，不写用 `~/.codex/config.toml` 里的默认值。
- `-o` 只写最后一条回复，过程在 `$OUT.log`。

## Antigravity CLI（`agy`）

会自己读文件，能用 Gemini 模型。`agy models` 列模型，`agy usage` 看剩余额度。

```bash
# 只读：在 git 仓库里跑，跑完查 git status
cd <目录> && agy --sandbox --model <模型> -p "$(cat "$BRIEF")" </dev/null > "$OUT" 2>"$OUT.log"
# 动手：在 worktree 里
cd <worktree> && agy --mode accept-edits --model <模型> -p "$(cat "$BRIEF")" </dev/null > "$OUT" 2>"$OUT.log"
```

- `-p` 必须放最后，紧跟任务文本；放前面会把下一个参数当任务。
- **不要用 `--mode plan` 跑只读活**：无头下它只写一份计划然后等批准，不回答问题。
- `--sandbox` 只限制终端命令，不拦它自己的写文件工具，所以只读活靠说明里写「不要创建或修改任何文件」加事后 `git status` 兜底。
- 输出走标准输出，没有 `-o`。

## Ollama（本地或实验室服务器上的模型）

不会读文件、不会动手，只做文字活。免费，材料不出本地/实验室网络。用本 skill 的脚本调用：

```bash
scripts/ask-ollama.sh -m <模型> -f paper.pdf -f notes.md -o "$OUT" "$(cat "$BRIEF")"
```

- `-f` 可以重复：脚本在本机读文件（PDF 用 `pdftotext` 转文字）后直接发给模型，**你不用读这些文件**，这是省 token 的关键。
- 地址从环境变量读：`DELEGATE_OLLAMA_URL`（默认 `http://localhost:11434`）；本机连不到、要经跳板机时设 `DELEGATE_OLLAMA_SSH=<ssh 主机名>`。名册里会写好这两个值，调用时放在命令前面。
- `-t` 打开思考模式（慢，适合推理题）；`-c <数字>` 调上下文长度，默认 32768。
- 专用翻译模型（如 PLaMo translate）不认指令，会把指令一起翻译。用翻译模式：`ask-ollama.sh -m <模型> -T Chinese:Japanese -f 原文.md -o "$OUT"`，不需要说明。
- `curl <地址>/api/tags` 列出可用模型。

## 加新工人

用户提到清单外的工具：跑它的 `--help`，找出三样东西——无头参数、只读参数、允许改文件的参数——试跑一个小任务，跑通了再写进名册（`/setup-delegate`）。
