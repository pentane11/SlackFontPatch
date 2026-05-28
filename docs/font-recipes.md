# Font recipes / フォント組み合わせ集

`Apply-SlackFonts.ps1` の `$Config` ブロックにそのまま貼って使えるレシピ集。
PR で追加歓迎です。

> 凡例: Reg = 通常字, Bold = 太字。Bold列を同じフォントにすると太字でも同じファミリが使われます。

---

## クラシック明朝 + ゴシック太字 (デフォルト)

論文・雑記用途。普段は游明朝、強調だけ游ゴシックでパキッと締まる。

```powershell
LatinFont        = 'Times New Roman'
LatinBoldFont    = 'Times New Roman'
JapaneseFont     = 'Yu Mincho'
JapaneseBoldFont = 'Yu Gothic'
MonoFont         = 'Consolas'
```

| 用途 | Latin | Japanese |
|---|---|---|
| Reg | Times New Roman | 游明朝 |
| Bold | Times New Roman | 游ゴシック |

## モダンサンセリフ統一

UIライブラリ風。視認性高め、長文も読みやすい。

```powershell
LatinFont        = 'Inter'
LatinBoldFont    = 'Inter'
JapaneseFont     = 'BIZ UDPGothic'
JapaneseBoldFont = 'BIZ UDPGothic'
MonoFont         = 'Cascadia Mono'
```

## 教科書体 (落ち着いた読書感)

```powershell
LatinFont        = 'Georgia'
LatinBoldFont    = 'Georgia'
JapaneseFont     = 'BIZ UDPMincho'
JapaneseBoldFont = 'BIZ UDPGothic'
MonoFont         = 'Source Code Pro'
```

## Windows標準 (混植違和感ゼロ路線)

何もインストールしたくない人向け。日本語UIフォントを Latin にもそのまま流用。

```powershell
LatinFont        = 'Segoe UI Variable'
LatinBoldFont    = 'Segoe UI Variable'
JapaneseFont     = 'Yu Gothic UI'
JapaneseBoldFont = 'Yu Gothic UI'
MonoFont         = 'Consolas'
```

## 研究室ノートっぽい

Markdownエディタ風の堅実さ。Meiryoの安定感。

```powershell
LatinFont        = 'Calibri'
LatinBoldFont    = 'Calibri'
JapaneseFont     = 'Meiryo'
JapaneseBoldFont = 'Meiryo UI'
MonoFont         = 'Consolas'
```

## ターミナル感全振り

全部等幅、コンソール風。長時間ターミナル作業する人の Slack 向け。

```powershell
LatinFont        = 'Cascadia Mono'
LatinBoldFont    = 'Cascadia Mono'
JapaneseFont     = 'BIZ UDGothic'
JapaneseBoldFont = 'BIZ UDGothic'
MonoFont         = 'Cascadia Mono'
```

## 論文っぽい (セリフ統一)

```powershell
LatinFont        = 'Cambria'
LatinBoldFont    = 'Cambria'
JapaneseFont     = 'Yu Mincho'
JapaneseBoldFont = 'Yu Mincho'
MonoFont         = 'Consolas'
```

---

## フォント名の確認方法

Windowsで使えるフォント名は、`設定 → 個人用設定 → フォント` に表示される名前と一致させます。スペース・大文字小文字も正確に。和文フォントは「Yu Mincho」「Yu Gothic UI」「Meiryo UI」など複数バリエがあるので、CSS に渡したい名前を確かめておくのが確実です。

PowerShellで一覧したい場合:

```powershell
[System.Drawing.FontFamily]::Families | Select-Object Name
```

## 追加してほしいレシピがあれば

`docs/font-recipes.md` への PR、または Issue で提案してください！
