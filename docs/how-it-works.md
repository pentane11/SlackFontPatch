# How it works / 仕組み

## TL;DR

Slack のデスクトップアプリは Electron (Chromium + Node) で作られているので、CSS を流し込めば見た目はほぼ何でも変えられます。SlackFontPatch がやっているのは：

1. **Electron の asar 完全性チェックを無効化**
2. **`app.asar` を展開してフォント注入用 JS を1行追記**
3. **元の "unpacked" 構造を保ったまま再パック**

これだけです。

---

## 1. Electron asar-integrity fuse

Electron 18+ は `app.asar` の SHA-256 を実行ファイルに焼き込み、起動時にハッシュ照合する **EnableEmbeddedAsarIntegrityValidation** という fuse (機能フラグ) を持っています。Slack はこれを有効化しているため、`app.asar` を1バイト書き換えただけで起動拒否されます (`FATAL: Integrity check failed for asar archive`)。

修正は単純で、`@electron/fuses` ツールで該当 fuse を OFF に書き換えるだけ。

```bash
npx @electron/fuses write --app slack.exe EnableEmbeddedAsarIntegrityValidation=off
```

これは `slack.exe` 内の1バイトを書き換える操作です。アンチウイルスや EDR が反応する可能性はゼロではありませんが、ツール自体は Electron 公式の `@electron/fuses` パッケージで、署名検証や暗号鍵には触りません。

> 注意: この fuse は **そのバージョンの slack.exe にのみ** 適用されます。Slack が自動更新で新しい `app-<ver>` を作ると、新しい `slack.exe` ではまた fuse が ON に戻っているので、再適用が必要です。

## 2. app.asar の中身

Slack の構造（インストーラ版・Windows）:

```
%LOCALAPPDATA%\slack\
├── slack.exe                  ← 起動用ラッパ
└── app-4.50.128\
    ├── slack.exe              ← 本体 (Electron binary, fuse はここ)
    └── resources\
        ├── app.asar           ← Slack のJS/CSS/HTML 全部入り
        └── app.asar.unpacked\ ← .node などの "asar に入れられない" ファイル群
```

`app.asar` は tar に近いシンプルなアーカイブ（先頭にJSON header、後ろにファイル本体が連結）です。`@electron/asar extract` で全部展開できます。

### なぜ `app.asar.unpacked` が別にあるのか

OS のダイナミックローダ (`LoadLibrary` / `dlopen`) は **本物のファイルパス** を要求します。Asar 仮想ファイルシステムの中身は普通の `fs.readFile` では読めますが、`require('./foo.node')` の native module はロードできません。

そこで Electron は asar 作成時に `--unpack <glob>` で「外に出すファイル」を指定でき、出されたファイルは `<archive>.unpacked/` に物理ファイルとして置かれます。Electron の asar 読み込み層がよしなにフォールバックします。

このしくみが本ツールを最初に壊した原因でもありました。単純に `extract → pack` すると `--unpack` 指定を渡し損ねて、`.node` が asar 内に閉じ込められ起動失敗する、というやつです。

SlackFontPatch は `app.asar.unpacked` のファイル一覧を実機から列挙し、それを丸ごと `--unpack` 引数に渡すことで元の構造を完全再現しています。

## 3. CSS をどこに注入するか

Electron の preload スクリプトはレンダラの window context より前に走り、DOM へのアクセス権があります。Slack の preload は `resources/app.asar/dist/preload.bundle.js` (古い版だと `ssb-interop.bundle.js`)。ここの末尾に下記のような JS を追記すれば、起動時に必ず CSS が差し込まれます：

```javascript
document.addEventListener('DOMContentLoaded', function () {
  var style = document.createElement('style');
  style.textContent = "/* font-family overrides */";
  document.head.appendChild(style);
});
```

contextIsolation が有効でも、DOM は main world と共有なので `document.head.appendChild` した style は普通にレンダラに反映されます。

## 4. 日英を別フォントにする CSS の核

`@font-face` の `unicode-range` で同じ family 名を別ファミリにマップします：

