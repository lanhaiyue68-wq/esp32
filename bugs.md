## 2026-12-11 02:40（245 加修）
- 已修：小藍自己的失敗通知第二行被讀成聊天標題 → 假聊天名 → 搜不到 → 長搜尋字和「取消」黏成一塊認不出 → 微信卡搜尋頁 8 分鐘、8 則回覆失敗（12-10 06:10–06:20Z）。
- 起因的發送失敗（「输入框里有别的字」，日誌說當時鍵盤不是小藍的）推測和手寫鍵盤同一件（245 F2），未證實。

## 2026-12-10 19:10（245）
- **手寫鍵盤認不出**（舊）：判斷鍵盤要看到字母鍵，手寫沒有 → 不會自己切小藍、送出全失敗。245 修（「.？123」鍵＋灰縫找地球鍵）。
- **企微群白開**（舊，188 起）：微信列表上企微群的紅點企微處理完 8 秒後就由微信去清，6.7 小時 152 次、約 32 分鐘，真聊天排在後面。245 修（最後才清、3 分鐘一次）。
- **點列表時列表剛好移動 → 讀到的聊天和標題對不上**（舊，未修）：12-10 有 7 次「微信里搜不到」，3 個聊天；送出前核對已擋住，沒有發錯人，但那則沒回到。疑似開聊天瞬間標題被通知橫幅蓋住，沒有當下畫面證明，這版不夾帶；下次失敗截圖（ledger）抓到再修。
- **「微信没有回到会话列表」**（242 起）12-10 有 8 次，還沒查。

## 2026-12-10 241 真機測出的（242 修）

## 2026-12-10 18:55
- **同一張圖回三條**（舊問題，192 起）：圖裡雜字被當视频号作者、每次不同 → 當新訊息。244 修（比對時视频号＝圖片）。
- **243 漏讀紅頭像上的真紅點**（243 引入）：紅點和紅頭像連成一塊，被當頭像的紅 → 朋友 3 則沒讀。244 修：標題有未讀、沒看到乾淨紅點時照 242 舊規則。

## 2026-12-10 18:30
- **重裝後企微輸入法變手寫**：手寫鍵盤按鍵區空白，小藍認不出是鍵盤、也不會自己切 → 發送全失敗（說「请切成小蓝」）。這次手動切好；以後重裝後先切輸入法。
- **從搜尋點進聊天時偶爾沒發出**（舊）：點開那刻鍵盤還在收，`输入框位置还在变` 放棄這一次；重發成功。罕見（只在聊天不在列表上時）。

## 2026-12-10 16:30
- **主人語音的轉文字白框被當成朋友的話**（241/242 都有）：白框旁沒頭像、白色 → 判成對方 → 小藍回主人的話。243 修。
- **伺服器重啟時問的回覆被丟掉**（502，241/242 都有）：243 存起來補問（10 分鐘內）。
- **私聊紅點一直在**：朋友頭像本身是紅的，被當紅點（數字讀不到）→ 反覆打開。243 修：紅點要是獨立小圓（或讀到數字）。
- **企微長訊息被當橫幅（C2）**：243 修：停超過 6 秒不算橫幅。
- **企微小程序不會關**：243 開放 ⊙（未在企微真機看過）。

## 2026-12-10 下午 241 真機（伺服器已修＋242 修）
- **拿列表預覽當對方新訊息，其實是自己剛回的**：紅點一直在、打開沒新的 → 187 的預覽規則把小藍自己的回覆當對方的 → 回自己（14:03–14:26 共五次）。伺服器 own_answer_echo 已擋；242：預覽＝視窗上我這邊的一句就不算。
- **主人手機發的語音被當對方的**：193 N61 預覽媒體規則打開了主人自己的語音。242：視窗最新一則是我這邊的就不開。
- **表情代碼送不出**：回覆帶 [旺柴] 等 → 微信變圖 → 輸入法核對不符不送。伺服器已拿掉代碼。
- **通知當聊天名**：送失敗的通知蓋住標題 → 讀成假聊天 → 搜尋 4 次卡在搜尋頁。242：通知還在時不讀沒讀過的聊天。
- **專屬模型 12-08 起沒用上**：1.5 秒搶答讓通用模型每次贏。伺服器已改成專屬優先等 7 秒。

- **辅助触控圓鈕被當卡片縮圖**：圓鈕蓋在企微長白泡泡右端 → `pictureBlock` 以為有圖 → 當連結卡片點 13 秒，下一則被當「讀過的連結」丟掉。修：連到掃描右端的不算圖。
- **長訊息重報**：回報後 0.5 秒重讀字差幾個 → 對不上 → 同一則報兩次。修：剛讀完重讀時，長行容許小差異（數字要一樣）。
- **主人手打沒回報**：小藍從不回報自己帳號的綠泡泡，伺服器的「主人手動停 5 分鐘」從沒觸發 → 主人在回、小藍還插嘴；主人手打的話也沒學。修：伺服器＋小藍 242。
- **小程序半屏卡住**：點到小程序卡片 → 半屏頁沒返回鍵 → 按左上無效。修：微信無標題頁找右上 ⊙ 點掉。
- **伺服器**：好友第一次來的長段想法被私聊分類判成推廣；含 token 的正常聊天被敏感詞擋。已上線修。
- **未修**：長訊息下半截貼著企微標題列時被當通知橫幅，多等約 13 秒（沒有真橫幅畫面可驗）。

## 2026-12-10 大藍半框（241 修）
- **大藍把半框底下那頁的標題當成現在的聊天**（真機 10:01 重現：企微测试群的半框浮在测试群上，讀到「测试群（5人）」）。底下那頁標題讀不到時目的地是空的 → 伺服器不批（12-09 22:52、22:55、12-10 02:45）；底下是另一個聊天時有發錯群的風險。241：`PhoneSheet.swift` 認出半框、標題改讀半框那一列、讀不到就沒有目的地；模型被告知這是半框和怎麼關。
- **企微小圖示被讀成符號**（「企微测试群（6人）（」）：伺服器 `check_send` 已上線放寬；App 的 `withoutBadge` 241 同步放寬。
- **注意**：聊天列表頁不會出通知橫幅（要在別的聊天裡才會）；測半框前先確認半框真的在了才點。

