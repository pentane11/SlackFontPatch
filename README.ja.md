# SlackFontPatch

> **使用前に必ず[免責事項](#免責事項)に目を通すこと。** 本ツールは Slack
> デスクトップアプリのバイナリを改変するものであり、Slack Technologies
> 公式のサポート対象外である。所属組織の利用規約に違反する場合がある。
> 本ツールの使用は利用者の自己責任において行うものとする。

![status](https://img.shields.io/badge/status-experimental-orange)
![platform](https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-blue)
![license](https://img.shields.io/badge/license-MIT-green)

[English version](README.md)

SlackFontPatch は、Slack デスクトップアプリに CSS を注入することで、
ラテン文字と日本語（およびそれぞれの太字）を独立した書体で表示できる
ようにするツールである。Slack 公式のフォント設定はラテン文字にのみ適用
される仕様のため、本ツールは日本語フォントの選択肢を補完する目的で開発
された。

内部的には以下の手順を行う。

1. Slack 実行ファイルに焼き込まれた Electron Fuse
   （`EnableEmbeddedAsarIntegrityValidation`）を無効化する。
2. `app.asar` アーカイブを直接編集し、レンダラ用 preload バンドルの末尾に
   CSS 注入用 JavaScript を追記する。
3. 元々アーカイブ外に配置されていたネイティブモジュール群（`*.node`等）
   を維持したまま再パッケージ化する。

これらの処理は PowerShell 標準機能と .NET の二進 I/O のみで実装されて
いる。実行時に Node.js や外部ライブラリを必要としない。

## 免責事項

本ソフトウェアを使用することにより、利用者は以下の各号に同意したものと
みなす。

1. **非公式な改変。** 本ツールは Slack デスクトップアプリに属するファイル
   を改変するものであり、Slack Technologies, LLC. による承認またはサポート
   を受けていない。
2. **所属組織の規定への抵触可能性。** インストール済みソフトウェアの改変
   は、利用者が所属する企業・大学等の利用規約に違反する場合がある。
   利用者は、本人が所有しない端末に本ツールを導入する前に、適用される
   すべての規定への適合性を自ら確認する責任を負う。
3. **無保証。** 本ソフトウェアは「現状有姿」で提供され、商品性、特定目的
   への適合性、および権利非侵害性を含むがこれらに限定されない、明示・
   黙示のいかなる保証も伴わない。
4. **責任の制限。** 本ソフトウェアまたはその使用に起因または関連して
   生じるいかなる請求・損害・その他の責任についても、著作権者は責任を
   負わないものとする。
5. **可逆性。** オリジナルファイルのバックアップは `.bak` として自動的
   に作成される。`Restore-SlackFonts` を実行することで元の状態に復元
   できる。本番環境に展開する前に、復元が正しく機能することを確認する
   ことを推奨する。

上記の各条項は、本ソフトウェアが配布される MIT ライセンスの条項に追加
されるものであり、これに代替するものではない。

## 機能

- ラテン文字と日本語を別々のフォントファミリで表示できる。
- 通常字と太字を独立に設定できる（両スクリプトについて）。
- コードブロック用の等幅フォントを個別に指定できる。
- 設定方法は、グラフィカルピッカー（Windows のみ）、JSON 設定ファイル
  （`slackfonts.config.json`）、コマンドライン引数のいずれかから選択
  できる。
- 冪等性: 既にパッチが適用されているインストールに対する再実行は無効
  化される（`-Force` 指定時を除く）。
- 自動バックアップおよびワンコマンドでの復元。
- Pure PowerShell 実装であり、Node.js 等の外部ランタイムを要しない。

## 対応環境

| OS                | Slack の配布形式            | 状態          |
|-------------------|------------------------------|---------------|
| Windows 10 / 11   | 公式インストーラ            | 動作確認済み  |
| Windows 10 / 11   | Microsoft Store 版          | 非対応        |
| macOS 12 以降     | slack.com の `.dmg`         | 動作確認済み  |
| Debian / Ubuntu   | slack.com の `.deb`         | 試験的サポート |
| その他の Linux    | `/opt/slack`, snap          | 試験的サポート |

Windows 環境は Slack 4.50.x で動作確認済みである。macOS は Apple
Silicon 上の現行 Slack で動作確認済みである。現行 Slack はレンダラ
バンドルをアーキテクチャ別の asar に分割しているため、後述の macOS に
関する注記を参照のこと。Linux の対応は asar と Fuse の仕組みが共通で
あることに基づくが、実環境での検証は限定的である。当該環境での動作
報告・修正提案を歓迎する。

### macOS に関する注記

macOS ではアプリケーションバンドルがコード署名されているため、本ツールは
Windows よりも多くの処理を行う。

- アーキテクチャ別の asar（`app-arm64.asar` または `app-x64.asar`）を
  パッチする。最上位の `app.asar` は転送専用のブートストラップである。
- `Info.plist` に記録された asar ヘッダのハッシュ
  （`ElectronAsarIntegrity`）を更新し、Slack の整合性チェックを通過させる。
- ハードランタイムおよび library validation が改変後のファイルを受理
  できるよう、バンドルを ad-hoc 署名し直す
  （`codesign --force --deep --sign -`）。

`codesign` と `PlistBuddy` は macOS に標準搭載されているため、追加の
ツールは不要である。`/Applications` 内のアプリを初めて改変する際、
ターミナルに対して「App 管理」権限の許可を求められる場合がある（一度
許可すればよい）。`Restore` は自動生成された `.bak` から asar・Electron
Framework の Fuse・`Info.plist` を復元し、再署名する。

## ダウンロード

リリース成果物は
[github.com/maedayoshiaki/SlackFontPatch/releases/latest](https://github.com/maedayoshiaki/SlackFontPatch/releases/latest)
に配置される。利用環境に対応するファイルを 1 つ選択する。

| プラットフォーム | ファイル | 備考 |
|---|---|---|
| **Windows** | `SlackFontPatch-<バージョン>-Windows-Setup.exe` | Inno Setup インストーラ。スタートメニューおよびアンインストーラを生成する。管理者権限不要。 |
| **macOS**   | `SlackFontPatch-<バージョン>-macOS.dmg`         | ディスクイメージ。マウント後、`Apply.command` をダブルクリックする。初回実行時に PowerShell 7 のポータブル版が取得される。 |
| **Linux**   | `SlackFontPatch-<バージョン>-Linux.AppImage`    | 単一ファイル実行形式。`chmod +x` の後に実行する。初回実行時に PowerShell 7 が取得される。 |

GitHub が自動生成するソースアーカイブも Releases ページから入手できる。

## インストール

### Windows

1. `SlackFontPatch-<バージョン>-Windows-Setup.exe` をダウンロードする。
2. インストーラを実行する。`%LOCALAPPDATA%\Programs\SlackFontPatch\`
   にファイルが配置され、スタートメニューにショートカットが作成される。
3. Slack を完全に終了する（タスクトレイ右クリック → Quit）。
4. スタートメニューから **Apply SlackFontPatch** を起動する。
5. フォントを選択し、**Apply** を押下する。
6. Slack を起動して結果を確認する。

### macOS

1. `SlackFontPatch-<バージョン>-macOS.dmg` をダウンロードして開く。
2. ディスクイメージ内の **SlackFontPatch** フォルダを任意の場所に
   コピーする（例: `~/Applications/`）。
3. Slack を完全に終了する。
4. コピー先フォルダ内の **Apply.command** をダブルクリックする。
   Terminal が起動し、初回実行時に PowerShell 7 のポータブル版（およそ
   80 MB）が同フォルダ内 `.runtime/` 配下にダウンロードされる。
5. Slack を起動して結果を確認する。

非 Windows プラットフォームではグラフィカルピッカーが利用できないため、
設定ファイルまたはコマンドライン引数でフォントを指定する。詳細は
[設定](#設定) を参照のこと。

### Linux

1. `SlackFontPatch-<バージョン>-Linux.AppImage` をダウンロードする。
2. 実行権限を付与する: `chmod +x SlackFontPatch-<バージョン>-Linux.AppImage`
3. Slack を完全に終了する。
4. `./SlackFontPatch-<バージョン>-Linux.AppImage` を実行する。
   初回実行時に PowerShell 7 が `~/.cache/slackfontpatch/runtime/` に
   ダウンロードされる。
5. 復元モードで実行する場合は
   `./SlackFontPatch-<バージョン>-Linux.AppImage --restore` とする。

### ソースから（全プラットフォーム）

```sh
git clone https://github.com/maedayoshiaki/SlackFontPatch.git
cd SlackFontPatch
# Windows:       powershell -ExecutionPolicy Bypass -File .\Apply-SlackFonts.ps1
# macOS / Linux: pwsh -File ./Apply-SlackFonts.ps1
```

## 設定

設定値は以下の優先順位で決定される（上位ほど優先される）。

1. `Apply-SlackFonts` に渡されたコマンドライン引数。
2. 実行ファイルと同一ディレクトリに配置された
   `slackfonts.config.json`。
3. スクリプトに組み込まれた既定値。

### コマンドライン引数

| 引数 | 型 | 説明 |
|------|------|------|
| `-LatinFont` | string | 通常字のラテン系フォント |
| `-LatinBoldFont` | string | 太字のラテン系フォント |
| `-JapaneseFont` | string | 通常字の日本語フォント |
| `-JapaneseBoldFont` | string | 太字の日本語フォント |
| `-MonoFont` | string | コードブロック用の等幅フォント |
| `-Force` | switch | 適用済みであっても再適用する |
| `-NoUi` | switch | グラフィカルピッカーを抑止する |
| `-ConfigPath` | string | 設定ファイルのパスを明示する |

### 設定ファイル形式

```json
{
  "LatinFont": "Times New Roman",
  "LatinBoldFont": "Times New Roman",
  "JapaneseFont": "BIZ UDPMincho",
  "JapaneseBoldFont": "BIZ UDPGothic",
  "MonoFont": "Consolas"
}
```

既定値として、Times New Roman と Windows 10 / 11 に標準搭載されている
「BIZ UDP 明朝 / ゴシック」を組み合わせている。本文を明朝、強調部を
ゴシックとすることで日英混植時の読書リズムが整う構成であり、用途に
応じて自由に変更できる。

組織の標準設定として配布する場合は、構成済みの
`slackfonts.config.json` を実行ファイルとともに配布することで、利用者
ごとの設定作業を不要にできる。

## 復元

`Restore-SlackFonts.exe`（Windows）または `./Restore.sh`（macOS /
Linux）を実行する。自動的に作成された `.bak` ファイルからオリジナル
の `app.asar` および `app.asar.unpacked` ディレクトリが復元される。

## Slack 更新時の挙動

Slack の自動更新により新たな `app-<バージョン>` ディレクトリ（Windows）
または新たなアプリケーションバンドル（macOS）が配置された場合、パッチ
は引き継がれず、Slack はデフォルトのフォント表示に戻る。再度 Apply 処理
を実行することで、保存済みの設定に基づきパッチが再適用される。Windows
ではタスクスケジューラ、macOS では `launchd` を用いて自動再適用を
スケジュールできる。

## ディレクトリ構成

```
SlackFontPatch/
├── Apply-SlackFonts.ps1        本体スクリプト (Apply)
├── Restore-SlackFonts.ps1      本体スクリプト (Restore)
├── Apply.bat / Restore.bat     Windows 用ダブルクリックランチャ
├── Apply.sh  / Restore.sh      macOS / Linux 用ラッパ
├── build/Build-Exe.ps1         ローカルビルド（PS2EXE + Inno Setup）
├── installer/SlackFontPatch.iss Inno Setup スクリプト
├── docs/                       技術ドキュメント
│   ├── how-it-works.md
│   └── font-recipes.md
├── .github/workflows/          CI: lint / release
├── README.md                   英語版（Primary）
├── README.ja.md                日本語版（本ファイル）
├── CHANGELOG.md
├── CONTRIBUTING.md
└── LICENSE
```

## ローカルビルド

```powershell
PowerShell -ExecutionPolicy Bypass -File .\build\Build-Exe.ps1
```

初回実行時に PS2EXE が自動でインストールされる。Inno Setup が
インストールされている場合は、スタンドアロン `.exe` およびソース
ZIP に加えてセットアップ用 `.exe` が `build/output/` に出力される。

## リリース

`v*` 形式のタグを push することで、`windows-latest` ランナー上で
全アーティファクトが自動ビルドされ、該当する GitHub Release に
添付される。

```powershell
git tag v0.6.0
git push --tags
```

## ドキュメント

- [docs/how-it-works.md](docs/how-it-works.md) — asar パーサ、Fuse
  操作、CSS 生成戦略の実装詳細。
- [docs/font-recipes.md](docs/font-recipes.md) — 用途別のフォント
  組み合わせ集。

## 謝辞

本プロジェクトは以下の先行研究・公開資料を参考にしている。

- [Mkassabov, *Injecting CSS into the Slack App*](https://mkassabov.com/projects/slack_css_patcher/writeup/)
- [openark/custom-slack-css](https://github.com/openark/custom-slack-css)
- [hinaloe, *Slack for Windowsのフォントを変更するパッチ*](https://blog.hinaloe.net/2015/03/24/change-font-of-slack-for-windows/)
- [@electron/asar](https://github.com/electron/asar) および
  [@electron/fuses](https://github.com/electron/fuses) — それぞれの
  バイナリ形式を本プロジェクトで再実装している。

## ライセンス

[MIT License](LICENSE) の下で公開する。

## コントリビュート

[CONTRIBUTING.md](CONTRIBUTING.md) を参照されたい。macOS および
Linux 環境での動作報告、フォント組み合わせの追加、スクリプト間
フォントマッチングの CSS 改善等の貢献を特に歓迎する。
