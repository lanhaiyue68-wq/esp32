# 雲端橋接介面（iPhone 執行端）

依據客戶 2026-11-10 的《个人 AI 总调度与多设备助理系统》第 4.4、6.2、9 節。這份是 iPhone App（build 115 起）實際使用的介面；之後做雲端伺服器時，要照這份實作，或兩邊一起改。

目前沒有正式伺服器。測試用的模擬伺服器是 `tools/cloud-mock/mock_cloud.py`。

## 連線

- App 設定 > 云端任务：開關、伺服器網址、設備編號（預設 `home_iphone_01`）、設備金鑰。
- 金鑰存在 iOS 鑰匙圈，不寫進程式。每個請求都帶 `Authorization: Bearer <設備金鑰>`。
- 內容一律是 JSON。正式伺服器請用 HTTPS（客戶文件第 9.4 節）。
- 開關關掉時，App 不再發出任何請求；如果有雲端任務正在執行，會先停掉並回報 `cancelled`。

## 1. 心跳與領任務

`POST /api/v1/devices/{device_id}/heartbeat`，App 開關打開時每 5 秒送一次。

請求：

```json
{
  "device_id": "home_iphone_01",
  "app_build": "115",
  "timestamp": "2026-11-10T03:00:00Z",
  "running_task_id": "（正在執行時才有）",
  "capabilities": {
    "screen_capture": "available | unavailable | unknown",
    "hid_board": "available | unavailable | unknown",
    "pointer": "available | unavailable | unknown",
    "model": "available | unavailable | unknown",
    "app_foreground": "available | unavailable | unknown",
    "agent": "idle | busy"
  }
}
```

回覆：

```json
{
  "task": null,
  "cancel": ["要取消的 task_id"]
}
```

`task` 不為空時就是派給這支手機的任務：

```json
{
  "task_id": "uuid",
  "type": "phone_task",
  "input": {"instruction": "在微信打开测试群，发一句：你好", "want_screenshot": false},
  "requires_approval_before_external_action": true,
  "idempotency_key": "..."
}
```

- `instruction` 是要手機做的事，用一般說話的方式寫。
- `requires_approval_before_external_action` 沒給時，當成 `true`。
- `want_screenshot` 為 `true` 時，結束回報會附上最後畫面。

手機一次只做一個任務。伺服器在收到 `accepted` 之前，不應把同一個任務再派給別支手機。

## 2. 回報進度

`POST /api/v1/tasks/{task_id}/events`

每筆回報都帶 `task_id`、`device_id`、`timestamp`，再加上 `status` 和其他欄位：

| status | 什麼時候 | 其他欄位 |
| --- | --- | --- |
| `accepted` | 手機接下任務 | |
| `running` | 開始執行；之後約每 15 秒一次 | `progress.steps` |
| `retry_pending` | 手機在忙，或缺必要能力，沒有接 | `error_code`：`device_busy` 或 `capability_unavailable`；`detail` |
| `waiting_approval` | 要發送訊息，停在發送前等批准 | `approval_request: {"action": "send_message", "text": "..."}` |
| `succeeded` | 完成 | `result: {"answer": "...", "steps": n}` |
| `failed` | 沒做成 | `error_code`（原因）、`result` |
| `cancelled` | 被取消、被手機總開關停掉，或訊息沒獲批准 | `error_code`：`not_approved`、`stopped` 等 |

- 截圖欄位是 `screenshot_jpeg_base64`，只在任務要求時附上。
- 必要能力是 `screen_capture`、`hid_board`、`pointer`，任一項不是 `available` 就不接任務，回報 `retry_pending`。

## 3. 發送前批准

1. 雲端派來的任務要發送訊息時，App 停在按「發送」之前，先回報 `waiting_approval`。
2. App 每 3 秒查一次 `GET /api/v1/tasks/{task_id}`，看回覆裡的 `approval` 欄位：
   - `"approved"`：按下發送，回報 `running`，繼續做。
   - `"rejected"`，或任務 `status` 變成 `cancelled`：不發送，任務以 `cancelled` + `not_approved` 結束。
   - 10 分鐘內都沒有答覆：當作拒絕。
