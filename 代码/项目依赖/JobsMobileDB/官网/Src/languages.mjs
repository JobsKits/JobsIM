export const languages = {
  'zh-Hans': '🇨🇳 简体中文', 'zh-Hant': '🇨🇳 繁體中文', bo: '🇨🇳 བོད་ཡིག',
  en: '🇬🇧 English', ja: '🇯🇵 日本語', fr: '🇫🇷 Français', es: '🇪🇸 Español',
  de: '🇩🇪 Deutsch', ru: '🇷🇺 Русский', ko: '🇰🇷 한국어'
}

export function preferred(list) {
  for (const tag of list) {
    const {language, script, region} = new Intl.Locale(tag)
    if (language === 'zh') return (script ? script === 'Hant' : ['TW','HK','MO'].includes(region)) ? 'zh-Hant' : 'zh-Hans'
    if (Object.hasOwn(languages, language)) return language
  }
  return 'en'
}

const keys = [
  'quick versions results product one three summary',
  'note job receipt model steps copy copied manual comment',
  'limits core engine format platform bridge state local pending sim compile tabs site',
  'theme language system light dark glass top bottom',
  'refresh empty offline current scope preview',
  'impl first send rate rows errors failure short report plain warm cold attempts',
  'localTest scenario singleWrite parallel millionRead millionSend scanning backupWrite backupTime browserProbe localScope samples testHelp unitHelp p50Help p95Help p99Help singleHelp parallelHelp millionHelp sendHelp scanHelp copyHelp backupHelp browserHelp timeouts rejections deadlineHelp capacityHelp',
  'normalWrites normalHelp largeScan largeScanHelp retryOpen retryOpenHelp overload overloadHelp continuousWrite continuousHelp commitTime commitHelp',
  'phoneRun phoneRate phoneP50 phoneP95 phoneP99 phoneAll phoneChecked phoneSmall phoneSmallTimeout phoneSmallLate phoneOnTime phoneTimeout phoneLate',
  'phoneRateHelp phoneSample phoneAllHelp phoneSmallHelp phoneCheckedHelp phoneOnTimeHelp',
  'probeTitle probeScope probeTasks probeOnTime probeLate probeTimeout',
  'probeTasksHelp probeOnTimeHelp probeLateHelp probeTimeoutHelp'
].join(' ').split(' ')

