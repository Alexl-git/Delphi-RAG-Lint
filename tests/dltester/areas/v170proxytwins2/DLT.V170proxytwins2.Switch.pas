unit DLT.V170proxytwins2.Switch;

/// <summary>Twin of run_lsp_switch_guard.ps1: drag-lint-switch must turn the IDE's custom LSP entry off AND put it back, exactly. CASE 1 --on
/// writes the entry and says "already" the second time; CASE 2 the values and their TYPES (Timeout a DWORD of 15000, InitString multi-line);
/// CASE 3 --off writes a UTF-16LE .reg backup and removes the entry; CASE 4 `reg import` of the backup restores every value, InitString
/// with its CRLFs; CASE 5 positive control: --off on an absent entry reports "already" and writes no backup; CASE 6 --on refuses a missing
/// exe; CASE 7 --status is read-only; the live BDS key is never touched.</summary>
/// <remarks>32 tests, 1:1 with the runner's Check lines. Everything runs against the scratch root HKCU\Software\DragLintTest\SwitchGuardTwin
/// (a root of its own, so the runner and the twin cannot collide), deleted before and after; the staged drag-lint-switch.exe is TS4Switch.Exe
/// (a missing exe is a hard failure, never a pass); the registry is read directly through TRegistry. Category v170proxytwins2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_switch_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins2')]
  TDLV170SwitchTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SwitchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Win.Registry,
  Winapi.Windows,
  Winapi.ShlwApi,
  DLT.Process,
  DLT.T4fs4.SwitchCommon;

const
  TOP_KEY = 'Software\DragLintTest\SwitchGuardTwin';
  REG_ROOT = TOP_KEY + '\LSP\UserDefined';
  ENTRY_KEY = REG_ROOT + '\drag-lint';
  PASCAL_OPTIONS = TOP_KEY + '\Editor\Source Options\Borland.EditOptions.Pascal';
  LIVE_ENTRY = 'Software\Embarcadero\BDS\37.0\LSP\UserDefined\drag-lint';
  TIMEOUT_MS = 15000;
  EXIT_ALREADY = 1;
  EXIT_REFUSED = 3;
  BOM_FF = $FF;
  BOM_FE = $FE;
  ID_ON_OK = '--on succeeded (exit 0)';
  ID_ENTRY = 'the entry exists';
  ID_ON_AGAIN = '--on again reports already (exit 1, not an error)';
  ID_NAME = 'Name';
  ID_FILENAME = 'FileName';
  ID_LANG = 'LanguageId';
  ID_TIMEOUT = 'Timeout is a DWORD of 15000';
  ID_MULTI = 'InitString is genuinely multi-line';
  ID_OFF_OK = '--off succeeded (exit 0)';
  ID_GONE = 'the entry is gone';
  ID_BK = 'a .reg backup was written';
  ID_BKPATH = 'the backup path was printed';
  ID_BOM = 'backup is UTF-16LE with BOM';
  ID_IMPORT = 'reg import succeeded';
  ID_BACK = 'the entry is back';
  ID_SAMESET = 'same set of values';
  ID_V_FILE = 'value restored exactly: FileName';
  ID_V_INIT = 'value restored exactly: InitString';
  ID_V_LANG = 'value restored exactly: LanguageId';
  ID_V_NAME = 'value restored exactly: Name';
  ID_V_PARAMS = 'value restored exactly: Parameters';
  ID_V_TIMEOUT = 'value restored exactly: Timeout';
  ID_STILL_DWORD = 'Timeout is still a DWORD';
  ID_INIT_RT = 'multi-line InitString survived the round trip';
  ID_OFF_NONE = '--off on nothing reports already (exit 1)';
  ID_NO_SPURIOUS = 'no spurious backup file written';
  ID_REFUSED = '--on rejected the missing exe (exit 3)';
  ID_NO_ENTRY = 'no entry was created';
  ID_STATUS_OK = '--status exits 0';
  ID_STATUS_RO = '--status changed nothing';
  ID_LIVE = 'no drag-lint entry under the LIVE BDS key';
  ID_CLEAN = 'scratch registry key cleaned up';
  TRIP_PREFIX = 'value restored exactly: ';

type
  { One registry key read directly (a tool reporting what it believes it wrote is no evidence). }
  TKeyDump = record
    Exists: Boolean;
    Names: TArray<string>;
    Values: TDictionary<string, string>;
    TimeoutIsDword: Boolean;
    TimeoutValue: Integer;
  end;

function KeyExists(const pKey: string): Boolean;
begin
  var R: TRegistry:= TRegistry.Create(KEY_READ);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    Result:= R.KeyExists(pKey);
  finally
    R.Free;
  end;
end;

procedure DeleteTop;
begin
  SHDeleteKey(HKEY_CURRENT_USER, PChar(TOP_KEY));
end;

