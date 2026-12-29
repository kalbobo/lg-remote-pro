# LG 智慧遙控 Pro — iOS 交接與編譯指南

這份專案使用 **Flutter 3.50（Android + iOS 單一程式碼庫）** 開發，Android 版 APK 已驗證完成，iOS 所需的權限說明、Bonjour、ATS 區網設定、麥克風與語音辨識權限都已經寫進 `ios/Runner/Info.plist`。

---

## 一、你要交給 iOS 工程師朋友的檔案
只需提供這一個壓縮檔即可：
- **`lg-remote-pro-source.zip`**（已移除暫存檔與 Android 私密簽章金鑰，解壓即用）

---

## 二、請朋友在 Mac 上執行這 4 步驟即可產出 iOS App

### 前置需求
- Mac 電腦 + **Xcode 16+**
- **Flutter SDK**（建議 stable 3.44+，支援 Dart `^3.14.0`）
- 朋友的 Apple ID 或公司 Apple Developer 帳號

### 步驟
1. **解壓並安裝套件**
   ```bash
   cd lg-remote-pro
   flutter pub get
   ```
2. **開啟 iOS 專案**
   ```bash
   open ios/Runner.xcworkspace
   ```
3. **設定簽章（Signing）與 Bundle Identifier**
   - 點選左側 `Runner` → Target `Runner` → **Signing & Capabilities**
   - 勾選 `Automatically manage signing`
   - 選擇 **Team**（朋友自己的開發者帳號）
   - 將 **Bundle Identifier** 改成自己帳號可用的唯一 ID（例如：`com.yourfriend.lgremotepro`）
4. **建置 / 打包**
   - **直接裝到連接的 iPhone**：選擇實機按 ▶ Run（或 `flutter run --release`）
   - **上傳 TestFlight / 匯出 `.ipa` 分享給朋友**：Xcode 上方選 `Any iOS Device (arm64)` → **Product → Archive** → **Distribute App**

---

## 三、已預先設定好的 iOS 權限（`ios/Runner/Info.plist`）
| 項目 | 用途 |
| :--- | :--- |
| `CFBundleDisplayName` | `LG 智慧遙控` |
| `NSLocalNetworkUsageDescription` | 搜尋並連線家裡 Wi-Fi 區網內的 LG 智慧電視 |
| `NSBonjourServices` | `_webos._tcp`、`_http._tcp` |
| `NSAppTransportSecurity` → `NSAllowsLocalNetworking` | 允許區網 `WS :3000` 備援與 UPnP XML 讀取 |
| `NSMicrophoneUsageDescription` | 中文語音遙控與語音輸入文字 |
| `NSSpeechRecognitionUsageDescription` | 使用 iOS 內建中文語音辨識（`zh_TW`） |
| `NSMotionUsageDescription` | 使用手機陀螺儀控制 LG 電視體感滑鼠游標 |

> 💡 **小提醒（iPhone 首次開啟）**：iPhone 第一次按「自動搜尋電視」時，系統會跳出「是否允許尋找並連線至區域網路上的裝置？」提示，記得按**好**；第一次按「聲控」也會要求麥克風與語音辨識權限。

---

## 四、使用 GitHub Actions 雲端自動打包 `.ipa`（選配）
專案內已附 `.github/workflows/ios-build.yml`：
- 推上 GitHub 後，到 **Actions → Build iOS IPA → Run workflow**，就會自動在免費雲端 macOS 主機執行單元測試並產出 `LG-Remote-Pro-unsigned.ipa`。
- 該檔案可直接交給 **Sideloadly / SideStore** 側載簽章，或依照 workflow 內註解加入 App Store Connect API secrets 即可自動上傳 TestFlight。