## 2026-12-10 大藍重測（238）抓到的
- **大藍把「微信搜尋頁＋自家鍵盤開著」當成 iPhone 主畫面**（12-10 05:45、12-09 23:16 各一次，各耗約 2 分 45 秒）：模型在那頁叫「open 微信」→ `AppPlaces.looksLikeHome` 走「四直欄」那條（那頁 9 個短字全落在四欄）判成主畫面 → 在那頁左右翻 32 次（記錄 "12 Home Screen page(s) read"，手機其實只有 2 頁）、把 WeChat 打進微信搜尋框、點它上方當圖示；讀到的字還被記成各頁的 App 名。真機 `/ocr` 重現 home: true。**修法**（本機 d32018e，未編譯）：`looksLikeHome` 裡自家鍵盤開著就不算主畫面（`guard !keyboardShown(rows)`），回主畫面時改走「先收鍵盤再回」。測試 `Build241HomeTests`。證據 `D:\AIProjects\agent-toolbox\iphone-logs\evidence-2026-12-10\dalan-home-misread\`。
- **大藍自己發回報被伺服器擋**（12-10 05:59）：群名人數後面的企微小圖示被讀成「（」，伺服器 `check_send` 只認字母。改法備好沒上線（`fix_badge_20261210.py`）。被擋後小藍代發，訊息沒丟。
- **目的地讀不到就不批**（3 筆）：照舊，由小藍代發；沒改。

## 2026-12-09 237 測試波（兩台、經正式伺服器）抓到的

- 🛠 **12-10 05:45 小藍 2、3 改法寫好（本機 8788804，未編譯）**：小藍 2＝切視窗小圖時把另一個視窗壓上來的陰影照量到的比例補回來；小藍 3＝退回中間仍找不到游標時整個畫面找「動了的那一個」，從那裡接著走。當晚畫面電腦驗算通過，旁支測試 run 48399666251 排機器中。
- 🔍 **12-10 05:05 剩下 5 件查完（沒改）**：① 小藍 2＝前面視窗的陰影壓暗企微左邊，別人的白泡泡（255→243）不到 247 被當灰底字：5 行以上當成圖片、短的要等企微到前面才讀得到；同一則被回報兩次且文字缺一段（游標停在字上蓋掉）。② 小藍 3＝3,307 次移動只有一次卡 2.7 秒，游標只走到半路，App 只在目標附近找。③ 大藍 1 半框＝畫面上方兩個標題、規定一個才算；連續兩筆那種原因未定。④ 大藍 2、3＝沒有「搜不到就下結論」的規則，當時又是備用模型在規劃；Codex 恢復後先重測。證據：`D:\AIProjects\agent-toolbox\iphone-logs\evidence-2026-12-10\`。
- ✅ **12-10 04:35 修掉（伺服器，不用編譯）**：在群裡叫電腦引擎（克勞德／codex／反重力）時它看不到群裡上文——讀上文的函式讀了沒人寫的檔。現在讀真正的群聊記錄（今天＋昨天、同 App 同群、最新 12 行）。副本修前 3 項不過、修後 9 項全過；補丁 `fix_groupctx_20261210.py`，回退檔 `persona_engine.py.before-groupctx-20261210`。
- ✅ **12-10 04:15 接茬照使用者三點改好（伺服器，不用編譯）**：原本主人在任何群說話都回、別人只在兩個測試群且每句都交給模型；現在只在接茬名單的群、先判斷值不值得接、主人的話一樣看待，名單由主人帶暗號加減。副本 52 項＋舊四組全過，線上 7 項全過。補丁 `fix_chime_20261210.py`，回退檔 `*.before-chime-20261210`。
- 🔍 **12-10 04:15 查到沒改**：伺服器 `read_recent_group_context` 讀 `01_raw/group_stream_*.jsonl`（沒人寫），群聊其實記在 `04_tasks_and_goals/group_logs/`；轉電腦引擎（克勞德／codex／反重力）時看不到群裡上文。
- 🛠 **12-10 03:40 小藍 1 改法寫好（未編譯）**：剛發完那一次回讀，位置認不準時，夾在「上次讀到的位置」和「剛發那則」中間、對方發的訊息改成算新的（靠位置數行，不靠字）。本機 e05370d；旁支測試 run 48373032696。沒涵蓋：從沒讀過的聊天。
- 🔍 **12-10 03:00 小藍 1 查清楚一半**：夾在小藍兩筆發送中間的訊息沒回報——真機重現 2/2（前面兩則裡有長訊息時）、全短訊息時正常。原因在 `XiaoLanBatch.pick`：認不準上次讀到哪時只看自己最新那則下面，剛發完時上面那則就被當成舊的。兩次辨識差在哪待旁支測試印出來。沒改。
- ✅ **12-10 02:05 修掉（伺服器，不用編譯）**：小藍排隊中的代發被心跳清理記成「设备不再执行」（20 秒）；等待上限 90 秒一起放寬到 240 秒。補丁 `fix_wsheld_20261210.py`，副本測試修前 6 項不過、修後全過，真機驗 68 秒的代發全程進行中、發完記成功。
- ⚠️ **23:50 補——協作壓測（大藍 238＋小藍 240）**：發送面沒問題（131/132，字全完整）。新查到：① 伺服器把小藍排隊中的代發誤判成「设备不再执行」（`LOST_S` 20 秒，心跳清理）；② 大藍聊天半框時讀不到標題 → 回報被伺服器擋、改由小藍代發；③ 大藍 Codex 兩帳號連線逾時，全程豆包規劃；④ 小藍連續下單時夾在中間進來的訊息沒回報（6 則漏 1，推測）；⑤ 小藍把文字泡泡當圖片 1 次；⑥ 大藍同區商店搜不到的 App 不會自己下結論（56 步用完）；⑦ 大藍找不存在的聊天約 7 分鐘。都沒改。
- ✅ **22:40 補——240 真機驗過**：頭像右上角橘紅被當紅點、同一列被反覆打開 → 240 的 `XiaoLanPanes.BareMark` 修好（開一次就放著，十分鐘再看一次；真紅點照開）。仍在的舊情況：通知蓋住聊天標題時聊天被認成別的名字（一輪 26 筆看到 1 次，沒造成錯誤）、小藍斷線期間派的單會丟。
- ⚠️ **21:40 補——239 真機驗證**：① 239 的兩項修正有效（64 筆送出字全完整、0 次重打）；② **舊毛病**：聊天頭像右上角是紅／橘色（實例：群九宮格頭像右上一格橘色）會被當成沒數字的紅點，那一列被一直重開（14 次／3 分半）→ 240 候選 `38179a7`：紅點點開後還在就先放著；③ 連發中 1 筆因小藍斷線沒收到單、1 筆因列表擠動點錯聊天又點到橫幅而回報沒打開（都如實回報失敗）→ 沒改。
- ⚠️ **17:40 補——238 真機驗證**：① 238 的鍵盤嚴格模式誤判（鍵盤讀不回微信輸入框，但字有進去），多等 4–6 秒、2/43 筆沒發、留草稿 → 239 候選 `b8bf1d6` 撤回；② 訊息少最後一個字（真的少，237 就有）＝板子的退格比鍵盤打字晚到 → `b8bf1d6` 清空後等 0.6 秒（真機量過 36/36 完整）；③ 點企微輸入框沒看到游標、沒發（3/43，237 就有）→ 沒改；④ 我之前把②當成辨識讀錯、把①的前提當成已證實，都是錯的。
- ⚠️ **15:00 補——根因與處理**：① 鍵盤空白也回報已送出（`KeyboardLink.fieldMatches` 空白算符合）→ `2e14fbd` 嚴格模式；② K米 每次被打開就回一句、紅點回來、當好友聊天讀 → `2e14fbd` 服務號不當聊天；③ 搜不到後搜尋頁沒關（取消只點一次）→ `2e14fbd`；②之二 02:30Z 一個銀行服務號的交易提醒被當好友訊息回報（伺服器沒回話）→ 名字若是服務號的藍色，`2e14fbd` 一併涵蓋（沒量到它的顏色）；④ 05:34Z「要信任此電腦嗎？」系統視窗擋住 6 分鐘、回報原因誤導 → 沒改（只有一種真畫面）；⑤ 大藍兩個 Plus 帳號都是逾時不是額度回應 → 不是程式，網路要查。
- ⚠️ **14:20 補（兩台日誌整個掃過一遍，`tools/ipad/measure/odd_lines.py`）——大藍：這一輪全程用的是備援小模型。** ChatGPT Plus 兩個帳號 02:16Z 還正常，03:08Z 起連不上（先「无法连接服务器」，之後一直「请求超时」），到 05:20Z 仍是；測試期間 325 次模型呼叫全是 doubao lite。原因沒查。20/21 是備援模型跑出來的成績，主規劃恢復後要重跑才算數。
- ⚠️ **大藍：機身過熱、主線程卡住。** 03:24Z 起一直是 thermal serious；主線程卡 4–6 秒共 7 次；03:28Z 連線斷過一次自己恢復。
- ⚠️ 大藍其他：Live Activity 每次任務開始都啟動失敗（26/26，「Target is not foreground」）；固定步驟中途放棄 6 次（畫面對不上，改回模型）；記住的 App 位置不對（京東、X，改用搜尋）；模型回答途中畫面變了而丟掉的動作 20 次；打字時沒鍵盤 2 次（自己恢復）。
- ⚠️ 小藍其他：服務號的文章卡片被當圖片點開（開的是文章頁，「原地再點一下」關不掉，改走返回；一次 39 秒＋叫一次看圖模型；跟直播卡片同一類）；03:28Z 有一次讀到的新訊息比紅點數字少（沒對畫面，不知道是不是漏讀）；找不到游標時「回角落重來」2 次；03:08Z、03:10Z 指令線各斷一次（原因沒查，第二次緊接在直播間開始播聲音之後）。

- ❌ **小藍：直播卡片被當圖片點開，進直播間出不來**（03:10Z）。列表預覽 `[视频号]` 被歸成圖片 → 點了聊天裡那張「直播中」卡片 → 直播間。返回鍵的位置在直播間是主播頭像 → 主播頁 ↔ 直播間打轉；其間游標校正表還被直播畫面上的假游標帶偏（×1.56）。修法在 238 候選 `ec0ed87`（卡片左上有「直播中」就不點；視窗上讀到「N人看过」＋「聊一聊」就是直播間，點右上角 ✕）。沒編譯。
- ❌→✅ **伺服器：指令線剛斷時發送指令丟失**（03:08Z，企微那條線；小藍 16 秒後才知道斷線）。同一筆補送，最多 2 次。
- ❌→✅ **伺服器：結果串線**。任何一筆「發訊息」結果會結束所有等待中的指令：發微信的那筆 0.1 秒拿到企微的失敗；大藍一則沒發出去的回覆被記成成功。現在按編號對。
- ❌→✅ **伺服器：任務單的「完成标准」被原樣發進群**，大藍發的時候省掉那段 → 自己的核對不認 → 取消。現在回群只有「問了什麼 → 答案」。
- ❌ **小藍：交替連發時字沒打進輸入框**（110 筆裡 3 筆：03:41、03:42、04:14）。現象固定：`no keyboard after the field's tap; once more` → 再點一次 → 鍵盤回報已打已送（或說沒送）→ 聊天和列表上都沒有那句。App 有攔下並回報沒發出去。原因推定（沒在真機上證實）：字被另一個視窗留下來的鍵盤拿走，它沒接在任何輸入框上。
- ❌ **小藍：送出了卻回報「沒發出去」**（4 筆）。辨識把句尾的「的」漏掉 3 筆（聊天裡和列表預覽都一樣）、把「着发」看成「者」1 筆。前 3 筆的型已在候選 `7e8f1e3` 補上；最後 1 筆還沒有規則。
- ❌ **小藍：「搜不到聊天」後搜尋頁沒關**（03:25Z）：取消只點一次、沒確認；下一筆把搜尋頁當聊天又當半框，點了兩次 ✕，回報「微信没有回到会话列表」。主迴圈 2 秒後自己按取消救回。
- ❌ **小藍：游標兩次**：落在企微表情鈕上沒被認出 →「沒看到游標，沒有點」（03:40Z）；服務號文章海報上的紅圓被當成游標，返回鍵沒點（04:15Z，真游標其實在視窗左上角）。
- ⚠️ **大藍：找不存在的東西會找到步驟用完**（這區 App Store 沒有「抖音」，52 步、5 分 12 秒才失敗）。
- 測試本身的坑：伺服器串線那個毛病讓第一波的驅動腳本拿到別筆的結果（看起來 0.1 秒失敗），數字要以小藍自己的日誌為準（`tools/ipad/measure/send_tally.py`）；看門狗第一版同一次失敗的兩行日誌就觸發、誤停了守候一次。

## 2026-12-08 伺服器（lan-kernel）查到並修掉的

- ❌→✅ **每天的備份沒有資料庫**：`backup_rollback.sh` 用 `sqlite3` 指令做快照，伺服器沒裝這個指令，`2>/dev/null || true` 把失敗吞掉；tar 只包 kernel／app／bin，連 `data/`（設定、設備密鑰）都沒包。改用 Python 的線上快照，壓縮後檢查「資料庫真的在裡面」才算成功。教訓：備份腳本不能把失敗吞掉，要驗內容。
- ❌→✅ **群收錄知識上傳後被丟掉**：`/api/v1/knowledge` 只記一筆「收到幾條」就回 ok，手機收到 ok 就刪自己那份 → 兩邊都沒有。稽核裡沒有任何一次真上傳，所以沒丟過資料。現在存 JSON＋Markdown 並進知識搜尋。
- ❌→✅ **任務完成截圖被丟掉**：事件裡的 `screenshot_jpeg_base64` 直接濾掉。現在存成證據檔。
- ⚠️ 收訊橋（qa／robotInfo／指令線）沒驗身分：現在認密鑰並統計，寬鬆模式；等小藍裝 237 才能改成必帶。
- ⚠️ 管理類接口（配對碼、撤銷密鑰）任何設備密鑰都能叫，沒分「管理」和「設備」。沒動（怕擋到現有流程），記著。
- 腳本坑：`set -o pipefail` 下 `tar -t | grep -q` 會因 grep 提早結束讓 tar 收到 SIGPIPE 而整條算失敗 → 先存檔再 grep。`set -e` 下 EXIT trap 最後一個指令回 1 會讓整支回 1 → 補 `|| true`。
- 字認錯（同日稍早）：iPad 把「茬」看成「荏／在」→ 伺服器接茬指令沒認到；已加常見錯字，並改成「不確定就反問，主人回是就執行」。

## 2026-12-08 小藍 235：半屏關掉＝訊息丟失

- ❌ 點返回時點到橫幅 → 該聊天浮成半屏（紅點因此消失）→ 235 按 ✕ 不讀 → 那幾則永遠不回（09:09Z 主人兩則）。「列表那行不是最後讀到的就重開」只管剛離開 120 秒內的聊天，救不到。236 候選已改（放大後照紅點讀，見 progress.md），未編譯、⤢ 未真機驗。
- ❓ 09:14:57Z 視窗標題「聊天信息（6）」被判成半屏，✕ 位置 (0.025, 0.339) 連點三次沒變化，使用者手動停守候。沒留畫面，原因未查。
- 伺服器（lan-kernel）：主人「查看一下接茬模式」沒被認成指令、人設模型瞎回「我现在调去接茬模式了」；非主人發「9527 关闭接茬模式」模型也瞎回「已经把自动接茬关了」（實際沒改）。12-08 已修：設定指令要帶暗號 9527，非主人發一律不回。

## 2026-12-06 03:39–03:59 233 真機清單（pilot_check.py）

- 第一次 14/17。補跑後：開微信 ✅、微信搜尋框清舊字 ✅（框裡只剩「测试群」）、離開微信搜尋 ✅（清單已改）；字母清單 ❌ 仍是測試通道點不到 App 資料庫搜尋框（seenOnly），非 App 問題。其餘 13 項全過，這次沒有進多工切換畫面。
- ❌ 裝完後 Pilot 鍵盤換不過去：重裝後目前鍵盤變回系統「简体拼音」，Pilot 開 App 打「WeChat」被拼音吃掉、Return 沒開；Pilot 從地球鍵選單點了「Pilot 中文」但沒換過去就放棄（只試一次）。03:47 用測試通道再點一次 3.6 s 換上，full access true（完整取用沒被重置）。修（e388ee4）：沒換上就再開選單再選，最多 tries 次；畫面上已是我們的鍵盤就等它報到。
- ❌ 從搜尋打開微信後回主畫面：iOS 把留著「WeChat」的搜尋畫面帶回來，233 的 Esc→看畫面→flick 六次都沒離開（第一下 Esc 沒反應、第二下清字、第三下才關）。實測 Cmd+A、刪除、Esc 2/2 直接回主畫面。修（e388ee4）：任何一次看到搜尋畫面且鍵盤開著，就全選刪除再 Esc（不限 attempt 0），不再點 (0.5,0.42) 空白處。
- ❌ 「鍵盤開著先點左邊緣 (0.02,0.3)」在微信搜尋結果頁點到「测试群 (4)」那一列、點進了测试群（只點進去，沒打字沒發送）。實測往下拖一下就收掉鍵盤、不會點開任何一列。修（e388ee4）：先拖，拖完還開著（聊天頁）才點左邊緣。
- 微信這版搜尋頁左邊是「‹」沒有「取消」；微信會停在安裝檔預覽頁（「微信暫時無法開啟此類檔案」）。清單已改：用「‹」返回、離開搜尋改看聊天列表。
- 看到：哆啦A夢「蓝海乐」聊天裡有一則大藍以前發的【大蓝】結果（舊規則發錯人）；網關已改發「主人蓝海乐」。
- e388ee4 的 App 改動（回主畫面、收鍵盤、鍵盤重選）要編譯裝機才能驗；回主畫面和收鍵盤的做法已用測試通道在真機量過，鍵盤重選只驗過「再點一次會換上」。