{ Reads the entry key: sorted value names and the string form of each value; Values is owned by the caller. }
function Dump: TKeyDump;
begin
  Result.Values:= TDictionary<string, string>.Create;
  Result.Names:= nil;
  Result.TimeoutIsDword:= False;
  Result.TimeoutValue:= 0;
  var R: TRegistry:= TRegistry.Create(KEY_READ);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    Result.Exists:= R.OpenKeyReadOnly(ENTRY_KEY);
    if not Result.Exists then
      Exit;
    var L: TStringList:= TStringList.Create;
    try
      R.GetValueNames(L);
      for var N: string in L do
      begin
        Result.Names:= Result.Names + [N];
        case R.GetDataType(N) of
          rdInteger: Result.Values.AddOrSetValue(N, IntToStr(R.ReadInteger(N)));
          rdString, rdExpandString: Result.Values.AddOrSetValue(N, R.ReadString(N));
        else
          Result.Values.AddOrSetValue(N, '<' + IntToStr(Ord(R.GetDataType(N))) + '>');
        end;
      end;
      Result.TimeoutIsDword:= R.ValueExists('Timeout') and (R.GetDataType('Timeout') = rdInteger);
      Result.TimeoutValue:= if Result.TimeoutIsDword then R.ReadInteger('Timeout') else 0;
    finally
      L.Free;
    end;
    R.CloseKey;
  finally
    R.Free;
  end;
  TArray.Sort<string>(Result.Names, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
end;

function Visible(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, '\r\n');
end;

function BackupsNewestFirst(const pDir: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(pDir, '*.reg');
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareDateTime(TFile.GetLastWriteTime(pB), TFile.GetLastWriteTime(pA));
    end));
end;

procedure PutPascalOptions;
begin
  var R: TRegistry:= TRegistry.Create(KEY_ALL_ACCESS);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    if R.OpenKey(PASCAL_OPTIONS, True) then
    begin
      R.WriteString('Insight Manager', 'Borland.CodeInsight.LSP.Pascal');
      R.CloseKey;
    end;
  finally
    R.Free;
  end;
end;

