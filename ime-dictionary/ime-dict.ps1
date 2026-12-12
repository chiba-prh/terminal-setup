# Microsoft IME（日本語）のユーザー辞書を、テキスト（UTF-8 のタブ区切り）に書き出す／取り込む。
#
#   書き出し： powershell -ExecutionPolicy Bypass -File ime-dict.ps1 export
#   取り込み： powershell -ExecutionPolicy Bypass -File ime-dict.ps1 import
#   1語削除：  powershell -ExecutionPolicy Bypass -File ime-dict.ps1 delete -Reading よみ -Display 語句
#
# ファイルは同じフォルダの user-dict.tsv（よみ<TAB>語句<TAB>品詞<TAB>コメント）。
# 公開リポに置くため、書き出し時にメールアドレス・電話番号らしい行は除外する。
# 除外したいものが他にあれば exclude.txt（1行1語、よみ か 語句 に含まれていたら除外）に書く。
# IME の COM インターフェース（IFEDictionary, ProgID "MSIME.Japan"）を使う。
param(
    [Parameter(Mandatory = $true)][ValidateSet('export', 'import', 'delete')][string]$Mode,
    [string]$File,
    [string]$Reading,
    [string]$Display
)
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $File) { $File = Join-Path $here 'user-dict.tsv' }
$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

