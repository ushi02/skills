# ushi02 / skills

我自己日常学习和开发用的 agent skills。Claude Code、Codex 等支持 Agent Skills 的工具都能用。

*My personal agent skills for study and development workflows (docs in Chinese).*

## Skills

| Skill | 干什么 |
|---|---|
| [`delegate`](skills/delegate/SKILL.md) | 让 Claude 当工头，把活外包给本机的其他 AI（Codex、Antigravity、本地或远程 Ollama、DeepSeek API），省 Claude 的 token。审代码换一家、读论文做笔记、翻译、出题、并行写代码。 |
| [`setup-delegate`](skills/setup-delegate/SKILL.md) | 问答式建一份「工人名册」：查本机工具、问额度和长短、定规矩、试跑命令，写进每个对话自动加载的设置文件。手动调用：`/setup-delegate`。 |

## 安装

```bash
npx skills@latest add ushi02/skills -g
```

或者在 Claude Code 里作为插件安装：

```
/plugin marketplace add ushi02/skills
/plugin install ushi-skills@ushi02
```

装好后先跑一次 `/setup-delegate` 建名册。

## 维护

```bash
git config core.hooksPath .githooks   # 提交前自动跑检查
./scripts/link-skills.sh              # 把仓库里的 skill 软链到 ~/.claude/skills 和 ~/.agents/skills
python3 scripts/check.py              # 检查结构、登记、链接和隐私泄露
```

新加 skill：在 `skills/<名字>/` 下放 `SKILL.md` 和 `agents/openai.yaml`，登记到 `.claude-plugin/plugin.json` 和本 README。

## 致谢

`delegate` 的思路参考了 [nagi-studio/skills](https://github.com/nagi-studio/skills) 的 `team` / `setup-team`（MIT）。

## License

MIT