{ CASE 4 tail: after `reg import` the entry is back and holds every value of pBefore, exactly. }
procedure CheckRoundTrip(pRec: TC4Rec; const pBefore: TKeyDump);
begin
  pRec.Add(ID_BACK, KeyExists(ENTRY_KEY));
  if not KeyExists(ENTRY_KEY) then
    Exit;
  var After: TKeyDump:= Dump;
  try
    pRec.Add(ID_SAMESET, string.Join(',', After.Names) = string.Join(',', pBefore.Names), 'got: ' + string.Join(',', After.Names));
    for var N: string in pBefore.Names do
    begin
      var Was: string:= pBefore.Values[N];
      var Now: string:= '';
      After.Values.TryGetValue(N, Now);
      pRec.Add(TRIP_PREFIX + N, Now = Was, 'expected [' + Visible(Was) + '] got [' + Visible(Now) + ']');
    end;
    pRec.Add(ID_STILL_DWORD, After.TimeoutIsDword, 'got: dword=' + BoolToStr(After.TimeoutIsDword, True));
    var Init: string:= '';
    After.Values.TryGetValue('InitString', Init);
    pRec.Add(ID_INIT_RT, Init.Contains(#13#10), 'got: [' + Visible(Init) + ']');
  finally
    After.Values.Free;
  end;
end;
procedure TDLV170SwitchTest.SetupFixture;
var
  Work: string;
  Fake: string;

  function Sw(const pArgs: TArray<string>): TDLProcResult;
  begin
    Result:= TS4Switch.Run(pArgs, Work);
  end;

  procedure Ck(const pId: string; pOk: Boolean; const pDetail: string = '');
  begin
    FRec.Add(pId, pOk, pDetail);
  end;

begin
  FRec:= TC4Rec.Create;
  TS4Switch.Exe;  // fail loudly when the artifact is not staged
  var Fx: TC4Fx:= TC4Fx.Create('v170swgd');
  try
    Work:= Fx.Work;
    DeleteTop;
    try
      PutPascalOptions;
      Fake:= Fx.P('pretend-server.exe');
      TFile.WriteAllText(Fake, 'not really an exe', TEncoding.ASCII);
      var Common: TArray<string>:= ['--reg-root', REG_ROOT];
      // CASE 1: --on registers, and is idempotent
      var R: TDLProcResult:= Sw(['--delphi', '--on', '--exe', Fake] + Common);
      Ck(ID_ON_OK, R.ExitCode = 0, Format('exit=%d %s', [R.ExitCode, R.Both.Trim]));
      Ck(ID_ENTRY, KeyExists(ENTRY_KEY));
      var R2: TDLProcResult:= Sw(['--delphi', '--on', '--exe', Fake] + Common);
      Ck(ID_ON_AGAIN, R2.ExitCode = EXIT_ALREADY, 'exit=' + IntToStr(R2.ExitCode));
      // CASE 2: the values, and their TYPES
      var Before: TKeyDump:= Dump;
      try
        var V: string;
        Before.Values.TryGetValue('Name', V);
        Ck(ID_NAME, V = 'drag-lint', 'got: ' + V);
        V:= '';
        Before.Values.TryGetValue('FileName', V);
        Ck(ID_FILENAME, V = Fake, 'got: ' + V);
        V:= '';
        Before.Values.TryGetValue('LanguageId', V);
        Ck(ID_LANG, V = 'pascal', 'got: ' + V);
        Ck(ID_TIMEOUT, Before.TimeoutIsDword and (Before.TimeoutValue = TIMEOUT_MS), Format('got: dword=%s %d', [BoolToStr(Before.TimeoutIsDword, True), Before.TimeoutValue]));
        V:= '';
        Before.Values.TryGetValue('InitString', V);
        Ck(ID_MULTI, V.Contains(#13#10), 'got: [' + Visible(V) + ']');
        // CASE 3: --off backs up, then deletes
        var R3: TDLProcResult:= Sw(['--delphi', '--off', '--backup-dir', Work] + Common);
        Ck(ID_OFF_OK, R3.ExitCode = 0, 'exit=' + IntToStr(R3.ExitCode));
        Ck(ID_GONE, not KeyExists(ENTRY_KEY));
        var Bk: TArray<string>:= BackupsNewestFirst(Work);
        Ck(ID_BK, Length(Bk) >= 1, Format('found %d', [Length(Bk)]));
        Ck(ID_BKPATH, R3.Both.Contains('.reg'), R3.Both.Trim);
        if Length(Bk) >= 1 then
        begin
          var B: TBytes:= TFile.ReadAllBytes(Bk[0]);
          Ck(ID_BOM, (Length(B) > 1) and (B[0] = BOM_FF) and (B[1] = BOM_FE), Format('first bytes: %.2X %.2X', [B[0], B[1]]));
          // CASE 4: THE ROUND TRIP
          var Imp: TDLProcResult:= TDLProcess.Run('reg.exe', ['import', Bk[0]], Work);
          Ck(ID_IMPORT, Imp.ExitCode = 0, 'exit=' + IntToStr(Imp.ExitCode));
          CheckRoundTrip(FRec, Before);
        end;
      finally
        Before.Values.Free;
      end;
      // CASE 5: POSITIVE CONTROL -- --off on an absent entry does nothing
      Sw(['--delphi', '--off', '--backup-dir', Work] + Common);
      var CountBefore: Integer:= Length(TDirectory.GetFiles(Work, '*.reg'));
      var R5: TDLProcResult:= Sw(['--delphi', '--off', '--backup-dir', Work] + Common);
      Ck(ID_OFF_NONE, R5.ExitCode = EXIT_ALREADY, 'exit=' + IntToStr(R5.ExitCode));
      var CountAfter: Integer:= Length(TDirectory.GetFiles(Work, '*.reg'));
      Ck(ID_NO_SPURIOUS, CountAfter = CountBefore, Format('before=%d after=%d', [CountBefore, CountAfter]));
      // CASE 6: --on refuses a missing executable
      var R6: TDLProcResult:= Sw(['--delphi', '--on', '--exe', TPath.Combine(Work, 'no-such-server.exe')] + Common);
      Ck(ID_REFUSED, R6.ExitCode = EXIT_REFUSED, 'exit=' + IntToStr(R6.ExitCode));
      Ck(ID_NO_ENTRY, not KeyExists(ENTRY_KEY));
      // CASE 7: --status never mutates
      var ExistedBefore: Boolean:= KeyExists(ENTRY_KEY);
      var R7: TDLProcResult:= Sw(['--delphi', '--status'] + Common);
      Ck(ID_STATUS_OK, R7.ExitCode = 0, 'exit=' + IntToStr(R7.ExitCode));
      Ck(ID_STATUS_RO, KeyExists(ENTRY_KEY) = ExistedBefore);
      // the live key must be untouched throughout
      Ck(ID_LIVE, not KeyExists(LIVE_ENTRY), 'the guard must never register against the real IDE config');
    finally
      DeleteTop;
    end;
    Ck(ID_CLEAN, not KeyExists(TOP_KEY));
  finally
    Fx.Free;
  end;
end;

procedure TDLV170SwitchTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170SwitchTest.T1SwitchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1SwitchCheck', [ID_ON_OK, ID_ENTRY, ID_ON_AGAIN, ID_NAME, ID_FILENAME, ID_LANG, ID_TIMEOUT, ID_MULTI, ID_OFF_OK, ID_GONE, ID_BK,
    ID_BKPATH, ID_BOM, ID_IMPORT, ID_BACK, ID_SAMESET, ID_V_FILE, ID_V_INIT, ID_V_LANG, ID_V_NAME, ID_V_PARAMS, ID_V_TIMEOUT, ID_STILL_DWORD,
    ID_INIT_RT, ID_OFF_NONE, ID_NO_SPURIOUS, ID_REFUSED, ID_NO_ENTRY, ID_STATUS_OK, ID_STATUS_RO, ID_LIVE, ID_CLEAN]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170SwitchTest);

end.
