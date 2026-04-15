# ClawAI 开发计划

> 基于 `prod.md` 的产品定位：**OS-aware AI Assistant** —— 一个懂 Linux/macOS/FreeBSD 内核、网络栈与工具链的本地 AI 助手。
> 核心目标不是赚钱，而是**影响力**：做出"一看就想转发"的系统级 AI 体验。

---

## 0. 项目代号与定位

- **代号**：`ClawAI`（备选 `AgentGate (System Mode)`）
- **一句话定位**：Local-first, OS-aware AI assistant that reads real system data and explains it like a senior Unix engineer.
- **目标用户**：
  - 主：系统工程师 / SRE / 网络工程师 / 安全研究员（懂行的人，会传播）
  - 次：想理解自己机器的开发者和高级用户
- **不做什么**：通用聊天、代码补全、shell 命令翻译器（这些已经卷烂了）

---

## 1. 北极星指标

只追一个指标：

> **首屏 Demo 视频在 X/Twitter 上的转发数**

一切工程决策都服务于"这个 Demo 录出来好不好看、能不能 viral"。
任何不影响这个指标的功能 → **砍**。

---

## 2. MVP 范围（v0.1，2 周内可演示）

### 必做（3 个能力，绝对不加第 4 个）

| # | 能力 | 输入 | 输出 | Demo 命令 |
|---|---|---|---|---|
| 1 | **Explain** | `lsof -i :443` 的原始输出 | 进程、用途、是否异常 | "为什么 443 端口被这个进程占着？" |
| 2 | **Diagnose** | 用户描述（"网络慢"） | 自动跑 `ping/route/netstat/tcpdump`，给原因 + 风险评分 | "我的 wireguard 抖动" |
| 3 | **Suggest** | 上一步诊断结果 | 给出 `sysctl` / `pf` / `route` 建议命令，**绝不直接执行** | 输出建议 + 复制按钮 |

### 不做（v0.1 红线）

- ❌ 自动执行系统命令（只 suggest，不 act）
- ❌ 云端模型 fallback（本地优先是核心叙事）
- ❌ Linux 支持（先 macOS，单平台 demo 先打透）
- ❌ Web 版 / 浏览器插件
- ❌ 多用户 / 账号 / 云同步
- ❌ 自训模型 / 微调

---

## 3. 技术架构

```
┌─────────────────────────────────────────┐
│  Host App (macOS, SwiftUI 菜单栏 + 主窗口) │
└─────────────────────────────────────────┘
                  ↓
┌─────────────────────────────────────────┐
│  System Collector Layer (Swift)          │
│   ├─ EndpointSecurity (进程/文件事件)     │
│   ├─ proc_pidinfo / sysctl              │
│   ├─ Shell exec wrapper (lsof/netstat)  │
│   └─ pcap (可选，后期)                    │
└─────────────────────────────────────────┘
                  ↓
┌─────────────────────────────────────────┐
│  Normalizer (Swift, 把异构输出 → JSON)    │
└─────────────────────────────────────────┘
                  ↓
┌─────────────────────────────────────────┐
│  Prompt Builder + Context Packer         │
└─────────────────────────────────────────┘
                  ↓
┌─────────────────────────────────────────┐
│  Local LLM via MLX (Qwen2.5-7B / Llama)  │
└─────────────────────────────────────────┘
                  ↓
┌─────────────────────────────────────────┐
│  Renderer: Markdown + 风险评分 + 命令卡片 │
└─────────────────────────────────────────┘
```

### 模块拆分（仓库目录建议）

