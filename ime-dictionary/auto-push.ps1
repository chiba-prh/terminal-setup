# IME ユーザー辞書を書き出し、変更があれば GitHub にプッシュする（タスクスケジューラから毎日実行）。
#
#   タスク登録： powershell -ExecutionPolicy Bypass -File auto-push.ps1 -Register      （毎日 10:30）
#   時刻変更：   powershell -ExecutionPolicy Bypass -File auto-push.ps1 -Register -At 9:00
#   タスク削除： powershell -ExecutionPolicy Bypass -File auto-push.ps1 -Unregister
#   手動実行：   powershell -ExecutionPolicy Bypass -File auto-push.ps1
#
# コミットするのは ime-dictionary/user-dict.tsv と README.md（一覧）だけ。ほかの変更には触らない。
# ログ：%LOCALAPPDATA%\terminal-setup\ime-auto-push.log
param(
    [switch]$Register,
    [switch]$Unregister,
    [string]$At = '10:30'
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent $here
$taskName = 'terminal-setup IME辞書の自動プッシュ'

if ($Unregister) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    Write-Host "削除しました：$taskName"
    return
}
if ($Register) {
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$($MyInvocation.MyCommand.Path)`""
    $trigger = New-ScheduledTaskTrigger -Daily -At $At
    # PC が 10:30 に起動していなかった日は、次に起動したときに実行する
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
    Write-Host "登録しました：$taskName（毎日 $At）"
    return
}

$logDir = Join-Path $env:LOCALAPPDATA 'terminal-setup'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir 'ime-auto-push.log'
function Log($m) { Add-Content -Path $log -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m" -Encoding UTF8 }

try {
    Set-Location $repo
    $ErrorActionPreference = 'Continue'   # git の警告（stderr）で止まらないように。失敗は $LASTEXITCODE で見る
    $env:GIT_TERMINAL_PROMPT = '0'
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here 'ime-dict.ps1') export 2>&1
    Log ($out -join ' / ')
    $files = @('ime-dictionary/user-dict.tsv', 'README.md')
    git add -- $files 2>$null
    git diff --cached --quiet -- $files
    if ($LASTEXITCODE -eq 0) { Log '変更なし'; return }
    $n = (Get-Content (Join-Path $here 'user-dict.tsv') -Encoding UTF8 | Where-Object { $_ -and -not $_.StartsWith('#') }).Count
    git commit -q -m "IME 辞書を自動更新（$n 語）" -- $files 2>&1 | Out-Null
    if ($LASTEXITCODE) { throw 'commit に失敗' }
    git pull -q --rebase --autostash 2>&1 | Out-Null
    if ($LASTEXITCODE) { throw 'pull に失敗' }
    git push -q 2>&1 | Out-Null
    if ($LASTEXITCODE) { throw 'push に失敗' }
    Log "プッシュしました（$n 語）"
}
catch {
    Log "エラー：$_"
    exit 1
}
