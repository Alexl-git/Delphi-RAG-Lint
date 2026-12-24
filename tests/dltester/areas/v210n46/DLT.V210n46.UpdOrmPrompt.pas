unit DLT.V210n46.UpdOrmPrompt;

/// <summary>`repo update-orm --apply` with a hand-edited (REFUSED) region while stdin is an open console and stdout / stderr are redirected: it must finish by itself, report the refusal and exit 1; it used to wait for a [y/N] answer nobody could see.</summary>
/// <remarks>The engine is a real child process behind cmd.exe with CREATE_NO_WINDOW and NO inherited standard handles, so its stdin is the child's own (open, never written) console, as under an agent or a CI step that redirects only the output. In-process runs and TDLProcess give it NUL, which never reproduced the hang. A 30 s limit kills the child tree. Category v210n46.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The N46 tests.</summary>
  [TestFixture]
  [Category('v210n46')]
  TDLV210N46Test = class
  public
    /// <summary>A REFUSED region, stdin an open console, output redirected: the verb ends by itself within the limit, exit 1, the refusal is reported and the unit is byte for byte unchanged.</summary>
    [Test] procedure RefusedRegionDoesNotWaitOnStdin;
    /// <summary>Positive control: the same console harness with --overwrite-edited all ends by itself, exit 0 and regenerates the region, so a pass above is not a harness that never starts the engine.</summary>
    [Test] procedure OverwriteAllThroughTheSameHarness;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T2c4.Common;

const
  Ansi1252 = 1252;
  LIMIT_MS = 30000;
  Field: array[0..12] of string = ('[DL_FIELDS_INFO ORDERS|AAA]', 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false',
    'UNIQUE_FLAG=false', 'FIELD_KIND=1', 'PRIMARY_KEY=false', 'CUSTOM_TYPE=false', 'ISCALCULATED=false', 'ISLOOKUP=false', 'ISENUM=false', '');
  Iold = 'unit iORDERS;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  ImcORDERS = interface'#13#10'    [''{7C0D8F0B-3B8C-4F3B-9D36-6B1C0B1F5A11}'']'#13#10 +
    '    {$REGION ''DB-RAD 2''}'#13#10'    /// <summary>'#13#10'    /// Summary here'#13#10'    /// </summary>'#13#10'    {$ENDREGION ''DB-RAD 2''}'#13#10 +
    '  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;

type
  TConsoleRun = record
    TimedOut: Boolean;
    ExitCode: Integer;
    Text: string;
  end;

  TOrdersFx = record
    Fx: TC4Fx;
    Repo: string;
    CodeDir: string;
    UnitPath: string;
    Edited: string;
  end;

procedure WriteAnsi(const pPath, pText: string);
begin
  var E: TEncoding:= TEncoding.GetEncoding(Ansi1252);
  try
    TFile.WriteAllText(pPath, pText, E);
  finally
    E.Free;
  end;
end;

function ReadAnsi(const pPath: string): string;
begin
  var E: TEncoding:= TEncoding.GetEncoding(Ansi1252);
  try
    Result:= TFile.ReadAllText(pPath, E);
  finally
    E.Free;
  end;
end;