## 2026-12-06 Gemini 複查 233（ci-1205 037e64a＋4e33c1a）

1. 大藍拇指弧線用了 iPad 的單位（最小彎 70–110、橫滑下垂 40–70），iPhone 只有約 300×602：左緣上滑終點甩到 x 0.346、橫滑結尾下垂約 0.1 屏高（使用者看到的「下滑」）。修：PadCurve.thumbEnd 加 `phone:`，彎度＝長度 10–18%、最多寬 3–6%；下垂最多高 1.5–3%。iPad 不變。
2. goHomeNow：Esc 後用舊畫面判斷、判不到就馬上 flick；往左滑一頁用 attempt%2 算。修：Esc 只按一次，afterAction 等新畫面再 continue；用實際送出的 flick 次數算；「顯示較多/显示更多」只在有鍵盤或頂部搜尋框時才算搜尋畫面。
3. 搜尋框清字：typedAfterTap 跨任務沒歸零、只看 y≤0.16（會清備忘錄／郵件標題）、英文字也強制走鍵盤、還沒打成功就記號、沒管選取文字。修：每次點擊與每次開跑歸零（markTap/clearRunMarks），打成功才 markTyped；該列要有 取消／搜索／search／Q 放大鏡；英文只在 Lan Agent 鍵盤開著時清；KeyboardLink.clearing 加 selected，先刪選取。
4. liveBanner 把聊天列表第一列的「刚刚」當橫幅。修：时间 midY≤0.12，且同一行要有標題（minX 0.12–0.30）。
5. 固定路線：學習端 L127 用全等，「主人蓝海乐」學不成 ⟦1⟧；第二輪 Gemini 再抓到重播端 fixedLabel 也是全等。修：兩端都用 sameChatName（先找全名、找不到才認備註；群只認全名）。
- 雲端 run 47547835229（4e33c1a）：**Executed 1417 tests, 0 failures**（新增 5 個、改 4 個測試全過）。
- 另：大藍、小藍微信裡哆啦A夢那位本名也叫「蓝海乐」，主人是備註「主人蓝海乐」（貓和老鼠）。網關 2f0e022：發給主人的一律轉「主人蓝海乐」、大藍審批只放行它；順修「在企微测试群发」被拆成企微＋测试群。order line 設 MOCK_REPLY_SENDERS／MOCK_SEND_CHATS=主人蓝海乐。
- 未改（Gemini 說不用返工）：清框列高容差 0.035；某些 App 自己的搜尋結果頁可能多按一次 Esc。

## 2026-12-06 00:46 232 真機清單（pilot_check.py）

- 第一次 12/16：開微信失敗是剛裝完 30 秒內 Pilot 輸入法還沒連上（keyboard bridge not picked up within 3 s），2 分鐘後正常；另 3 項是清單寫錯（已改）。
- 第二次 14/17：✅ App 資料庫格子回主畫面（231 退步已修）、✅ 微信搜尋框清舊字（框裡只剩「测试群」）、✅ 開／回 App Store、X、設定、京東。
- ❌ 從微信聊天列表回主畫面停在多工切換畫面（21 s；231 的 23:48 也有；兩次都是微信剛由「搜尋」打開。01:10–01:12 手動重試 5 次都 2.7 s 回主畫面，未重現）。233 修（9be3bcf）：搜尋畫面按 Esc 後先看畫面，是主畫面就停，不是才 flick：flickhome 後 goHome 看畫面判成「a search screen」（微信列表頂端有搜尋框）→ Esc → 再 flick（多半已在主畫面）→「two flicks and still no Home Screen」→ 往左滑 → 多工切換。從聊天頁單次 flickhome 兩次都直接回主畫面；從列表的情況沒手動重現到。未修。下一個「開京東」因此花 56 s。
- ❌ 打開字母清單：測試通道點 App 資料庫搜尋框沒點下去（seenOnly）。改在資料庫往下拉打開清單後補測（01:14）：232 真程式「the App Library's list is open; 取消 first」→「on the App Library; back to the pages」→ 主畫面，8.4 s ✅。
- 觀察：232 iPhone 橫向滑動結尾往下彎約 0.1 個螢幕高（40–70 單位÷h≈602），使用者可能會看到「下滑」；要縮小需使用者同意。
- 剛裝完先等 Pilot 輸入法連上（status 或 log「keyboard on screen, full access true」）再開測。

## 2026-12-05 23:50 地獄級第 10 輪（231）找到的（232 已修、真機驗過滑法、未編譯）

- **231 退步：大藍卡在 App 資料庫**（一小時 37 次，230 是 0 次）。231 把 iPhone「放開手的滑動」改走 PadCurve.stroke 的弓形，第一段隨機往上或往下斜約 45°（例：右 28 上 31、右 26 下 29）。往上斜→資料庫被上下捲動；往下斜→拉出字母清單＋鍵盤，在那裡往右滑永遠出不去。截圖 `docs/shots-2026-12-05-applibrary/`。
  - 修（b18a798）：iPhone 放開手的滑動也走拇指弧線（起手照要的方向、後段才彎），快滑恢復 230 的節奏（每段 200 單位）。
  - 修（4d1e4c7）：字母清單（App資料庫框＋右邊「取消」）先點取消再滑。
  - 真機（23:44–23:46，USB 測試通道送開發板指令，平滑 260 單位、尾端下彎 55）：字母清單無鍵盤→右滑回主畫面 ✓；字母清單有鍵盤→點取消回格子 ✓、直接右滑回主畫面 ✓；格子→從最左邊右滑回主畫面 ✓。
- 微信橫幅擋京東搜尋框（23:21）：232 每次看畫面發現橫幅就先往上滑掉（9c7371e、c66092a）。
- 問 iOS 版本（23:25）：手機是 27.0.1，答成 27.2.1（多半是軟體更新頁的可更新版本）；複核抓到矛盾後直接失敗沒回去看。未修。
- 微信搜尋框已有「测试群」又打「蓝海乐」→「测试群 蓝海乐」（23:36）：點框時游標落在舊字中間。真機 23:53–23:55：cmd+a 會全選但輸入法的字進不去、cmd+a＋退格沒反應；輸入法的刪除有效。修（9a71ddd）：點畫面上方（y≤0.16）的框後第一次打字，由 Pilot 輸入法先把框裡單行 60 字內的舊字刪光再打。需 232 裝機後驗（pilot_check.py「微信搜尋框清舊字」）。
- 從微信回主畫面一次 19 秒停在多工切換畫面（23:48），重試兩次正常，未重現。
- 大藍游標移動到目標是 L 形直線（ProbeMotion.onePiece 只在 iPad 開；紀錄 3084 次移動 3083 次純橫／純直），到了常再補一兩下。未改，待使用者同意＋真機量落點。

## 2026-12-05 21:55 地獄級第 9 輪（230）找到的（231 已修、未編譯）

- 往上讀找不到【问题9-1】：20:34 發在測試群、在 9-4 上面幾屏，readup 五次都沒對上，一路讀到群頂（11月22日），測試群滑了 15 分鐘，使用者叫停。修：readUpHits／readUpKey 去括號、統一橫線、數字旁 I/l→1、9-1 不配 9-10。真因（OCR 讀成什麼）未在畫面確認。
- 取消後下一筆「沒進過微信」退三次：上一輪 open 記的是「WeChat」，比對用「微信」。修：sameGoalApp。
- 電量「約80%（状态栏绿色电池图标）」實際 100%：數字檢查是整輪集合，別頁有 80 就過。修：guessedFromLooks 退一次、再說標未核實。
- 同句 1 分鐘內第二次發，複核把新氣泡當舊的說沒送出（輸入框空）→ 未核實。修：notSentButBoxEmpty。
- 「主人蓝海乐」被規劃模型判不是「蓝海乐」→ 找不到失敗。修：chatPlaceLine 備註名提示。
- 8da8c7f 的 noteSubject 用 Character.isNumber，「京」算數字→「东京明天」切成「东」（CI 1402 掛 1）。修：只認 0–9。
- 未修：微信語音模式點鍵盤圖示 4 次沒反應（21:22，游標在圖示上）；X 時間軸 441 s。

## 2026-12-05 20:30 蓝海乐 回報被擋（環境＋網關）

- 現象：第 8 輪回「蓝海乐」的都失敗或被小藍代發。原因①：大藍微信裡這位好友備註被 148 那輪測試改成「148测试备注」，搜「蓝海乐」打開後標題對不上。使用者 20:0x 要改回「主人蓝海乐」→ 已由大藍改好（已看畫面確認）。原因②：網關 check_send 要求標題完全等於「蓝海乐」，「主人蓝海乐」也會被擋 → 已修（私聊前備註 ≤4 字算同一聊天，群不算）。

## 214（2026-12-01 213 裝機當晚實測找到，本機已修、未編譯）
- 幻影圖片：微信聊天開著時企微打字→微信輸入列卡在上面＋企微視窗陰影→認不出輸入列→輸入框被當對方圖片，回報「し[图片]」並回覆（3／3）。修：Pixels.inputTop 整列不白時看單側 0.62＋邊緣白。
- 聊天翻上去後找不到輸入框（「没找准」「没找到输入框」，回覆 4 次都沒發）：底部輸入列上緣透出氣泡顏色。修：inputField 底部那條允許透色。
- 引用回覆已發卻回報「没有发出去」：辨識漏讀一個字（的）。修：XiaoLanSelf.oneDropped。
- 企微 pdf 已發卻回報「结果不明」：檔名讀成 ECholest218.paf。修：findFile 容許一個字母讀錯。
- 微信引用找不到原句（引→5），不帶引用就發。修：quoteSpot 加 oneHanMisread。
- 重裝後第一筆發圖片卡在相簿權限視窗 5 分鐘。修：開守候時先問（單獨提交 770366c）。
- 仍開著（移動方式，等使用者決定）：返回鍵短跳盲點——12-01 00:40、01:14 各一次點到視窗頂、聊天捲到最上（30 次短跳 2 次）；企微＋面板翻頁 22 次 1 次沒翻過去。

## 213（2026-11-30 使用者出門時在 212 上測「想不到的場景」找到，本機已修、未編譯）
- 新圖片發不出去（相簿最後一排沒看）、0 位元組檔案、企微側邊欄、微信＋面板太早看：見 a47e201 之前的 5 個提交。
- 企微聊天帶引用條→快捷列消失→兩視窗認不出、之後左右對調：企微聊天改用偏藍底色認（weworkGrey／chatGrey）。
- 微信殘留引用條→普通訊息變引用回覆：發送前點 ✕（quoteBarClose；退格清不掉）。
- 訊息含企微快捷列的字（客户转账…）→微信視窗被當企微、在企微亂回一句：快捷列只認短按鈕字、且不在微信底色上。
- 聊天最後一行含「工作台」／「邮件」＋「文档」→聊天被當企微列表：分頁列只認分頁標籤（tabPiece）。
- 訊息或預覽含兩個＋選單的字→以為選單開著、每 2 秒空點、不讀訊息：＋選單只認右上的短選項。
- ＋選單真的開著（滿列表）點標題列關不掉：改點搜尋列左端（menuCloseAt）。
- 守候開始時停在非聊天頁（檔案預覽、聊天詳情）→永久沒人管：記住左右各是誰（paneSidesV1）＋ XiaoLanPanes.tell；發送前核對渠道（otherAppsChat）。
- 停在通訊錄等別的分頁不切回、來指令用通訊錄搜尋：先點回第一個分頁（otherTab）。
- 另一個小藍鍵盤實例搶工作（微信 10 個字母只進 1～4 個）：鍵盤帶編號、只交給最後 HELLO 的那個、0.7 秒沒人領才照舊（KeyboardLink.Turns）；沒點過輸入框的失敗發送點輸入框重打一次。**未在真機驗（改到鍵盤擴充套件）。**
- 沒打出去卻回報已發送（上一則結尾相同）：鍵盤 2 秒內回「沒成功」就不拿舊訊息當證據。
- type 寫成字串的指令被無聲丟掉：數字字串照數字讀。
- 仍開著（移動方式，等使用者決定）：返回鍵短跳是盲點——16:08 點到微信的「＋」、18:24 企微連 3 次沒點中。

