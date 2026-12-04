<#
  run_param_prefix_intf_bound.ps1 -- 1.65 FP165 (b): param-name-prefix stays silent on the parameters of a
  class method that IMPLEMENTS an interface method -- the interface declaration names them (ORM3 SERVER:
  269 x "Obj" on generated TDataService_*.Load/Save(const Obj: I), the names of IDataService<I> in
  IuMicObject.pas; QueryInterface(const IID; out Obj) of IInterface).
  uIntf.pas declares IStore.Save(const Obj: TObject) and ICounted (generic IDataSvc<T> inherits IStore).
  uImpl.pas: TStoreImpl = class(TInterfacedObject, IDataSvc<TObject>) implements Save(const Obj ...)
    CASE BOUND   : TStoreImpl.Save Obj                 -> silent (inherited interface method)
    CASE INTF    : IStore.Save Obj (the declaration)     -> FIRES once (the name is chosen there)
    CASE CONTROL : TStoreImpl.Extra(Count) -- not in any interface -> FIRES (positive control)
    CASE PLAIN   : TPlain = class(TObject).Save(Obj)    -> FIRES (same name, no interface)
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$WorkDir = "$env:TEMP\drag-lint-ppib-$PID")
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d }))
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe"; exit 2 }
New-Item -ItemType Directory -Force $WorkDir | Out-Null
try {
  $src = Join-Path $WorkDir 'src'; New-Item -ItemType Directory -Force $src | Out-Null
  function W($n, $t) { [IO.File]::WriteAllText((Join-Path $src $n), ($t -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII) }
  W 'uIntf.pas' @"
unit uIntf;

interface

type
  IStore = interface
    ['{6B1F6E52-5B0A-4C6E-9B39-0C5D2F7E1A01}']
    function Save(const Obj: TObject): Boolean;
  end;

  IDataSvc<T> = interface(IStore)
    ['{6B1F6E52-5B0A-4C6E-9B39-0C5D2F7E1A02}']
    function Load(const pObj: T): Boolean;
  end;

implementation

end.
"@
  W 'uImpl.pas' @"
unit uImpl;

interface

uses
  uIntf;

type
  TStoreImpl = class(TInterfacedObject, IDataSvc<TObject>)
  public
    function Save(const Obj: TObject): Boolean;
    function Load(const pObj: TObject): Boolean;
    procedure Extra(Count: Integer);
  end;

  TPlain = class(TObject)
  public
    function Save(const Obj: TObject): Boolean;
  end;

implementation

function TStoreImpl.Save(const Obj: TObject): Boolean;
begin
  Result:= Obj <> nil;
end;

function TStoreImpl.Load(const pObj: TObject): Boolean;
begin
  Result:= pObj <> nil;
end;

procedure TStoreImpl.Extra(Count: Integer);
begin
  if Count > 0 then Exit;
end;

function TPlain.Save(const Obj: TObject): Boolean;
begin
  Result:= Obj <> nil;
end;

end.
"@
  $db = Join-Path $WorkDir 'p.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --rule param-name-prefix --json --quiet 2>$null } | Out-String
  $rows = @(); $b = $raw.IndexOf('['); if ($b -ge 0) { $rows = @(($raw.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) }
  $rows | ForEach-Object { Write-Host ("    {0}:{1} {2}" -f [IO.Path]::GetFileName($_.file_path), $_.start_line, $_.message) }
  function At($file, $line) { @($rows | Where-Object { $_.file_path -match "$file\.pas$" -and [int]$_.start_line -eq $line }).Count }
  Check 'BOUND: TStoreImpl.Save Obj (uImpl.pas:11) silent' ((At 'uImpl' 11) -eq 0)
  Check 'INTF: IStore.Save Obj (uIntf.pas:8) fires' ((At 'uIntf' 8) -eq 1)
  Check 'CONTROL: TStoreImpl.Extra Count (uImpl.pas:13) fires' ((At 'uImpl' 13) -eq 1)
  Check 'PLAIN: TPlain.Save Obj (uImpl.pas:18) fires' ((At 'uImpl' 18) -eq 1)
  Check 'exactly three findings' ($rows.Count -eq 3)
  # CASE LIBRARY: the interface lives only in a LIBRARY index (IInterface / ToolsAPI in real runs);
  # `lint <file> --rule param-name-prefix` must open the library for it, as a full run does.
  $lsrc = Join-Path $WorkDir 'lib'; New-Item -ItemType Directory -Force $lsrc | Out-Null
  [IO.File]::WriteAllText((Join-Path $lsrc 'uLibSvc.pas'), ("unit uLibSvc;`r`n`r`ninterface`r`n`r`ntype`r`n  ILibSvc = interface`r`n" +
    "    procedure Run(const Ctx: Integer);`r`n  end;`r`n`r`nimplementation`r`n`r`nend.`r`n"), [Text.Encoding]::ASCII)
  $ldb = Join-Path $WorkDir 'lib.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $lsrc --db $ldb 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $psrc = Join-Path $WorkDir 'prj'; New-Item -ItemType Directory -Force $psrc | Out-Null
  $pf = Join-Path $psrc 'uUseLib.pas'
  [IO.File]::WriteAllText($pf, ("unit uUseLib;`r`n`r`ninterface`r`n`r`nuses`r`n  uLibSvc;`r`n`r`ntype`r`n  TRunner = class(TInterfacedObject, ILibSvc)`r`n" +
    "  public`r`n    procedure Run(const Ctx: Integer);`r`n    procedure Other(Num: Integer);`r`n  end;`r`n`r`nimplementation`r`n`r`n" +
    "procedure TRunner.Run(const Ctx: Integer);`r`nbegin`r`nend;`r`n`r`nprocedure TRunner.Other(Num: Integer);`r`nbegin`r`nend;`r`n`r`nend.`r`n"), [Text.Encoding]::ASCII)
  $pdb = Join-Path $WorkDir 'prj.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $psrc --db $pdb 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $lraw = & { $ErrorActionPreference = 'Continue'; & $Exe lint $pf --db $pdb --library-db $ldb --rule param-name-prefix --json --quiet 2>$null } | Out-String
  $lrows = @(); $lb = $lraw.IndexOf('['); if ($lb -ge 0) { $lrows = @(($lraw.Substring($lb) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) }
  Check 'LIBRARY: TRunner.Run Ctx (uUseLib.pas:11, ILibSvc in the library only) silent under lint --rule' (@($lrows | Where-Object { [int]$_.start_line -eq 11 }).Count -eq 0)
  Check 'LIBRARY control: TRunner.Other Num (uUseLib.pas:12) fires' (@($lrows | Where-Object { [int]$_.start_line -eq 12 }).Count -eq 1)
} finally { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:Failed) { Write-Host 'RESULT: FAIL'; exit 1 }
Write-Host 'RESULT: PASS'; exit 0