const labels = {
  'zh-Hans': [
    '快速接入|数据库与版本|同设备数据库测评|跨端移动数据库原型|一次提交|三份记录|离线保存笔记时，把正文、待同步任务和回执写入同一个 SQLite 事务。重开后，用原操作 ID 核对结果。',
    '笔记|待同步任务|回执|切换当前记录，左右方向键旋转模型|通过 C ABI 传入 UTF-8 请求。先打开测试库，再提交批次。每次调用都要检查结果并释放返回值，最后关闭库。|复制|已复制|请手动复制|检查并复制结果',
    '原型使用明文测试库。请勿写入真实用户数据。|共享核心|随包引擎|库格式|平台|桥接|验证范围|本地原型|真机待验证|arm64 模拟器通过|arm64 交叉编译通过|Chrome 159 跨标签页通过|本站只保存主题和语言偏好，读取公开测评文件。无聊天库访问。',
    '主题|语言|跟随系统|白天|黑夜|液态玻璃|回到顶部|到底部',
    '检查更新|尚无同设备、同条件的多款数据库测评。|更新失败，请检查网络或报告完整性。|已核对批次|首屏与补拉时入队耗时越低越好，持续写入吞吐量越高越好。只比较同一设备和配置下的结果。|离线预览。请通过 HTTPS 查看正式报告。',
    '实现|首屏|补拉时入队|持续写入中位数|条|错误率|正确性未通过|成功样本不足 20 个|原始报告|明文|热启动|冷启动|每项样本',
    "本机测试报告|测试场景|逐条保存消息|32 路同时保存|百万条中读最近 50 条|百万条中发送消息|后台搜索时读最近 50 条|备份时保存消息|完成一次备份|浏览器重开核对",
    "用模拟消息测本地数据库。耗时越短越好，不含网络传输和界面绘制。|查看样本与测试方法|查看说明",
    "ms 是毫秒。1,000 毫秒等于 1 秒。比如表里的 10 毫秒就是 0.01 秒。|P50 是中间水平。把 100 次成功操作按耗时从短到长排列，看第 50 次。它代表常见的等待时间。|P95 表示至少 95% 的成功操作能在这个时间内完成。把 100 次耗时从短到长排列，取第 95 个值。最后 5 次可能等得更久。|P99 用来看偶尔的卡顿。100 次成功操作按耗时从短到长排，看第 99 次。最慢的一次还可能更久。",
    "一条消息保存完成才发下一条，共测 3,072 次。每次一起保存正文和待发送记录。|32 个任务同时各存一条消息。测过 1、4、16 路后，再加到 32 路，观察写入集中时要排多久的队。队列上限是 64。这里数的是写入任务，共测 3,072 次。|先在库里放 100 万条消息。后台补入 128 条、同时发送 1 条时，取出当前会话最新 50 条供首屏显示。测 300 次，只计取数耗时。|库里已有 100 万条消息，同时还在补历史和读列表。测 300 次把新消息和待发送记录保存到本机的时间。送达对方另计。|模拟两个需要查遍消息的搜索，同时读聊天列表。测 100 次，观察后台工作会不会拖慢打开会话。",
    "复制数据库期间再保存一条消息。6 次测试取 P50，只计保存消息的等待时间。|从复制约 13 万条消息到重新打开副本并检查数据。只测了 6 次，展示 P50，不推算罕见的慢操作。|3 轮各写 64 条大消息。重开后逐条检查正文和保存凭据，192 条都完整，没有重复。",
    "短时限下超时|高峰时暂未接收|4 个数据库同时写入同一块磁盘，每库 32 个任务，每笔限时 20 毫秒。12,288 笔中，1,248 笔返回超时，9,844 笔晚到成功。重试前先核对保存凭据。|每轮同时提交 96 个请求，队列最多接收 64 个。3 轮共 288 次，其中 96 次提示稍后再试。等队列腾出空间后按原编号重试，全部核对成功。",
    "32 路常规写入|32 个任务同时各存一条消息，使用默认 5 秒时限。三轮共 3,072 笔，全部成功并在重开后逐条核对。",
    "浏览器大消息扫描|每次追加 8 条近 1 MiB 的消息，重开后逐条扫描。共 24 次，每轮最后扫 64 条，三轮分别用时 391、412、904 毫秒。",
    "首次建库受阻后重试|模拟预检通过后，浏览器只拒绝正式库的独占访问。10 次均在恢复权限后打开成功，换账户会被拒绝。未模拟写入过程中断电。",
    "浏览器大消息首次超时|192 条大消息都在首次提交时成功。这里统计的是浏览器返回超时的次数，不代表每笔都在 20 毫秒内完成。",
    "持续写入 100 万笔|32 个任务向同一个空库连续写入，每笔限时 5 秒。100 万笔一次写入成功，平均每秒 2,555 笔。表中是单笔耗时。最后 10 万笔的 P95 为 24.765 毫秒。重开两次逐条核对通过。",
    "百万笔中的提交耗时|同一轮 100 万笔写入中，从提交开始到数据库确认的时间，包含等待系统刷盘，不含前面排队。同组消息共用一次提交，每笔都记下这段等待。"
  ],
  'zh-Hant': [
    '快速接入|資料庫與版本|壓測比較|跨平台行動資料庫原型|一次提交|三筆紀錄|離線儲存筆記時，將本文、待同步工作和回執寫入同一個 SQLite 交易。重新開啟後，用原操作 ID 核對結果。',
    '筆記|待同步工作|回執|切換紀錄，左右方向鍵旋轉模型|透過 C ABI 傳入 UTF-8 請求。開啟測試資料庫後提交批次。每次呼叫都要檢查結果並釋放回傳值，最後關閉資料庫。|複製|已複製|請手動複製|檢查並複製結果',
    '原型使用明文測試資料庫。請勿寫入真實使用者資料。|共享核心|內建引擎|資料庫格式|平台|橋接|驗證範圍|本地原型|實機待驗證|arm64 模擬器通過|arm64 交叉編譯通過|Chrome 159 跨分頁通過|本站只儲存主題和語言偏好，讀取公開測評檔案，不存取聊天資料庫。',
    '主題|語言|跟隨系統|白天|黑夜|液態玻璃|回到頂部|到底部',
    '檢查更新|尚無同一裝置、同一條件的多款資料庫評測。|更新失敗，請檢查網路或報告完整性。|已核對批次|首屏與補拉時入列耗時愈低愈好，持續寫入吞吐量愈高愈好。只比較同一裝置和設定的結果。|離線預覽。請透過 HTTPS 查看正式報告。',
    '實作|首屏|補拉時入列|持續寫入中位數|筆|錯誤率|正確性未通過|成功樣本不足 20 個|原始報告|明文|熱啟動|冷啟動|各項樣本',
    "本機回歸報告|測試情境|逐筆儲存訊息|32 路同時儲存|百萬筆中讀最近 50 筆|百萬筆中傳送訊息|背景搜尋時讀最近 50 筆|備份時儲存訊息|完成一次備份|瀏覽器重開核對",
    "用模擬訊息測試本機資料庫。時間越短越好，不含網路傳輸與畫面繪製。|查看樣本與測試方法|查看說明",
    "ms 是毫秒，1,000 毫秒等於 1 秒。|P50 表示常見等待時間。將 100 次成功操作由快到慢排列，取第 50 次。|若 P95 為 20 毫秒，100 次成功操作中至少 95 次在 20 毫秒內完成，其餘可能較慢。|P99 用來觀察偶發延遲。取 100 次成功操作中由快到慢的第 99 次，最慢一次可能更久。",
    "每次等一筆寫完才存下一筆，連同待傳送紀錄共測 3,072 次。|測過 1、4、16 路後，用 32 路同時寫入觀察排隊情況，仍低於 64 筆請求上限。這不是上線人數。共測 3,072 次。|已有 100 萬筆訊息，同時補入 128 筆、傳送 1 筆，讀出最新 50 筆供首屏使用。共測 300 次。|百萬筆訊息下同時補歷史、讀列表。測 300 次儲存新訊息和待傳送紀錄的時間。|兩個搜尋需掃描訊息，同時讀取最近 50 筆。共測 100 次。",
    "備份時另存一筆訊息，6 次測試取 P50。|複製約 13 萬筆訊息，重開並檢查副本。共測 6 次，只列 P50。|3 輪各寫 64 則大訊息。重開後逐筆檢查內容和儲存憑據，192 則都完整，沒有重複。",
    "短時限下逾時|尖峰時暫未接收|4 個資料庫共用同一磁碟，每庫 32 個工作，每筆限時 20 毫秒。12,288 筆中，1,248 筆逾時，9,844 筆延遲成功。重試前先查憑據。|每輪同時送出 96 筆，佇列上限為 64。3 輪共 288 筆，96 筆需稍後再試。沿用原編號重試後全部核對成功。",
    "32 路一般寫入|32 個工作同時各存一則訊息，預設時限 5 秒。三輪共 3,072 筆，全部成功並在重開後逐筆核對。",
    "瀏覽器大訊息掃描|每次新增 8 則近 1 MiB 的訊息，重開後逐筆掃描。共 24 次，各輪最後掃描 64 則，分別用時 391、412、904 毫秒。",
    "首次建庫受阻後重試|預檢通過後，瀏覽器只拒絕正式檔案的獨佔存取。10 次均在權限恢復後開啟成功，其他帳戶遭拒。未模擬寫入時斷電。",
    "大訊息首次逾時|192 則大訊息首次寫入都成功。這裡統計瀏覽器回報逾時的次數，不代表每筆都在 20 毫秒內完成。",
    "持續寫入 100 萬筆|32 個任務向同一個空資料庫連續寫入，每筆限時 5 秒。100 萬筆一次寫入成功，平均每秒 2,555 筆。表中是單筆耗時。最後 10 萬筆的 P95 為 24.765 毫秒。重開兩次逐筆核對通過。",
    "百萬筆中的提交耗時|同一輪 100 萬筆寫入中，從提交開始到資料庫確認的時間，包含等待系統寫入磁碟，不含排隊。同組共用一次提交，每筆都記下這段等待。"
  ],
  en: [
    'Quick start|Database versions|Benchmarks|Cross-platform mobile database prototype|One commit|Three records|Save a note offline with its sync task and receipt in a single SQLite transaction. Reopen the database and check the original operation ID.',
    'Note|Sync task|Receipt|Select the next record. Use arrow keys to rotate.|Send UTF-8 requests via the C ABI. Open a test database and submit a batch. Check and free each result, then close the database.|Copy|Copied|Copy manually|Check and copy the result',
    'This prototype stores test data in plain text. Keep real user data out.|Shared core|Bundled engine|File format|Platform|Bridge|Verification|Local prototype|Device tests pending|arm64 simulator passed|arm64 cross-build passed|Cross-tab tests passed in Chrome 159|This site stores only theme and language preferences. It reads public reports and has no access to chats.',
    'Theme|Language|System|Light|Dark|Liquid glass|Back to top|Go to bottom',
    'Check for updates|No same-device results for other databases yet.|Update failed. Check connection and report integrity.|Verified batch|Lower times are better for the first page and for enqueueing during catch-up. Higher throughput is better. Compare only identical devices and settings.|Offline preview. Use HTTPS to view published reports.',
    'Implementation|First page|Enqueue during sync|Median throughput|rows|Error rate|Correctness check failed|Under 20 successful samples|Raw report|Plain text|Warm|Cold|Attempts per metric',
    "Local regression report|Scenario|Save one at a time|32 concurrent writers|Read 50 of a million|Send with a million stored|Read 50 during searches|Save during backup|Complete a backup|Browser check after reopening",
    "Local database timings with synthetic messages. Lower is faster. Network and rendering time are excluded.|Samples and method|Explain",
    "One second is 1,000 milliseconds (ms).|P50 is the typical wait. Sort 100 successful timings from fastest to slowest and take the 50th.|A P95 of 20 ms means at least 95 of 100 successful operations finished within 20 ms.|P99 highlights rare delays. It is the 99th of 100 successful timings in ascending order. The slowest may take longer.",
    "Save the message and outbox entry together. Wait for each save before starting the next. 3,072 saves.|After 1, 4 and 16 writers, 32 tests queueing under a burst below the 64-request limit. These are tasks, not user counts. 3,072 saves.|Start with a million messages. Fetch the latest 50 for the first screen while importing 128 and sending one. 300 reads.|Time 300 local saves including the outbox entry while reading and syncing a million-message store. Delivery time is excluded.|Two searches scan messages while the chat fetches the latest 50. 100 reads.",
    "Time a separate save while the file is being copied. P50 of six trials.|Copy about 131,000 messages, reopen and check the copy. Six samples support only a typical time here.|Three runs of 64 large messages. All 192 bodies and receipts matched after reopening, with no duplicates.",
    "Tight deadline timeouts|Busy queue rejections|Four databases shared one disk, with 32 tasks each and 20 ms per call. Of 12,288 attempts, 1,248 returned a timeout and 9,844 succeeded late. Check receipts before retrying.|96 requests compete for 64 slots. Of 288 attempts across three bursts, 96 needed a retry. All were verified after retrying with the same IDs.",
    "32 writers, default limit|32 tasks each save a message with the default 5-second deadline. All 3,072 writes across three runs were checked after reopening.",
    "Large message scans|After every 8 messages of nearly 1 MiB each, reopen and scan all rows. All 24 scans passed. The final 64 rows took 391, 412 and 904 ms in the three runs.",
    "Retry after first open was blocked|After preflight, only the final file refused exclusive access. All 10 opened after access returned and rejected a different account. Power loss during publication was not tested.",
    "Large message timeouts on first try|All 192 large messages succeeded on the first attempt. This counts browser timeout errors. Individual saves may take longer than 20 ms.",
    "1 million writes|32 tasks wrote to one empty database. All one million writes succeeded within 5 seconds each, averaging 2,555 per second. Times are per write. P95 for the last 100,000 was 24.765 ms. Every row was checked after two reopens.",
    "Commit during 1M writes|Time from starting a commit to database confirmation, including waiting for storage, excluding the queue. Each write in a group records the same shared commit duration."
  ],
  bo: [
    'མགྱོགས་མྱུར་སྦྲེལ།|གཞི་གྲངས་མཛོད་དང་པར་གཞི།|ཚོད་ལྟ་བསྡུར་བ།|འགུལ་བདེའི་གཞི་གྲངས་མཛོད་ཚོད་ལྟ།|ཐེངས་གཅིག་ཕུལ།|ཟིན་ཐོ་གསུམ།|དྲ་མེད་སྐབས་ཟིན་བྲིས་དང་དུས་མཉམ་ལས་ཀ འབྱོར་འཛིན་བཅས་ SQLite ནང་མཉམ་དུ་ཉར། ཡང་བསྐྱར་ཁ་ཕྱེ་ནས་སྔར་གྱི་ ID ཡིས་ཞིབ་བཤེར་བྱོས།',
    'ཟིན་བྲིས།|དུས་མཉམ་ལས་ཀ|འབྱོར་འཛིན།|ཟིན་ཐོ་བརྗེ་བ། མདའ་རྟགས་ཀྱིས་སྐོར།|C ABI བརྒྱུད་ UTF-8 རེ་ཞུ་གཏོང་། ཚོད་ལྟའི་མཛོད་ཁ་ཕྱེ་ནས་མཉམ་དུ་ཕུལ། མཇུག་འབྲས་རེ་རེ་ཞིབ་བཤེར་དང་གློད་རྗེས་མཛོད་ཁ་རྒྱག|འདྲ་བཤུས།|བཤུས་ཟིན།|ལག་བཤུས་བྱོས།|ཞིབ་བཤེར་དང་འདྲ་བཤུས་བྱོས།',
    'ཚོད་ལྟའི་མཛོད་ལ་གསང་སྡོམ་མེད། སྤྱོད་མཁན་གྱི་དངོས་གྲངས་མ་འབྲི།|ཐུན་མོང་སྙིང་པོ།|ནང་འཇུག་འཕྲུལ་ཆས།|མཛོད་རྣམ་གཞག|སྟེགས་བུ།|སྦྲེལ་ཟམ།|ཞིབ་བཤེར།|རང་སའི་དཔེ།|འཕྲུལ་ཆས་ལ་ཚོད་ལྟ་བྱ་རྒྱུ།|arm64 ལད་ཟློས་ཚོད་ལྟ་འཕྲོད།|arm64 སྒྲིག་སྒྱུར་ལེགས་གྲུབ།|Chrome 159 ཤོག་བྱང་བར་གྱི་ཚོད་ལྟ་འཕྲོད།|དྲ་ཚིགས་འདིས་ཚོན་དང་སྐད་ཡིག་འདེམས་ཚུལ་ཁོ་ན་ཉར། སྤྱི་བསྒྲགས་སྙན་ཞུ་ཀློག་གི་ཡོད། གླེང་མོལ་མཛོད་མི་ཀློག',
    'བརྗོད་གཞི།|སྐད་ཡིག|མ་ལག་རྗེས་འབྲང་།|ཉིན།|མཚན།|གཤེར་ཤེལ།|རྩེར་ལོག|མཐིལ་ལ་འགྲོ།',
    'གསར་བསྒྱུར་བཤེར།|འཕྲུལ་ཆས་གཅིག་ཐོག་གཞི་གྲངས་མཛོད་མང་པོའི་ཚོད་ལྟ་མེད།|གསར་བསྒྱུར་མ་ཐུབ། དྲ་བ་དང་སྙན་ཞུ་བཤེར།|ཞིབ་བཤེར་ཚར་བའི་སྐོར།|ཤོག་ངོས་དང་པོ་དང་རུ་སྒྲིག་དུས་ཐུང་ན་བཟང་། འབྲི་ཚད་མཐོ་ན་བཟང་། ཆ་རྐྱེན་གཅིག་པར་བསྡུར།|དྲ་མེད་སྔོན་ལྟ། HTTPS བརྒྱུད་སྙན་ཞུ་ཀློག',
    'ལག་ལེན།|ཤོག་ངོས་དང་པོ།|རུ་སྒྲིག|འབྲི་ཚད་དབུས་མ།|ཐིག|ནོར་ཚད།|དག་ཆ་མ་འཕྲོད།|ལེགས་གྲུབ་དཔེ་ 20 ལས་ཉུང་།|མ་ཡིག|གསང་སྡོམ་མེད།|དྲོན་པོ།|གྲང་མོ།|དཔེ་གྲངས།',
    "འཕྲུལ་ཆས་རང་གི་བསྐྱར་ཞིབ།|ཚོད་ལྟ།|རེ་རེ་བཞིན་ཉར།|མཉམ་དུ་ 32 ཉར།|ས་ཡ་གཅིག་ནས་ 50 ཀློག|ས་ཡ་གཅིག་ཡོད་དུས་སྐུར།|འཚོལ་དུས་ 50 ཀློག|འདྲ་བཤུས་སྐབས་ཉར།|གྲབས་ཉར་ཚར་བ།|བསྐྱར་ཕྱེ་ནས་ཞིབ་བཤེར།",
    "ཚོད་ལྟའི་འཕྲིན་ཐུང་གི་དུས་ཚོད་ཡིན། ཇི་ཙམ་ཐུང་ན་དེ་ཙམ་མགྱོགས། དྲ་རྒྱ་དང་མངོན་སྟོན་མི་ཚུད།|མ་དཔེ་དང་ཚོད་ལྟའི་ཐབས་ལམ།|འགྲེལ་བཤད།",
    "1,000 ms ནི་སྐར་ཆ་གཅིག་ཡིན།|ལེགས་གྲུབ་ཐེངས་ 100 མགྱོགས་ནས་དལ་བར་བསྒྲིགས་པའི་ཨང་ 50 ནི་ P50 ཡིན།|P95 ནི་ 20 ms ཡིན་ན། ཐེངས་ 100 ནས་ཉུང་མཐར་ 95 དེའི་ནང་ཚར།|P99 ནི་ཐེངས་ 100 ནས་ཨང་ 99 ཡིན། ཆེས་དལ་བ་དེ་ད་དུང་རིང་སྲིད།",
    "འཕྲིན་ཐུང་དང་སྐུར་རྒྱུ་ཉར་ཚར་རྗེས་རྗེས་མ་ཉར། ཐེངས་ 3,072 །|1 དང་ 4 དང་ 16 རྗེས་ལས་ཀ་ 32 མཉམ་དུ་བྱས་ནས་སྒུག་ཡུན་འཇལ། ཚད་ 64 ཡིན། མི་གྲངས་མིན།|འཕྲིན་ཐུང་ས་ཡ་གཅིག་ནས་ 128 སྣོན་ཞིང་ 1 སྐུར་དུས་གསར་ཤོས་ 50 ཀློག ཐེངས་ 300 །|ས་ཡ་གཅིག་ལ་ཀློག་པ་དང་མཉམ་དུ་སྐུར་རྒྱུ་ཉར། ཐེངས་ 300 །|འཚོལ་བ་གཉིས་དང་མཉམ་དུ་གསར་ཤོས་ 50 ཀློག ཐེངས་ 100 །",
    "འདྲ་བཤུས་སྐབས་གཅིག་ཉར། ཐེངས་ 6 གི་ P50 །|འཕྲིན་ཐུང་ 131,000 ཙམ་འདྲ་བཤུས་བྱས་ནས་བསྐྱར་ཕྱེ་ཞིབ་བཤེར། ཐེངས་ 6 གི་ P50 །|ཐེངས་ 3 ལ་འཕྲིན་ཆེན་པོ་ 64 རེ་བྲིས། བསྐྱར་ཕྱེ་ནས་འཕྲིན་ 192 དང་དཔང་ཡིག་རེ་རེ་ཞིབ་བཤེར་བྱས།",
    "དུས་ཚད་བརྒལ།|གྲལ་ཕྲེང་ཁེངས་པ།|སྡུད་སྡེར་གཅིག་ཏུ་གཞི་གྲངས་མཛོད་ 4 ལ་ལས་ཀ་ 32 རེ། རེར་ 20 ms བཅད། 12,288 ནང་ 1,248 དུས་ཚད་བརྒལ། 9,844 ཕྱི་རུ་གྲུབ། བསྐྱར་སྐུར་གོང་དཔང་ཡིག་ཞིབ་བཤེར་བྱ།|ཚད་ 64 ལ་རེ་ཞུ་ 96 ཐེངས་གསུམ་སྐུར། 288 ནས་ 96 ཨང་རྙིང་པས་བསྐྱར་སྐུར་བྱས་ནས་ཚང་མ་ཞིབ་བཤེར་བྱས།",
    "ལས་ཀ་ 32 འབྲི་བ།|དུས་ཚད་སྐར་ཆ་ 5 ནང་ལས་ཀ་ 32 མཉམ་དུ་འབྲི། ཐེངས་ 3 ལ་ཁྱོན་ 3,072 བསྐྱར་ཕྱེ་ནས་ཞིབ་བཤེར་བྱས།",
    "འཕྲིན་ཆེན་ཀློག་པ།|འཕྲིན་ 8 རེ་སྣོན་རྗེས་བསྐྱར་ཕྱེ་ནས་ཆ་ཚང་ཀློག ཐེངས་ 24 ལེགས་གྲུབ། མཐའ་མའི་ 64 ལ་ 391, 412, 904 ms འགོར།",
    "ཐོག་མར་ཁ་ཕྱེ་མ་ཐུབ་རྗེས།|ཚོད་ལྟ་རྗེས་ཡིག་ཆ་གཙོ་བོ་ཁོ་ན་བཀག དབང་ཆ་སླར་གསོ་བྱས་རྗེས་ཐེངས་ 10 ཚང་མར་ཁ་ཕྱེ་ཐུབ། གློག་ཆད་ཚོད་ལྟ་བྱས་མེད།",
    "ཐོག་མའི་དུས་ཚད་ལས་བརྒལ།|འཕྲིན་ཆེན་པོ་ 192 ཚང་མ་ཐེངས་དང་པོར་ལེགས་གྲུབ། དུས་ཚད་ལས་བརྒལ་བའི་གྲངས་ 0 ཡིན།",
    "ཐེངས་ས་ཡ་གཅིག་འབྲི་བ།|ལས་ཀ་ 32 ཀྱིས་གཞི་གྲངས་མཛོད་གཅིག་ཏུ་ས་ཡ་གཅིག་བྲིས། རེ་རེ་སྐར་ཆ་ 5 ནང་གྲུབ། སྐར་ཆ་རེར་ཆ་སྙོམས་ 2,555 དང་མཐའ་མའི་ 100,000 གི་ P95 ནི་ 24.765 ms ཡིན། ཐེངས་གཉིས་བསྐྱར་ཕྱེ་ནས་ཞིབ་བཤེར་བྱས།",
    "ས་ཡ་གཅིག་གི་གཏན་འབེབས་དུས།|འབྲི་མགོ་ཚུགས་ནས་གཞི་གྲངས་མཛོད་ཀྱིས་ངོས་ལེན་བྱེད་བར་གྱི་དུས། སྒུག་གྲལ་མི་རྩི། ཚོ་གཅིག་གི་དུས་གཅིག་ཡིན།"
  ],
  ja: [
    '使い始める|データベースとバージョン|性能比較|モバイルデータベース試作版|一度のコミット|三つの記録|オフラインでメモ、同期タスク、受領記録を一つの SQLite トランザクションに保存します。再起動後は元の操作 ID で結果を確認できます。',
    'メモ|同期タスク|受領記録|次の記録を選択。左右キーで回転。|C ABI に UTF-8 のリクエストを渡します。テスト用 DB を開き、一括書き込みを行います。結果を毎回確認して解放し、最後に DB を閉じます。|コピー|コピー済み|手動でコピー|結果を確認してコピー',
    '試作版は平文で保存します。実際のユーザーデータは使用しないでください。|共通コア|同梱エンジン|ファイル形式|対象|ブリッジ|検証範囲|ローカル試作版|実機未検証|arm64 シミュレーターで確認済み|arm64 クロスコンパイル済み|Chrome 159 の複数タブで確認済み|このサイトが保存するのはテーマと言語の設定だけです。公開レポートを読み込み、チャットにはアクセスしません。',
    'テーマ|言語|システム|ライト|ダーク|リキッドガラス|先頭へ|末尾へ',
    '更新を確認|同じ端末での複数のデータベースの測定結果はまだありません。|更新に失敗しました。接続とレポートを確認してください。|確認済みバッチ|初期表示と同期中のキュー追加は短いほど、書き込み速度は高いほど良好です。同じ端末と設定でのみ比較します。|オフラインプレビュー。公開レポートは HTTPS で確認してください。',
    '実装|初期表示|同期中の追加|書き込み中央値|件|エラー率|整合性エラー|成功サンプルが20件未満|元レポート|平文|ウォーム|コールド|項目別試行数',
    "ローカル回帰テスト|測定内容|1 件ずつ保存|32 件を同時に保存|100 万件から最新 50 件|100 万件での送信|検索中に最新 50 件を取得|バックアップ中の保存|バックアップ完了|ブラウザで再度開いて確認",
    "模擬データの端末内処理時間です。短いほど高速です。通信と描画を除きます。|測定方法とサンプル|説明を表示",
    "1 秒は 1,000 ミリ秒（ms）です。|P50 は成功した 100 回を速い順に並べた 50 番目で、普段の待ち時間の目安です。|P95 が 20 ms なら成功 100 回のうち少なくとも 95 回は 20 ms 以内です。|P99 は速い順で 100 回中 99 番目。まれな遅延の目安で、最長時間とは異なります。",
    "本文と送信待ち情報を一緒に保存し、完了してから次に進みます。計 3,072 回。|1、4、16 に続き、上限 64 未満の 32 並列で待ち行列を確認。人数ではなく書き込み処理数です。計 3,072 回。|100 万件を準備し、128 件を追加して 1 件を送信しながら最初に表示する 50 件を取得。300 回測定。|100 万件の履歴を同期・表示しながら、本文と送信待ちを端末に保存。300 回測定。|全体を調べる検索 2 件と同時に最新 50 件を読む時間を 100 回測定。",
    "コピー中に 1 件を保存する時間。6 回の P50。|約 13 万件をコピーし、開き直して検証。6 回のため P50 のみ表示。|大きなメッセージを各回 64 件、計 3 回保存。再度開き、全 192 件の本文と受領記録が重複なく一致しました。",
    "短い制限での時間切れ|満杯で受付保留|同じディスク上の 4 つのデータベースに各 32 並列で書き込み。制限は 20 ミリ秒。12,288 件中 1,248 件が時間切れ、9,844 件は期限後に成功。再試行前に受領記録を確認します。|64 件の枠に 96 件ずつ 3 回送信。288 件中 96 件は同じ ID で再試行し、全件確認しました。",
    "32 並列の通常保存|標準の制限時間は 5 秒。32 個の処理が同時に 1 件ずつ保存し、3 回で全 3,072 件を再起動後に確認しました。",
    "大きな本文の全件検索|約 1 MiB のメッセージを 8 件追加するたびに開き直して全件確認。全 24 回成功。最後の 64 件は 391、412、904 ミリ秒でした。",
    "初回作成拒否後の再試行|事前確認後に正式ファイルだけが排他アクセスを拒否。権限回復後 10 回とも開け、別アカウントは拒否されました。公開中の電源断は未検証です。",
    "大容量の初回タイムアウト|全 192 件が初回に成功。ブラウザがタイムアウトを返した回数で、20 ミリ秒を超える保存もあります。",
    "100 万件の連続保存|32 個の処理で空のデータベースに 100 万件を保存。各件 5 秒以内に成功し、平均は毎秒 2,555 件。表は 1 件あたりの時間です。最後の 10 万件の P95 は 24.765 ミリ秒。2 回開き直して全件を確認しました。",
    "100万件のコミット時間|コミット開始から確認まで。ディスクへの書き込み待ちを含み、順番待ちは除きます。同時に確定した各件に同じ時間を記録します。"
  ],
  fr: [
    'Démarrage|Base et versions|Mesures|Prototype de base mobile multiplateforme|Un seul commit|Trois entrées|Hors ligne, une transaction SQLite enregistre la note, la tâche de synchronisation et le reçu. À la réouverture, vérifiez le résultat avec l’identifiant initial.',
    'Note|Synchronisation|Reçu|Passer à l’entrée suivante. Les flèches font pivoter le modèle.|Envoyez des requêtes UTF-8 via l’ABI C. Ouvrez une base de test et écrivez un lot. Vérifiez et libérez chaque résultat avant de fermer la base.|Copier|Copié|Copie manuelle|Vérifier et copier le résultat',
    'Ce prototype stocke en clair. N’utilisez aucune donnée réelle.|Noyau partagé|Moteur intégré|Format|Plateforme|Interface|Vérification|Prototype local|Test sur appareil en attente|Test sur simulateur arm64 réussi|Compilation croisée arm64 réussie|Test entre onglets réussi dans Chrome 159|Le site mémorise uniquement la langue et le thème. Il lit les rapports publics et n’accède pas aux conversations.',
    'Thème|Langue|Système|Clair|Sombre|Verre liquide|Haut de page|Bas de page',
    'Actualiser|Aucune mesure de plusieurs bases sur le même appareil.|Échec de la mise à jour. Vérifiez la connexion et le rapport.|Lot vérifié|Privilégiez des délais courts pour l’affichage et la mise en file pendant la synchronisation et un débit élevé. Comparez à appareil et configuration identiques.|Aperçu hors ligne. Consultez les rapports via HTTPS.',
    'Implémentation|Affichage|Mise en file|Débit médian|lignes|Taux d’erreur|Échec des contrôles|Moins de 20 succès|Rapport brut|En clair|À chaud|À froid|Essais par mesure',
    "Tests locaux de régression|Scénario|Écriture individuelle|32 écritures en parallèle|Lire 50 messages sur un million|Envoyer avec un million en base|Lire 50 pendant la recherche|Écrire pendant la copie|Sauvegarde complète|Contrôle après réouverture",
    "Messages simulés, temps local hors réseau et affichage. Une valeur basse indique un traitement rapide.|Données et méthode|Explication",
    "Une seconde vaut 1 000 millisecondes (ms).|P50 donne une attente typique. Sur 100 réussites classées de la plus rapide à la plus lente, prenez la 50ᵉ.|Un P95 de 20 ms indique que 95 opérations réussies sur 100 au moins ont pris 20 ms ou moins.|P99 montre les retards rares. On prend la 99ᵉ durée sur 100. La dernière peut être plus longue.",
    "On attend chaque enregistrement du message et de son envoi en attente avant le suivant. 3 072 essais.|Après 1, 4 et 16 tâches, 32 permettent de tester la file sous la limite de 64 requêtes. Ce nombre mesure des tâches, pas des personnes. 3 072 essais.|Sur un million de messages, lire les 50 derniers pour le premier écran pendant un ajout de 128 et un envoi. 300 lectures.|Sur un million de messages, enregistrer un envoi local en cours de lecture et de synchronisation. 300 mesures.|Lecture des 50 derniers messages pendant deux recherches complètes. 100 mesures.",
    "Temps pour enregistrer un message pendant la copie. P50 de six essais.|Copier environ 131 000 messages, rouvrir et vérifier la copie. Six essais, P50 uniquement.|Trois séries de 64 grands messages. À la réouverture, les 192 contenus et reçus correspondaient, sans doublon.",
    "Délais dépassés|File pleine|4 bases sur le même disque avec 32 tâches par base et 20 ms par appel. Sur 12 288 essais, 1 248 ont expiré et 9 844 ont abouti en retard. Vérifier les reçus avant tout nouvel essai.|96 requêtes pour 64 places. Sur trois séries, 96 des 288 ont été relancées avec le même identifiant. Toutes ont été vérifiées.",
    "32 écritures en parallèle|Délai standard de 5 s. Les 32 tâches enregistrent chacune un message. Les 3 072 écritures des trois essais ont été vérifiées après réouverture.",
    "Lecture des gros messages|Lecture complète après chaque ajout de 8 messages de près de 1 Mio. Les 24 lectures ont réussi. Les 64 derniers ont pris 391, 412 et 904 ms.",
    "Nouvel essai à la création|Après le contrôle, seul le fichier final a refusé l’accès exclusif. Les 10 ouvertures ont réussi après rétablissement des droits. Autre compte refusé. Coupure de courant non testée.",
    "Délais au premier envoi|Les 192 messages ont été enregistrés du premier coup. Seules les erreurs de délai du navigateur sont comptées. Un enregistrement peut dépasser 20 ms.",
    "1 million d’écritures|32 tâches sur une base vide. Un million de succès en moins de 5 s chacun, soit 2 555 par seconde. Durée par écriture, avec un P95 de 24,765 ms sur les 100 000 dernières. Vérification de chaque ligne après deux réouvertures.",
    "Validation sur 1 million|Du début de la validation à la confirmation, attente du disque comprise et file exclue. Chaque écriture du groupe reçoit la même durée."
  ],
  es: [
    'Inicio rápido|Base y versiones|Rendimiento|Prototipo de base de datos móvil multiplataforma|Un solo commit|Tres registros|Sin conexión, guarda la nota, la tarea de sincronización y el recibo en una transacción SQLite. Al volver a abrir, verifica la operación con su ID original.',
    'Nota|Sincronización|Recibo|Siguiente registro. Usa las flechas para girar.|Envía solicitudes UTF-8 mediante la ABI de C. Abre una base de prueba y escribe un lote. Comprueba y libera cada resultado antes de cerrar la base.|Copiar|Copiado|Copia manual|Comprobar y copiar el resultado',
    'El prototipo usa texto sin cifrar. Evita los datos reales.|Núcleo compartido|Motor incluido|Formato|Plataforma|Puente|Verificación|Prototipo local|Prueba en dispositivo pendiente|Simulador arm64 verificado|Compilación cruzada arm64 verificada|Prueba entre pestañas superada en Chrome 159|El sitio solo guarda las preferencias de idioma y tema. Lee informes públicos sin acceso a chats.',
    'Tema|Idioma|Sistema|Claro|Oscuro|Vidrio líquido|Ir al inicio|Ir al final',
    'Actualizar|Aún no hay datos de varias bases en el mismo dispositivo.|Error de actualización. Verifica la conexión y el informe.|Lote verificado|Menos tiempo de carga y de espera en la cola durante la sincronización es mejor. Se prefiere un mayor rendimiento. Compara solo en equipos y ajustes idénticos.|Vista sin conexión. Consulta los informes por HTTPS.',
    'Implementación|Carga inicial|Cola durante la sincronización|Mediana de escritura|filas|Tasa de error|Validación fallida|Menos de 20 muestras válidas|Informe original|Sin cifrar|En caliente|En frío|Intentos por métrica',
    "Pruebas locales de regresión|Escenario|Guardar de uno en uno|32 escrituras simultáneas|Leer 50 de un millón|Enviar con un millón guardados|Leer 50 durante búsquedas|Guardar durante la copia|Copia completa|Verificación al reabrir",
    "Mensajes simulados. Un tiempo menor indica mayor rapidez. Se excluyen la red y el dibujo de la pantalla.|Muestras y método|Explicación",
    "Un segundo equivale a 1.000 milisegundos (ms).|P50 indica la espera habitual. Ordena 100 operaciones correctas por duración y mira la número 50.|Si P95 es 20 ms, al menos 95 de cada 100 operaciones correctas tardaron 20 ms o menos.|P99 muestra retrasos poco frecuentes. Es el tiempo 99 de 100 ordenados de menor a mayor. El último puede tardar más.",
    "Se guardan el mensaje y su envío pendiente antes del siguiente. 3.072 pruebas.|Tras 1, 4 y 16 tareas, 32 permiten medir la cola sin llegar al límite de 64 solicitudes. Son tareas, no usuarios. 3.072 pruebas.|De un millón se leen los últimos 50 para la primera pantalla mientras se importan 128 y se envía uno. 300 lecturas.|Guardar el mensaje y su envío pendiente mientras se lee y sincroniza una base de un millón. 300 pruebas.|Se leen los últimos 50 durante dos búsquedas completas. 100 pruebas.",
    "Tiempo de guardar un mensaje mientras se copia la base. P50 de seis pruebas.|Copiar unos 131.000 mensajes, reabrir y verificar. Se muestra solo P50 porque son seis pruebas.|Tres tandas de 64 mensajes grandes. Al reabrir, los 192 textos y sus recibos coincidieron sin duplicados.",
    "Plazo agotado|Cola llena|4 bases en un disco, cada una con 32 tareas y 20 ms por llamada. De 12.288 intentos, 1.248 agotaron el plazo y 9.844 se guardaron tarde. Revisar recibos antes de reintentar.|96 solicitudes para 64 plazas. En tres rondas, 96 de 288 se repitieron con los mismos identificadores. Todas verificadas.",
    "32 tareas en paralelo|Con el límite habitual de 5 s, 32 tareas guardan un mensaje cada una. Se verificaron las 3.072 escrituras de las tres rondas al reabrir la base.",
    "Lectura de mensajes grandes|Lectura completa al reabrir tras cada 8 mensajes de casi 1 MiB. Las 24 lecturas pasaron. Los últimos 64 tardaron 391, 412 y 904 ms.",
    "Reintento de creación|Tras la comprobación solo se denegó el acceso exclusivo al archivo final. Al recuperar permisos, las 10 aperturas funcionaron. Se rechazó otra cuenta. Sin prueba de corte eléctrico.",
    "Plazo agotado al primer envío|Los 192 mensajes se guardaron al primer intento. Se cuentan los avisos de tiempo agotado del navegador. Una escritura puede tardar más de 20 ms.",
    "Un millón de escrituras|32 tareas en una base vacía. El millón de escrituras terminó en menos de 5 s por operación, a 2.555 por segundo. El P95 de las últimas 100.000 fue de 24,765 ms. Se revisaron todas las filas tras dos reaperturas.",
    "Confirmación en 1 millón|Desde el inicio de la confirmación hasta la respuesta, incluida la espera del disco y sin la cola. Se asigna la misma duración a cada escritura del grupo."
  ],
  de: [
    'Schnellstart|Datenbank und Versionen|Leistungsvergleich|Prototyp einer mobilen Datenbank für mehrere Plattformen|Ein Commit|Drei Einträge|Notiz, Synchronisierungsauftrag und Beleg gemeinsam in einer SQLite-Transaktion offline speichern. Nach dem Neustart das Ergebnis mit der ursprünglichen Vorgangs-ID prüfen.',
    'Notiz|Synchronisierung|Beleg|Nächster Eintrag. Mit den Pfeiltasten drehen.|UTF-8-Anfragen über die C-ABI senden. Testdatenbank öffnen und einen Stapel schreiben. Jedes Ergebnis prüfen und freigeben, danach die Datenbank schließen.|Kopieren|Kopiert|Manuell kopieren|Ergebnis prüfen und kopieren',
    'Dieser Prototyp speichert im Klartext. Keine echten Nutzerdaten verwenden.|Gemeinsamer Kern|Mitgelieferte Engine|Dateiformat|Plattform|Anbindung|Prüfung|Lokaler Prototyp|Gerätetest ausstehend|arm64-Simulatortest bestanden|Kreuzkompilierung für arm64 bestanden|Tabübergreifender Test in Chrome 159 bestanden|Die Website speichert nur Sprache und Design. Sie liest öffentliche Berichte und hat keinen Zugriff auf Chats.',
    'Design|Sprache|System|Hell|Dunkel|Flüssigglas|Nach oben|Nach unten',
    'Aktualisieren|Noch kein Vergleich mehrerer Datenbanken auf demselben Gerät.|Aktualisierung fehlgeschlagen. Verbindung und Bericht prüfen.|Geprüfte Messreihe|Für die erste Seite und das Einreihen während der Synchronisierung sind kurze Zeiten besser, beim Durchsatz hohe Werte. Nur identische Geräte und Einstellungen vergleichen.|Offline-Vorschau. Berichte über HTTPS aufrufen.',
    'Umsetzung|Erste Seite|Einreihen|Medianer Durchsatz|Zeilen|Fehlerquote|Korrektheitsprüfung fehlgeschlagen|Unter 20 erfolgreiche Versuche|Rohdaten|Klartext|Warmstart|Kaltstart|Versuche je Messgröße',
    "Lokaler Regressionstest|Vorgang|Einzeln speichern|32 parallele Schreibvorgänge|50 von einer Million lesen|Bei einer Million senden|50 während der Suche lesen|Bei Sicherung speichern|Sicherung abschließen|Prüfung nach erneutem Öffnen",
    "Lokale Messungen mit Testnachrichten ohne Netzwerk und Darstellung. Kürzere Zeiten sind besser.|Messwerte und Methode|Erklärung",
    "1.000 Millisekunden (ms) ergeben eine Sekunde.|P50 steht für die typische Wartezeit. Sortiert man 100 erfolgreiche Vorgänge nach Dauer, ist es der 50. Wert.|P95 von 20 ms bedeutet, dass mindestens 95 von 100 erfolgreichen Vorgängen höchstens 20 ms dauerten.|P99 weist auf seltene Verzögerungen hin. Es ist der 99. von 100 sortierten Werten. Der langsamste kann höher sein.",
    "Erst nach dem Speichern von Nachricht und Versandauftrag folgt die nächste Nachricht. 3.072 Versuche.|Nach 1, 4 und 16 Aufgaben testen 32 den Rückstau unterhalb der Grenze von 64 Anfragen. Gezählt werden Aufgaben, keine Nutzer. 3.072 Versuche.|Bei einer Million Nachrichten werden die jüngsten 50 zur Anzeige gelesen, während 128 hinzukommen und eine gesendet wird. 300 Messungen.|Lokales Speichern beim Lesen und Abgleich von einer Million Nachrichten. 300 Messungen.|Während zwei Suchen alle Nachrichten prüfen, werden die letzten 50 gelesen. 100 Messungen.",
    "Speicherdauer einer Nachricht während der Sicherung. P50 aus sechs Versuchen.|Rund 131.000 Nachrichten kopieren, Kopie öffnen und prüfen. Nur P50 bei sechs Versuchen.|Drei Durchläufe mit je 64 großen Nachrichten. Nach erneutem Öffnen stimmten alle 192 Texte und Belege ohne Duplikate überein.",
    "Frist überschritten|Warteschlange voll|4 Datenbanken auf einem Laufwerk mit je 32 Aufgaben und 20 ms pro Aufruf. Von 12.288 Versuchen liefen 1.248 ins Zeitlimit, 9.844 waren verspätet erfolgreich. Vor einem neuen Versuch die Belege prüfen.|96 Anfragen für 64 Plätze. In drei Durchläufen wurden 96 von 288 mit gleicher ID wiederholt und alle geprüft.",
    "32 parallele Schreibvorgänge|32 Aufgaben speichern je eine Nachricht mit dem üblichen Zeitlimit von 5 s. Alle 3.072 Schreibvorgänge aus drei Durchläufen wurden nach dem Öffnen geprüft.",
    "Suche in großen Nachrichten|Nach je 8 Nachrichten von fast 1 MiB neu geöffnet und alle gelesen. 24 Prüfungen bestanden. Die letzten 64 dauerten 391, 412 und 904 ms.",
    "Erneuter Erststart|Nach der Vorprüfung verweigerte nur die Zieldatei den exklusiven Zugriff. Nach Freigabe gelangen alle 10 Öffnungen. Fremdes Konto abgelehnt. Stromausfall ungeprüft.",
    "Zeitlimit beim ersten Versuch|Alle 192 Nachrichten wurden beim ersten Versuch gespeichert. Gezählt werden Zeitfehler des Browsers. Einzelne Vorgänge können länger als 20 ms dauern.",
    "1 Mio. Schreibvorgänge|32 Aufgaben in einer leeren Datenbank. Alle eine Million Schreibvorgänge dauerten jeweils unter 5 s, im Mittel 2.555 pro Sekunde. P95 der letzten 100.000 lag bei 24,765 ms. Alle Zeilen wurden nach zweimaligem Öffnen geprüft.",
    "Commit bei 1 Mio.|Zeit vom Commit-Start bis zur Bestätigung, inklusive Warten auf den Datenträger, ohne Warteschlange. Jede Buchung derselben Gruppe erhält die gleiche Dauer."
  ],
  ru: [
    'Быстрый старт|База и версии|Сравнение|Прототип кроссплатформенной мобильной базы данных|Один коммит|Три записи|Сохраните заметку, задачу синхронизации и квитанцию в одной транзакции SQLite без сети. После перезапуска проверьте результат по исходному ID операции.',
    'Заметка|Синхронизация|Квитанция|Следующая запись. Стрелки поворачивают модель.|Передавайте запросы UTF-8 через C ABI. Откройте тестовую базу и запишите пакет. Проверьте и освободите каждый результат, затем закройте базу.|Копировать|Скопировано|Скопировать вручную|Проверить и скопировать результат',
    'Прототип хранит данные без шифрования. Не используйте реальные данные.|Общее ядро|Встроенный движок|Формат файла|Платформа|Интерфейс|Проверка|Локальный прототип|На устройстве не проверено|Проверено на симуляторе arm64|Кросс-сборка arm64 прошла|Тест между вкладками в Chrome 159 прошёл|Сайт сохраняет только язык и тему. Он читает открытые отчёты без доступа к чатам.',
    'Тема|Язык|Системная|Светлая|Тёмная|Жидкое стекло|В начало|В конец',
    'Обновить|Пока нет замеров нескольких баз на одном устройстве.|Ошибка обновления. Проверьте подключение и отчёт.|Проверенная серия|Для первой страницы и добавления в очередь при синхронизации лучше меньшее время, для скорости записи — большее значение. Сравнивайте на одном устройстве при одинаковых настройках.|Автономный просмотр. Для отчётов нужен HTTPS.',
    'Реализация|Первая страница|Очередь|Медиана записи|строк|Доля ошибок|Проверка не пройдена|Менее 20 успешных попыток|Исходный отчёт|Без шифрования|Горячий старт|Холодный старт|Попыток на метрику',
    "Локальная проверка|Сценарий|Сохранение по одному|32 параллельные записи|Чтение 50 из миллиона|Отправка при миллионе записей|Чтение 50 во время поиска|Запись при копировании|Создание копии|Проверка после открытия",
    "Тестовые сообщения. Чем меньше время, тем быстрее операция. Сеть и отрисовка исключены.|Данные и методика|Пояснение",
    "В секунде 1 000 миллисекунд (мс).|P50 показывает обычное ожидание. Это 50-е время из 100 успешных операций от быстрых к медленным.|Если P95 равен 20 мс, минимум 95 из 100 успешных операций уложились в 20 мс.|P99 показывает редкие задержки. Это 99-е время из 100 по возрастанию. Самое долгое ожидание может быть больше.",
    "Следующая запись начинается после сохранения текста и задания на отправку. 3 072 замера.|После 1, 4 и 16 задач берём 32 для проверки очереди при лимите 64. Это число задач, а не пользователей. 3 072 замера.|Из миллиона сообщений читаем последние 50 для первого экрана, пока загружаются 128 и отправляется одно. 300 замеров.|Сохранение сообщения в очередь при чтении и синхронизации миллиона сообщений. 300 замеров.|Читаем последние 50 сообщений во время двух полных поисков. 100 замеров.",
    "Сохранение одного сообщения при копировании базы. P50 по шести замерам.|Копируем около 131 000 сообщений, открываем и проверяем копию. При шести замерах показан только P50.|Три серии по 64 больших сообщения. После повторного открытия сверены все 192 текста и квитанции, дублей нет.",
    "Превышение срока|Очередь заполнена|4 базы на одном диске, по 32 задачи и 20 мс на вызов. Из 12 288 попыток 1 248 вернули ошибку по времени, а 9 844 завершились с задержкой. Перед повтором нужна проверка квитанций.|96 запросов на 64 места. За три серии повторили 96 из 288 с теми же идентификаторами. Все записи проверены.",
    "32 параллельные записи|При стандартном лимите 5 с каждая из 32 задач сохраняет сообщение. После открытия проверены все 3 072 записи за три запуска.",
    "Поиск по большим сообщениям|После каждых 8 сообщений почти по 1 МиБ базу открывали и читали целиком. Все 24 проверки прошли. Последние 64 заняли 391, 412 и 904 мс.",
    "Повтор при создании|После проверки был запрещён доступ только к целевому файлу. При восстановлении прав все 10 открытий успешны. Другая учётная запись отклонена. Отключение питания не проверялось.",
    "Тайм-аут первой попытки|Все 192 сообщения сохранены с первой попытки. Считаются только ошибки тайм-аута браузера. Запись может занять больше 20 мс.",
    "Миллион записей|32 задачи записали миллион сообщений в одну пустую базу. Каждая операция заняла менее 5 с, в среднем 2 555 записей в секунду. P95 последних 100 000 составил 24,765 мс. Все строки проверены после двух повторных открытий.",
    "Фиксация при 1 млн записей|От начала фиксации до подтверждения, включая ожидание диска, без очереди. Для каждой записи группы учитывается одно и то же время фиксации."
  ],
  ko: [
    '빠른 시작|데이터베이스 및 버전|성능 비교|크로스 플랫폼 모바일 데이터베이스 시제품|한 번의 커밋|세 개의 기록|오프라인에서 메모와 동기화 작업, 영수증을 하나의 SQLite 트랜잭션에 저장합니다. 다시 열 때 처음 사용한 작업 ID로 결과를 확인합니다.',
    '메모|동기화 작업|영수증|다음 기록 선택. 방향키로 회전합니다.|C ABI로 UTF-8 요청을 보냅니다. 테스트 데이터베이스를 열고 일괄 저장합니다. 각 결과를 확인하고 해제한 후 데이터베이스를 닫습니다.|복사|복사됨|직접 복사|결과 확인 및 복사',
    '시제품은 평문으로 저장합니다. 실제 사용자 데이터를 사용하지 마세요.|공유 코어|내장 엔진|파일 형식|플랫폼|브리지|검증 범위|로컬 시제품|실기기 검증 전|arm64 시뮬레이터 통과|arm64 교차 컴파일 통과|Chrome 159 탭 간 테스트 통과|이 사이트는 언어와 테마 설정만 저장하며 공개 보고서를 읽습니다. 채팅 데이터에는 접근하지 않습니다.',
    '테마|언어|시스템 설정|밝게|어둡게|리퀴드 글라스|맨 위로|맨 아래로',
    '업데이트 확인|같은 기기에서 여러 데이터베이스를 측정한 자료가 없습니다.|업데이트 실패. 연결과 보고서를 확인하세요.|검증된 배치|첫 화면과 동기화 중 대기열 추가 시간은 짧을수록, 쓰기 처리량은 높을수록 좋습니다. 동일한 기기 및 설정에서만 비교하세요.|오프라인 미리보기입니다. HTTPS에서 보고서를 확인하세요.',
    '구현|첫 화면|동기화 중 추가|쓰기 중앙값|행|오류율|정확성 검증 실패|성공 표본 20개 미만|원본 보고서|평문|웜 스타트|콜드 스타트|항목별 시도 횟수',
    "로컬 회귀 테스트|측정 항목|한 건씩 저장|32개 동시 저장|100만 건 중 최근 50건 읽기|100만 건에서 전송|검색 중 최근 50건 읽기|백업 중 저장|백업 완료|브라우저에서 다시 열어 확인",
    "모의 메시지로 잰 로컬 처리 시간입니다. 짧을수록 빠르며 통신과 화면 표시 시간은 제외합니다.|표본과 측정 방법|설명 보기",
    "1초는 1,000밀리초(ms)입니다.|P50은 성공한 100건을 빠른 순서로 놓았을 때 50번째로, 보통의 대기 시간입니다.|P95가 20ms라면 성공한 100건 중 최소 95건이 20ms 이내에 끝납니다.|P99는 100건 중 속도순 99번째입니다. 간헐적인 지연을 보여 주며 최장 시간은 더 길 수 있습니다.",
    "메시지와 전송 대기 기록을 함께 저장한 다음 다음 건을 시작합니다. 총 3,072건입니다.|1, 4, 16에 이어 64건 한도보다 낮은 32개 작업으로 몰릴 때 대기를 봅니다. 사용자 수와 다릅니다. 총 3,072건입니다.|100만 건에 128건을 추가하고 1건을 보내면서 첫 화면용 최근 50건을 읽습니다. 총 300회입니다.|100만 건에서 동기화와 조회 중 메시지와 전송 대기 기록을 저장하는 시간입니다. 300회 측정했습니다.|전체 검색 두 건을 실행하면서 최근 50건을 가져오는 시간을 100회 측정했습니다.",
    "복사 중 메시지 한 건을 저장한 시간입니다. 6회의 P50입니다.|약 13만 건을 복사하고 다시 열어 검증합니다. 6회라 P50만 표시합니다.|큰 메시지를 64개씩 3회 저장하고 다시 열었습니다. 192개 본문과 영수증이 중복 없이 모두 일치했습니다.",
    "짧은 제한 시간 초과|대기열 초과|같은 디스크에 있는 DB 4개에 각각 작업 32개로 건당 20ms 동안 기록했습니다. 12,288건 중 1,248건은 시간 초과, 9,844건은 늦게 성공했습니다. 재시도 전 저장 기록을 확인합니다.|64개 한도에 96개씩 3회 요청했습니다. 288건 중 96건은 같은 ID로 재시도해 모두 확인했습니다.",
    "기본 제한 32개 작업|기본 제한은 5초입니다. 32개 작업이 메시지를 하나씩 저장하고 세 차례에 걸쳐 총 3,072건을 다시 열어 확인했습니다.",
    "대용량 본문 전체 검색|약 1 MiB 메시지 8개마다 다시 열어 전체를 읽었습니다. 24회 모두 성공했고 마지막 64건은 각각 391, 412, 904밀리초가 걸렸습니다.",
    "첫 생성 거부 후 재시도|사전 확인 후 실제 파일만 독점 접근을 거부했습니다. 권한 복구 뒤 10회 모두 열렸고 다른 계정은 거부됐습니다. 게시 중 정전은 시험하지 않았습니다.",
    "대용량 첫 시도 시간 초과|큰 메시지 192개가 모두 첫 시도에 성공했습니다. 브라우저의 시간 초과 오류만 집계하며 저장에 20밀리초 이상 걸릴 수도 있습니다.",
    "100만 건 연속 저장|32개 작업이 빈 데이터베이스 하나에 100만 건을 저장했습니다. 모든 건이 5초 안에 처리됐고 초당 평균 2,555건입니다. 표는 한 건당 시간이며 마지막 10만 건의 P95는 24.765밀리초입니다. 두 번 다시 열어 모든 행을 확인했습니다.",
    "100만 건 중 커밋 시간|커밋 시작부터 데이터베이스 확인까지 디스크 대기를 포함하고 대기열 시간은 제외합니다. 같은 그룹의 각 요청에는 같은 커밋 시간이 기록됩니다."
  ]
}

