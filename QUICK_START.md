# Quick Start - Multi-Agent Workflow

## Cấu hình đã sẵn sàng

**File:** `opencode.json` chứa 7 models:

| Model ID | Tên hiển thị | Context | Dùng cho |
|----------|--------------|---------|----------|
| `xviro/claude-opus-5` | Claude Opus 5 | 200K | Architecture, complex logic |
| `xviro/gpt-5.6-luna` | Codex GPT 5.6 Luna | 128K | Code review, optimization |
| `gc/grok-4.6` | Grok 4.6 | 128K | Alternative reasoning |
| `antigravity/gemini-3.8-flash-tiered` | Gemini 3.8 Flash | 1M | UI components, large context |
| `tokenrouterfree/z-ai/glm-5.3-free` | GLM 5.3 Free | 128K | Documentation |
| `xkiroreal/deepseek/deepseek-v4-flash` | DeepSeek V4 Flash | 64K | Fast iteration |
| `xkiroreal/deepseek/deepseek-v4-pro` | DeepSeek V4 Pro | 64K | Code generation (default) |

## Sử dụng OpenCode

### 1. Khởi động với model mặc định (DeepSeek V4 Pro):
```bash
cd D:\workspace\spotube-harmonyos
opencode
```

### 2. Chuyển đổi model trong session:
Gõ lệnh:
```
/model
```
Sẽ hiện popup với 7 models để chọn.

### 3. Khởi động với model cụ thể:
```bash
opencode --model "custom-router/xviro/claude-opus-5"
opencode --model "custom-router/xviro/gpt-5.6-luna"
opencode --model "custom-router/gc/grok-4.6"
opencode --model "custom-router/antigravity/gemini-3.8-flash-tiered"
opencode --model "custom-router/tokenrouterfree/z-ai/glm-5.3-free"
opencode --model "custom-router/xkiroreal/deepseek/deepseek-v4-flash"
opencode --model "custom-router/xkiroreal/deepseek/deepseek-v4-pro"
```

### 4. Ví dụ sử dụng:

**Task 6.1 - Album Page (DeepSeek V4 Pro):**
```bash
opencode --model "custom-router/xkiroreal/deepseek/deepseek-v4-pro"
> Đọc docs/TASKS.md Task 6.1. Tạo AlbumPage.ets
```

**Task 7.3 - Code Review (Codex GPT 5.6):**
```bash
opencode --model "custom-router/xviro/gpt-5.6-luna"
> Review pagination code trong SpotifyApiService.ets
```

**Task 6.2 - Artist Page (Gemini 3.8 Flash):**
```bash
opencode --model "custom-router/antigravity/gemini-3.8-flash-tiered"
> Đọc docs/TASKS.md Task 6.2. Tạo ArtistPage.ets
```

## Workflow Song Song

Mở nhiều terminals, mỗi terminal chạy 1 agent:

**Terminal 1 - DeepSeek V4 Pro:**
```bash
cd D:\workspace\spotube-harmonyos
opencode --model "custom-router/xkiroreal/deepseek/deepseek-v4-pro"
> Implement AlbumPage.ets (Task 6.1)
```

**Terminal 2 - Gemini 3.8 Flash:**
```bash
cd D:\workspace\spotube-harmonyos
opencode --model "custom-router/antigravity/gemini-3.8-flash-tiered"
> Implement ArtistPage.ets (Task 6.2)
```

**Terminal 3 - DeepSeek V4 Flash:**
```bash
cd D:\workspace\spotube-harmonyos
opencode --model "custom-router/xkiroreal/deepseek/deepseek-v4-flash"
> Implement pagination (Task 7.1)
```

**Terminal 4 - Codex:**
```bash
cd D:\workspace\spotube-harmonyos
opencode --model "custom-router/xviro/gpt-5.6-luna"
> Code review (Task 7.3)
```

## Claude Code (Opus 5)

Claude Code đã chạy sẵn trong session này (xviro/claude-opus-5). Không cần khởi động lại.

Sử dụng cho các tasks phức tạp:
- Task 4.1: DevEco setup
- Task 4.3: Test Innertube parser
- Task 5.2: Implement AVSession
- Task 8.1-8.3: HUKS encryption

## Task Assignment

Xem chi tiết trong `docs/TASKS.md`

| Task | Agent | Model |
|------|-------|-------|
| 4.1-4.5 | Claude Code | xviro/claude-opus-5 |
| 5.1-5.2 | Claude Code | xviro/claude-opus-5 |
| 6.1 | OpenCode | DeepSeek V4 Pro |
| 6.2 | OpenCode | Gemini 3.8 Flash |
| 6.3 | OpenCode | DeepSeek V4 Pro |
| 7.1 | OpenCode | DeepSeek V4 Flash |
| 7.2 | OpenCode | Gemini 3.8 Flash |
| 7.3 | OpenCode | Codex GPT 5.6 |
| 8.1-8.3 | Claude Code | xviro/claude-opus-5 |
| Documentation | OpenCode | GLM 5.3 Free |

## Commit & Push

Sau mỗi task:
```bash
git add -A
git commit -m "feat: [task description]"
git push origin main
```

## Troubleshooting

### "Provider not found":
- Kiểm tra `opencode.json` có trong thư mục project
- Verify API key và baseURL đúng

### "Model not found":
- Kiểm tra model ID đúng format: `custom-router/<provider>/<model-id>`

### Router timeout:
- Thử lại sau 1 phút
- Switch sang model khác

## Next Steps

1. ✅ Config đã sẵn sàng
2. ⏳ Test: `opencode` rồi gõ `/model` để xem danh sách models
3. ⏳ Bắt đầu workflow song song
4. ⏳ Commit progress sau mỗi task

Good luck! 🚀
