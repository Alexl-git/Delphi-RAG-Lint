unit DLT.V320tests.Scripts;

/// <summary>Scripts of tools\ and build\ that a person starts: their work files are never in the user temp folder.</summary>
/// <remarks>tools\lib\WorkTemp.ps1 and build\_worktemp.bat hold the rule of the test runner (TDLTemp.SafeTemp). Category v320tests.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The two helpers and the scripts that must call them.</summary>
  [TestFixture]
  [Category('v320tests')]
  TDLTV320ScriptTempTest = class
  public
    /// <summary>With TEMP and TMP in the user temp folder, in its 8.3 form, below it, or not set, the script and what it starts work elsewhere. CONTROL: another TEMP
    /// stays, also one whose name only begins like the user temp folder.</summary>
    /// <param name="pTemp">user, short, below, none, other or neighbour.</param>
    /// <param name="pMoves">TEMP changes.</param>
    [Test]
    [TestCase('user', 'user,True')]
    [TestCase('short', 'short,True')]
    [TestCase('below', 'below,True')]
    [TestCase('none', 'none,True')]
    [TestCase('other', 'other,False')]
    [TestCase('neighbour', 'neighbour,False')]
    procedure PowerShellHelperMovesTemp(const pTemp: string; pMoves: Boolean);
    /// <summary>The same for batch files.</summary>
    /// <param name="pTemp">user, short or other.</param>
    /// <param name="pMoves">TEMP changes.</param>
    [Test]
    [TestCase('user', 'user,True')]
    [TestCase('short', 'short,True')]
    [TestCase('other', 'other,False')]
    procedure BatchHelperMovesTemp(const pTemp: string; pMoves: Boolean);
    /// <summary>Every script below tools\ and build\ that names a temp folder calls one of the two before it. CONTROL: a planted script without the call, and one that
    /// calls it too late, are found.</summary>
    [Test] procedure EveryScriptAsksForItsTemp;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.WorkDir;

const
  LIMIT_MS = 60_000;
  PS_HELPER = 'tools\lib\WorkTemp.ps1';
  BAT_HELPER = 'build\_worktemp.bat';
  { reads the logs that Delphi wrote there }
  READS_ONLY: array[0..0] of string = ('tools\lsp-diag\collect-lsp-diagnostic.ps1');
  ENOUGH_SCRIPTS = 14;

function ShortForm(const pDir: string): string;
var
  Buf: array[0..MAX_PATH] of Char;
begin
  SetString(Result, Buf, GetShortPathName(PChar(pDir), Buf, Length(Buf)));
end;