## 195（2026-11-28 194 裝機實測找到，本機已修、未編譯）
- N76 企微單獨「1」OCR 讀不出→那則沒回：頭像旁沒讀到行就用像素讀泡泡數字（bubbleDigits/unreadDigits）。
- N77 單字數字回覆時找不到要引用的那句：digitSpot 用泡泡數字找。
- N70b 企微選單「引用」讀不到→沒引用：quoteSlot 依鄰居推位置（企微转发↔添加至中間；微信提醒左一格）。待補：推出的位置點下去沒看到引用框要回 false。
- N78 圖片/語音回覆沒引用：quoteLine 回標籤，mediaQuoteSpot 依位置引用。
- N79 正常停共享只在 Echo 畫面顯示、沒通知：等超過 20 s 發一次通知。
- N70b 收尾：推算位置點了沒看到引用框→當沒引用（關選單／另一頁返回一次）；推前審：引用失敗一律重看畫面再找輸入框（免得拿舊畫面點到鍵盤）。

## 194（2026-11-27 193 裝機實測找到，本機已修、未編譯）
- N68 單獨「1」OCR 讀不出 → 紅點 N 往回數到舊訊息；改用頭像數（avatarTops）。N69 讀紅點後才進來的被漏；從預覽那行起算。N66 iPad 地球鍵位置（0.125, 0.969）。N67 送出核對錯一字誤報沒送出。N70 游標蓋住選單「引用」→ 移開再讀。N71 不確定錨點把舊「1」當新。N72 引用的句子被小藍鍵盤擋住。N73 企微引用泡泡被當圖片→問話被丟＋連環回報（嚴重）。N74 企微私聊引用被退格刪掉。N75 雜訊假名當訊息。模擬伺服器改成照看到的內容回答。

## 193（2026-11-27）本機已修、待 CI 驗證
- N46 紅點數字讀不到 → 像素讀（XiaoLanBadge）；N52/N60/N61/N63 → 單一入口 XiaoLanBatch；N47/N50b/N53/N54/N56/N57/N58/N59/N62/N64/N65 各自修，見 docs/test-2026-11-27-echo-188-night.md 末段。
- 風險：紅點模板用 iOS 系統字型畫，真機只驗過企微「2」；讀不到會走保守規則（只回上次讀到那行之後）。微信已轉文字的框是白色的假設未在真機截圖驗過（不符時會退回長按選單）。

# 问题与验证

## 2026-11-25 162
- 161 在 iPad 上：①韌體 home 高速甩過頂邊拉下通知中心 → 校準探測點擊沒到（日誌 calibration failed: Clicks aren't reaching the screen）；②App 名稱顯示 Pilot（沿用大藍 InfoPlist.xcstrings）、介面是大藍。162 已改，未編譯、未真機驗。
- 測試時我觸發了 3 次 iPad 系統動作（通知中心 2 次、回主畫面 1 次），使用者手動關掉；都在主畫面或小藍上，沒點到任何東西。
- iPad 一屏≈3900×5270 app 單位，歸零從畫面中間要推約 2–3 秒，比 iPhone 慢很多；可考慮請使用者調高 AssistiveTouch 追蹤速度（調了要重新校準）。

## 2026-11-25 小藍 iPad 版 161（未編譯）
- 161 全部程式（XiaoLanOrders、XiaoLanMedia、ChatToolLink、WatchMode.runOrder、設定頁、測試）都沒編譯過：本機沒 Swift，要推 CI 才知道有沒有編譯錯。
- 一個代理任務都還沒在 iPad 上跑過；iPad 版微信／企業微信的按鈕名稱、位置可能和目標文字寫的不同。
- 推測欄位：215–217 防騷擾、225 改群成員資訊、230 合併發送、235 點推薦項、305 移除排隊（用 selectList／duplicateMessageId 當 messageId）。
- 查詢類回傳的資料欄位名照引擎 bean 欄位推的（例如 507 用 nameList、508 用 titleList），要和客戶伺服器對過。
- 修正過的錯：我原本說「iPad 抓不到朋友圈原圖，有圖的跟圈發不了」，使用者糾正後改成打開圖片截螢幕、裁黑邊、上傳（不是原圖）。
- 寫程式時踩過：用 Python heredoc 改 Swift，`\n` 會被吃成真的換行（測試檔一處、XiaoLanOrders 一處，已改用編輯工具修好）。

## 2026-11-14 build 132 回歸問題（133 已改，未編譯）

c3 京東沒裝，連喊失敗用光額度、第 16–20 項沒做（A1）；c2 沒鍵盤打「首尔」被記成已打、重打被擋（A2）；c3 美團加號不計次、一份加到 10 件（A3）；g4、c1「未完整读取／未确认」沒被退回（A4）；g5、g7 游標被讀成待收貨角標（A5）；c3 星期幾算錯（A6）。明細 docs/build133-summary.md。

## 2026-11-13 build 131 回歸問題（132 已改，未 commit）

Codex 兩帳號都不能用時，豆包規劃的最後一段 done 只交一項（V）；帳號 1「模型不支援」每幾分鐘重試、帳號 2 到頂固定休息 30 分鐘不看 resets_at（W）；重讀主畫面先清空位置、過熱讀到 0 頁後全部走搜尋且 3 天不重讀（J2）；使用者測試中開 Lan Agent，0.5 秒前剛有動作被當成自己開的、連按兩次回主畫面後被停（X）；共享螢幕時每張畫面都讓整頁重畫，黃色按鈕按了沒反應（Y，使用者回報）；群裡舊訊息讓模型以為發過（N2）。明細 docs/build132-summary.md。

## 2026-11-13 build 128 兩輪回歸問題（129 已改，未編譯）

完成檢查拿本輪自己發的訊息推翻「最新三條」（3 次）；微信聊天一開停在舊位置讀錯最新三條；外賣最便宜的一份是加購品就判做不到（2 次）；購物車跨輪累加被當成多加而去減數量；Safari 搜尋後舊頁還沒換就讀結果；備忘錄寫完上下來回捲 15 次；右欄圖示在 App 重開後漏點（右邊框修正值從 0 學起）。

## 2026-11-10 build 113 第二輪問題（115 已改，未編譯）

沿用記下的路線換群時發錯聊天（路線沒有「點進哪個群」這步）；邊緣滑動在動畫背景頁面不捲動卻被當成有變化；完成檢查只看最後 40 筆而漏掉開 App 紀錄；一次回覆重複開同一 App。iPhone 計算機不吃 HID 鍵盤輸入（實測）。

## 2026-11-10 build 112 真機問題（113 已修，待真機驗證）

自動點取消誤判：點擊後 0.2 到 0.4 秒內還有最後一張畫面（Pointer.answerIfAsked）。從角落到右側目標中位數短少 0.07（Pointer.beyondReach）。輸入後無效位置標記不解除，連續被拒絕 48 次（AgentLoop.step）。未修：豆包在設定走錯路、點 Dock 圖示沒反應、中文輸入切換 App 迷路後停下來等人、手機發熱、系統寫入量偏高。

## 2026-11-09 build 111 真機問題（112 已修，待真機驗證）

指針修正撞到上緣後原路退回，多走 160 單位，之後每次跳點都偏（Pointer.look）。頂部細長目標跳點常不準（Pointer.tapNow）。點到左上紅色時鐘會跳出停止共享視窗，畫面全停且看不到視窗（Pointer.answerIfAsked）。完成檢查不知道日期、看不到點擊，誤退正確答案（AgentLoop.wrongClaim）。未修：豆包給錯計算機座標、點錯頻道後不一定退回、手機發熱。

## 2026-11-09 build 110 真機問題（未修）

Codex 逾時後默默換豆包且每個任務都卡 76 秒（PlusChat.swift:40、ChatGPTPlus.swift:198）；假完成 5 題（e02、f09、f12、f13、f16）；滑動會變點擊（原因未查清，安全問題）；滑動起點容差過嚴，連 3 次偏離就中止（Pointer.swift:15）；擷取重開反而弄丟共享；繞圈保險誤殺。證據與修法：docs/stress-2026-11-09-build110-report.md。

## 2026-11-09 iOS 擷取停住，App 仍顯示共享中

現象：07:23 起 frame_age 一直增加，所有任務啟動時「直接取屏尚未就绪」。根因：系統 SCStream 不再送畫面也不報錯（replayd Health：screenframeCount=0，_screenTimeSeconds 不動）。修法（build110，未上真機）：等畫面時 3 秒什麼事件都沒有，就用已同意的 filter 重開一條串流（VideoFeed.restartCapture、NativeScreenCapture.restart），15 秒最多一次。其餘 14 類原因見 docs/stress-2026-11-09-report.md。

## 2026-10-24 微信指令无法执行微信外任务

根因：WatchSettings.composePrompt 与 ownerTask 都明确限定微信内操作；主页任务执行器本身支持其他 App。

修复：显式开关 + 精确匹配的会话/发言人范围，跨 App 使用本轮授权消息原文。模型只决定是否要执行，不能替换主人指令。回报保存为单独待发项，失败只重试回报。

RED 证据：工作流 40050688780；WatchPhoneTaskTests.testAnEnabledOwnersRequestCanBecomeATaskOutsideWeChat 断言失败；其余 202 项通过。日志及 Headroom 压缩证据位于 ../tmp/codex-watch-red.log 和 .headroom.json（节省 1,200 tokens / 35.5%）。

GREEN 证据：工作流 40051367358，57e066330899ff5882cedf8d852045ab56dddfe0；设备 Release 编译成功，207 项 XCTest、包括新增 5 项回归全过。完整日志和包校验在 ../out/build45-wechat-phone-tasks；Headroom 对构建日志节省 7,123 tokens / 19.3%。

当前限制：微信显示名/OCR 不是强身份认证；一次下一个任务，等结果后再发下一条；真实手机点击、镜像与发送尚未验收。发送回报失败最多三次会停止守候，待回报保留供下次开始时续发。没有新增固件变更或设备设置改动。


## 2026-10-24 build 46 微信任务提速已交付
- 用户反馈慢；代码 f616a058a06abb9b6e2beec6b738303143f3974f，分支 codex/wechat-phone-tasks。去掉首次回报前 6 秒冷却；回报成功后 20 秒退避改正常 6 秒冷却（失败仍 20 秒）；守候/任务完成轮询改 0.5/0.1 秒；后台启动跳过 0.8 秒不可见动画。2 秒持续画面变化、5 秒检查限流、发送核对、文字校验、权限和停止检查均保留。
- 关键文件 WatchMode.swift、RunSession.swift、Shared.xcconfig；新增 watch timing 阶段耗时，不增加消息内容。路由 systematic-debugging / verification-before-completion，沿用现有规格作小范围调整，无子 Agent。
- 工作流 40099241832：Xcode 设备 Release 编译及 207 项模拟器 XCTest 全部通过，112 Swift 文件语法检查通过。仅固定等待调整，未增加镜像实现的测试。Headroom 压缩云端日志节省 7,137 tokens（19.3%），原文保留。
- 桌面 E:/桌面/Lan-Agent-build46-unsigned.ipa，4,985,868 bytes；SHA256 d0c46aae0589e087349e78018d81d478ab64b7113405f124ae8f02a8a7d4d47d。包/Widget build、中文开关、ZIP、无模型 key 和桌面 SHA256 核对通过。build 45 保留回退。
- 证据 ../out/build46-watch-speed/{verification.json,baseline-timing.json,optimized-timing.json,xcode-build-and-tests.log}。这些是源代码固定等待变化，不是实机加速比例。未安装/发真实消息/刷固件；下一步 T009/T013 真机验收并按 watch timing 对比模型、任务、回报耗时。