```
haizhu/
├── ClawAI.xcodeproj/
├── Sources/
│   ├── App/                  # SwiftUI 入口、菜单栏、主窗口
│   ├── Collector/            # System Collector Layer
│   │   ├── ESClient.swift    # EndpointSecurity 封装
│   │   ├── ProcInfo.swift    # proc_pidinfo / sysctl
│   │   └── ShellRunner.swift # 安全 exec lsof/netstat/ping
│   ├── Normalizer/           # 异构 → JSON schema
│   │   ├── Schemas/          # JSON schema 定义
│   │   └── Parsers/          # lsof/netstat/ps 各自的 parser
│   ├── LLM/                  # MLX 调用 + Prompt 模板
│   │   ├── MLXRunner.swift
│   │   ├── Prompts/          # explain.md / diagnose.md / suggest.md
│   │   └── RiskScorer.swift
│   ├── UI/                   # SwiftUI 组件
│   └── Shared/               # 工具、日志、配置
├── Tests/
├── prod.md
└── DEVPLAN.md
```

---

## 4. JSON Schema 草案（Normalizer 输出）

LLM 不直接吃原始 shell 输出，必须先 normalize：

```json
{
  "snapshot_id": "uuid",
  "timestamp": "2026-04-15T12:00:00Z",
  "host": {
    "os": "macOS 15.4",
    "uptime_sec": 12345,
    "load_avg": [1.2, 1.0, 0.8]
  },
  "processes": [
    {
      "pid": 1234,
      "name": "WireGuard",
      "user": "root",
      "cpu_pct": 1.2,
      "rss_mb": 32,
      "open_ports": [{ "proto": "udp", "port": 51820 }]
    }
  ],
  "network": {
    "interfaces": [...],
    "connections": [...],
    "routes": [...]
  },
  "anomalies": [
    { "kind": "high_cpu", "ref": "pid:1234", "score": 0.7 }
  ],
  "raw_excerpts": {
    "lsof": "...(截断到 N 行)..."
  }
}
```

`raw_excerpts` 是为了让 LLM 能在解释中引用原文，但又不会爆 context。

---

## 5. Prompt 模板策略

System prompt 统一：

> You are a senior Unix systems engineer with 20+ years of experience in BSD, Linux and macOS internals, networking (TCP/IP, WireGuard, pf/iptables), and security. You read structured system snapshots and explain them in plain English with concrete next steps. You never invent processes or ports that aren't in the snapshot.

针对三个能力分别准备 user prompt 模板：
- `Prompts/explain.md` —— 输入 normalized snapshot + 用户提问，输出解释
- `Prompts/diagnose.md` —— 输入症状描述，先选择要采集的数据，再分析
- `Prompts/suggest.md` —— 输入诊断结论，输出命令卡片（含风险等级）

风险评分由 LLM 输出 0–1 + 一个 `risk_reason` 字段，UI 用红/黄/绿三色渲染。

---

## 6. 里程碑

### Phase 0 — 骨架（Day 1–2）
- [ ] 初始化 Xcode 项目（macOS App，SwiftUI，最低 macOS 14）
- [ ] Git 仓库初始化，落盘 `DEVPLAN.md`、`README.md`
- [ ] 集成 MLX Swift，跑通 Qwen2.5-7B-Instruct 4bit 的"hello world"
- [ ] 主窗口 + 菜单栏图标 + 一个输入框 + 一个输出区

**交付**：能在窗口里和本地模型聊天（无系统能力）。

### Phase 1 — Explain（Day 3–5）
- [ ] `ShellRunner` 封装：白名单命令 + 超时 + 输出截断
- [ ] `lsof` / `ps` / `netstat` parser → JSON
- [ ] `Prompts/explain.md` 第一版
- [ ] UI：粘贴命令输出 → "Explain this" → 流式显示
- [ ] 录第一段 30 秒 demo 视频

**交付**：一段可发推的视频 —— 粘贴 `lsof -i :443`，AI 解释每一行。

### Phase 2 — Diagnose（Day 6–9）
- [ ] System Collector 自动采集 snapshot（ps + netstat + route + uptime + 最近 ES 事件）
- [ ] `Prompts/diagnose.md`：让模型根据症状选择要看哪些数据
- [ ] `RiskScorer`：把 LLM 输出的风险等级渲染成色块
- [ ] UI：预设症状按钮（"网络慢" / "ssh 掉线" / "wireguard 抖动"）
- [ ] 录第二段 demo —— "我 wireguard 一直断" → AI 自动诊断

