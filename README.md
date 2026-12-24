# terminal-setup

Windows Terminal と PowerShell で、**タブ・ペイン・プロジェクトの切り替えをキーボードだけで速くする**ための小さなコマンド集です。
Claude Code からも同じ操作ができるスキル（`/p`・`/t`）を入れています。

- 動作環境：Windows 11 ／ Windows Terminal ／ Windows PowerShell 5.1 ／ Claude Code（Codex は任意）
- **別の PC に入れるとき**：Claude Code に「このリポの [SETUP-AI.md](SETUP-AI.md) を読んでセットアップして」と頼めば、同じ環境を作れます。

---

## できること（早見表）

| どこで打つ | コマンド | 何が起きるか |
|---|---|---|
| PowerShell | `p` | デスクトップのフォルダを番号付きで表示（**最近更新したものほど下、最新＝1番が一番下**） → 番号（または名前の一部）を入れると、**今のペインで** Claude を起動 |
| PowerShell | `p zou` | 名前に `zou` を含むフォルダだけに絞る。1件ならすぐ開く |
| PowerShell | `t` | 今いるフォルダで**新しいタブ**（普通の PowerShell）を開く |
| PowerShell | `t C:\path` | 指定したフォルダで新しいタブを開く（`tab` でも同じ） |
| PowerShell | `w` | 今のタブを閉じる（ペイン分割中は今のペインだけ閉じる）。大文字 `W`、日本語入力のままの全角 `ｗ`・`Ｗ` でも同じ |
| Claude Code | `/p` | 同じ一覧から選んで、**新しいタブで** Claude を起動（タブ名＝プロジェクト名）。引数なしは最近の 30 件 |
| Claude Code | `/p zou` | 絞り込んでから開く |
| Claude Code | `/t` | 今のプロジェクトフォルダで新しいタブを開く。`/t <フォルダ名>` でデスクトップのフォルダを指定 |

### Claude / Codex ランチャー（PowerShell）

`$WorkDir` ＝「いつもの作業ディレクトリ」（プロファイルで設定）。どれも **今のウィンドウの中で分割** し、今いるペインでも AI が起動します。

| コマンド | レイアウト | 中身 | 場所 |
|---|---|---|---|
| `cl` | 分割なし | Claude | `$WorkDir` へ移動して起動 |
| `cla` | 分割なし | Claude（エージェント画面） | `$WorkDir` へ移動して `claude agents` を開く |
| `x` | 分割なし | Codex | `$WorkDir` へ移動して起動 |
| `cl2` / `cl2w` | 左右 2 分割 | 両方 Claude | 今のフォルダ / `$WorkDir` |
| `clx` / `clxw` | 左右 2 分割 | 左 Claude・右 Codex | 今のフォルダ / `$WorkDir` |
| `cl4` / `cl4w` | 2×2 の 4 分割 | 全部 Claude（各ペインが agmsg に Claude_1〜4 で参加） | 今のフォルダ / `$WorkDir` |
| `clq` / `clqd` | 右 / 下に 1 ペイン追加 | 「質問用 Claude」：今進行中の会話ログを読ませて、横から質問できる | 今のフォルダ |

- `claude` と打つと、セッション名（`-n`）に自動でフォルダ名が付きます（タブ名・通知にプロジェクト名が出る）。`-n`・`-r`・`-c` を自分で付けたときはそのまま。
- `codex` は `--no-daemon` 付きで起動します。

### キー操作（Windows Terminal）

| キー | 動き |
|---|---|
| `Alt + ←` / `Alt + →` | 前のタブ / 次のタブ |
| `Ctrl + ← → ↑ ↓` | ペイン間の移動 |
| `Ctrl + Shift + T` | 新しいタブ（既定のまま） |

> ⚠ `Ctrl + ←→` をペイン移動に使うので、PowerShell や Claude Code の入力欄での「単語ごとのカーソル移動」は使えなくなります。

---

## フォルダ構成

```
terminal-setup/
├─ SETUP-AI.md                 … 別の PC にセットアップする手順（AI が読んで実行できる）
├─ powershell/
│   ├─ launchers.ps1           … cl / cl2 / clx / cl4 / clq などのランチャー
│   └─ terminal-commands.ps1   … p / tab / t / w の本体
├─ ime-dictionary/
│   ├─ ime-dict.ps1            … IME のユーザー辞書を書き出す／取り込む
│   ├─ auto-push.ps1           … 毎日の自動プッシュ（タスクスケジューラ登録も）
│   └─ user-dict.tsv           … 書き出した辞書（よみ・語句・品詞・コメント）
├─ claude-skills/
│   ├─ p/SKILL.md              … Claude Code の /p
│   └─ t/SKILL.md              … Claude Code の /t
└─ windows-terminal/
    └─ keybindings.json        … settings.json の "keybindings" に入れる中身
```