## 2026-10-24 build 47 日志 21 提速交付完成
- 已测试源码 744d3e727a647ed00ff134b46ab50eefdae2f415，分支 codex/wechat-phone-tasks。多会话巡查复用固定计划；后台钩子仅在没有成功解码的可用新帧时重建 GOP（其余恢复路径保留）；后台无离开动作时直接核验当前帧。包含 build46 等待提速。stale plan、文字/发送/隐私/停止/权限及动作后新帧验证均保留。
- 关键文件 ios/IPhoneAgent/Video/VideoFeed.swift、App/AppModel.swift、App/RunSession.swift、App/WatchMode.swift、IPhoneAgentTests/DecoderRecoveryTests.swift、Config/Shared.xcconfig。
- RED 工作流 40102025495：210 项仅新健康解码案例失败。GREEN 40102487275：Xcode 设备 Release 编译和 210 项模拟器 XCTest（含新增3项）全部通过。113 Swift 文件语法、JSON/plist、git diff --check 通过。设备上表现和速度仍需同任务对比，不能用单元测试代替。
- 桌面 E:/桌面/Lan-Agent-build47-unsigned.ipa、.sha256、Lan-Agent-build47-使用说明.txt。IPA 4,986,172 bytes；SHA256 0a9c978d042cbdea9ba988243337978f2e983162c941f1023d5d8d8d4bca16e3。App/Widget build47、ZIP、中文开关、无模型凭据和桌面 SHA256 均核对。旧45/46保留。
- 原日志和截图只在 E:/AgentStorage/esp32/out/logs21-performance/ 本地分析，未上传仓库。诊断报告区分 trace 跨度和动作done：39.17秒会话导航/52.87秒手机任务；输入动作14.36秒与854单元GOP恢复重叠。最后CancellationError对应用户手动停止。
- 证据 ../out/build47-logs21-speed/{verification.json,xcode-build-and-tests.log,checkpoint.json}。路由 systematic-debugging/TDD/verification-before-completion，沿用现有 Spec Kit 规格；未派子 Agent。Headroom 实际压缩诊断及CI日志（GREEN省7137、RED省7237 tokens），未更改模型代理。
- 下一步 T009/T013/T018：用户原BundleID签名安装47，真机同任务比较 watch timing / decoder 日志并验收低错误率。未安装、未发送真实消息、未修改硬件/网络/模型设置。没有其他待实施代码差距；仅真机验收待办。


## 2026-10-24 桌面旧版本清理完成
遵照用户要求，将桌面 build44/45/46 的7个旧IPA/校验码/说明文件送资源回收筒；桌面只留 build47 及其对应说明/校验码，最新版SHA256复核通过。以后新版验证交付后自动同样清理桌面旧版，用户偏好记入 memory.md。源码和原始日志不属于此次清理范围。工具拦下永久删除后，使用可恢复的回收筒方式完成，没有绕过删除限制。

## 2026-10-25：build 47 多会话漏读与反复切页
症状：目标未读会话打开后又退出，返回 {"chat":""}；一轮29.6秒并失败 kept going back and forth between two screens。根因：把多会话原始目标直接作为固定计划，缺少“已到目标则完成”状态分支。修复：状态计划＋本机完整标题导航完成，仍必须独立读取确认会话；不删除防循环/失效画面保护。验证：五项新增回归及云端完整测试进行中；手机端修复效果待新版日志验证。

验证补充：上述47导航回归的build48修复在最终源码0f1315e、CI 40105825214通过215项XCTest与设备编译；已完成桌面交付。真机验证待办，不声称测得成功率或总提速比例。47已消耗未读的旧消息不自动补执行。


## 2026-10-25 速度調查補充（未新增產品修改）
- 影片快慢不能歸因於 ESP32 算力；公開對應架構縮短畫面傳輸鏈路，模型往返仍有成本。
- 本專案已知導航回歸由 build48 修復且離線測試通過，真機速度和可靠度尚待新版日誌。不得由 215 項測試或演示影片推導成功率百分比。
- 影片作者精確版本、模型和網路條件未確認；直接取畫面遷移尚未實作或驗證。


## 2026-10-25 build49：有效静止画面等待与多余初始规划
- RED真解码合成帧重现：动作后已收到有效heartbeat仍耗时1.838秒；currentFrame只等新pixels，确认信号过期后进入snap并报snapshot did not decode a new frame。
- 修复轮询时持续使用完整usable(after:)条件，确认即可继续，画面落后／证据早于动作／broken仍拒绝。手机任务直接调用actor以省去额外初始planner，恢复路径保留。
- 最终设备编译和223项XCTest通过，包含48版导航回归等既有215项。测试不代表真机速度或成功率百分比；需49日志确认。原生iOS27擷取未接入，现有模型延迟／镜像带宽仍会影响总耗时。


## 2026-10-25 build50：聊天页退不回列表／重复耗时
- 根因：发送checked paste+Return在AgentLoop中直接done，发送计划的返回没有执行；无须回复时直接goBack但吞掉错误并忽略屏幕，失败仍立即继续扫同一会话。日志23重现18次/约92秒循环，读消息占约61秒。
- 修复：发送只发送，独立pending返回以本机完整标题定位左上返回按钮，核对列表标题和四底部标签；单次本机动作不成才做有界模型导航；返回未确认不再读/发/执行任务，退避20秒、四次失败停止。
- 首轮新增代码的MainActor默认参数编译错误已修；最终设备编译、231项XCTest全通过（保留原223项），117Swift语法与交付包50核对通过。原始日志只本机；真实手机行为和整体速度待新版日志验收，不能用测试换算成功率。


## build51 / 50版交付后复查修复 — 2026-10-25
- 已修：前景/操作中暂停误计导航失败；列表OCR要求四标签过严且未验横向列；既存模型决策超时/坏JSON提前消耗消息历史。
- WatchListReturn改arrived/deferred/failed，仅真失败累加；列表要求标题和至少三个正确列tab，容忍漏认一个；WatchMode在模型失败/坏格式时回滚history并fail check，明确有效空回复仍正常记录。保留50版发送/返回分离、49提速和48先读消息顺序。
- RED1 40113904071：238项5失败，原231通过；RED2 40114372304：241项7失败（加模型超时/坏格式2）。新增10测试包含真实iOS Vision读取合成画面；GREEN1 40114949695编译检出缺await，已修复。
- 设备Release与241项XCTest全通过，GREEN40115040451，源码f9d3a6801fae7f310d9a4c0a4bf94d1f6254c120；118Swift语法、13JSON、4plist/entitlements和diff通过。App/Widget51、ZIP、minimumOS18、无模型预设、新二进制路径和桌面hash均核对。
- 未操作真机微信；实际返回、暂停恢复、模型失败重试及整体速度待真机日志验收，不能给出实际容错率/提速百分比。未改固件、网络、账号、模型或签名。


## APK性能分析限制 — 2026-10-25
- 无新增App改动；静态分析不构成性能测量。肉包/尖椒存在部分反编译失败，关键机制已核对，不对未恢复路径或云端行为作确定性结论。51真机验收仍待日志。报告../out/apk-performance-review-20261025/APK性能机制对照.md。


## build52 / 保留51回退的本机单会话导航试验 — 2026-10-25
- 改善候选：51在单会话列表页先试readChat，随后导航再读取，存在可避免模型调用；52确认列表行后直接点一次并核对目标。实际收益待真机日志。
- 防护：预览提名、同名/截断拒绝快路；过期/错误目的地不能继续读/发送；前景暂停不记检查失败。
- RED40129055561：254项中15个预期断言失败，均为新快路测试，原241通过。GREEN40129446177：设备Release与254项XCTest全部通过，源码551ef25368e7de76095914abd41089ed3a5305bc；含新增13项和真实Vision读取合成列表画面。120Swift语法、13JSON、4plist/entitlements、diff、App/Widget52、ZIP、minimumOS18、空模型预设及桌面hash核对通过。
- 本轮没有改固件、网络、模型、账号权限或签名。没有真机测速，不能承诺全任务提速比例。新增快路主要省单一目标从列表进入时的试读/导航调用；51原有已在单一聊天直接读取的行为保留，不把它当新提升。多会话及复杂跨App任务本版没有新增快路。


## 2026-10-25 build58

- 日誌28：主人任務重複發送「你好」；角落小偏差誤標校準失效。已修，待真機確認。

## 2026-10-25 build57

- 日誌27：輸入框點偏、無鍵盤仍輸入、校準學了邊緣探測點（x ±4%）。已修，待真機確認。

## 2026-10-25 build56

- 多會話打開與發送都靠 agent run（慢）；已改本機 OCR＋紅點＋標題核對。限制：同名會話、預覽太短、紅色頭像可能誤判（誤判只多讀一次）。

## 2026-10-25 build55

- 日誌26：重複發送、回報發錯會話、暱稱可冒充主人。已修（build55），待真機確認。

## 2026-10-25 build54

- 日誌25：微信座標正確但落點錯；saved span 494x1110 vs 實際約 445x620，單次修正從角落跳到 Watch。已修（263999a），待真機確認。

## 2026-10-25 build53
- 已修复：52首次守候被前景暂停、停止后旧启动仍继续、明确THINK/DO标签同一行反复解析失败、截图/录影/历史执行及导出无限累积；新增20项测试，GREEN274项0失败。
- 已修复本轮编译错误：AboutView不能直接修改AppModel.log(private(set))，通过AppModel.clearLog()清空。
- 构建环境：旧仓库付款/额度阻止已记录；用户授权的新私人仓库运行成功。
- 未解决/需真机：模型将主画面误认白板画布；未验证实际点击落点、完整任务正确性或速度。51保护保留，53为测试版。


## 2026-10-26 — logs(32) / build71

Fixed in source (400d296): clipboard fallback hardcoded WeChat; OCR-joined QWERTY labels not recognized; bare retry「重新去做」lost original goal; planner records hid repeated unchanged gestures; automatic done after unverified send; failed send gestures recorded as sent. 340 XCTest pass and unsigned device build succeeds.

Known verification gap: no physical iPhone install/test yet. Clipboard restore requires matching fresh readable source content and layout; if the screen changes or cannot be verified it deliberately stops without pasting. No claim of universal task success.


## 2026-10-26 — logs33 / build72

Fixed in source d8555a1: an entire due-message batch required owner proof, so unverified old files blocked an individually valid task. Bare filename/[文件] OCR differences made historical cards look new; file-only cards triggered irrelevant replies. Acknowledgements now reference the selected command.

Build71 regression addressed: paste fingerprint included the input field, so transient Pinyin/clearing state could reject the same conversation. Fresh source capture and comparison above the input field pass a targeted regression. Exact internal source frames are absent from logs33, so device confirmation is still required; wrong-app rejection remains. 348 XCTest and device build pass.


## 2026-10-26 — logs34：正确输入被自动删除并改用粘贴（build73修复）
- 根因：旧 shows 把候选词和输入框一起计数。候选你好→输入框你好且候选改变时，前后同为1，被判输入失败；typedQuickly 和 quickSend 自动 Cmd+A/Backspace 后粘贴，未确认粘贴也会被删掉重打。
- 日志：14:05:08Z拼音，14:05:11Z清空，14:05:31Z粘贴目标内容不匹配后paused；未执行发送。原始内部源/返回画面没导出，无法从这份附件确定返回错App还是同App画面/OCR变化。
- 修复：键盘以上核验完整文字；识别不确定时保留输入、继续视觉核查，拒绝盲目重打，明确修正后恢复；快速发送保留输入交接。不确定不再自动清空、重贴或将其计为拼音失败。
- RED357测试12失败→最终359测试0失败，unsigned设备版编译成功。补粘贴源/返回本机诊断和具体失败回报；仍保持目标不明停止输入。真机导航、候选和发送仍需设备验证。