**交付**：一键诊断常见网络问题。

### Phase 3 — Suggest（Day 10–12）
- [ ] `Prompts/suggest.md`：输出结构化命令卡片（命令 + 解释 + 风险 + 回滚方式）
- [ ] UI：命令卡片组件，**只允许复制，不允许执行**
- [ ] 加 disclaimer：每次显示前提醒用户 review
- [ ] 录第三段 demo —— 完整闭环：诊断 → 建议 → 用户复制粘贴

**交付**：完整 v0.1，可以发布 landing page。

### Phase 4 — 打磨与发布（Day 13–14）
- [ ] 性能：首 token < 2s，整体响应 < 10s
- [ ] 错误处理：模型加载失败 / 命令权限不足 / context 超限
- [ ] 打包 .app + 签名（开发者签名即可，不上架）
- [ ] Landing page（一个 HTML 单页 + 三段 demo 视频）
- [ ] 第一条推文 + 工程日志博客

**交付**：可下载、可演示、可传播。

---

## 7. 影响力配套（与工程并行）

> 这部分不是"做完产品再说"，是**和工程同步推进**。否则发布日没东西可发。

| Day | 内容平台 | 内容 |
|---|---|---|
| 2 | X | "I'm building an OS-aware AI assistant. Day 1." + 截图 |
| 5 | X | Phase 1 demo 视频（Explain `lsof`） |
| 7 | Blog | "Why LLMs fail at system debugging" |
| 9 | X | Phase 2 demo 视频（Diagnose wireguard） |
| 12 | X | Phase 3 demo 视频（完整闭环） |
| 14 | X + HN | v0.1 发布帖 + Show HN |

---

## 8. 风险与规避

| 风险 | 影响 | 规避 |
|---|---|---|
| MLX 7B 模型在系统分析上幻觉太多 | demo 翻车 | Prompt 强约束 + JSON schema 输入 + "never invent" 指令 + 人工审 100 条样例 |
| EndpointSecurity 需要 entitlement / 系统扩展 | 普通用户装不上 | v0.1 不依赖 ES，先用 shell wrapper，ES 放 v0.2 |
| 模型加载慢（首次 30s+） | 用户流失 | 启动时后台预热 + 进度条 + "warming up" 文案 |
| Shell 命令权限不足（如 tcpdump 需 sudo） | 功能残缺 | 明确标注哪些需要权限 + 提供 helper tool 引导 |
| 演示视频不好看 | 影响力归零 | Phase 1 结束就开始录，迭代 5+ 个版本 |

---

## 9. 决策记录（待用户确认）

下列事项需要在动工前确认或在 Phase 0 内决定：

1. **模型选型**：Qwen2.5-7B-Instruct vs Llama-3.1-8B vs Mistral-Nemo —— 建议先用 Qwen2.5-7B 4bit（中英文都强，MLX 社区已验证）
2. **最低系统版本**：macOS 14 还是 15？（MLX 性能在 15 上更好）
3. **签名与分发**：开发者 ID 签名 + DMG 分发，还是先无签名 zip？
4. **UI 风格**：菜单栏常驻 + 弹出窗口（Raycast 风），还是独立主窗口？建议前者，更"可传播"
5. **是否开源**：开源会显著放大影响力，但需要决定 license（建议 Apache-2.0）

---

## 10. 下一步（如果用户 say go）

按 Phase 0 立刻执行：
1. 初始化 Xcode 项目结构
2. 落盘 `Sources/` 骨架 + 占位文件
3. 写 `Prompts/explain.md` 第一版
4. 跑通 MLX 推理 hello world

---

> 🔥 **核心原则**：不做一个很强的工具，做一个别人一看就想转发的体验。