---

## 導入手順

> AI に任せる場合は [SETUP-AI.md](SETUP-AI.md) を読ませてください。以下は手でやる場合です。

### 1. PowerShell のコマンド

プロファイル（`$PROFILE`）の末尾に次を足します。

```powershell
$WorkDir = "C:\Users\<ユーザー名>\Desktop\<いつもの作業フォルダ>"
. "$env:USERPROFILE\Desktop\terminal-setup\powershell\launchers.ps1"
. "$env:USERPROFILE\Desktop\terminal-setup\powershell\terminal-commands.ps1"
```

- 反映：新しい PowerShell を開く、または `. $PROFILE`
- `p` は Claude を `claude` コマンドで起動します（`claude` が PATH にあること）。
- 一覧の対象フォルダは `$ProjectsRoot`（既定：デスクトップ）。変えたいときはファイル内の 1 行を書き換えてください。
- ファイルは **UTF-8（BOM 付き）** のまま保存してください（PowerShell 5.1 で日本語が化けないため）。

### 2. Claude Code のスキル（/p・/t）

`~/.claude/skills/` にジャンクション（フォルダのリンク）を張ると、このリポを直せばそのまま反映されます（管理者権限は不要）。

```cmd
mklink /J %USERPROFILE%\.claude\skills\p %USERPROFILE%\Desktop\terminal-setup\claude-skills\p
mklink /J %USERPROFILE%\.claude\skills\t %USERPROFILE%\Desktop\terminal-setup\claude-skills\t
```

- スキルはユーザーのデスクトップ（`%USERPROFILE%\Desktop`）を見ます。

### 3. Windows Terminal のキー

`settings.json`（Windows Terminal の「設定」→ 左下「JSON ファイルを開く」）の `"keybindings"` に、`windows-terminal/keybindings.json` の中身を入れます。
変更前に `settings.json` のバックアップを取っておくと安心です。

### 4. IME のユーザー辞書（日本語入力の単語登録）

`ime-dictionary/user-dict.tsv` に、Microsoft IME に登録した単語（主に短縮よみ）が入っています。

```powershell
cd $env:USERPROFILE\Desktop\terminal-setup\ime-dictionary
# 別の PC で取り込む（既にある語はそのまま）
powershell -ExecutionPolicy Bypass -File .\ime-dict.ps1 import
# 単語を増やしたら書き出してコミット
powershell -ExecutionPolicy Bypass -File .\ime-dict.ps1 export
# 1 語だけ消す
powershell -ExecutionPolicy Bypass -File .\ime-dict.ps1 delete -Reading よみ -Display 語句
```

- 公開リポなので、書き出し時にメールアドレス・電話番号らしい語は自動で外します。ほかに外したい語は `ime-dictionary/exclude.txt`（1 行 1 語、Git には上げない）に書きます。
- コミット前に `git diff` で中身を確認してください。
- **毎日 10:30 に自動プッシュ**（タスクスケジューラ「terminal-setup IME辞書の自動プッシュ」）：辞書を書き出し、変更があれば `user-dict.tsv` と README の一覧だけをコミットしてプッシュします。PC が 10:30 に起動していなければ、次に起動したときに実行されます。
  - 登録：`powershell -ExecutionPolicy Bypass -File .\auto-push.ps1 -Register`（`-At 9:00` で時刻変更）／ 削除：`-Unregister` ／ 今すぐ実行：引数なし
  - ログ：`%LOCALAPPDATA%\terminal-setup\ime-auto-push.log`

#### 登録している単語の一覧

<!-- ime-dict:start -->
全 68 語（`ime-dict.ps1 export` で自動更新）

