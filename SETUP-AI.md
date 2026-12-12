# AI 向けセットアップ手順（別の PC にこの環境を再現する）

> このファイルは、Claude Code などの AI エージェントが読んで、そのまま実行できるように書いています。
> 人がやる場合も同じ手順です。ユーザーには「このリポの SETUP-AI.md を読んでセットアップして」と頼むだけで OK。

## 前提（先に確認する）

- Windows 10/11、Windows Terminal、Windows PowerShell 5.1（`powershell.exe`）
- Claude Code が入っていて `%USERPROFILE%\.local\bin\claude.exe` にある（無い場所なら手順 3 のラッパーのパスを直す）
- Codex を使う場合：`%APPDATA%\npm\codex.cmd` にある（`npm i -g @openai/codex`）
- git がある

## 手順

### 1. リポをデスクトップに置く

```powershell
cd $env:USERPROFILE\Desktop
git clone https://github.com/chiba-prh/terminal-setup.git
```

以下、`$R = "$env:USERPROFILE\Desktop\terminal-setup"` とする。

### 2. ユーザーに 1 つだけ聞く

- **「いつもの作業ディレクトリ」はどこか**（`cl`・`cl2w`・`x` などで移動する先）。
  答えが無ければ `$env:USERPROFILE\Desktop` にする。

### 3. PowerShell プロファイルに追記する

- 使われるプロファイルは `$PROFILE`（PowerShell 5.1 で `$PROFILE` を表示して確認。OneDrive の「ドキュメント」配下になっていることがある）。
- ファイルが無ければ作る。**既存の中身は消さず、末尾に追記**する。編集前にバックアップを取る（`<プロファイル>.bak-<日付>`）。
- 追記する内容（`<作業ディレクトリ>` は手順 2 の答え）：

```powershell
# --- terminal-setup（https://github.com/chiba-prh/terminal-setup） ---
$WorkDir = "<作業ディレクトリ>"
. "$env:USERPROFILE\Desktop\terminal-setup\powershell\launchers.ps1"
. "$env:USERPROFILE\Desktop\terminal-setup\powershell\terminal-commands.ps1"
```

- **保存は UTF-8（BOM 付き）**。BOM なしだと PowerShell 5.1 で日本語のコメント・メッセージが化けて構文エラーになることがある。
- 既に同じ名前の関数（`claude`・`codex`・`cl`・`p`・`t`・`w` など）がプロファイルにあれば、重複するのでユーザーに確認してから古い方を消す。
- 構文チェック（エラー 0 なら OK）：

```powershell
$e=$null; [void][System.Management.Automation.Language.Parser]::ParseFile($PROFILE,[ref]$null,[ref]$e); $e.Count
```

- 実行ポリシーで読み込めない場合は、ユーザーの了承を得て `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`。

### 4. Claude Code のスキル（/p・/t）をリンクする

コピーではなくジャンクション（管理者権限は不要）にすると、`git pull` だけで更新が反映される。
既に `%USERPROFILE%\.claude\skills\p` や `t` があれば、中身を確認してユーザーに聞いてから置き換える。

```cmd
mkdir %USERPROFILE%\.claude\skills
mklink /J %USERPROFILE%\.claude\skills\p %USERPROFILE%\Desktop\terminal-setup\claude-skills\p
mklink /J %USERPROFILE%\.claude\skills\t %USERPROFILE%\Desktop\terminal-setup\claude-skills\t
```

（Git Bash から実行するときは `cmd //c 'mklink /J ...'` の形にする）

### 5. Windows Terminal のキー設定

- 設定ファイル：`%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`
- 編集前に同じフォルダへバックアップ（`settings.json.bak-<日付>`）。
- `"keybindings"` 配列に、`windows-terminal\keybindings.json` の 6 件を追加する。
  - 同じキー（`alt+left`・`alt+right`・`ctrl+left/right/up/down`）が既に別の動作に割り当てられていたら、その項目は消す（重複すると後ろが優先されて紛らわしい）。
- JSON として壊れていないか確認する（保存後に Windows Terminal がエラーを出さないこと）。

### 5.5 IME のユーザー辞書を取り込む

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Desktop\terminal-setup\ime-dictionary\ime-dict.ps1" import
```

「取り込み：N / N 件」と出れば OK。
毎日の自動プッシュ（`ime-dictionary\auto-push.ps1 -Register`）は、その PC の辞書を正にしてよいかユーザーに聞いてから登録する（複数の PC で登録すると、それぞれの辞書の内容で上書きし合うため）。Microsoft IME（日本語）が入っていない PC では失敗するので、その場合はユーザーに伝えて飛ばす。

### 6. 動作確認

新しい PowerShell タブを開いて（または `. $PROFILE`）：

```powershell
Get-Command claude,cl,cl2,cl2w,clx,clxw,codex,x,cl4,cl4w,clq,clqd,p,t,tab,w | Select Name
```

16 個すべて `Function` として出れば OK。`p` を打って一覧が出る（最新が一番下）ことも確認する。

### 7. ユーザーに伝えること

- 使い方は README.md の早見表。
- 新しいキー：`Alt+←→` でタブ切り替え、`Ctrl+矢印` でペイン移動（代わりに入力欄の「単語ごとのカーソル移動」は使えない）。

## 更新するとき

```powershell
cd $env:USERPROFILE\Desktop\terminal-setup
git pull
```

PowerShell は新しいタブから反映。スキルはジャンクションなので即反映。