[ComImport, Guid("019F7153-E6DB-11d0-83C3-00C04FDDB82E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IFEDictionary {
  [PreserveSig] int Open(IntPtr path, IntPtr shf);
  [PreserveSig] int Close();
  [PreserveSig] int GetHeader(IntPtr a, IntPtr b, IntPtr c, IntPtr d);
  [PreserveSig] int DisplayProperty(IntPtr h);
  [PreserveSig] int GetPosTable(out IntPtr tbl, out int n);
  [PreserveSig] int GetWords(IntPtr first, IntPtr last, IntPtr disp, uint pos, uint sel, uint src, IntPtr buf, uint cb, out uint cnt);
  [PreserveSig] int NextWords(IntPtr buf, uint cb, out uint cnt);
  [PreserveSig] int Create(IntPtr path, IntPtr shf);
  [PreserveSig] int SetHeader(IntPtr shf);
  [PreserveSig] int ExistWord(IntPtr wrd);
  [PreserveSig] int ExistDependency(IntPtr dp);
  [PreserveSig] int RegisterWord(int reg, IntPtr wrd);
}

public class ImeWord { public string Reading, Display, Pos, Comment; }

public static class ImeDict {
  // IMEWRD（x64, 4バイト詰め）：reading*(0) display*(8) ulPos(16) attrs[2](20) cbComment(28) uct(32) pvComment*(36) = 44
  const int WRD = 44;
  // POSTBL（1バイト詰め）：WORD nPos(0) BYTE* szName(2) = 10
  const int POS = 10;

  static IFEDictionary OpenDict() {
    Type t = Type.GetTypeFromProgID("MSIME.Japan");
    if (t == null) throw new Exception("Microsoft IME (MSIME.Japan) が見つかりません");
    var d = (IFEDictionary)Activator.CreateInstance(t);
    int hr = d.Open(IntPtr.Zero, IntPtr.Zero);
    if (hr < 0) throw new Exception("ユーザー辞書を開けません hr=0x" + hr.ToString("X8"));
    return d;
  }

  static Dictionary<int, string> PosTable(IFEDictionary d) {
    var m = new Dictionary<int, string>();
    IntPtr tbl; int n;
    if (d.GetPosTable(out tbl, out n) < 0) return m;
    Encoding sjis = Encoding.GetEncoding(932);
    for (int i = 0; i < n; i++) {
      IntPtr e = tbl + i * POS;
      int p = (ushort)Marshal.ReadInt16(e, 0);
      IntPtr nm = Marshal.ReadIntPtr(e, 2);
      int len = 0; while (Marshal.ReadByte(nm, len) != 0) len++;
      byte[] b = new byte[len]; Marshal.Copy(nm, b, 0, len);
      m[p] = sjis.GetString(b);
    }
    return m;
  }

  public static List<ImeWord> Export() {
    var d = OpenDict();
    var res = new List<ImeWord>();
    uint cb = 1 << 22; IntPtr buf = Marshal.AllocHGlobal((int)cb);
    try {
      var pos = PosTable(d);
      uint cnt;
      // pos=全品詞, select=全項目, src=ユーザー登録語のみ
      int hr = d.GetWords(IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, 0x1ffff, 0xF, 1, buf, cb, out cnt);
      while (true) {
        if (hr < 0) throw new Exception("単語の取得に失敗 hr=0x" + hr.ToString("X8"));
        for (int i = 0; i < cnt; i++) {
          IntPtr w = buf + i * WRD;
          int p = (ushort)Marshal.ReadInt16(w, 16);
          int cbc = Marshal.ReadInt32(w, 28);
          IntPtr pc = Marshal.ReadIntPtr(w, 36);
          string pn; if (!pos.TryGetValue(p, out pn)) pn = p.ToString();
          res.Add(new ImeWord {
            Reading = Marshal.PtrToStringUni(Marshal.ReadIntPtr(w, 0)),
            Display = Marshal.PtrToStringUni(Marshal.ReadIntPtr(w, 8)),
            Pos = pn,
            Comment = (cbc > 0 && pc != IntPtr.Zero) ? Marshal.PtrToStringUni(pc) : ""
          });
        }
        if (hr != 0x00040002) break; // IFED_S_MORE_ENTRIES 以外なら終わり
        hr = d.NextWords(buf, cb, out cnt);
      }
    } finally { Marshal.FreeHGlobal(buf); d.Close(); }
    return res;
  }

  // よみ・語句が一致するユーザー登録語を削除（品詞は全部試す）。消した件数を返す。
  public static int Delete(string reading, string display) {
    int n = 0;
    foreach (var w in Export()) {
      if (w.Reading != reading || w.Display != display) continue;
      var d = OpenDict();
      try {
        int p; var byName = new Dictionary<string, int>();
        foreach (var kv in PosTable(d)) if (!byName.ContainsKey(kv.Value)) byName[kv.Value] = kv.Key;
        if (!byName.TryGetValue(w.Pos, out p)) int.TryParse(w.Pos, out p);
        IntPtr r = Marshal.StringToHGlobalUni(reading), s = Marshal.StringToHGlobalUni(display), st = Marshal.AllocHGlobal(WRD);
        try {
          for (int k = 0; k < WRD; k++) Marshal.WriteByte(st, k, 0);
          Marshal.WriteIntPtr(st, 0, r); Marshal.WriteIntPtr(st, 8, s); Marshal.WriteInt32(st, 16, p);
          int hr = d.RegisterWord(2, st); // IFED_REG_DEL
          if (hr < 0) throw new Exception("削除に失敗 hr=0x" + hr.ToString("X8")); n++;
        } finally { Marshal.FreeHGlobal(st); Marshal.FreeHGlobal(r); Marshal.FreeHGlobal(s); }
      } finally { d.Close(); }
    }
    return n;
  }

  // 戻り値：登録した件数。失敗した語は failed に入る。
  public static int Import(List<ImeWord> words, List<string> failed) {
    var d = OpenDict();
    int ok = 0;
    try {
      var byName = new Dictionary<string, int>();
      foreach (var kv in PosTable(d)) if (!byName.ContainsKey(kv.Value)) byName[kv.Value] = kv.Key;
      foreach (var w in words) {
        int p;
        if (!byName.TryGetValue(w.Pos, out p) && !int.TryParse(w.Pos, out p)) { failed.Add(w.Reading + "\t" + w.Display + "\t(品詞不明: " + w.Pos + ")"); continue; }
        IntPtr r = Marshal.StringToHGlobalUni(w.Reading), s = Marshal.StringToHGlobalUni(w.Display);
        IntPtr c = string.IsNullOrEmpty(w.Comment) ? IntPtr.Zero : Marshal.StringToHGlobalUni(w.Comment);
        IntPtr st = Marshal.AllocHGlobal(WRD);
        try {
          for (int k = 0; k < WRD; k++) Marshal.WriteByte(st, k, 0);
          Marshal.WriteIntPtr(st, 0, r); Marshal.WriteIntPtr(st, 8, s);
          Marshal.WriteInt32(st, 16, p);
          if (c != IntPtr.Zero) {
            Marshal.WriteInt32(st, 28, (w.Comment.Length + 1) * 2);
            Marshal.WriteInt32(st, 32, 2); // IFED_UCT_STRING_UNICODE
            Marshal.WriteIntPtr(st, 36, c);
          }
          if (d.ExistWord(st) == 0) { ok++; continue; } // 既にある（S_OK）→ そのまま
          int hr = d.RegisterWord(0, st); // IFED_REG_HEAD
          if (hr < 0) failed.Add(w.Reading + "\t" + w.Display + "\t(hr=0x" + hr.ToString("X8") + ")"); else ok++;
        } finally {
          Marshal.FreeHGlobal(st); Marshal.FreeHGlobal(r); Marshal.FreeHGlobal(s);
          if (c != IntPtr.Zero) Marshal.FreeHGlobal(c);
        }
      }
    } finally { d.Close(); }
    return ok;
  }
}
'@

$utf8 = New-Object System.Text.UTF8Encoding $false

if ($Mode -eq 'export') {
    $excludeFile = Join-Path $here 'exclude.txt'
    $exclude = @()
    if (Test-Path $excludeFile) { $exclude = @(Get-Content $excludeFile -Encoding UTF8 | Where-Object { $_.Trim() -ne '' -and -not $_.StartsWith('#') }) }
    $words = [ImeDict]::Export()
    $kept = @(); $dropped = 0
    foreach ($w in $words) {
        $t = "$($w.Reading) $($w.Display) $($w.Comment)".Normalize([Text.NormalizationForm]::FormKC)
        $bad = ($t -match '[\w.+-]+@[\w-]+\.[\w.]+') -or ($t -match '\d{2,4}-\d{2,4}-\d{3,4}')
        foreach ($x in $exclude) { if ($t.Contains($x)) { $bad = $true } }
        if ($bad) { $dropped++; continue }
        $kept += $w
    }
    $kept = $kept | Sort-Object Reading, Display
    $lines = @('# Microsoft IME ユーザー辞書（ime-dict.ps1 export で作成）', '# よみ	語句	品詞	コメント')
    foreach ($w in $kept) {
        $lines += (@($w.Reading, $w.Display, $w.Pos, $w.Comment) | ForEach-Object { ($_ -replace "[`t`r`n]", ' ') }) -join "`t"
    }
    [IO.File]::WriteAllText($File, (($lines -join "`n") + "`n"), $utf8)
    Write-Host "書き出し：$($kept.Count) 件 → $File（除外 $dropped 件）"

    # README.md の一覧（<!-- ime-dict:start --> ～ <!-- ime-dict:end --> の間）も書き直す
    $readme = Join-Path (Split-Path -Parent $here) 'README.md'
    if (Test-Path $readme) {
        $md = [IO.File]::ReadAllText($readme, $utf8)
        $md = $md -replace "`r`n", "`n"   # 改行は LF にそろえる（Git 上の README と同じ）
        $s = '<!-- ime-dict:start -->'; $e = '<!-- ime-dict:end -->'
        $i = $md.IndexOf($s); $j = $md.IndexOf($e)
        if ($i -ge 0 -and $j -gt $i) {
            $esc = { param($v) (($v -replace '\|', '\|') -replace '^\s+|\s+$', '') }
            $tbl = @("全 $($kept.Count) 語（``ime-dict.ps1 export`` で自動更新）", '', '| よみ | 語句 | 品詞 |', '|---|---|---|')
            foreach ($w in $kept) { $tbl += "| $(& $esc $w.Reading) | $(& $esc $w.Display) | $(& $esc $w.Pos) |" }
            $md = $md.Substring(0, $i + $s.Length) + "`n" + ($tbl -join "`n") + "`n" + $md.Substring($j)
            [IO.File]::WriteAllText($readme, $md, $utf8)
            Write-Host "README の一覧も更新：$readme"
        }
    }
}
elseif ($Mode -eq 'delete') {
    if (-not $Reading -or -not $Display) { throw '-Reading と -Display を指定してください' }
    $n = [ImeDict]::Delete($Reading, $Display)
    Write-Host "削除：$n 件（よみ「$Reading」→「$Display」）"
}
else {
    if (-not (Test-Path $File)) { throw "ファイルがありません：$File" }
    $list = New-Object 'System.Collections.Generic.List[ImeWord]'
    foreach ($line in [IO.File]::ReadAllLines($File, $utf8)) {
        if ($line -eq '' -or $line.StartsWith('#')) { continue }
        $c = $line -split "`t"
        if ($c.Count -lt 3) { continue }
        $w = New-Object ImeWord
        $w.Reading = $c[0]; $w.Display = $c[1]; $w.Pos = $c[2]; $w.Comment = $(if ($c.Count -ge 4) { $c[3] } else { '' })
        $list.Add($w)
    }
    $failed = New-Object 'System.Collections.Generic.List[string]'
    $n = [ImeDict]::Import($list, $failed)
    Write-Host "取り込み：$n / $($list.Count) 件（既にあった語も含む）"
    if ($failed.Count) { Write-Host '登録できなかった語：'; $failed | ForEach-Object { Write-Host "  $_" } }
}