## 2026-10-27 性能分析补充
日志34的75.743秒/13次actor调用属于单次失败样本；视频不足以证明模型更强或量化速度倍数。build73处理误删和输入保留，画面延迟及整体执行效率仍需实机验证。详见视频对照报告。

## 2026-10-27 可行性边界
用户当前为iOS27，不能再根据旧日志26.7.1将其判为系统不支持。直接取屏有助于移除视频绕行，但中文输入、任务完成判定和模型耗时仍需单独处理。当前6动作计划遇tap会重新取景，不能为提速全局取消。

## 2026-10-27 硬件推断纠正
此前根据检出源码USBHID示例断言用户实际USB连接，已由用户否定。实机无线，禁止以USB作为运行前提；实际固件版本/协议待核对。修正docs/ios27-capture-feasibility-2026-10-27.md，未对尚未验证的无线适配或token节省比例作完成声明。

速度统计注意：metrics.steps是累计数据，本轮用相邻导出共同前缀一致性检查隔离新增13步；不能将此前任务计时重复算入当前过程，也不能将页面稳定等待和暂停等待全部当成传输耗时。

日志35新增：启动前台可通过，退后台后画面落后板约67.583秒，snap传输失败/超时，0模型调用。错误文案称无法解码但decode_errors为0，不能以此认定iOS27不支持H264。旧MetricKit报告不是本次证据。未修复，禁止宣称73已通过任务验收。


## 2026-10-27 — build74 iOS27 direct capture preview

User-approved native whole-display preview completed; existing wireless controls and build73 input safeguards preserved. Skills: spec-kit-orchestration + test-driven-development + ponytail; review used scoped source inspection, Jev advisory scoring and CI. Spec/plan/tasks/quickstart/review: specs/002-ios27-direct-capture. Source8e8248645be1276daf5333b975c369225126a061; final CI40407538020 passed 8 policy + 368 simulator tests and device Release. Artifact E:/桌面/Lan-Agent-build74-unsigned.ipa, SHA256c1f1ee76575e01610e03f2e3bed9421ebfc5f4ab77e8018e9c9c79e548c2aaca. Inspected build74/SDK27.1/backgroundscreen-capture/linked framework/no signature/ZIP integrity. No new firmware, hardware, USB or cloud frame-streaming requirement. Device-only system consent/cross-app/background/cursor/gestures/input/CPU/thermal and matched speed comparison remain pending user-installed signed build plus exported logs. User asked storage: existing bounded app-owned diagnostic retention was verified and explained, no Photos writes introduced.


## 2026-10-27 logs36: confirmed bugs, repair under validation

- Mouse finder accepts a blinking insertion caret as a nudge, causing a large wrong correction and typing p instead of sending. Reproduced caret coordinate is (0.1683, 0.4840), closely matching the observed false mouse location.
- A successfully acknowledged click is mistaken for successful sending; corrections are blocked even with the same corrupted draft visible. Recovery is now limited to positive draft-corruption evidence and a bounded number of attempts.
- Prefix matching wrongly verifies 你好p as 你好; IME first candidates turn long report prefixes into homophones. Full-text checks and exact clipboard preference address these separately.
- Missing OCR keys hide a visible keyboard and contaminate text counts with suggestions. Ordered-key recognition now tolerates omissions.
- Final CI and phone validation are pending; details in docs/logs36-input-send-review.md.


## 2026-10-27 build75 additional findings
- Ordinary tasks bypassed exact text routing because fastText defaulted false. Multiline code and short unsupported scripts now enter the common paste path. JSON quoting preserves code text that the old line protocol truncated/stripped.
- Existing learning was real but hidden; added observable provenance, use counts, eligibility/review status and bounded clear/delete/disable protection. Legacy lesson JSON arrays still decode.
- Remaining regression checks include punctuation/operator preservation and stopping before keyboard Enter/Tab fallback when exact paste is unavailable. Pending simulator outcomes; no claim of physical phone accuracy.

- Build75 boundary fixes: retain punctuation/operators when verifying OCR text; refuse multiline/unsupported keyboard fallback when exact paste fails. Device build passed; full simulator result pending a98364c. The temporary test-only inaccessible task setter was corrected before delivery.

- Build75 final: logs36 and shared text/learning regressions pass with full CI (393 simulator + 8 capture tests). No remaining failure observed in automated checks. Actual iPhone input/tapping and app-specific behavior remain unverified. Old build outputs cleaned at user's request; latest build75 re-hashed afterward.


## 2026-10-27 logs37: confirmed defects under repair
- First send tap takes the open-loop path; acknowledged HID delivery is mistaken for sending. A complete unchanged draft cannot recover and expires in read-only verification.
- Precision aiming falls through to click when no pointer is found, a correction loses it, or corrections do not converge. RED regression confirms all three.
- Five internal report/navigation runs hide owner task frames from export. Retain the existing bounded run history without increasing local or export byte limits.
- Physical Claude outcome is not reconstructible because its frames are absent. Do not claim this export proves the exact Claude landing or a completed real-device repair.

- logs37/build76 code defects closed by sourcef9531e9 and passing CI1926117: open-loop first send, unverified precision-click fallthrough, wrong post-probe position, unchanged-draft lock, missing task export window.401+8 tests pass. Actual Claude outcome in logs37 is still unknown because its frames were missing; build76 phone behavior remains for external acceptance.


## logs38 confirmed regression
- A visible new acknowledgement is rejected by the actor; WatchMode requires sent=true and discards the authorized owner task. Fix independent receipt verification and remove acknowledgement as authorization prerequisite. Pointer withholding occurred once but second verified send succeeded; do not conflate it with root execution failure.


## logs38 repair validated in CI
- Fixed lost owner task after a false acknowledgement failure; confirmed receipts complete before the actor can retype. Full-reply anchor tests reject stale/missing request, wrong operators and same-prefix messages. All408+8 automated tests pass at480db61. Phone behavior remains unverified; do not equate simulator/CI success with physical completion.


### 2026-10-27 logs39 checkpoint
logs39 confirmed: maxCheckError=5%; applyProbe saved before verification; missing check tap returned success; interior OLS offset extrapolated into status region; watch returned with unverified top-left tap. Same X units show Y-dependent landing, incompatible with separable constant-speed diagonal assumptions.


### 2026-10-27 build78 implementation checkpoint
- Active goal: repair logs39 calibration >2% and native stop-sharing alert after top-left back taps.
- Source 6ea708b758758e5183dfa83a5f5b8732315a4c12. Build78 full CI 40441518572 running; device compile previously passed at 9751904, final adds homing consistency for gesture starts.
- Changed ProbeMap/ProbeMotion, Pointer provisional persistence/motion version, AutoCalibrator, TouchCalibration, WatchListReturn. No capture or firmware changes; wireless only.
- RED f011955 / 40439396466: all five regression tests failed, seven assertion failures. Final suite adds thirteen regression methods.
- Raw logs and frames remain outside Git: E:/AgentStorage/esp32/log39-inspection. Sanitised diagnosis: docs/logs39-pointer-calibration.md.
- Next: inspect full CI results, repair failures if any, verify IPA build/hash/arm64/ScreenCaptureKit, deliver desktop build78, delete superseded77 and temporary cloud test artifacts only after verified new package. Update PR1 and final docs. No physical phone verification available.


### 2026-10-27 build78 delivered
- Source 6ea708b758758e5183dfa83a5f5b8732315a4c12; CI 40441518572 passed Release build, 421 simulator tests (13 new regressions), 8 capture-policy tests, zero failures.
- Verified desktop E:/桌面/Lan-Agent-build78-unsigned.ipa, 5,267,769 bytes, SHA256 072d43b2f0756558fcc88173720fcc50d77d2c0a337cecf956a00bad5c1afd30. Build78/arm64/ScreenCaptureKit and ZIP integrity confirmed.
- Removed obsolete desktop77, duplicate downloaded78, and old cloud build/test artifacts after new package verification. Preserved source/Git and original diagnostic ZIPs.
- Fixed measured movement mapping, provisional multi-point calibration <=1.5%, legacy calibration migration, gesture homing consistency and middle-edge WeChat return. No USB/firmware/capture API changes.
- Remaining: actual phone installation/calibration/task validation; no physical phone attached. Do not claim real HID accuracy from simulator results.


## 2026-10-27 build79 / logs40 checkpoint
- Goal: fix repeated build78 calibration residual 2.1% without loosening accuracy.
- Evidence: v34 metrics curve=true rev20; identical move 140 265 differs by 5.1% in x. Matching firmware uses random Bezier paths even for axis-only move commands.
- Change cb6d2f2: query curve before mapped home, disable and require off acknowledgement; explicit unsupported-command only permits old straight firmware; invalidate old motionVersion1; 7 sampling + 4 fresh checks, optional bounded refinement.
- Validation: RED run40444842738 reproduced 7 failing tests / 10 assertions out of8. Final build79 Release and complete tests pending.
- Skills/routing: systematic-debugging + test-driven-development. Spec-kit triage resolves to bounded bug fix after logs40 identifies firmware mode, so no core model rewrite. Headroom processed log40 calibration evidence locally.
- Paths: ios/IPhoneAgent/Agent/ProbeMap.swift, Pointer.swift, App/TouchCalibration.swift, tools/pointer-motion-tests, docs/logs40-straight-motion.md. Raw evidence stays E:/AgentStorage/esp32/calibration78-inspection.
- Next: inspect CI, repair failures, verify IPA build/arch/hash, then replace78 and clean old outputs. No physical phone attached; no USB/firmware changes.

- build79 CI attempt1: Release + both policy suites passed. Simulator runner restarted during Logs36RegressionTests.testLongChineseReportUsesExactPasteBeforeHomophonePronePinyin; no assertion failure shown. Distinct passing tests: 422. Full job attempt2 restarted with identical cb6d2f2 source; package delivery remains blocked on successful validation, not user approval.

- build79 verified/delivered: CI40445212700 attempt2 all423 simulator +8 motion +8 capture tests passed; prior interrupted Chinese paste case passed9.938s. Source cb6d2f2. Desktop E:/桌面/Lan-Agent-build79-unsigned.ipa, 5269969 bytes, SHA256 8c3f2d71cea78493ed471ea473a3c95ad2a2fe9f2e1b2779edd1ca2abb22a016. ZIP/arm64/ScreenCaptureKit/build79/extension79 verified. Old78 + checksum and duplicate download removed after hash check. Raw logs retained outside Git. Physical iPhone landing accuracy still needs installed-device validation; no USB or firmware change. Permanent motion tests live in ipa.yml; temporary RED workflow removed.

- 2026-10-27 build80 in validation: user requires Bezier preserved; build79 persistent curve-off withdrawn. logs41 confirms repeated y=.09 -> .109 despite straight mode. Plateau midpoint pooling and invented zero-origin low inverse reproduced RED (run40450951228); fix retains measured flat intervals and low-end gain. All real scatter and 1.5% fresh-validation requirement retained; no firmware/USB/raw-log upload. Source6f213bd, CI40451309403 running; no package delivered yet.

- build80 complete: CI40451309403 attempt1 passed Release +423 simulator +12 Bezier/map +8 capture tests. Desktop E:/桌面/Lan-Agent-build80-unsigned.ipa (5269123 bytes), SHA256 c2795d45fbb81e1f6df82729e0340fc586573c600a36d886e4a772d72ddd1b76; ZIP/arm64/capture/build80/extension80 verified. Source6f213bd. Superseded79 desktop/cloud package and duplicate downloaded IPA removed after new hash check. Bezier restored for calibration/runtime; real landing accuracy still needs installed-phone confirmation. Key source ios/IPhoneAgent/Agent/ProbeMap.swift; record docs/logs41-bezier-calibration.md. No firmware/USB/raw-log upload.

