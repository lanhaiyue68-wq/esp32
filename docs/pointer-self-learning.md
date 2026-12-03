# Echo（小藍 iPad）游標的自主學習：怎麼運作、換設備怎麼接手

給之後接手的人（Claude Code 或 Codex）。使用者 2026-12-03：「這個自主學習要加到程式裡面…不可能在這一個設備上用，要考慮到以後多設備用的時候…換個設備什麼的，能讓 Codex 來接入學習。」

## 游標怎麼移動

- 板子是藍牙滑鼠。Echo 送「往右 N 格、往下 M 格」，iPad 依自己的「跟蹤速度」換算成螢幕上的距離。
- Echo 記住上一次**看到**游標的位置（`CommandChannel.padPos`），用整個螢幕的格數（`CommandChannel.padSpan`，這台 iPad 9 是 1750 × 2330）算出要送幾格，再乘上每個方向的**增益**（`Pointer.padGain`，存在 UserDefaults `padGainV1`）。
- 增益就是「這台 iPad、這個跟蹤速度下，1 格實際走多遠」的校正值。換 iPad、換跟蹤速度，增益就要變。

## 自己學（每次移動都在學）

- 每次從看到的位置移出去、到點後又看到游標，就算一筆：「要走的距離 ÷ 實際走的距離 × 現在的增益」＝這次說的增益（`padGainSample`）。
- **一般情況**：這筆和現在的增益差在 ±25% 內，就收進最近 15 筆，增益取中位數（`padGainMiddle`）。中位數不會被一兩筆看錯的拉走。
- **速度變了（221 新加）**：差超過 25%、但在一半到兩倍之間的，另外收（`padGainFar`）。**連續三筆都在同一邊、彼此差不到 8%**，就判定「游標速度變了」，增益直接換成這三筆的中位數（`padGainRefit`），log 寫 `ipad gain re-fit across/down: a → b`。
  - 只有一筆、或三筆亂跳（看錯成別的紅色東西、起點算錯），不會動。
  - 兩倍以上的不算，那通常不是游標。
  - 12-03 實測：跟蹤速度一格約差 27%。220 只能學 25% 以內，所以一格都學不過去；221 起三下就校好（用當晚 4 次真實移動驗算：校成 0.868，推算值 0.866）。
  - **222：** 不分「窗內／窗外」，最近三下只要彼此差不到 8%、又離現在的增益超過 12%，就重校（221 會被剛好落在 ±25% 線內的那幾下歸零，一段要點 8 下）。**一個方向重校，另一個方向照同樣比例一起調**：跟蹤速度對左右、上下的影響一樣（12-03 只左右來回點，左右校了三次，上下一直停在 1.134，往下一移就衝出螢幕）。
  - 12-03 實測紀錄（221，滑桿一段一段往右）：左右 1.105 → 0.862 → 0.679 → 0.514，每段約三下校好；用 222 規則重算第二段，第 3 下就校、上下跟著 1.134 → 0.891。

## 換一台 iPad／新客戶時怎麼接手

1. 裝好 Echo，照原本流程完成板子、螢幕共享、滑鼠校準。
2. 跟蹤速度隨客戶喜好，**不用固定**。開守候後先讓它點幾次（或用測試通道點兩個視窗的標題列），看 log：
   - 有 `ipad gain re-fit` 就是它自己校過了；之後 `ipad gain a / b (was …)` 會慢慢穩定。
   - 用 `tools/ipad/lan_usb_ipad.py`：`g '{"do":"tap","x":0.24,"y":0.054,"aim":true}'`、`(0.74, 0.054)` 來回，一次一下，每下看 `arrive (x, y): seen at (…)`。第一下離目標在 0.02 內就算準。
3. 如果一直不準（第一下常偏 >0.05）：
   - 先查 iPad「設定 → 通用 → 觸控板與滑鼠 → 跟蹤速度」是不是被改了（**不在**「輔助使用 → 指標控制」那頁）。
   - 看 log 有沒有 `ipad gain re-fit`；沒有的話，看那幾下是不是「看不到游標」（unseen）——看不到就學不到。紅色桌布、通知、別的 App 蓋住都會看不到。
   - 新型號的 iPad 要先量 `padSpan`（整個螢幕的格數），現在寫死在 `BoardCommands.swift` 的 iPad 9 數字。
4. **規矩**：不准把游標推到邊或四個角（記憶 `ipad-pointer-pace-facts`）；移動方式（一段貝塞爾曲線到位）不能自己改，只有「找不到游標時朝螢幕中間退回一小段再找」是使用者同意的例外（記憶 `echo-pointer-lost-pull-back-ok`）。

## 相關的檔案和記錄

- 程式：`ios/IPhoneAgent/Agent/Pointer.swift`（`padGainSample`、`padGainFar`、`padGainRefit`、`padGainMiddle`、`paceRatio`）、`App/XiaoLanPaneWatch.swift`（`panePulledBackOnto`）。
- 測試：`ios/IPhoneAgentTests/Build218Tests.swift` 的 `testTheGainReFitsWhenThePointersSpeedChanged`。
- 12-03 的經過：`docs/test-2026-12-03-218.md`、`progress.md`；記憶 `ipad-tracking-speed-drift`。