```css
@font-face {
  font-family: 'SlackMixed';
  src: local('Times New Roman');
  unicode-range: U+0000-007F, U+0080-00FF, ...; /* Latin */
}
@font-face {
  font-family: 'SlackMixed';
  src: local('Yu Mincho');
  unicode-range: U+3000-303F, U+3040-309F, U+4E00-9FFF, ...; /* Japanese */
}
* { font-family: 'SlackMixed', sans-serif !important; }
```

ブラウザは文字ごとに「この文字を含む `@font-face` はどれ？」と探索し、合うものを使います。同じ family 名でも `unicode-range` が違えば別物として扱われるのがポイント。

### 太字フォントだけ別

`@font-face` には `font-weight` ディスクリプタもあって、これを範囲指定すると **要求された font-weight が範囲内のときだけ** その face が選ばれます：

```css
@font-face {  /* regular */
  font-family: 'SlackMixed';
  src: local('Yu Mincho');
  font-weight: 100 500;
  unicode-range: U+3000-9FFF;
}
@font-face {  /* bold */
  font-family: 'SlackMixed';
  src: local('Yu Gothic');
  font-weight: 600 900;
  unicode-range: U+3000-9FFF;
}
```

`<strong>` や Slack の太字書式は `font-weight: 700` が指定されるので、自動的に Yu Gothic 側が選ばれます。これで「明朝 (Yu Mincho) で書いて、太字は中央寄せ感のある Yu Gothic」のような混植が可能になります。

## 5. 何が起きないか

このパッチで触らないもの:
- Slack のサーバ通信、認証、暗号化、メッセージ内容
- ワークスペース設定や個人プリファレンス
- Slack のセキュリティパッチや脆弱性対応 (Slack 本体は普通に更新される)

触るもの:
- `slack.exe` の1バイト (fuse)
- `app.asar` (全体再生成、内容はオリジナル + 1つの JS スニペット末尾追記)

## 6. 復元

`.bak` で `app.asar` と `app.asar.unpacked/` のオリジナルを残してあるので、`Restore.bat` で完全に戻ります。fuse の OFF だけは戻していませんが、asar が元に戻ればハッシュは一致するため Slack の動作には影響しません (Slack 更新で新 exe になると fuse は自動で ON に戻ります)。

## 7. macOS の差分

macOS（特に Apple Silicon の現行 Slack）では、上記の Windows 向け前提が
いくつか成り立たないため、追加の処理が必要です。

1. **アーキ別 asar。** 現行 Slack の `Contents/Resources/app.asar` は
   `index.js` と `package.json` だけのブートストラップで、実体は
   `app-arm64.asar` / `app-x64.asar`（各 10 MB 前後）にあります。注入先の
   `dist/preload.bundle.js` はこちらに含まれるため、ホストのアーキテクチャに
   一致する asar をパッチします。

2. **fuse の場所。** `EnableEmbeddedAsarIntegrityValidation` fuse は
   `Contents/MacOS/Slack`（小さなランチャ）ではなく、
   `Contents/Frameworks/Electron Framework.framework` 内の Electron 本体
   バイナリ（約 380 MB）に埋め込まれています。

3. **Info.plist のヘッダ整合性。** macOS では fuse を OFF にしても、
   `Info.plist` の `ElectronAsarIntegrity` に記録された **asar ヘッダ
   （ヘッダ JSON 文字列）の SHA-256** との照合が走り、不一致だと
   `FATAL: Integrity check failed` で起動を拒否します。そのため本ツールは、
   注入したファイルの per-file 整合性（内容の SHA-256 と 4 MB ブロック
   ハッシュ）をヘッダ内で再計算し、さらにヘッダ全体の SHA-256 を
   `Info.plist` に書き戻します。

4. **コード署名。** asar と Framework を書き換えると Developer ID 署名の
   シールが壊れ、ハードランタイム + library validation により起動できなく
   なります。パッチ後にバンドル全体を ad-hoc 署名し直すことで
   （`codesign --force --deep --sign -`）、本体・Framework・各ヘルパが同一
   署名として検証を通ります。

復元時は、`.bak` から asar・Electron Framework・`Info.plist` を戻したうえで
再び ad-hoc 署名します。`codesign` と `PlistBuddy` は macOS 標準のため追加
依存はありません。