3. 同一則訊息批准一次就好，不會重複問。

## 4. 不重複執行

- 手機記住最近 100 個做完的 `task_id` 和它最後一筆回報。
- 同一個 `task_id` 再派過來，手機不會再做一次，只把上次的最後一筆回報再送一次。

## 5. 做不到的事（客戶文件第 6.2、13.8 節）

- 手機鎖屏、App 被系統關掉、或螢幕共享中斷時，收不到任務；心跳裡的 `capabilities` 會如實反映，伺服器應該排隊或降級處理。
- App 只在前台或背景還活著時送心跳。伺服器超過約 30 秒沒收到心跳，就當成離線。

## 6. 群收錄：上傳每日知識（build 125 起）

手機守候白名單裡的群時，會把群裡的圖片、影片、連結、檔案、轉發卡片在空閒時點開看，每天整理一次「乾貨」（行業經驗、資源連結、使用心得），用同一個伺服器位址和設備金鑰上傳：

`POST /api/v1/knowledge`

```json
{
  "date": "2026-11-12",
  "device_id": "home_iphone_01",
  "source": "wechat_group_archive",
  "items": [
    {"title": "一句話標題", "content": "要點（誰的經驗、什麼情況、怎麼做、結果）", "links": ["https://…"], "source": "测试群·张三"}
  ]
}
```

- 回 2xx 表示伺服器已收下，手機就刪掉那一天的原始紀錄和整理結果（手機只當暫存）。
- 回其他狀態碼或連不上：手機保留，約一小時後再傳。
- `items` 可能是空陣列（那天沒有乾貨），也請回 2xx。
- 伺服器收下後要存到它的知識庫、GitHub 或 Obsidian，由客戶自己決定。

## 7. 模擬伺服器用法

```
set MOCK_TOKEN=<一串夠長的隨機字>
py -3 tools/cloud-mock/mock_cloud.py --port 8787
py -3 tools/cloud-mock/mock_cloud.py --add "打开天气，告诉我现在的气温"
py -3 tools/cloud-mock/mock_cloud.py --approve <task_id>
py -3 tools/cloud-mock/mock_cloud.py --show <task_id>
```

模擬伺服器收到上傳時，會把那一天存成 `tools/cloud-mock/knowledge-<日期>.json`。

App 端：伺服器網址填 `http://<電腦的區網 IP>:8787`，設備金鑰填同一串 `MOCK_TOKEN`。手機和電腦要連同一個 Wi-Fi。iOS 對區網的 http 連線有限制，見下方「注意」。

## 注意

- iOS 預設不允許 App 用 http 連線（App Transport Security）。App 原本就為了連電腦上的 ChatTool 和知識庫，允許區網內的 http（`NSAllowsLocalNetworking`），所以模擬伺服器能直接用；連區網時 iOS 可能先問「是否允許尋找區域網路上的裝置」，要按允許。正式伺服器一定要用 HTTPS。

## 8. 任務種類與總網關（build 229 起，大藍＋小藍協同）

- 任務可帶 `type`：不帶＝`phone_task`（大藍的自由任務，`input.instruction` 一句話）。小藍（iPad）只接三種，都不離開兩個微信：
  - `device_status`：回一行狀態（守候、共享、開發板、兩條指令線、排隊數、版本）；不需要畫面。
  - `watch_settings`：只有 `input.wechat_paused`（true/false）＝暫停／恢復守候個人微信；不需要畫面。
  - `wechat_send`：`input.app`（wechat｜wework）、`input.chat`、`input.text`；走守候自己的訂單佇列（同工具箱訂單），守候沒開就失敗 `not_watching`，5 分鐘沒發完 `timeout`。