const deviceLabels = {
  'zh-Hans': [
    "真机压测|32 路每秒写入|32 路保存 P50|32 路保存 P95|32 路保存 P99|5 秒内首次成功|重开补交后核对|普通消息 20 毫秒内成功|普通消息首次超时|普通消息晚到成功|大消息 20 毫秒内成功|大消息首次超时|大消息晚到成功",
    "32 个任务同时存消息，每笔限时 5 秒。两轮各 32,768 笔，总笔数除以两轮写入用时，取整到每秒。|这里合并两轮 32 路持续写入的 65,536 笔，按单笔耗时排序。|两轮所有 5 秒时限测试，含普通消息和大消息。首次提交均成功。|每条正文由编号、短横线和 256 字节的内容组成。统计两轮普通消息首次写入在 20 毫秒内返回成功的笔数。|两轮合计。重开查保存凭据，只补交缺少的编号，再次重开逐条核对。|两轮各同时写入 8 条消息，每条 100 万字节。统计 16 笔首次调用中，20 毫秒内收到成功结果的笔数。",
    "大消息专项 · 每条 1 MB|另测 4 种并发数，每行 64 笔。只统计首次写入，每笔限时 20 毫秒。|并发数|按时成功|晚到成功|超时错误",
    "同时写入的任务数。从 1 路逐步加到 8 路，观察排队的影响。每档用 8 个新库，各存 8 条，每条 100 万字节。|发起保存后，20 毫秒内收到成功结果。|消息已保存，超过 20 毫秒才收到成功结果，无须重发。|首次写入返回超时。重开后先查保存凭据，只用原编号补交缺少的消息。"
  ],
  'zh-Hant': [
    "實機壓測|32 路每秒寫入|32 路儲存 P50|32 路儲存 P95|32 路儲存 P99|5 秒內首次成功|重開補送後核對|一般訊息 20 毫秒內成功|一般訊息首次逾時|一般訊息延遲成功|大訊息 20 毫秒內成功|大訊息首次逾時|大訊息延遲成功",
    "32 個工作同時寫入，每筆限時 5 秒。兩輪各 32,768 筆，總筆數除以兩輪寫入時間，取整到每秒。|這裡合併兩輪 32 路持續寫入的 65,536 筆，依單筆耗時排序。|兩輪所有 5 秒時限測試，包含一般與大訊息。首次提交均成功。|正文含編號、連字號和 256 位元組的內容。統計兩輪一般訊息首次寫入在 20 毫秒內回報成功的筆數。|重開查儲存憑據，只補送缺少的編號，再次重開逐筆核對。|每輪同時寫入 8 則各 100 萬位元組的訊息。統計兩輪 16 筆中，首次寫入在 20 毫秒內回報成功的筆數。",
    "大訊息專測 · 每則 1 MB|另測 4 種並行數，每列 64 筆。只計首次寫入，每筆限時 20 毫秒。|並行數|按時成功|延遲成功|逾時錯誤",
    "同時寫入的工作數。從 1 路加到 8 路以觀察排隊影響。每組用 8 個新庫，各存 8 則，每則 100 萬位元組。|開始儲存後，20 毫秒內收到成功結果。|訊息已儲存，超過 20 毫秒才收到成功結果，無須重送。|首次寫入回報逾時。重開先查憑據，只用原編號補送缺少的訊息。"
  ],
  'en': [
    "Device test|Writes/s at 32 tasks|32 tasks · P50|32 tasks · P95|32 tasks · P99|First try within 5 s|Verified after retry|Small messages in 20 ms|Small message timeouts|Small messages saved late|Large messages in 20 ms|Large message timeouts|Large messages saved late",
    "32 tasks with 5 seconds per write. Total writes in two runs of 32,768 divided by their combined write time, rounded per second.|This measures the 65,536 individual saves across both long runs with 32 tasks.|All writes with a 5-second budget succeeded on the first try, including large messages.|Each small message contains an ID, a hyphen and 256 bytes of text. We counted first attempts confirmed within 20 ms across two runs.|After reopening, we retried only IDs without receipts. We reopened again and checked every row.|Each run wrote 8 messages of 1,000,000 bytes at once. We counted calls confirmed within 20 ms across the 16 first attempts.",
    "Large messages · 1 MB each|Separate test with 64 first attempts per row and a 20 ms limit per write.|Tasks|On time|Late|Timeout",
    "We varied the number of simultaneous writers from 1 to 8 to measure queuing. Each row covers 8 new databases with 8 messages of 1,000,000 bytes each.|The call returned success within 20 ms.|The message was saved. Success arrived after 20 ms, so no retry was needed.|The first attempt returned a timeout. We reopened the database, checked receipts and retried only missing IDs."
  ],
  'ja': [
    "実機テスト|32 並列の件数/秒|32 並列 P50|32 並列 P95|32 並列 P99|5 秒以内の初回成功|再送後の確認|通常の保存 20 ms 以内|通常の時間切れ|通常の遅延成功|大容量の保存 20 ms 以内|大容量の時間切れ|大容量の遅延成功",
    "32 並列、各 5 秒まで。2 回各 32,768 件を合計の書き込み時間で割り、秒あたりに丸めました。|32 並列の連続書き込み 2 回分、計 65,536 件の所要時間です。|大容量を含む 5 秒制限の書き込みは全て初回に成功しました。|本文は ID、ハイフンと 256 バイトの文字列です。2 回の試験で初回書き込みが 20 ミリ秒以内に成功した件数です。|再度開いて記録のない ID だけを再送し、もう一度開いて全件を照合しました。|100 万バイトのメッセージを 8 件ずつ同時に保存。2 回の試験、計 16 件で初回に 20 ミリ秒以内に成功した件数です。",
    "大容量メッセージ · 1 件 1 MB|別の試験で各行 64 件の初回書き込みを測定。制限は 1 件 20 ミリ秒です。|並列数|時間内|遅延成功|時間切れ",
    "待ち時間の影響をみるため同時処理数を 1 から 8 まで変えました。各行は 8 つの新規データベースに各 8 件、1 件 100 万バイトです。|20 ミリ秒以内に成功の応答がありました。|保存済みで、成功の応答が 20 ミリ秒を超えました。再送は不要です。|初回が時間切れ。再度開いて記録を確認し、不足分のみ元の ID で再送しました。"
  ],
  'ko': [
    "실기기 테스트|32개 작업의 초당 저장|32개 작업 P50|32개 작업 P95|32개 작업 P99|5초 내 최초 성공|재시도 후 확인|일반 메시지 20ms 이내|일반 메시지 시간 초과|일반 메시지 지연 성공|큰 메시지 20ms 이내|큰 메시지 시간 초과|큰 메시지 지연 성공",
    "32개 작업에서 건당 5초를 허용했습니다. 두 번에 걸쳐 각 32,768건을 저장하고 총 건수를 총 저장 시간으로 나눈 초당 값입니다.|32개 작업으로 두 번 연속 저장한 65,536건의 개별 소요 시간입니다.|큰 메시지를 포함한 5초 제한 저장은 모두 첫 시도에 성공했습니다.|본문은 ID, 하이픈, 텍스트 256바이트로 구성됩니다. 두 번의 시험에서 첫 저장이 20ms 안에 확인된 건수입니다.|다시 열어 영수증이 없는 ID만 재시도하고 한 번 더 열어 전부 확인했습니다.|한 번에 100만 바이트의 메시지 8개를 저장했습니다. 두 번의 시험에서 첫 시도 16건 중 20ms 내 성공한 건수입니다.",
    "큰 메시지 · 건당 1 MB|별도 시험으로 각 행마다 첫 시도 64건을 측정했습니다. 건당 제한은 20ms입니다.|동시 작업|제시간|늦은 성공|시간 초과",
    "대기 영향을 보려고 동시 작업 수를 1개에서 8개까지 늘렸습니다. 행마다 새 DB 8개에 100만 바이트 메시지 8건씩 기록했습니다.|20ms 안에 성공 응답을 받았습니다.|저장된 뒤 성공 응답이 20ms를 넘겼습니다. 재시도는 필요 없습니다.|첫 시도에서 시간 초과가 발생했습니다. 다시 열어 저장 기록을 확인하고 누락된 ID만 다시 보냈습니다."
  ],
  'fr': [
    "Test sur appareil|Écritures/s à 32 tâches|32 tâches · P50|32 tâches · P95|32 tâches · P99|Premier essai en 5 s|Vérifiés après reprise|Petits messages en 20 ms|Petits messages hors délai|Petits messages confirmés tard|Gros messages en 20 ms|Gros messages hors délai|Gros messages confirmés tard",
    "32 tâches, 5 secondes par écriture. Total de deux séries de 32 768 divisé par leur durée cumulée, arrondi par seconde.|Les deux séries à 32 tâches réunissent 65 536 mesures individuelles.|Tous les enregistrements limités à 5 secondes ont réussi du premier coup, grands messages compris.|Chaque message contient un identifiant, un trait d’union et 256 octets de texte. Seuls les premiers essais confirmés en 20 ms sur les deux séries sont comptés.|Après réouverture, seuls les identifiants sans reçu ont été renvoyés. Chaque ligne a été vérifiée après une nouvelle ouverture.|Deux séries de 8 messages de 1 000 000 octets enregistrés en parallèle. Le total indique les succès en 20 ms parmi les 16 premiers essais.",
    "Gros messages · 1 Mo chacun|Test séparé de 64 premiers essais par ligne, avec 20 ms par enregistrement.|Tâches|À temps|Retard|Délai dépassé",
    "De 1 à 8 tâches simultanées pour mesurer les attentes. Chaque ligne couvre 8 bases neuves de 8 messages de 1 000 000 octets chacun.|Confirmation reçue en 20 ms maximum.|Confirmation reçue après 20 ms. Le message est enregistré, sans renvoi.|Le premier appel a expiré. Après réouverture et contrôle des reçus, seuls les identifiants manquants ont été relancés."
  ],
  'es': [
    "Prueba en dispositivo|Escrituras/s con 32 tareas|32 tareas · P50|32 tareas · P95|32 tareas · P99|Primer intento en 5 s|Verificados al reintentar|Mensajes cortos en 20 ms|Plazo agotado en cortos|Cortos guardados tarde|Mensajes grandes en 20 ms|Plazo agotado en grandes|Grandes guardados tarde",
    "32 tareas con 5 segundos por escritura. Total de dos tandas de 32.768 dividido por el tiempo de escritura acumulado, redondeado por segundo.|Son los tiempos de 65.536 escrituras de las dos tandas con 32 tareas.|Con 5 segundos por escritura, todas se guardaron al primer intento, incluso las grandes.|Cada mensaje consta de ID, guion y 256 bytes de texto. Se cuentan los primeros intentos confirmados en 20 ms en ambas rondas.|Al reabrir se reenviaron solo los ID sin recibo. Se volvió a abrir y se comprobó cada fila.|Dos rondas de 8 mensajes simultáneos de 1.000.000 de bytes. Se cuentan los éxitos en 20 ms de los 16 primeros intentos.",
    "Mensajes grandes · 1 MB cada uno|Prueba aparte con 64 primeros intentos por fila y 20 ms por escritura.|Tareas|A tiempo|Tarde|Sin tiempo",
    "De 1 a 8 tareas simultáneas para medir la espera. Cada fila usa 8 bases nuevas con 8 mensajes de 1.000.000 de bytes cada uno.|Se confirmó el guardado en 20 ms o menos.|Se confirmó pasados 20 ms. El mensaje se guardó y no requirió reenvío.|El primer intento agotó el plazo. Al reabrir, revisamos los recibos y repetimos solo los ID pendientes."
  ],
  'de': [
    "Gerätetest|Einträge/s bei 32 Aufgaben|32 Aufgaben · P50|32 Aufgaben · P95|32 Aufgaben · P99|Erster Versuch in 5 s|Nach erneutem Senden geprüft|Kurze Nachrichten in 20 ms|Zeitfehler bei kurzen Nachrichten|Kurze Nachrichten spät bestätigt|Große Nachrichten in 20 ms|Zeitfehler bei großen Nachrichten|Große Nachrichten spät bestätigt",
    "32 Aufgaben, je 5 Sekunden Zeit. Zwei Läufe mit je 32.768 Einträgen geteilt durch die gesamte Schreibzeit, gerundet pro Sekunde.|Beide Dauerläufe mit 32 Aufgaben ergeben 65.536 Einzelzeiten.|Mit 5 Sekunden Zeit gelangen alle Schreibvorgänge beim ersten Versuch, auch große Nachrichten.|Die Nachricht enthält eine ID, einen Bindestrich und 256 Byte Text. Gezählt werden Erstversuche beider Läufe mit Bestätigung binnen 20 ms.|Nach dem Öffnen wurden nur IDs ohne Beleg erneut gesendet. Danach wurde jede Zeile erneut geprüft.|Pro Lauf 8 Nachrichten zu je 1.000.000 Byte gleichzeitig. Gezählt werden Bestätigungen binnen 20 ms bei 16 Erstversuchen.",
    "Große Nachrichten · je 1 MB|Separater Test mit 64 Erstversuchen pro Zeile und 20 ms je Schreibvorgang.|Parallel|Im Limit|Später|Zeitlimit",
    "1 bis 8 Aufgaben gleichzeitig, um Wartezeiten zu messen. Je Zeile 8 neue Datenbanken mit je 8 Nachrichten zu je 1.000.000 Byte.|Erfolg innerhalb von 20 ms bestätigt.|Erfolg erst nach 20 ms bestätigt. Erneutes Senden war unnötig.|Der erste Aufruf meldete einen Zeitfehler. Nach erneutem Öffnen und Belegprüfung wurden nur fehlende IDs wiederholt."
  ],
  'ru': [
    "Тест на телефоне|Записей/с при 32 задачах|32 задачи · P50|32 задачи · P95|32 задачи · P99|С первого раза за 5 с|Проверено после повтора|Обычные за 20 мс|Тайм-ауты обычных|Обычные с задержкой|Большие за 20 мс|Тайм-ауты больших|Большие с задержкой",
    "32 задачи, по 5 секунд на запись. Число записей двух серий по 32 768 делим на общее время записи и округляем до целого в секунду.|Взяты времена всех 65 536 записей двух длинных серий с 32 задачами.|Все записи с лимитом 5 секунд удались с первого раза, включая большие сообщения.|В сообщении есть ID, дефис и 256 байт текста. Учтены первые попытки с подтверждением за 20 мс в двух запусках.|После открытия повторили только записи без квитанции. Ещё раз открыли базу и сверили все строки.|В каждом запуске одновременно писали 8 сообщений по 1 000 000 байт. Из 16 первых попыток учитываются подтверждённые за 20 мс.",
    "Большие сообщения · по 1 МБ|Отдельный тест. В каждой строке 64 первые попытки, по 20 мс на запись.|Задачи|В срок|Позже|Тайм-аут",
    "Для оценки очереди меняли число параллельных задач от 1 до 8. В каждой строке 8 новых баз по 8 сообщений размером 1 000 000 байт.|Сохранение подтверждено за 20 мс.|Подтверждение пришло позже 20 мс. Запись сохранена, повтор не нужен.|Первая попытка вернула ошибку по времени. После открытия и проверки квитанций повторили только недостающие ID."
  ],
  'bo': [
    "ཁ་པར་དངོས་ཀྱི་ཚོད་ལྟ།|ལས་ཀ་ 32 ཀྱི་སྐར་ཆ་རེ།|ལས་ཀ་ 32 · P50|ལས་ཀ་ 32 · P95|ལས་ཀ་ 32 · P99|སྐར་ཆ་ 5 ནང་གྲུབ།|བསྐྱར་སྐུར་རྗེས་ཞིབ་བཤེར།|འཕྲིན་ཆུང་ 20 ms ནང་།|འཕྲིན་ཆུང་དུས་ཚད་བརྒལ།|འཕྲིན་ཆུང་ཕྱི་རུ་གྲུབ།|འཕྲིན་ཆེན་ 20 ms ནང་།|འཕྲིན་ཆེན་དུས་ཚད་བརྒལ།|འཕྲིན་ཆེན་ཕྱི་རུ་གྲུབ།",
    "ལས་ཀ་ 32 མཉམ་དུ་སྒྲུབ། རེར་སྐར་ཆ་ 5 ཡོད། ཐེངས་ 2 ལ་ 32,768 རེ་བྲིས་ནས་དུས་ཡུན་གྱིས་བགོས།|ལས་ཀ་ 32 ཀྱི་ཐེངས་ 2 ནང་གི་འཕྲིན་ 65,536 གི་དུས་ཡུན་ཡིན།|སྐར་ཆ་ 5 བཅད་པའི་འཕྲིན་ཆེ་ཆུང་ཚང་མ་ཐོག་མར་གྲུབ།|ཨང་དང་ཐིག་ཐུང་། བཱའི་ཊི་ 256 ཡོད་པའི་འཕྲིན་ཆུང་། ཐེངས་གཉིས་སུ་ཐོག་མར་ 20 ms ནང་ལེགས་གྲུབ་གྲངས་ཀ|བསྐྱར་ཕྱེ་ནས་དཔང་ཡིག་མེད་པ་ཁོ་ན་བསྐྱར་སྐུར་བྱས། ཡང་བསྐྱར་ཚང་མ་ཞིབ་བཤེར་བྱས།|ཐེངས་རེར་བཱའི་ཊི་ 1,000,000 ཡོད་པའི་འཕྲིན་ 8 མཉམ་དུ་འབྲི། 16 ནང་ནས་ 20 ms ནང་གྲུབ་པའི་གྲངས་ཀ",
    "འཕྲིན་ཆེན་པོ། རེར་ 1 MB|ཟུར་དུ་ཚོད་ལྟ། ཐིག་རེར་ཐེངས་དང་པོ་ 64 རེ། རེར་ 20 ms བཅད།|ལས་ཀ།|དུས་ཐོག|ཕྱི་རུ།|དུས་ཚད།",
    "གྲལ་སྒུག་དུས་ཚོད་ལ་བལྟ་ཕྱིར་ལས་ཀ་ 1 ནས་ 8 བར་མཉམ་དུ་སྒྲུབ། ཐིག་རེར་མཛོད་གསར་ 8 དང་རེར་འཕྲིན་ 8 རེ། རེར་བཱའི་ཊི་ 1,000,000 །|20 ms ནང་ཉར་བའི་ལན་འབྱོར།|20 ms རྗེས་ལན་འབྱོར། ཉར་ཟིན་པས་བསྐྱར་སྐུར་མི་དགོས།|ཐེངས་དང་པོ་དུས་ཚད་བརྒལ། བསྐྱར་ཕྱེ་ནས་དཔང་ཡིག་ཞིབ་བཤེར་བྱས་ཏེ་ཨང་མེད་པ་རྣམས་བསྐྱར་སྐུར་བྱས།"
  ]
}

export function dictionary(language) {
  const values = [...labels[language], ...deviceLabels[language]].join('|').split('|')
  if (values.length !== keys.length || values.includes('')) throw Error('Incomplete labels for ' + language)
  const words = Object.fromEntries(keys.map((key, i) => [key, values[i]]))
  words.phoneP50Help = words.phoneSample + ' ' + words.p50Help
  words.phoneTimeoutHelp = words.phoneSmallTimeoutHelp = words.probeTimeoutHelp
  words.phoneLateHelp = words.phoneSmallLateHelp = words.probeLateHelp
  words.phoneP95Help = words.phoneSample + ' ' + words.p95Help
  words.phoneP99Help = words.phoneSample + ' ' + words.p99Help
  return words
}
