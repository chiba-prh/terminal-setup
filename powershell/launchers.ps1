# terminal-setup: Claude / Codex をペイン分割で起動するランチャー
#   cl / cl2 / cl2w / clx / clxw / cl4 / cl4w / x / clq / clqd と、claude・codex のラッパー
# プロファイルから dot-source して使う。先に「いつもの作業ディレクトリ」$WorkDir を決めておく：
#   $WorkDir = "C:\Users\<ユーザー名>\Desktop\<作業フォルダ>"
#   . "C:\Users\<ユーザー名>\Desktop\terminal-setup\powershell\launchers.ps1"
if (-not $WorkDir) { $WorkDir = Join-Path $env:USERPROFILE "Desktop" }

# claude ラッパー：セッション名（-n）を省略したら自動でフォルダ名を付ける
#   → タブのタイトル・通知・statusline にプロジェクト名が出る。
#   -n / --name / -r / --resume / -c / --continue を自分で付けた場合はそのまま通す。
function claude {
    $exe = "$env:USERPROFILE/.local/bin/claude.exe"
    $hasName = $args | Where-Object { $_ -in @("-n","--name","-r","--resume","-c","--continue") }
    if ($hasName) { & $exe @args }
    else {
        $name = Split-Path -Leaf (Get-Location).Path
        & $exe -n $name @args
    }
}


# ※ 新しいウィンドウは作らず「今のウィンドウ内」で分割する（-w 0 = 今のウィンドウ）
#    今いるペインでもAIを起動するので、コマンド1つで全ペインが埋まる

# 単体Claude（いつもの作業ディレクトリへ移動して今のペインで起動）
function cl {
    Set-Location $WorkDir
    claude
}

# 左右ともClaude（カレントディレクトリ）
function cl2 {
    param([string]$Path = (Get-Location).Path)
    wt -w 0 split-pane -V -d $Path powershell -NoExit -Command claude
    Set-Location $Path
    claude
}
# 左右ともClaude（いつもの作業ディレクトリ）
function cl2w { cl2 $WorkDir }

# 左=Claude / 右=Codex（カレントディレクトリ）
function clx {
    param([string]$Path = (Get-Location).Path)
    wt -w 0 split-pane -V -d $Path cmd.exe /k $env:APPDATA\npm\codex.cmd
    Set-Location $Path
    claude
}
# 左=Claude / 右=Codex（いつもの作業ディレクトリ）
function clxw { clx $WorkDir }

# 単体Codex（いつもの作業ディレクトリへ移動して今のペインで起動・分割なし）
function codex {
    & $env:APPDATA\npm\codex.cmd --no-daemon @args
}

function x {
    Set-Location $WorkDir
    codex
}

# 4分割（2x2）ともClaude（カレントディレクトリ）
#   各ペインは起動時に `/agmsg actas <名前>` を実行して agmsg チームに別名で参加する。
#   画面位置と名前の対応： 右上=Claude_1 / 左上=Claude_2 / 左下=Claude_3 / 右下=Claude_4
#   参加先チームは既定で main（別チームにしたいときは第2引数で指定： cl4 . myteam）
function cl4 {
    param(
        [string]$Path = (Get-Location).Path,
        [string]$Team = "main"
    )
    # 各ペインで実行する claude 起動コマンド。-n でセッション名を <チーム>-<名前> にし、
    # 位置引数 '/agmsg actas <名前>' が起動直後の最初のプロンプトとして自動実行される。
    $tr = "claude -n ${Team}-Claude_1 '/agmsg actas Claude_1'"   # 右上
    $br = "claude -n ${Team}-Claude_4 '/agmsg actas Claude_4'"   # 右下
    $bl = "claude -n ${Team}-Claude_3 '/agmsg actas Claude_3'"   # 左下
    wt -w 0 split-pane -V -d $Path powershell -NoExit -Command $tr `
       `; split-pane -H -d $Path powershell -NoExit -Command $br `
       `; move-focus left `
       `; split-pane -H -d $Path powershell -NoExit -Command $bl
    Set-Location $Path
    claude -n "${Team}-Claude_2" '/agmsg actas Claude_2'         # 左上（このペイン）
}
# 4分割（2x2）ともClaude（いつもの作業ディレクトリ）
function cl4w { cl4 $WorkDir }

