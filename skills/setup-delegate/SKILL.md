---
name: setup-delegate
description: 建或改 delegate 用的工人名册：查本机有哪些 AI 工具、问额度和每家长短、定派活规矩、试跑命令，写成每个新对话自动加载的设置文件。用于：/setup-delegate、建名册、改名册、加一个模型、set up delegate、add a worker。
---

# 建工人名册

名册是 `delegate` 派活的依据，写进设置文件：

- Claude Code：`~/.claude/rules/delegate.md`（每个新对话整份加载）
- 其他工具：`~/.agents/delegate.md`（delegate 派活前去读）

下文「设置文件」指当前工具对应的那个。名册会一直占每个对话的上下文，所以写得越短越好。

## 步骤

每次只问一个问题，每步开头说「第 N 步，共 5 步」。设置文件已存在时先读它，把里面的内容当默认答案，每步只问要不要改。

1. **查工具。** 读 [../delegate/references/workers.md](../delegate/references/workers.md)，对里面每个命令跑 `command -v`；Ollama 先试 `curl -s --max-time 5 <地址>/api/tags`，连不上就问用户 Ollama 是否在远程服务器上、本机能 ssh 到哪台（主机名），经它再试。DeepSeek 等 API 先看 key 有没有配好（见 workers.md），没有就教用户自己写进 key 文件，不要让他把 key 贴进对话。把找到的工具和 Ollama 模型列给用户，问还有没有清单外在用的；清单外的工具照 workers.md 末尾「加新工人」处理。**完成**：用户确认工具清单。
2. **问额度。** 每家是订阅、API 按量付费、免费（本地），还是没有。能查额度的顺手查（如 `agy usage`）。**完成**：每个工具都知道怎么付钱，没有额度的不进名册。
3. **问长短。** 一家一家问：擅长什么、不适合什么。用户说不上来时，给它和一个用户熟悉的模型派同一个小任务，把两份结果并排给他看再请他说。Ollama 模型多时，只问用户实际想用的两三个。**完成**：每个工人都有一句擅长、一句不适合。
4. **派活规矩。** 问用户有哪些硬规矩，举例启发但不替他定，例如：
   - 未发表数据、他人隐私只派本地模型；
   - 审代码必须换一家；
   - 某家额度紧，只派重要的活；
   - 日英翻译固定用某个模型。
   **完成**：用户说定完了，或者说不要。
5. **试跑、写文件。** 名册里每条命令用一个小任务（如「用一句话回答 2 的 10 次方是多少」）试跑一次，跑不通的照 `--help` 改到能跑。整份名册给用户看，他点头后整份覆盖写进设置文件。**完成**：每条命令都试跑通过，文件已写好；告诉用户路径，以及从下一个新对话起生效。

## 设置文件的样子

```markdown
# delegate 工人名册。派活照此挑人；删掉一行就不再派给它。重跑 /setup-delegate 更新。
# $BRIEF 是任务说明文件，$OUT 是报告文件；命令都接 </dev/null。

| 工人 | 付费 | 擅长 | 不适合 | 只读命令 | 动手命令 |
|---|---|---|---|---|---|
| Codex <模型> | 订阅 | <擅长> | <不适合> | `codex exec -s read-only --ignore-rules -C <目录> -o "$OUT" "$(cat "$BRIEF")" </dev/null` | `codex exec -s workspace-write -C <worktree> -o "$OUT" "$(cat "$BRIEF")" </dev/null` |
| DeepSeek <模型> | API | <擅长> | 读代码库、动手 | `<delegate 目录>/scripts/ask-deepseek.sh -m <模型> -f <文件> -o "$OUT" "$(cat "$BRIEF")"` | — |
| Ollama <模型> | 免费 | <擅长> | 读代码库、动手、最新消息 | `DELEGATE_OLLAMA_URL=<地址> DELEGATE_OLLAMA_SSH=<ssh 主机名，可省> <delegate 目录>/scripts/ask-ollama.sh -m <模型> -f <文件> -o "$OUT" "$(cat "$BRIEF")"` | — |

派活规矩：
- <用户定的规矩，一条一行>
```

Ollama、DeepSeek 行的 `<delegate 目录>` 写成 delegate skill 实际安装位置的绝对路径。
