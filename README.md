# SlackFontPatch

> Windows版Slack（公式インストーラ版）の **日本語フォントと英字フォントを別々に指定** できるパッチ。太字は別フォントに切り替え可能。

![status](https://img.shields.io/badge/status-experimental-orange)
![platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-blue)
![Slack](https://img.shields.io/badge/Slack-4.50.x-purple)
![license](https://img.shields.io/badge/license-MIT-green)

Slack公式の「フォント変更」設定は **欧文（Latin系）にしか効きません**。日本語フォントは OS のフォールバック任せで、英字との混植コントロールができません。

このツールは Slack（Electron製）の内部に CSS を注入して、

- **英字と日本語を別フォント** にできる（`@font-face` + `unicode-range`）
- **通常字と太字でフォントを分けられる**（`font-weight` レンジ指定）
- **コードブロックには等幅フォント** を別途指定

ます。

## こんなことができます

| 用途             | Latin (通常)      | Latin (太字)      | 日本語 (通常) | 日本語 (太字)  |
| ---------------- | ----------------- | ----------------- | ------------- | -------------- |
| デフォルト       | Times New Roman   | Times New Roman   | 游明朝        | **游ゴシック** |
| Modernサンセリフ | Inter             | Inter             | BIZ UDPGothic | BIZ UDPGothic  |
| Windows標準      | Segoe UI Variable | Segoe UI Variable | Yu Gothic UI  | Yu Gothic UI   |

→ もっと組み合わせは [`docs/font-recipes.md`](docs/font-recipes.md) に。

## ダウンロード

最新版は **[Releases](https://github.com/maedayoshiaki/SlackFontPatch/releases/latest)** から取得できます。

| ファイル                    | 用途                                                  |
| --------------------------- | ----------------------------------------------------- |
| `Apply-SlackFonts.exe`      | ダブルクリックで適用（PowerShellを意識しない人向け）  |
| `Restore-SlackFonts.exe`    | ダブルクリックで復元                                  |
| `SlackFontPatch-exe.zip`    | exe一式 + README + LICENSE                            |
| `SlackFontPatch-source.zip` | スクリプト + ドキュメント一式（中身編集したい人向け） |

> exe を使う場合でも **Node.js LTS は必要** です（`@electron/asar` と `@electron/fuses` を `npx` 経由で呼ぶため）。

## クイックスタート

### 1. Node.js LTS をインストール

[https://nodejs.org/](https://nodejs.org/) から LTS 版を入れて、PowerShell で `npx --version` が通ることを確認。

### 2. ファイルを取得

**(A) Releases から exe を取得**（一番簡単）

[Releases ページ](https://github.com/maedayoshiaki/SlackFontPatch/releases/latest) から `SlackFontPatch-exe.zip` をダウンロードして展開。

**(B) リポジトリを clone**（中身を編集したい人）

```powershell
git clone https://github.com/maedayoshiaki/SlackFontPatch.git
cd SlackFontPatch
```

### 3. 実行

Slack を完全終了（タスクトレイ右クリック → Quit）してから、用途に応じて:

**(A) exe をダブルクリックする場合**

`Apply-SlackFonts.exe` をダブルクリック。デフォルトのフォント組み合わせ（Times New Roman + 游明朝 + 游ゴシック太字 + Consolas）で適用されます。

**(B) フォントを変えたい場合（コマンドライン）**

```powershell
.\Apply-SlackFonts.exe -LatinFont 'Inter' -JapaneseFont 'BIZ UDPGothic' -JapaneseBoldFont 'BIZ UDPGothic'
```

サポートされているパラメータ:

| パラメータ          | 例                | 説明                 |
| ------------------- | ----------------- | -------------------- |
| `-LatinFont`        | `'Inter'`         | 英字の通常フォント   |
| `-LatinBoldFont`    | `'Inter Bold'`    | 英字の太字フォント   |
| `-JapaneseFont`     | `'BIZ UDPMincho'` | 日本語の通常フォント |
| `-JapaneseBoldFont` | `'BIZ UDPGothic'` | 日本語の太字フォント |
| `-MonoFont`         | `'Cascadia Mono'` | コードブロック       |
| `-Force`            | (フラグ)          | パッチ済みでも再適用 |

**(C) .ps1 を直接編集する場合**

メモ帳などで `Apply-SlackFonts.ps1` を開き、冒頭の `$Config` ブロックでデフォルト値を変えれば、`Apply.bat` ダブルクリックでその設定が使われます。

成功すると最後に：

```
==========================================
 Done. Patched app-4.50.128.
 Launch Slack and check fonts.
==========================================
```

Slack を起動して、`Hello こんにちは 漢字テスト` のように打てば、それぞれが指定どおりのフォントで表示されるはずです。

### 5. 元に戻す

`Restore.bat` をダブルクリックで完全復元。

## 仕組みざっくり

1. `slack.exe` の Electron fuse `EnableEmbeddedAsarIntegrityValidation` を OFF
   （これがONだと `app.asar` の改変版は起動拒否される）
2. `resources\app.asar` を `@electron/asar` で展開
3. `dist\preload.bundle.js` の末尾に CSS 注入用 JS を追記
4. 元々 unpacked だったファイル（ネイティブモジュール `.node` 等）を維持しつつ再パック
5. 起動時に Slack の preload が走り、`@font-face` + `unicode-range` + `font-weight` で文字種別＆太さ別にフォントを差し替え

技術的な詳細は [`docs/how-it-works.md`](docs/how-it-works.md) に。

## ファイル一覧

| ファイル                        | 役割                                              |
| ------------------------------- | ------------------------------------------------- |
| `Apply.bat`                     | ダブルクリックで適用するランチャ                  |
| `Apply-SlackFonts.ps1`          | 本体スクリプト（先頭の `$Config` を編集して使う） |
| `Restore.bat`                   | ダブルクリックで復元                              |
| `Restore-SlackFonts.ps1`        | 復元スクリプト                                    |
| `docs/how-it-works.md`          | 仕組みの詳しい解説                                |
| `docs/font-recipes.md`          | フォント組み合わせレシピ集                        |
| `build/Build-Exe.ps1`           | PS1 から exe をビルドするスクリプト               |
| `.github/workflows/release.yml` | tag push で自動Release                            |
| `CHANGELOG.md`                  | 変更履歴                                          |
| `CONTRIBUTING.md`               | コントリビュートガイド                            |

## ビルド方法（メンテナ向け）

`.exe` をローカルで作りたい場合:

```powershell
PowerShell -ExecutionPolicy Bypass -File .\build\Build-Exe.ps1
```

初回は PSGallery から PS2EXE を自動インストールします。出力は `build/output/` に:

- `Apply-SlackFonts.exe`
- `Restore-SlackFonts.exe`
- `SlackFontPatch-exe.zip`
- `SlackFontPatch-source.zip`

### 新しい Release を出す

```powershell
git tag v0.3.0
git push --tags
```

GitHub Actions が `windows-latest` 上で `Build-Exe.ps1` を回し、生成された .exe と zip を自動的に該当 Release に添付します。

## FAQ

### Q. Slack が起動しなくなったら？

`Restore.bat` をダブルクリックで元に戻ります。それでもダメな場合は Slack を再インストールしてください（ログインや設定はサーバ側にあるので失われません）。

### Q. Slack が自動更新されると戻ってしまう

そうです。Slack は新しいバージョンを `app-<新version>` フォルダに展開して使うようになるため、パッチも引き継がれません。`Apply.bat` をもう一度走らせれば再適用できます。

タスクスケジューラに「ログオン時 → `Apply.bat`」を仕掛けておくと自動で再適用されます。

### Q. Microsoft Store版だとどうなる？

Store版はサンドボックス化されていて `app.asar` を直接書き換えられません。[公式インストーラ版](https://slack.com/downloads/windows)を使ってください。

### Q. fuse の書き換えは安全？

`EnableEmbeddedAsarIntegrityValidation` を OFF にしているだけで、Slack の通信やセキュリティ機能に手は加えていません。詳細は [`docs/how-it-works.md`](docs/how-it-works.md) のセクション 1 を参照。

### Q. 会社や学校の管理PCで使っていい？

`app.asar` および `slack.exe` の書き換えは Slack 公式サポート外です。情シスのポリシーをご確認の上、自己責任で使用してください。

### Q. .exe を起動したら SmartScreen に止められた

PS2EXE で作った署名なしの .exe なので、Windows SmartScreen が警告を出すことがあります。「詳細情報」→「実行」で続行できます。

気になる場合は **`SlackFontPatch-source.zip` の方を使い、`Apply.bat` で `.ps1` を直接動かしてください**（こちらは PowerShell スクリプトなので exe としては扱われません）。

### Q. 動作確認した環境は？

- Windows 11 24H2
- Slack desktop 4.50.128 (standalone installer)
- Node.js 20.x LTS

それ以外の組み合わせでも動くはずですが、報告があれば README に追加します。

## トラブルシューティング

「Slack のメッセージ欄に `/slackdevtools` と打ってEnter」で DevTools が開けます。Console で次を実行すれば注入の有無がわかります：

```javascript
!!document.getElementById('slack-font-patch')
// true なら注入成功
```

`document.querySelectorAll('style')` で挿入された style 一覧も見られるので、フォント名のタイポなど CSS 側の問題を切り分けるのに便利です。

## ライセンス

[MIT](LICENSE)

## クレジット

このプロジェクトの開発過程で参考にしたもの：

- [Mkassabov - Injecting CSS into the Slack App](https://mkassabov.com/projects/slack_css_patcher/writeup/)
- [openark/custom-slack-css](https://github.com/openark/custom-slack-css)
- [Slack for Windowsのフォントを変更するパッチ — ぴんくいろにっき](https://blog.hinaloe.net/2015/03/24/change-font-of-slack-for-windows/)
- [@electron/asar](https://github.com/electron/asar) & [@electron/fuses](https://github.com/electron/fuses)

## コントリビュート

歓迎です。詳細は [`CONTRIBUTING.md`](CONTRIBUTING.md) を見てください。
特にフォントレシピの追加と他OSへのポートはありがたいです。