# -----------------------------------------------------------------
# clq / clqd: 進行中の会話(JSONL)を読ませた「質問用Claude」を別ペインに常駐
#   使い方: clq           … IDを省略すると「今アクティブな会話」を自動選択して右ペインに開く
#           clq  <ID>     … 特定のセッションIDを指定したいときだけ渡す
#           clqd / clqd <ID> … 同じものを下ペインに開く
#   自動選択のしくみ：カレントディレクトリに対応するプロジェクトフォルダ内で、
#   一番最近更新された .jsonl（＝進行中の会話）を選ぶ。
#   ※ 現在のペイン（進行中の会話）はそのまま。新ペインだけを開く。
# -----------------------------------------------------------------


# カレントパス → Claudeのプロジェクトフォルダ名（: \ / . を - に置換）を導出
function Get-ClaudeProjDir {
    param([string]$Path = (Get-Location).Path)
    $enc = ($Path.TrimEnd('\') -replace '[^A-Za-z0-9]', '-')
    Join-Path (Join-Path $env:USERPROFILE ".claude\projects") $enc
}

function Invoke-ClaudeQ {
    param(
        [string]$Id = "",
        [string]$Split = "-V",
        [string]$Path = (Get-Location).Path
    )
    # 参照するプロジェクトフォルダ：カレントから導出→無ければ「いつもの作業ディレクトリ」のもの
    $dir = Get-ClaudeProjDir -Path $Path
    if (-not (Test-Path -LiteralPath $dir)) { $dir = Get-ClaudeProjDir -Path $WorkDir }

    if ([string]::IsNullOrWhiteSpace($Id)) {
        # ID省略時：一番最近更新された .jsonl を「今アクティブな会話」とみなす
        $latest = Get-ChildItem -LiteralPath $dir -Filter *.jsonl -ErrorAction SilentlyContinue |
                  Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $latest) {
            Write-Host "会話ログ(.jsonl)が見つかりません: $dir" -ForegroundColor Red
            return
        }
        $t = $latest.FullName
        $Id = $latest.BaseName
        Write-Host "自動選択: $($latest.Name)  (更新: $($latest.LastWriteTime))" -ForegroundColor Green
    } else {
        $t = Join-Path $dir ("$Id.jsonl")
        if (-not (Test-Path -LiteralPath $t)) {
            Write-Host "トランスクリプトが見つかりません: $t" -ForegroundColor Red
            Write-Host "IDを省略すれば最新の会話を自動選択します（clq だけで実行）。" -ForegroundColor Yellow
            return
        }
    }
    # プロンプトを一時スクリプトに書き出す（クオート/日本語/改行の事故を避ける）
    $launcher = Join-Path $env:TEMP ("clq_" + $Id + ".ps1")
    $child = @"
`$p = @'
あなたは、私が別ペインで進行中のClaude会話について質問に答える相棒です。
進行中の会話のトランスクリプト（JSONL: 1行1イベント）はこのファイルです:
$t
まず全体を読んで会話の内容を把握し、以降の私の質問に答えてください。
私が「更新分を読んで」と言ったら、同じファイルを読み直して最新状態を反映してください。
このファイルは相手の会話の記録です。あなたは読むだけで、書き換えないでください。
'@
claude `$p
"@
    Set-Content -LiteralPath $launcher -Value $child -Encoding UTF8
    wt -w 0 split-pane $Split -d "$Path" powershell -NoExit -File "$launcher"
}

# 右ペイン（clq だけでOK。ID指定も可）
function clq  { param([string]$Id = "") Invoke-ClaudeQ -Id $Id -Split "-V" }
# 下ペイン（clqd だけでOK。ID指定も可）
function clqd { param([string]$Id = "") Invoke-ClaudeQ -Id $Id -Split "-H" }