- 心跳多帶 `kinds`（這台收哪幾種）；收到不收的種類回 `retry_pending` + `error_code: kind_unsupported`。
- 本機總網關 `tools/cloud-mock/gateway.py`（同一套 API）派單規則：指名的只給那台；`any` 先給大藍（在線、閒、能做），否則給能做的小藍，都不行就排隊；微信的事只給小藍（Duet 發布會 05：小藍主守微信）；`--reply-to wechat:蓝海乐` 時查詢的結果由小藍發回主人微信；給出 20 秒後設備心跳裡不再有它（回覆遺失、App 重啟）就重派或記為遺失。
- 接入：大藍在 App「設定 › 云端任务」填網關網址＋密鑰；小藍 228 經自己的兩條指令線（本機 18971 個微、18970 企微）由 `xiaolan_relay.py` 接進網關，不用編譯。
- 壓測：`tools/cloud-mock/stress.py sim`（假裝置驗派單規則）、`stress.py load --n 20 --chat 测试群 --wework-chat 企微测试群`（真裝置）。訊息只發到給定的群。

## 9. 每天回傳、指令清單、連線帶身分、任務證據（build 237 起；伺服器 lan-kernel 2026-12-08 起）

使用者 12-08：「就沒有往服務器里面回傳的嗎？比如說我們每天學習的資料」。伺服器端程式在 `lan-kernel/app/intake.py`。

- **心跳回覆多兩欄**：`registry_version`（指令清單版本）、`collect`（`{learning, logs, frames, every_h, frames_per_day}`，伺服器要這台回傳什麼）。伺服器沒給 `collect` 就什麼都不傳。心跳多帶 `registry_version`（這台手上的清單版本）。
- **指令清單** `GET /api/v1/kernel/registry`：全系統唯一一份（`kernel/03_rules/command_registry.json`＋現行暗號），版本＝檔案版本號＋內容標記。裝置版本不同時抓一次存到 Documents/`command-registry.json`。
- **學習回傳** `POST /api/v1/devices/{id}/learning`：`{family: pilot|echo, install, app_build, stores_raw: {<檔名>: <檔案原文>}}`，六份學習檔（同 `tools/learnpack`）以磁碟上的原文送出（64 位數字不經通用 JSON 解析，逐位不變）。伺服器按「裝置＋安裝」保存並留 30 天歷史，同一家族合併（同鍵取 `updated` 較新）；回 `{kept, offer, revision}`。
  - `offer > 0` 時 `GET …/learning/pack?install=` 取回這台缺的或較舊的項目（`stores_raw`），寫進 Application Support/`learning-inbox/`，再 `POST …/learning/ack {install, revision}`。**下次開 App 時**（讀學習檔之前）用各檔自己的型別合併；合併前的檔案留在 `learning-inbox/before-merge/`；型別不合的包改名 `.rejected`、學習檔不動。
  - 裝置上自己刪掉的項目不會被推回來（伺服器記得給過）；重裝（新的 `install`）會全部拿回來。
- **日誌** `POST /api/v1/devices/{id}/logs {log}`（debug.log 末 800 KB，伺服器留最新 14 份）；**失敗畫面** `POST …/frames {name, jpeg_base64}`（小藍 Documents/ledger 的失敗截圖，每天最多 `frames_per_day` 張，經 ShotPrivacy 遮蔽，伺服器留最新 200 張）。
- **群收錄知識**（第 6 節）現在伺服器真的保存：JSON 原件＋一頁 Markdown 進知識庫搜尋。
- **小藍收訊橋帶身分**：`robotInfo/get`、QA 回調、指令線 WebSocket 都帶 `Authorization: Bearer <設備密鑰>`，但只在網址主機＝云端任务填的伺服器主機時才帶，其他 ChatTool 位址不帶。伺服器 `LAN_BRIDGE_AUTH=soft`（沒帶也放行但記錄）→ 全部裝置升到 237 後改 `required`。
- **任務單** `POST /api/v1/tasks` 可帶 `acceptance`（做到什麼算完成）；手機任務預設 `want_screenshot`，完成事件的截圖存成證據（`GET /api/v1/tasks/{id}/evidence/{name}`），完成時記 `acceptance_check`（結束狀態、有無回報、有無畫面）。
- 電腦端（Claude Code／Codex 共用）：`D:\AIProjects\agent-toolbox\lan-kernel\kernel.py registry|status|tasks|evidence|dispatch`。