- logs42 follow-up: build80 still fails eight fresh rounds; curve on confirmed. Identical150/150 varies X0.541–0.604; per-axis map cannot certify random/coupled motion. Reusing existing bounded visual aim for measured curved calibration/runtime; no curve/firmware change. RED source f9b616c; run40455498579 in new private caoshihui5211314-cloud/esp32-iphone-agent-build, main account invitation accepted. Production unchanged pending RED. Local evidence E:/AgentStorage/esp32/logs42-inspection; plan docs/logs42-feedback-positioning.md.


## 2026-10-27 logs42 / build81
- Root cause: original Bezier long moves have variable gain and cross-axis effects; a fixed independent-axis map could look fitted while fresh physical checks missed by1.6–6.7% (one12.9%). No curve disabling or tolerance inflation used.
- Fixed in source70e5094: feedback-required calibration persisted through restart; normal click/press withheld on missing/uncorrected endpoints; raw scatter retained independently of corrected real-click quality.
- Fixed pixel finder: subtract actual observed nudge translation/2, rather than guessed shift/2.
- Review regression reproduced then fixed: exact centre-at-edge requirement blocked back/app switching. Scoped system gesture inset validation and recheck after bottom pin preserve these gestures; normal taps/calibration remain exact.
- Validation CI40457162983:434 simulator +20 independent policy tests passed,0 failures; unsigned Release and app/extension81 metadata/hash/arm64/framework verified.
- Remaining: physical iPhone execution not available locally; no promise of hardware precision from simulation. Raw evidence stays E:/AgentStorage/esp32/logs42-inspection, outside Git.

## logs43 / build82
- build81 withheld every ordinary tap the pixel finder could not see; the home screen hides the translucent pointer, so every watch run failed at step 1 and calibration checks failed on grid/probe dots. Fixed in 3959f4d (unseen ordinary tap → calibrated estimate; plain board during checks). Precision taps stay strict.
- Fixed in build85: unrelated lessons reached the watch task (bigram Jaccard ≥ 0.2 now required); self-learned lessons reset once.

## logs 2026-11-06 / build85 → build86
- 10 of 12 paste hops ended "lost, original target unverified": no reply ever went out. Three causes in the trace frames: (1) the back button's unread count changed 321 → 322 during the hop and the return check compared it as text; (2) WeChat banners for other groups covered the title on the return frame; (3) 8 s spent aiming in Lan Agent, iOS re-ordered the app switcher, the reverse swipe did nothing and the hop threw "did not leave Lan Agent".
- Fixed in build86: number-only OCR pieces not compared; up to 3 looks (0/2/4 s), each fresh and equally strict; reverse swipe that stays in Lan Agent is followed by one forward swipe, source check unchanged.
- Not code: watch chats ["测试群","主人蓝海乐"] with senders ["蓝海乐"] → owner false, phone tasks never ran (app already warns in the log); the phone uses 9-key Pinyin, which forces every Chinese reply through the paste hop.
- Release builds were never stripped (`xcodebuild build`): 79k symbols / 5.95 MB of the 9.6 MB binary. Fixed in build86 (DEPLOYMENT_POSTPROCESSING) with a CI guard.

## logs 2026-11-06 evening / build86 → build87
- Nothing sent: the paste hop now filled (3rd look matched), the text was in the box, but the confirm-send run tapped the keyboard's 发送 key (0.863, 0.886) as a precise tap; the dark keyboard hid the pointer, 6× "pointer not found", withheld, "3 errors in a row" (76 s, 16 model calls). Owner task "去给测试群发个消息" typed 你好 and stuck the same way. Fixed in build87: a tap on the keyboard's bottom-right key with a keyboard up is sent as Return.
- Jitter: requiresFeedback made every ordinary tap search for the pointer; 31 searches found it 6×, ~5 wiggles per tap, 4.6–6 s per tap; 13 "lost during correction" then clicked at the estimate; all 10 taps still landed. Fixed in build87: ordinary taps open-loop on the map; precise taps / edge gestures still aim; app switch aims once.
- Learning: RouteBook replayed 6 navigation runs without the model (1 stopped at a changed label); lessons are only text tips and could not fix a mechanical failure.