| よみ | 語句 | 品詞 |
|---|---|---|
| ｃ | これはどんなコードですか？ | 短縮語 |
| ｇ | @gemini | 短縮語 |
| ｋ | これはどんな構文ですか？ | 短縮語 |
| ｋ | これは何をしていますか？ | 短縮語 |
| ｋ | これは何を表していますか？ | 短縮語 |
| ｍ | これはどんなコマンドですか？ | 短縮語 |
| あ | arXiv | 短縮語 |
| あ | これは何を表していますか？ | 短縮語 |
| あｇ | agmsg | 短縮語 |
| あｇ | 今ってagmsgのチームに入ってます？ | 短縮語 |
| ああ | arXiv | 短縮語 |
| あい | iPhone | 短縮語 |
| あいだ | 間を線形で補完するコードをください。可変の箇所だけでOKです。 | 短縮語 |
| あん | Anthropic | 短縮語 |
| あん | Antigravity | 短縮語 |
| い | いつからありますか？ | 短縮語 |
| い | 何を意味しますか？ | 短縮語 |
| うぃ | Windows | 短縮語 |
| え | この英文は文法的にどう読めばいいですか？ | 短縮語 |
| え | どこかにエラーがありますか？ | 短縮語 |
| お | おかしいですか？ | 短縮語 |
| お | お願いします。 | 短縮語 |
| か | 書き起こしてください。 | 短縮語 |
| が | 画面幅が | 短縮語 |
| ぎ | GitHub | 短縮語 |
| く | chrome | 短縮語 |
| く | クォータ | 短縮語 |
| く | について詳しく知りたいです。 | 短縮語 |
| ぐ | Google | 短縮語 |
| くら | Cloudflare | 短縮語 |
| くろ | Claude | 短縮語 |
| こ | これはどんな構文ですか？ | 短縮語 |
| こ | どんな技術構成か知りたいまずは簡潔にステップバイステップで | 短縮語 |
| こｄ | Codex | 短縮語 |
| さ | この構造になるscssの入れ子構造を書いてください。プロパティはなしでOKです。 | 短縮語 |
| し | ■ | 名詞 |
| し | これはどんな指定ですか？ | 短縮語 |
| じぇ | Gemini | 短縮語 |
| じゃ | JavaScript | 短縮語 |
| せ | 線形で補完してください。 | 短縮語 |
| ぜ | これ全プロジェクト | 短縮語 |
| たい | TypeScript | 短縮語 |
| つ | の使い方は？ | 短縮語 |
| て | Tailwind | 短縮語 |
| と | とは | 短縮語 |
| ど | どうしたらいいですか？ | 短縮語 |
| な | これは何ですか？ | 短縮語 |
| ね | Next.js | 短縮語 |
| の | NotebookLM | 短縮語 |
| ぱ | Perplexity | 短縮語 |
| ぱ | PowerShell | 短縮語 |
| ぱわ | PowerShell | 短縮語 |
| ひ | chromeで開いて | 短縮語 |
| ぶ | このコードの構文について教えてください。 | 短縮語 |
| ぷ | プロジェクト | 短縮語 |
| ふぃ | Figma | 短縮語 |
| ふぃ | フィードバックループ | 短縮語 |
| ほ | セッション切るので保存してください | 短縮語 |
| も | module | 短縮語 |
| ゆ | YouTube | 短縮語 |
| よ | より詳しくお願いします。 | 短縮語 |
| よ | 読み | 短縮語 |
| り | これは何の略ですか？ | 短縮語 |
| りあ | React | 短縮語 |
| れ | 768pxの時の特定の値と、1440pxの時の特定の値の間を、画面幅に応じて自動で滑らかに（リニアに）補完したいです。 | 短縮語 |
| わ | WordPress | 短縮語 |
| わ | ここが分かりませんでした。 | 短縮語 |
| ー | ーーーーーーーーーーーーーーーーーー | 短縮語 |
<!-- ime-dict:end -->

---

## つまずきポイント（メモ）

- **`tab` は「Tab キー」ではなく文字で `t` + Enter**。Tab キーに割り当てると補完が使えなくなるので割り当てていません。
- `tab` の中は `wt` を直接呼ばず `Start-Process wt.exe` にしています（直接呼ぶと単体で打ったときだけ反応しないことがあったため）。
- `wt` の引数の `;` は「サブコマンドの区切り」です。`wt ... powershell -Command "a; b"` のように書くと分割されて余計なタブが開きます。複数の命令を渡したいときは `-File` でスクリプトを渡します。

---

## 更新のしかた

```bash
cd C:\Users\<ユーザー名>\Desktop\terminal-setup
git add -A
git commit -m "変更内容"
git push
```