{ A repository with one table ORDERS / one data field AAA, made through the product's own text format. }
function MakeRepo(pFx: TC4Fx): string;
begin
  var Empty: string:= pFx.P('r.empty.dlrepo');
  var Bk: string:= pFx.P('r.txt');
  pFx.Run(['repo', 'init', '--repo', Empty]);
  pFx.Run(['repo', 'backup', '--repo', Empty, '--output', Bk]);
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    var MetaEnd: TRegEx:= TRegEx.Create('^#end DL_META \d+$');
    for var L: string in TFile.ReadAllLines(Bk) do
      if L = '#end DL_FIELDS_INFO 0' then
      begin
        for var F: string in Field do
          Sb.Append(F).Append(#10);
        Sb.Append('#end DL_FIELDS_INFO 1').Append(#10);
      end
      else if MetaEnd.IsMatch(L) then
      begin
        Sb.Append('[DL_META schema_read_at_utc]'#10'META_VALUE=2026-11-23T00:00:00Z'#10#10);
        Sb.Append('#end DL_META ').Append(StrToInt(L.Substring(Length('#end DL_META '))) + 1).Append(#10);
      end
      else
        Sb.Append(L).Append(#10);
    var Txt: string:= Sb.ToString;
    var M: TMatch:= TRegEx.Match(Txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)');
    if M.Success then
      Txt:= Txt.Replace(M.Value, M.Groups[2].Value + M.Groups[1].Value);
    TFile.WriteAllText(Bk, Txt, TEncoding.ASCII);
  finally
    Sb.Free;
  end;
  Result:= pFx.P('r.dlrepo');
  if pFx.Run(['repo', 'restore', '--repo', Result, '--in', Bk]).Code <> 0 then
    raise EInvalidOpException.Create('restore failed');
end;

{ The unit with its regions generated, then region 2 edited by hand (hash no longer matches). }
function MakeOrders(pFx: TC4Fx; out pOrders: TOrdersFx): Boolean;
begin
  pOrders.Fx:= pFx;
  pOrders.Repo:= MakeRepo(pFx);
  pOrders.CodeDir:= pFx.P('orm');
  TDirectory.CreateDirectory(pOrders.CodeDir);
  pOrders.UnitPath:= TPath.Combine(pOrders.CodeDir, 'iORDERS.PAS');
  WriteAnsi(pOrders.UnitPath, Iold);
  var R: TC4Res:= pFx.Run(['repo', 'update-orm', '--repo', pOrders.Repo, '--code-dir', pOrders.CodeDir, '--table', 'ORDERS', '--no-backup', '--apply']);
  var Generated: string:= ReadAnsi(pOrders.UnitPath);
  pOrders.Edited:= TRegEx.Replace(Generated, '(?m)^(    procedure SetAAA.*)$', '$1 // mine');
  WriteAnsi(pOrders.UnitPath, pOrders.Edited);
  Result:= (R.Code = 0) and (pOrders.Edited <> Generated);
end;

{ The engine behind cmd.exe, output redirected to files, stdin = the child's own open console (nothing is ever typed). }
function RunWithConsoleStdin(const pArgs: array of string; const pWork: string): TConsoleRun;
begin
  Result:= Default(TConsoleRun);
  var OutPath: string:= TPath.Combine(pWork, 'console.out');
  var ErrPath: string:= TPath.Combine(pWork, 'console.err');
  var Cmd: string:= '"' + TDLPaths.EngineExe + '"';
  for var A: string in pArgs do
    Cmd:= Cmd + ' "' + A + '"';
  var Line: string:= 'cmd.exe /d /c "' + Cmd + ' >"' + OutPath + '" 2>"' + ErrPath + '""';
  var Cmd32: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\cmd.exe');
  var Si: TStartupInfo:= Default(TStartupInfo);
  Si.cb:= SizeOf(Si);
  var Pi: TProcessInformation:= Default(TProcessInformation);
  UniqueString(Line);
  if not CreateProcess(PChar(Cmd32), PChar(Line), nil, nil, False, CREATE_NO_WINDOW, nil, PChar(pWork), Si, Pi) then
    raise EOSError.Create('CreateProcess failed: ' + SysErrorMessage(GetLastError));
  try
    if WaitForSingleObject(Pi.hProcess, LIMIT_MS) = WAIT_TIMEOUT then
    begin
      Result.TimedOut:= True;
      var Kill32: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\taskkill.exe');
      var Kill: string:= 'taskkill.exe /T /F /PID ' + IntToStr(Pi.dwProcessId);
      var KSi: TStartupInfo:= Default(TStartupInfo);
      KSi.cb:= SizeOf(KSi);
      var KPi: TProcessInformation:= Default(TProcessInformation);
      UniqueString(Kill);
      if CreateProcess(PChar(Kill32), PChar(Kill), nil, nil, False, CREATE_NO_WINDOW, nil, nil, KSi, KPi) then
      begin
        WaitForSingleObject(KPi.hProcess, LIMIT_MS);
        CloseHandle(KPi.hProcess);
        CloseHandle(KPi.hThread);
      end;
      WaitForSingleObject(Pi.hProcess, LIMIT_MS);
    end;
    var Code: DWORD:= 0;
    GetExitCodeProcess(Pi.hProcess, Code);
    Result.ExitCode:= Integer(Code);
  finally
    CloseHandle(Pi.hProcess);
    CloseHandle(Pi.hThread);
  end;
  for var P: string in [OutPath, ErrPath] do
    if TFile.Exists(P) then
      Result.Text:= Result.Text + TFile.ReadAllText(P, TEncoding.ANSI);
end;

procedure TDLV210N46Test.RefusedRegionDoesNotWaitOnStdin;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210n46a');
  try
    var O: TOrdersFx;
    Assert.IsTrue(MakeOrders(Fx, O), 'set-up: the unit has a hand-edited region 2');
    var Before: TBytes:= TFile.ReadAllBytes(O.UnitPath);
    var R: TConsoleRun:= RunWithConsoleStdin(['repo', 'update-orm', '--repo', O.Repo, '--code-dir', O.CodeDir, '--table', 'ORDERS', '--no-backup', '--apply'], Fx.Work);
    Assert.IsFalse(R.TimedOut, 'update-orm waited for an answer on stdin (' + IntToStr(LIMIT_MS) + ' ms): ' + R.Text);
    Assert.AreEqual(4, R.ExitCode, 'a kept region exits 4: ' + R.Text);
    Assert.IsTrue(TRegEx.IsMatch(R.Text, 'iORDERS\.PAS: REFUSED region 2, hand-edited'), 'the refusal is reported: ' + R.Text);
    Assert.IsFalse(R.Text.Contains('Overwrite it with the generated code'), 'no hidden question: ' + R.Text);
    var After: TBytes:= TFile.ReadAllBytes(O.UnitPath);
    Assert.IsTrue((Length(Before) = Length(After)) and CompareMem(@Before[0], @After[0], Length(Before)), 'the unit is unchanged');
  finally
    Fx.Free;
  end;
end;

// positive-control: the harness starts the engine and lets it finish
procedure TDLV210N46Test.OverwriteAllThroughTheSameHarness;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210n46b');
  try
    var O: TOrdersFx;
    Assert.IsTrue(MakeOrders(Fx, O), 'set-up: the unit has a hand-edited region 2');
    var R: TConsoleRun:= RunWithConsoleStdin(['repo', 'update-orm', '--repo', O.Repo, '--code-dir', O.CodeDir, '--table', 'ORDERS', '--no-backup', '--apply', '--overwrite-edited', 'all'], Fx.Work);
    Assert.IsFalse(R.TimedOut, 'timed out: ' + R.Text);
    Assert.AreEqual(0, R.ExitCode, R.Text);
    Assert.IsFalse(R.Text.Contains('REFUSED'), R.Text);
    Assert.AreNotEqual(O.Edited, ReadAnsi(O.UnitPath), 'region 2 regenerated');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210N46Test);
end.
