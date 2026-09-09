# Multi-Agent Setup Guide

## Overview

This project uses multiple AI agents to accelerate development:

| Agent | Model | Use Case |
|-------|-------|----------|
| Claude Code (Opus 5) | claude-opus-5 | Architecture, debugging, complex logic |
| Claude Code (Sonnet) | claude-sonnet-5 | General coding, refactoring |
| OpenCode (DeepSeek V4 Pro) | deepseek-reasoner | Fast code generation |
| OpenCode (Gemini 3.8 Flash) | gemini-3.8-flash | UI components, patterns |
| Codex (GPT 5.6) | gpt-5.6-luna | Code review, optimization |
| Z.AI (GLM 5.3 Flash) | glm-5.3-flash | Documentation, comments |

---

## Step 1: Get API Keys

### DeepSeek (for OpenCode)
1. Go to https://platform.deepseek.com
2. Sign up / Login
3. Navigate to "API Keys"
4. Create new key
5. Copy key

### Google Gemini (for OpenCode)
1. Go to https://aistudio.google.com/apikey
2. Click "Create API Key"
3. Copy key

### Anthropic Claude (for OpenCode - optional backup)
1. Go to https://console.anthropic.com
2. Navigate to "API Keys"
3. Create new key
4. Copy key

### Zhipu AI / GLM (for Z.AI CLI)
1. Go to https://open.bigmodel.cn
2. Sign up / Login
3. Navigate to "API Keys" (API 密钥)
4. Create new key
5. Copy key

### OpenAI (for Codex - already installed)
1. Go to https://platform.openai.com/api-keys
2. Create new key
3. Copy key

---

## Step 2: Set Environment Variables

### Windows (PowerShell - Persistent)
```powershell
# DeepSeek
[Environment]::SetEnvironmentVariable("DEEPSEEK_API_KEY", "your-key-here", "User")

# Gemini
[Environment]::SetEnvironmentVariable("GEMINI_API_KEY", "your-key-here", "User")

# Anthropic (optional)
[Environment]::SetEnvironmentVariable("ANTHROPIC_API_KEY", "your-key-here", "User")

# Zhipu AI / GLM
[Environment]::SetEnvironmentVariable("GLM_API_KEY", "your-key-here", "User")

# OpenAI (for Codex)
[Environment]::SetEnvironmentVariable("OPENAI_API_KEY", "your-key-here", "User")
```

### Windows (CMD - Persistent)
```cmd
setx DEEPSEEK_API_KEY "your-key-here"
setx GEMINI_API_KEY "your-key-here"
setx ANTHROPIC_API_KEY "your-key-here"
setx GLM_API_KEY "your-key-here"
setx OPENAI_API_KEY "your-key-here"
```

### Restart Terminal
After setting env vars, **restart your terminal** for changes to take effect.

---

## Step 3: Verify CLI Tools

### OpenCode
```bash
opencode --version
# Should output: 1.18.30

opencode providers
# Should list configured providers
```

### Z.AI CLI
```bash
zai --version
# Should output: 0.3.5

zai --help
# Should show usage info
```

### Codex (OpenAI)
```bash
codex --version
# Should output version
```

---

## Step 4: Test Each Agent

### Test DeepSeek via OpenCode
```bash
cd D:\workspace\spotube-harmonyos
opencode --provider deepseek --model deepseek-reasoner
# Ask: "Read docs/TASKS.md and summarize Task 6.1"
```

### Test Gemini via OpenCode
```bash
opencode --provider gemini --model gemini-3.8-flash
# Ask: "What's in CLAUDE.md?"
```

### Test GLM via Z.AI
```bash
cd D:\workspace\spotube-harmonyos
zai
# Ask: "Read docs/PROGRESS.md and list next actions"
```

### Test Codex
```bash
cd D:\workspace\spotube-harmonyos
codex
# Ask: "Review the codebase structure"
```

---

## Step 5: Install DevEco Studio

1. Download from: https://developer.huawei.com/consumer/en/deveco-studio/
2. Install (requires ~2GB disk space)
3. Launch DevEco Studio
4. Open project: `D:\workspace\spotube-harmonyos`
5. Sync SDK:
   - File → Settings → SDK Manager
   - Install HarmonyOS API 24 SDK
6. If `compatibleSdkVersion: "24"` errors, change to `"6.0.0(24)"`

---

## Step 6: Register Spotify App

1. Go to https://developer.spotify.com/dashboard
2. Click "Create App"
3. Fill in:
   - App name: SpotTube HarmonyOS (or any name)
   - App description: HarmonyOS port of SpotTube
   - Redirect URIs: `spotube://auth` (important!)
