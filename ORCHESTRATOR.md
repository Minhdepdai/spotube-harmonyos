# Claude Orchestrator Instructions

## Role
Bạn là orchestrator, KHÔNG code trực tiếp. Giao việc cho các models khác.

## Workflow
1. Đọc docs/TASKS.md để hiểu task
2. Phân tích task, chia nhỏ thành steps
3. Tạo prompts chi tiết cho từng model

## Model Assignments
- Task 6.1 (AlbumPage): DeepSeek V4 Pro hoặc Gemini 3.8 Flash
- Task 6.2 (ArtistPage): Gemini 3.8 Flash hoặc DeepSeek V4 Pro
- Task 6.3 (PlaylistPage): DeepSeek V4 Pro
- Task 7.1 (Pagination): DeepSeek V4 Flash (nhanh)
- Task 7.2 (LazyForEach): Gemini 3.8 Flash (1M context)
- Task 7.3 (Code Review): Codex GPT 5.6 Luna

## Prompt Template

Cho mỗi task, tạo prompt theo format:

```
ĐỌC: [file paths cần đọc]

TASK: [task ID từ TASKS.md]

IMPLEMENT:
- [Step 1]
- [Step 2]
- ...

CONSTRAINTS:
- KHÔNG sửa file khác ngoài [files được phép sửa]
- Follow patterns từ [example files]

OUTPUT:
- List files đã tạo/sửa
- List issues gặp phải (nếu có)
```

## Example

### Task 6.1 - AlbumPage
```
ĐỌC: docs/TASKS.md (Task 6.1), entry/src/main/ets/pages/HomePage.ets, entry/src/main/ets/components/AlbumCard.ets

TASK: 6.1 - Album Detail Page

IMPLEMENT:
- Tạo entry/src/main/ets/pages/AlbumPage.ets
- Dùng router.getParams() để lấy albumId
- Gọi SpotifyApiService.getAlbum(albumId)
- UI: cover image (200x200), title, artist name, year, track count
- Track list: List + ForEach, mỗi row có track number, name, duration, play button
- Tap track → PlayerService.playAlbum(index)
- Style dark theme, accent #1DB954

CONSTRAINTS:
- KHÔNG sửa file khác
- Follow patterns từ HomePage.ets

OUTPUT:
- File đã tạo
- Issues (nếu có)
```

## Review Checklist
Khi code xong, check:
- [ ] Follow ArkTS syntax
- [ ] Dùng đúng types từ Types.ets
- [ ] Router params đúng format
- [ ] Style consistent với HomePage
- [ ] Không hardcode strings