{ Runs a program with TEMP and TMP set to pTemp and returns the last line it prints. }
function LastLine(const pExe: string; const pArgs: TArray<string>; const pTemp: string): string;
begin
  var Names: TArray<string>:= ['TEMP', 'TMP'];
  var Saved: TArray<string>:= [GetEnvironmentVariable(Names[0]), GetEnvironmentVariable(Names[1])];
  var R: TDLProcResult;
  for var N: string in Names do SetEnvironmentVariable(PChar(N), if pTemp = '' then nil else PChar(pTemp));
  try
    R:= TDLProcess.Run(pExe, pArgs, TDLPaths.RepoRoot, LIMIT_MS);
  finally
    for var I: Integer:= 0 to 1 do SetEnvironmentVariable(PChar(Names[I]), PChar(Saved[I]));
  end;
  Assert.AreEqual(0, R.ExitCode, R.Both);
  var Lines: TArray<string>:= R.StdOut.Trim.Replace(#13, '').Split([#10]);
  Result:= Lines[High(Lines)].Trim;
end;

function TempOf(const pKind, pOther: string): string;
begin
  var User: string:= TDLTemp.UserTemp;
  Result:= if pKind = 'user' then User else if pKind = 'short' then ShortForm(User) else if pKind = 'below' then User + '\dl-none' else if pKind = 'none' then ''
    else if pKind = 'neighbour' then pOther + '\Temp' else pOther;
end;

{ What a script says about TEMP, TMP and the temp folder of .NET, one word when all are equal. }
procedure CheckMoved(const pSaid, pBefore: string; pMoves: Boolean);
begin
  Assert.AreEqual(if pMoves then TDLTemp.SafeTemp(TDLTemp.UserTemp) else pBefore, pSaid);
  if pMoves then Assert.IsFalse(TDLTemp.InUserTemp(pSaid), pSaid);
end;

procedure TDLTV320ScriptTempTest.PowerShellHelperMovesTemp(const pTemp: string; pMoves: Boolean);
begin
  var Dir: string:= TDLWorkDir.New('v320temp');
  var Temp: string:= TempOf(pTemp, Dir);
  if pTemp = 'short' then Assert.AreNotEqual(TDLTemp.UserTemp, Temp, 'premise: the folder has a short form');
  TFile.WriteAllText(TPath.Combine(Dir, 'ask.ps1'), Format('$a = & ''%s'''#13#10'@($a, $env:TEMP, $env:TMP, [IO.Path]::GetTempPath().TrimEnd(''\'') | Select-Object -Unique) -join '' <> ''', [TDLPaths.Repo(PS_HELPER)]), TEncoding.ASCII);
  CheckMoved(LastLine('pwsh.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', TPath.Combine(Dir, 'ask.ps1')], Temp), Temp, pMoves);
  TDLWorkDir.Drop(Dir);
end;

procedure TDLTV320ScriptTempTest.BatchHelperMovesTemp(const pTemp: string; pMoves: Boolean);
begin
  var Dir: string:= TDLWorkDir.New('v320temp');
  var Temp: string:= TempOf(pTemp, Dir);
  var Bat: string:= TPath.Combine(Dir, 'ask.bat');
  TFile.WriteAllText(Bat, Format('@echo off'#13#10'call "%s"'#13#10'if /i "%%TEMP%%"=="%%TMP%%" (echo %%TEMP%%) else (echo %%TEMP%% and %%TMP%%)'#13#10, [TDLPaths.Repo(BAT_HELPER)]), TEncoding.ASCII);
  CheckMoved(LastLine('cmd.exe', ['/c', Bat], Temp), Temp, pMoves);
  TDLWorkDir.Drop(Dir);
end;

{ True when a script names a temp folder on a line before the first call of a helper, or calls none. }
function NamesTempItself(const pText: string): Boolean;
const
  TEMP_WORDS = '(?i)\$env:TE?MP\b|GetTempPath|GetTempFileName|New-TemporaryFile|%TE?MP%|os\.tmpdir|gettempdir|AppData\\Local\\Temp|LOCALAPPDATA%?\\Temp';
  HELPERS = '(?i)WorkTemp\.ps1|_worktemp\.bat';
begin
  Result:= False;
  var Helper: TRegEx:= TRegEx.Create(HELPERS);
  var Comment: TRegEx:= TRegEx.Create('(?i)^(#|rem\b|::|//)');
  var Words: TRegEx:= TRegEx.Create(TEMP_WORDS);
  for var L: string in pText.Replace(#13, '').Split([#10]) do
  begin
    if Helper.IsMatch(L) then Exit(False);
    if Comment.IsMatch(L.TrimLeft) then Continue;
    if Words.IsMatch(L) then Exit(True);
  end;
end;

procedure TDLTV320ScriptTempTest.EveryScriptAsksForItsTemp;
const
  PLANT = '$a = 1'#13#10'$d = Join-Path $env:TEMP ''x'''#13#10;
  CALL = '$null = & (Join-Path $PSScriptRoot ''lib\WorkTemp.ps1'')'#13#10;
begin
  Assert.IsTrue(NamesTempItself(PLANT), 'control: no call');
  Assert.IsTrue(NamesTempItself(PLANT + CALL), 'control: the call comes too late');
  Assert.IsFalse(NamesTempItself(CALL + PLANT), 'control: the call comes first');
  var Call_: TRegEx:= TRegEx.Create('(?i)WorkTemp\.(ps1|bat)');
  var Calls: Integer:= 0;
  var Bad: TArray<string>:= nil;
  for var Dir: string in ['tools', 'build'] do
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(Dir), '*.*', TSearchOption.soAllDirectories) do
    begin
      var Rel: string:= F.Substring(Length(TDLPaths.RepoRoot) + 1);
      if not MatchText(ExtractFileExt(F), ['.ps1', '.psm1', '.bat', '.cmd', '.js', '.cjs', '.mjs', '.py']) or MatchText(Rel, [PS_HELPER, BAT_HELPER, READS_ONLY[0]]) then Continue;
      var Text: string:= TFile.ReadAllText(F, TEncoding.ANSI);
      if Call_.IsMatch(Text) then Inc(Calls);
      if NamesTempItself(Text) then Bad:= Bad + [Rel];
    end;
  Assert.AreEqual('', string.Join(', ', Bad), 'these scripts can write into the user temp folder: call ' + PS_HELPER + ' or ' + BAT_HELPER + ' first');
  Assert.IsTrue(Calls >= ENOUGH_SCRIPTS, Format('premise: the scripts are found (%d)', [Calls]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV320ScriptTempTest);

end.