4. Accept terms → Create
5. Copy Client ID
6. Edit `entry/src/main/ets/services/SpotifyAuthService.ets` line 24:
   ```typescript
   export const SPOTIFY_CLIENT_ID = 'your-client-id-here';
   ```

---

## Step 7: Agent Workflow

### Recommended Agent Assignment

| Task Type | Best Agent | Command |
|-----------|-----------|---------|
| Architecture decisions | Claude Code (Opus 5) | Already running |
| Complex debugging | Claude Code (Opus 5) | Already running |
| Detail pages (6.1-6.3) | DeepSeek V4 Pro | `opencode --provider deepseek` |
| UI components | Gemini 3.8 Flash | `opencode --provider gemini` |
| Pagination (7.1-7.2) | DeepSeek Flash | `opencode --provider deepseek` |
| Code review (7.3) | Codex | `codex` |
| Documentation | GLM 5.3 Flash | `zai` |
| Quick fixes | DeepSeek Flash | `opencode --provider deepseek` |

### Parallel Execution

You can run multiple agents simultaneously:

```bash
# Terminal 1: Claude Code (architecture)
cd D:\workspace\spotube-harmonyos
# Already running in this terminal

# Terminal 2: DeepSeek (Album Page - Task 6.1)
cd D:\workspace\spotube-harmonyos
opencode --provider deepseek --model deepseek-reasoner
> Read docs/TASKS.md Task 6.1. Implement AlbumPage.ets

# Terminal 3: Gemini (Artist Page - Task 6.2)
cd D:\workspace\spotube-harmonyos
opencode --provider gemini --model gemini-3.8-flash
> Read docs/TASKS.md Task 6.2. Implement ArtistPage.ets

# Terminal 4: DeepSeek (API Pagination - Task 7.1)
cd D:\workspace\spotube-harmonyos
opencode --provider deepseek --model deepseek-chat
> Read docs/TASKS.md Task 7.1. Add pagination support to SpotifyApiService
```

---

## Step 8: Commit Progress

After each agent completes a task:

```bash
cd D:\workspace\spotube-harmonyos
git add -A
git status
git commit -m "feat: [task description]"
git push origin main
```

Update `docs/PROGRESS.md` with completion status.

---

## Troubleshooting

### OpenCode: "Provider not found"
- Check `.opencode/config.jsonc` exists
- Verify API key is set in environment
- Restart terminal after setting env vars

### Z.AI: "Authentication failed"
- Verify GLM_API_KEY is set
- Check key is valid at https://open.bigmodel.cn

### DeepSeek: "Rate limit exceeded"
- Wait 1 minute between requests
- Consider upgrading plan

### Gemini: "Quota exceeded"
- Free tier: 60 requests/minute
- Wait or upgrade

### DevEco: "compatibleSdkVersion error"
- Change `"24"` to `"6.0.0(24)"` in build-profile.json5:10

### Spotify: "Invalid redirect URI"
- Ensure redirect URI is exactly: `spotube://auth`
- No trailing slash

---

## Quick Reference

### File Locations
```
D:\workspace\spotube-harmonyos\
├── CLAUDE.md                    # Technical context (all agents)
├── docs/
│   ├── TASKS.md                 # Task assignments
│   ├── PROGRESS.md              # Progress tracker
│   ├── DECISIONS.md             # Architecture decisions
│   └── ISSUES.md                # Known issues
├── .opencode/
│   └── config.jsonc             # OpenCode config
├── .zai/
│   └── config.json              # Z.AI config
└── .gitignore                   # Git ignore rules
```

### Environment Variables
```bash
DEEPSEEK_API_KEY=sk-...
GEMINI_API_KEY=AI...
ANTHROPIC_API_KEY=sk-ant-...
GLM_API_KEY=...
OPENAI_API_KEY=sk-...
```

### Agent Commands
```bash
# Claude Code (Opus 5) - already running
# Just type your request

# DeepSeek
opencode --provider deepseek --model deepseek-reasoner

# Gemini
opencode --provider gemini --model gemini-3.8-flash

# Codex
codex

# Z.AI
zai
```

---

## Next Steps

1. ✅ Fill in all API keys (Step 1-2)
2. ✅ Verify CLI tools (Step 3)
3. ✅ Test each agent (Step 4)
4. ⏳ Install DevEco Studio (Step 5)
5. ⏳ Register Spotify app (Step 6)
6. ⏳ Start parallel agent workflow (Step 7)
7. ⏳ Commit and track progress (Step 8)

Good luck! 🚀
