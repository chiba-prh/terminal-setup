# terminal-setup: Windows Terminal / PowerShell の便利コマンド（p・tab・t・w）
# プロファイルから dot-source して使う：
#   . "C:\Users\<ユーザー名>\Desktop\terminal-setup\powershell\terminal-commands.ps1"
# p は、プロファイル側の claude ラッパー関数（無ければ claude.exe）で Claude を起動する。

# --- p: デスクトップのプロジェクト一覧から選んで、今のペインで Claude を起動（cl・j と同じ） ---
#   p         … 一覧を番号付きで表示（最新が一番下＝1番）→ 番号を入力
#   p zou     … 名前に「zou」を含むものだけ表示（1件だけならそのまま開く）
#   番号の代わりに名前の一部を入力してもOK。空 Enter でキャンセル。
$ProjectsRoot = Join-Path $env:USERPROFILE "Desktop"
function p {
    param([string]$Filter = "")
    $list = @(Get-ChildItem -LiteralPath $ProjectsRoot -Directory |
              Where-Object { $_.Name -notlike '.*' } |
              Sort-Object LastWriteTime -Descending)
    if ($Filter) { $list = @($list | Where-Object { $_.Name -like "*$Filter*" }) }
    if ($list.Count -eq 0) { Write-Host "該当するフォルダがありません。" -ForegroundColor Yellow; return }

    if ($list.Count -eq 1) { $pick = $list[0] }
    else {
        # 古い順に上から並べ、最新（1番）を一番下＝入力欄のすぐ上に出す
        for ($i = $list.Count - 1; $i -ge 0; $i--) {
            Write-Host ("  {0,2}. {1}" -f ($i + 1), $list[$i].Name)
        }
        $ans = Read-Host "番号（または名前の一部）"
        if ([string]::IsNullOrWhiteSpace($ans)) { return }
        if ($ans -match '^\d+$' -and [int]$ans -ge 1 -and [int]$ans -le $list.Count) {
            $pick = $list[[int]$ans - 1]
        } else {
            $hit = @($list | Where-Object { $_.Name -like "*$ans*" })
            if ($hit.Count -eq 1) { $pick = $hit[0] }
            elseif ($hit.Count -eq 0) { Write-Host "見つかりません: $ans" -ForegroundColor Yellow; return }
            else { p $ans; return }   # 複数ヒット → 絞り込んで出し直す
        }
    }
    Write-Host "開きます: $($pick.Name)" -ForegroundColor Green
    Set-Location $pick.FullName
    claude
}

# --- tab: 今のウィンドウに新しいタブを開く（今いるフォルダのまま） ---
#   tab          … 今いるフォルダで新しいタブ
#   tab <パス>   … 指定したフォルダで新しいタブ
function tab {
    param([string]$Path = "")
    if (-not $Path) { $Path = (Get-Location).Path }
    # 直接 wt を呼ぶと、単体で打ったときだけ反応しないことがあるため、Start-Process で別プロセスとして起動する
    Start-Process wt.exe -ArgumentList @('-w','0','new-tab','-d',"`"$Path`"")
}
# t: tab の短縮（t と打って Enter で新しいタブ）
function t { tab @args }

# --- w: 今のタブを閉じる（PowerShell を終了 → タブが閉じる） ---
#   ペインを分割しているときは、今のペインだけが閉じる。
function w { exit }
# 日本語入力のまま打った全角の「ｗ」「Ｗ」でも同じように閉じる（大文字の W・Ｗ は自動で同じ扱い）
function ｗ { exit }
