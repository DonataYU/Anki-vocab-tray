# Anki Vocabulary Tray

**A small Windows system-tray app for turning English or Japanese words into reviewed Anki vocabulary cards with ChatGPT.**

**一个常驻 Windows 系统托盘的小工具：输入英文或日文词汇，使用 ChatGPT 生成卡片内容，确认后添加到 Anki。**

## Features / 功能

- Enter one English or Japanese word; review the generated content before adding it to Anki.  
  输入一个英文或日文词汇，检查生成内容后再添加到 Anki。
- Kanji headwords include a hiragana reading. Japanese and English example sentences are left-aligned; the Chinese meaning is shown as a short note.  
  日文汉字词会标注平假名读音。日语和英语例句左对齐，中文释义简短显示。
- English input includes a Japanese equivalent. If it has no kanji, it must include katakana.  
  输入英文时会返回对应日文；日文词头不含汉字时必须包含片假名。
- Regenerate an answer or add the confirmed card to Anki.  
  可以重新生成，也可以将确认后的卡片添加到 Anki。
- Duplicate English headwords in the selected deck are rejected with a clear message.  
  所选牌组中已有相同英文词头时会阻止添加，并显示重复提示。
- Skip a generated entry and return to the compact input window.  
  可以跳过当前词条，回到紧凑输入框。
- Uses your signed-in ChatGPT browser session. No API key is required.  
  使用已登录的 ChatGPT 浏览器会话，无需填写 API 密钥。

## Requirements / 运行要求

- Windows 10 or 11 / Windows 10 或 11
- Anki Desktop and the AnkiConnect add-on / Anki 桌面版及 AnkiConnect 插件
- Google Chrome or Microsoft Edge / Google Chrome 或 Microsoft Edge
- A ChatGPT account that can be used in the browser / 可在浏览器中使用的 ChatGPT 账号

The app does not use a local AI model or the OpenAI API. Your word prompts and generated card content are processed in the ChatGPT account and browser session you configure. ChatGPT access is subject to your account and OpenAI's current product limits.  
本工具不运行本地 AI，也不调用 OpenAI API。词汇提示和生成内容会通过你配置的 ChatGPT 账号及浏览器会话处理；ChatGPT 的使用受账号状态和 OpenAI 当前产品限制约束。

## Quick start / 快速开始

1. Download and extract `AnkiVocabTray-1.1.4-portable.zip`. Keep all extracted files together.  
   下载并解压 `AnkiVocabTray-1.1.4-portable.zip`，请将解压出的文件放在同一文件夹。
2. Install Anki Desktop and AnkiConnect, then leave Anki running. AnkiConnect's default address is `http://localhost:8765`.  
   安装 Anki 桌面版和 AnkiConnect，并保持 Anki 运行。AnkiConnect 默认地址为 `http://localhost:8765`。
3. Double-click `Start Anki Vocab Tray.vbs`. The app runs in the system tray.  
   双击 `Start Anki Vocab Tray.vbs`，程序会常驻系统托盘。
4. Right-click the tray icon and open **Settings**. Choose Chrome or Edge, confirm the AnkiConnect address and target deck, and save the URL of a dedicated ChatGPT conversation.  
   右键托盘图标打开 **Settings**，选择 Chrome 或 Edge，确认 AnkiConnect 地址和目标牌组，并保存专用 ChatGPT 对话的网址。
5. From the tray menu, choose **Open ChatGPT** and sign in if needed. Choose **Copy Setup Prompt**, create a new ChatGPT conversation, paste and send the prompt once, then save that conversation's URL in Settings.  
   在托盘菜单中选择 **Open ChatGPT**，如有需要先登录；选择 **Copy Setup Prompt**，新建 ChatGPT 对话，粘贴并发送提示词，然后把该对话的网址保存到 Settings。
6. Choose **Add Word**, enter a word, click **Generate**, review the fields, then choose **Add to Anki** or **Skip**.  
   选择 **Add Word**，输入词汇并点击 **Generate**；检查字段后可选择 **Add to Anki** 或 **Skip**。

The first browser launch may use a separate app-controlled Chrome or Edge profile. Sign in to ChatGPT in that profile. Use **Regenerate** if the response is incomplete or its Japanese reading is missing.  
首次打开时，程序可能使用单独的 Chrome 或 Edge 配置文件；请在该配置文件中登录 ChatGPT。如果回答不完整或日文读音缺失，可点击 **Regenerate**。

## Anki card / Anki 卡片

The app creates or updates the `Vocab_Compact_v2` note type. The card shows the Japanese headword and optional furigana, a large centered English headword, Japanese and English examples, and a small Chinese meaning. Examples are not annotated with readings. A matching English headword in the selected deck is treated as a duplicate and is not added.  
程序会创建或更新 `Vocab_Compact_v2` 笔记类型。卡片包含日文词头及可选假名、大号居中的英文词头、日语和英语例句，以及小字中文释义。例句不添加假名标注。所选牌组中相同的英文词头会被视为重复并阻止添加。

## Settings and logs / 设置和日志

Settings and browser sign-in data are stored locally for the current Windows user and are not included in the portable ZIP. App settings are under `%LOCALAPPDATA%\AnkiVocabTray\settings.json`. Diagnostics and startup errors are under `%LOCALAPPDATA%\AnkiVocabTray\`.  
设置和浏览器登录信息保存在当前 Windows 用户本机，不会打入便携 ZIP。程序设置位于 `%LOCALAPPDATA%\AnkiVocabTray\settings.json`；运行日志和启动错误日志位于 `%LOCALAPPDATA%\AnkiVocabTray\`。

If startup fails, check `startup-errors.log`. If the app starts but generation or Anki import fails, check `diagnostics.log`.  
如果程序无法启动，请查看 `startup-errors.log`；如果程序已启动但生成或导入失败，请查看 `diagnostics.log`。

## GitHub publishing / 发布到 GitHub

For a public repository, upload the source files and README. Publish the portable ZIP as a GitHub Release asset so users can download it without browsing the source. Before publishing, review the files and remove any personal settings, logs, browser profile data, or credentials.  
公开发布时，将源码文件和本 README 上传到 GitHub 仓库；再把便携 ZIP 作为 GitHub Release 附件，方便用户直接下载。发布前请检查文件，确认没有个人设置、日志、浏览器配置文件或账号凭据。

Suggested repository description: **A lightweight Windows tray app for creating English/Japanese vocabulary cards in Anki with ChatGPT.**  
仓库简介建议：**A lightweight Windows tray app for creating English/Japanese vocabulary cards in Anki with ChatGPT.**

This project automates the ChatGPT website and may need updates if its page structure changes. Use the app in accordance with the terms of the services you use.  
本项目通过自动化操作 ChatGPT 网页工作；如果网页结构改变，程序可能需要更新。请遵守所使用服务的相关条款。