## logs 2026-11-06 night / build87 → build88
- Sends now work (Return): "pressing Return instead" → "sent message verified", 测试群 你好 sent.
- Back-and-forth in 主人蓝海乐: the unread-check task text never changes, so RouteBook learned "tap 主人蓝海乐" and replayed it each check ("route: replayed 1/1" → 0 new messages → return → again). Fixed: learnedRoutes off for the unread check and the return fallback.
- Back swipe: 13/13 edge swipes failed, each followed by a model run tapping the chevron (55,86) 7/7. Fixed: WatchListReturn taps the verified chevron first, swipe second. The return fallback had also learned a junk route (label "20:21").
- Claude 发送 at (0.908, 0.543): above the keyboard, so not Return; precise + pointer unseen → withheld 17× → fail. Fixed: unseen precise taps click at the estimate while calibration is trusted; seen-off-target and stale calibration still withheld.
- First send run opened 小柳 and another group (model's row guess). Fixed for watch send runs: list taps snap to the target chat's OCR row.

## logs 2026-11-06 21:03 / build89 → build90 ("Claude 你好" twice)
- Learned send button worked on run 2 ("send: the learned send button … score 1.00"; Claude part 35 s → 29 s), but round 2 took 207 s vs 156 s.
- Ack paste hop: Claude sat between WeChat and Lan Agent in the app order; 2 swipes there, the 2 reversed swipes stopped in Claude; return check refused 3× (correct) → 65 s model run (Home ×4) failed the same way. Fixed: watched WeChat chats are reopened by weixin:// after filling the pasteboard.
- Owner-task route never replayed: learned from inside WeChat, run 2 started on the Home Screen. Fixed: RouteBook.entry joins at the step learned on the current screen. An old route's anchor "20:20" stopped replays: times/counts never anchors.
- Walk back after the phone task tapped (0.06, 0.088) twice in Claude (its menu). Fixed: afterPhoneTask skips blind back taps.

## speed / build90 → build91 (same logs, "second run barely faster")
- build89 session: 44 steps, frame wait 40.7 s, LLM 85.6 s, HID 33.6 s; 18 steps waited ~2.07 s (the settle cap), 11 stale plans, 53 model calls.
- Cause: direct capture publishes every changed pixel; the blinking caret kept `updated` fresh, so settled() always hit `most` (2 s per action, 4 s at task start). Fixed: VideoFeed.changedAt from a 24×48 look below the status bar (cell diff > 16), settled() waits on it.
- Same caret made plans stale (Vision.changed fine pass ≥ 6 px). Fixed: stale check passes caret: true (one thin upright stroke is no change); action results keep counting it.
- Ack "收到，我去处理。" (8 chars > 6) always pasted. Now WatchSettings.taskAcknowledgement = "收到", typed as pinyin.

## logs 2026-11-06 21:51 + 2026-11-07 22:59 / build91 → build92
- Reports never sent (11-07): after the phone task used Clock and a drawing app, Lan Agent was 3+ apps back; 6 hops "Lan Agent not reached after 2 switches", watch stopped. Fixed: second attempt opens Lan Agent through Search (Home, swipe down, type "Lan Agent", Return) when the source is a watched WeChat chat (reopened by weixin://).
- 2/5 weixin:// returns failed "stable content text not matched" (11-06; frames rotated out). Fixed: watched WeChat chat verified by its navigation title; input box tapped (0.45, 0.925) when the keyboard is down.
- Unread checks went to the model every time (target 蓝海乐 rarely in view → .unknown): 2 calls, 7–11 s, opened 主人蓝海乐 4× with 0 new, once 虾笔刀陪跑学员元群(93). Fixed: out-of-view listed chats are not unread.
- Alarm + draw + message task failed twice at the step limit: ~35 swipes on the hour wheel (hold-swipes still overshoot in curve mode). Fixed partly: AgentLoop refuses the 2nd wheel swipe (thought mentions 滚轮/wheel/picker) with "tap the centre number, type 0800", twice per run. Not verified that the Clock wheel takes typed digits on iOS 27.
- "你去给我画一个" (11-06) also hit the step limit; trace rotated out, not analysed.
- Route anchors "它" and "可按住转文字" stopped replays; 1-char anchors dropped (placeholder text still possible).

## logs 2026-11-08 00:01 / build92 → build93 ("doesn't work, slower")
- Model service slowdown, not app: doubao-seed-2-1-lite first token 11.5 s avg (15–16 s headers), vs 1.3–1.4 s on 11-06/11-07 with the same prompt size (~4.4k tokens). Two report runs took 68 s / 155 s and were stopped by the user.
- App-side waits were fixed as intended: step frame waits 0.15–0.9 s (was ~2.1 s), start settle 3.4 s (was ~7 s). Paste hop with weixin:// filled.
- A report pending at Start went to a model run from the Home Screen (quickSend requires Lan Agent in background). Fixed: within 15 s of Start, hopToWeChat opens WeChat by URL, then the quick send.
- 4 stale-plan drops in one report, each a 7–15 s model call. Fixed: an action with a target acts on the first stale look when nothing changed near it (Build14ReviewTests updated).

## logs 2026-11-08 00:24 / build93 — analysis only (user: stop fixing, discuss first)
- Worked: local unread checks 0.3–0.5 s, 0 model calls; wheel guard → model tapped centre and typed 08/00, alarm set to 8:00; WeChat by URL at Start; URL return in the paste hop.
- Failed: (1) ack "收到" 45 s — quick pinyin typed but not confirmed by OCR → inspection run (6 calls). (2) Result report never delivered: Lan Agent unreachable after the multi-app task, Search route failed 4/4 (no frames saved; cause unknown), then direct capture dropped ("超过 2 秒未收到系统画面确认") and the watch stopped. (3) Alarm+sun+message: 308 s, 42 calls, step limit; ~20 steps only to open Clock (pinyin 时钟→始终, then "clock" → Google → App Store). (4) App relaunched 9 s after the first Start, during a walk tap; no crash report in the export. (5) Model first token avg 5.1 s (29/70 > 5 s), vs 1.3 s on 11-06.
- Structural: Chinese text depends on the paste hop (Lan Agent must come to the front), which breaks whenever other apps were used; multi-part phone tasks do not fit 40 steps at ~7 s/step; failures without saved frames cannot be diagnosed.

## 2026-11-09 build95 phase B notes
- Our keyboard shows no letter keys, so "keyboard up" checks miss it: focusBox (quick send) and the paste hop's box tap now skip when the keyboard reports in, else the tap would land on its 空格/換行 key.
- Known limit: apps in the dock have no label under the icon, so `open` cannot learn their spot; they are opened by Search each time.
- To confirm on the phone: board Enter sends in WeChat/Claude while Lan Agent's keyboard is up (phase A ③ typed, sending not yet confirmed).

## 2026-11-08 logs(9) build95
- Globe taps did not switch to Lan Agent: a pointer click on the globe opens nothing/menu toggling; menu needs a long press (user). Fixed build96 (hold + menu pick).
- Every tap re-homed to the corner (Pointer.moveTo rehomes whenever ProbeMap is set; X then Y moves). build96 only fixes same-spot repeats; nearby moves pending (build97).
- WeChat resumed old work: WatchTaskReply persisted in UserDefaults is resent at watch start; navigator prompt "already in a chat in scope → done, don't check unread" picked out-of-scope 小柳、. Pending build97.
- Mirror never connected: board waited for xiaomi_804/HUAWEI-510, not on the phone's Wi-Fi within 30 s. Needs user's network info.
- Alarm task: model did not use `open`, pinyin typed 始终, wandered to Google/App Store, step limit.

## 2026-11-08 logs(11) build96
- No reaction to a second task: watch baseline dropped while the direct capture was quiet (mirroring false). Fixed build97 (watchable).
- Lan Agent keyboard reports in >1.5 s after the menu pick on first start; Return right after the keyboard's text did not send. Fixed build97 (4 s / 0.6 s).
- Redundant report "已在微信会话…中回复收到" after a reply-only owner task. Open.

## 2026-11-09 build98
- App send button blocked with direct capture ("Start Screen Mirroring"): checked the board's AirPlay state only. Fixed build98.
- Keep-awake never nudged a still direct-captured screen (live needs ≤2 s confirmation): could lock, watch blind after 3 min. Fixed build98.
- One listed chat was tapped without a red mark. Fixed build98 (one list path for all).
- Redundant report after a reply-only task: by design (sent after the task finishes, user 11-09). Closed.

## 2026-11-08 logs(12) build98
- Owner's task never seen on the list: top row (0.145) and long previews (to 0.94) were outside the row filter; preview heights not smaller; OCR misread one char. Fixed build99.
- Taps past the calibrated x range (0.864) overshot (0.899 → 0.975): alarm ✓ never hit. Fixed build99 (right-border approach).
- Watch start ran the model with Lan Agent in front (opened an unlisted group, then a listed chat with no red mark). Fixed build99 (WeChat by URL, local list).

## 2026-11-08 live test (build99)
- open App by Simplified name on a Traditional phone: never found. Fixed build100.
- Alarm ✓ missed 0.027 low, clicked again in place until the step limit. Fixed build100 (taps around a dead spot; y last).
- Mid-run "直接取屏尚未就绪" pause: 1-unit nudge invisible. Fixed build100.

## 2026-11-08 build104 live session (fixed in build105)
- WeChat banner covering the title → model read the banner's sender as the chat → group talk answered into 主人蓝海乐 (privacy risk). Fixed: centred navigation title via local OCR, banner waited out.
- Reply stayed in the input box: board Enter does nothing while Lan Agent keyboard is up. Fixed: keyboard return (newline), board Enter fallback.
- flickhome sometimes opens the app switcher; page scan swiped into the App Library; app opening failed for 备忘录/美团/微信. Fixed: Home verified on screen, App Library search.
- Part done refused by whole-task checks; refused count not reset after help; single-part tasks never reached Codex. Fixed.

## 195 再審找到（未修）
- N80 N76 只在紅點模式補讀泡泡數字：聊天開著時新進來的單獨「1」、紅點數字讀不到時仍會漏。→ 已修（本機）：每次讀聊天都補讀。
- N81 群聊補讀的數字行發送者用上一則別人的名字 → 已修（本機）：取泡泡正上方的名字行。
- N82 群聊名字行和泡泡數字黏在一起，群裡單獨數字永遠讀不出 → 已修（本機）：只看泡泡紙色列。
- N83 群聊發送者名字 OCR 錯一字（主人监海乐）就送給伺服器 → 已修（本機）：只出現一次且差一字就改成常見的那個。
- N85 N80 帶進來：舊的單獨數字前一次被擋住、這次露出來會被當新訊息 → 已修（本機）：只收歷史錨點與我的回覆下面的。
- （編譯）paneQuote 同層 guard let menu 重名 → 已改名 pressed。
- N84 群聊泡泡從名字行開始框（N82 只差 1 像素碰巧對），名字行高就框錯／重複插入 → 已修（本機）：bubbleTop 找泡泡頂。

## 197 前（2026-11-28 實測）未修
- N90 模型規劃的指令（建群 206 等）在 iPad 分屏不能用：Codex 座標 y 偏約 2% 點到隔壁按鈕、畫面一變跑去另一邊視窗；使用者還沒選「固定步驟」或「修模型點擊」。
- N91 iPad 短於 640 單位的移動（和守候每 25 s 的 8 單位保活小晃、aim 側向小推）沒有貝塞爾曲線：開發板把曲線限在這段移動自己的框裡 → 直線（使用者：「必須强制走！不要設立門檻！」）→ 已修（本機 197）：PadCurve 不設門檻、短的弧 8–16 %、照 padShortTable 放大整條曲線；靠邊縮弧不退直線；padSlowNudge 也畫弧。只有游標位置不知道時（慢速推邊）仍直線。
- N90 → 已修（本機 197）：群指令 206/207/219 改固定步驟（XiaoLanGroups，不再交給模型）；其他模型規劃的指令在 iPad 上，想法裡寫了要點的字、附近 0.05 內讀得到就改點那個字（TapSnap）。「跑去另一邊視窗」未另外處理。
- N78 → 已修（本機 197）：同一聊天還排著引用同一種媒體的回覆時，前面那則引用倒數第 n 個（mediaQuoteSpot fromEnd）。
- N83 邊角 → 已修（本機 197）：只差一字只有在兩字是 OCR 常混的（蓝/监…）才合併成常見名字；真的不同的新成員不改。
- N86 未修：只有診斷（196），要裝 197 實測再看 debug.log「fewer new than its mark said」和 diagnostics 的視窗圖找原因。
- 已知會漏（打字途中進來的單獨數字）：使用者選 A，不改核心規則。
- N92 企微新群資訊頁剛出現就點群名沒反應 → 198：畫面沒變就再點一次。
- N93 微信「+」小圖示容許太寬（0.019），點在旁邊 → 198：±0.0095。
- N94 換頁後那張畫面還在滑（讀到半新半舊：群公告沒出現、群公告列位置是舊版面）→ 198：每步等畫面停再看。
- N95 模型任務開始前 leaveApp 在 iPad 回主畫面 flick＋橫滑：叫出 Echo 視窗、把企微列表一列滑出刪除鈕、任務沒開始 → 198：用 URL 叫回兩個 App，不 flick。
- （198 新功能）自動通過好友：兩邊各一開關＋每分鐘上限、隨機間隔、從最下面（最早）開始。未在真機跑過（要裝 198 後再請人加一次）。
- （198 推前補）自動通過好友：打開申請頁後通讯录紅點消失會讓第 2 個以後停住 → AutoAccept.more；列表超出視窗時往下滑找最早的 → maybeBelow。仍未真機跑。
- （198 推前靜態檢查，11-28 晚）全部 ios/ diff 的呼叫逐一對過定義（函式名、參數標籤、型別、actor），沒找到編譯錯（Windows 沒 Swift，未實際編譯）。找到一個閃退：跟圈 posts() 最後一則日期在視窗最底（y>0.982）時 top...floor 下界大於上界 → 198：底下被切的日期先不算（留給下一屏），加 testAlbumDateAtTheFootLeftOut。
- （198 新功能，11-28 晚）名片與分享卡片（B13/B17 根治）：XiaoLanMediaFind.cardLines——從字左邊往左掃白找氣泡左緣（外面要是聊天灰；不看頭像），左緣再往右 0.02（過氣泡指向頭像的小尾巴）上下掃白＝同一個氣泡。最後一行「个人名片」→ 一行「[名片] 名字」不點開；≥3 段字、氣泡高 ≥0.09、小字（<0.62×最大字高）合計 ≥6 字、沒有網址／檔名／語音／檔案大小／引用框 → 一行「[链接] 標題」（標題＝最大字那幾行），走 paneMediaLink → paneMediaCard：照標題點開（cardSpot）→ paneMediaPage(card:) 讀頁面（不走 Safari 退路）→ 返回。引用判斷改成「名字：」開頭且在灰框上（封面底色 249–252 會被 onQuote 誤判）。d2 真截圖用 Python 照同演算法驗證：卡片 793–1043px、名片 494–602px、一般訊息與表情圖不中。測試 testContactCardOneLine／testShareCardOneLine／testCardSpotByItsTitle／testCardBubbleOnTheWindow。未在真機跑過；企微卡片沒截圖。
- （199 待編，11-28 18:20）198 實機測出並已改：mineLine 改看底色＋整個氣泡比對（226/205）；引用／轉發／撤回找不到就停穩再找；groupMenuItem＋menuItemLoose（转发讀不到）；＋面板點圖示 panelTile（使用者指出）；218 輸入欄停穩重找；WatchOCR.inBubble（我自己照片上的字不當訊息）。測試：testMineLineWideBubbles／testMenuItemLoose／testWordsOnAPictureAreNoLine。細節 docs/test-2026-11-27-echo-188-night.md 最後一段。
- （199 待編，11-28 18:50）使用者「全程都要貝塞爾曲線」：位置未知時的移動（找游標晃動、上下移）原本在 padPush 慢段直線送出 → PadCurve.strokeAnywhere 一律曲線；B6 短跳拿掉、照 197。
- （199 新功能，11-28 19:00）手這一層：OrderLedger 發送賬＋證據截圖、同一指令不重做、同樣高風險指令 30 分鐘內不盲目重做、結果分 成功／失敗／部分完成／不明、RiskPace 限速、DeviceLock 手動優先、發送前核對目標、登出偵測。細節見測試紀錄最後一段。
- （200 待編，11-28 20:10）使用者看 199「一開始不是貝塞爾曲綫」：199 起全部是 stroke，但保活小晃（move 8→80）、找游標晃動弧度只有 3–12 單位（2–6 px）看起來直線 → PadCurve.stroke 每段弧度至少 40–70 單位（隨機，≤0.9×長度）；Python 驗算偏離 7→38、12→38 單位，終點不變。測試 testTinyMovesBowVisibly。
- （200 待編，11-28 20:25）使用者：「你怎麽還是亂動個微啊」→ WatchSettings.wechatOff「暫停守候個人微信」：不看不點、不叫回（paneRecall 直接 false、URL 不開 weixin://）、微信指令直接回報未執行。
- （201 待編，11-28 20:55）使用者：「一定要每一步都要用貝塞爾曲綫！！！」→ 查「按著移動」：PadCurve.thumbEnd 短於 640 單位回 nil＝直線；iPad 左右拖（＋面板翻頁、滑出刪除、相簿翻頁）走 pacedMove 一步步直線。→ 拇指弧線去掉門檻、至少彎 40–70 單位；iPad 左右拖也走拇指弧線（未實測：翻頁、滑出刪除要在 iPad 上確認還認得）。測試 testShortSwipesBend，改 WatchModeTests「too short shows no bend」為短的也彎。
- （202 待編，11-28 20:55）201 實測：左右拖一筆 0.29 s 太快，＋面板不翻頁；下彎 0.021 到红包那排 → 左右拖沿曲線慢推、下彎固定 40–70 單位。

## 2026-12-05 17:15 小藍點出微信後很久不切回（228）
- 現象：17:01 使用者點出微信，Echo 頁在前，守候「有人手動操作」暫停到 17:12:36 才接著守、用網址叫回兩個視窗。
- 原因：我的網關與模擬指令線在 16:25 隨工作階段結束而停；小藍一直重連，Echo 頁的「連接中／連不上」每幾秒變一次，畫面永遠不算靜止 30 秒。17:16 已重開網關、18970/18971、relay，兩條線都連上。
- 已改（230 待編，commit 99d16c8）：新增 `EchoPage.changedAt`，指令線狀態／待執行數、守候狀態字、已讀數一變就記時間；`paneHandStillLong` 改用 `XiaoLanPanes.ownChange`：Echo 自己動作後 2 秒內，或 Echo 頁在畫面上（非 background）且頁面內容變後 2 秒內的畫面變化，都算 Echo 自己的（換基準圖、不重算 30 秒）。Echo 頁上會常變的只有兩行指令線狀態（StatusChips 只是 ok／不 ok）。單元測試 `List1205Tests.testEchosOwnPageRedrawnIsNoHand`。裝上 230 後要驗：守候中斷掉一條指令線、點出微信露出 Echo 頁，約 30 秒後自己叫回兩個視窗。
