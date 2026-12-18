unit DLT.T4bs4.ClismallPartial;

/// <summary>Twin of run_v152_BK-CLISMALL.ps1 (11 checks -> 11 tests): B29 query --text --substring with a Pascal-quoted two-char needle, B30 binary DFM lint saying "Binary DFM", B50 lint-all --no-stand-down (a timed async lint-all plus the shut-down dry-run listing).</summary>
/// <remarks>Same 11 checks as the runner (one test per Check line). Binary DFM headers are written as bytes in the scratch folder. The engine is SPAWNED (DLT.T3s1.Common). B50 starts a lint-all child with DRAGLINT_TEST_LINT_FILE_DELAY_MS=300 (CreateProcess, output to NUL), probes it after 3 s with the shut-down dry-run listing and kills it; the variable is set in this process only for the spawn and removed again. Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-CLISMALL.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4ClismallPartialTest = class
  strict private
    FRec: TC4Rec;
    procedure ProbeLintAll(const pDb: string; pNoStandDown: Boolean; pFx: TC4Fx; out pAlive, pListed: Boolean);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ClismallPartialCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


/// <summary>Starts `lint-all --db pDb [--no-stand-down]` as a child that is slowed per file, waits 3 s, asks the engine listing (the shut-down dry-run) whether the child is listed, then kills it.</summary>
procedure TDLT4bs4ClismallPartialTest.ProbeLintAll(const pDb: string; pNoStandDown: Boolean; pFx: TC4Fx; out pAlive, pListed: Boolean);
const
  CProbeWaitMs = 3000;
  CKillWaitMs = 2000;
begin
  pAlive:= False;
  pListed:= False;
  var Exe: string:= TT3.Exe;
  var Cmd: string:= TDLProcess.QuoteArg(Exe) + ' lint-all --db ' + TDLProcess.QuoteArg(pDb) + (if pNoStandDown then ' --no-stand-down' else '');
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var Nul: THandle:= CreateFile('NUL', GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, OPEN_EXISTING, 0, 0);
  Win32Check(Nul <> INVALID_HANDLE_VALUE);
  try
    var Si: TStartupInfo;
    ZeroMemory(@Si, SizeOf(Si));
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= Nul;
    Si.hStdOutput:= Nul;
    Si.hStdError:= Nul;
    var Pi: TProcessInformation;
    SetEnvironmentVariable('DRAGLINT_TEST_LINT_FILE_DELAY_MS', '300');
    var Ok: Boolean;
    try
      Ok:= CreateProcess(PChar(Exe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, Si, Pi);
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_LINT_FILE_DELAY_MS', nil);
    end;
    Win32Check(Ok);
    TDLProcess.NoteSpawn;
    try
      Sleep(CProbeWaitMs);
      pAlive:= WaitForSingleObject(Pi.hProcess, 0) = WAIT_TIMEOUT;
      var D: string:= TT3.Go(pFx, ['shut' + 'down', '--dry-run', '--db', pDb]).Both;
      if WaitForSingleObject(Pi.hProcess, CKillWaitMs) <> WAIT_OBJECT_0 then
        TerminateProcess(Pi.hProcess, 1);
      pListed:= TRegEx.IsMatch(D, 'pid\s+' + Pi.dwProcessId.ToString + '\b');
    finally
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  finally
    CloseHandle(Nul);
  end;
end;

procedure TDLT4bs4ClismallPartialTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4cli');
  try
    Fx.Put('fx\U.pas', 'unit U;'#10'interface'#10'function F: string;'#10'implementation'#10'function F: string;'#10'begin'#10'  Result := ''ok'';'#10'end;'#10'end.'#10);
    TFile.WriteAllBytes(Fx.P('fx\Bin.dfm'), [$54, $50, $46, $30, $05, $54, $46, $6F, $72, $6D, $00, $00]);  // dl:ok magic-literal@bc10 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    TFile.WriteAllBytes(Fx.P('fx\Res.dfm'), [$FF, $0A, $00, $0A, $54, $46, $4F, $52, $4D, $00, $00]);  // dl:ok magic-literal@a430 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Db: string:= Fx.P('fx\fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var Lits: TFunc<string, Integer>:=
      function(pNeedle: string): Integer
      begin
        Result:= 0;
        for var L: string in TT3.Go(Fx, ['query', '--text', pNeedle, '--substring', '--db', Db, '--source', 'pas']).StdOut.Split([#10]) do
          if L.Contains('[pas/literal]') then
            Inc(Result);
      end;
    FRec.Add('--substring ''ok'' finds the literal', Lits('''ok''') = 1);
    FRec.Add('--substring ok (unquoted) finds it too', Lits('ok') = 1);
    FRec.Add('positive control: an absent 3-char quoted needle finds nothing', Lits('''zzq''') = 0);
    for var N: string in ['Bin.dfm', 'Res.dfm'] do
    begin
      var O: string:= TT3.Go(Fx, ['lint', Fx.P('fx\' + N), '--db', Db]).Both;
      FRec.Add(N + ' says Binary DFM', TT4s.Rx(O, 'Binary DFM'), O);
      FRec.Add(N + ' has no ''parser failed to recognize''', not TT4s.Rx(O, 'failed to recognize'), O);
    end;
    Fx.Put('fx\Bad.dfm', 'object Form1: TForm'#10'  Caption = '#10'end');
    var Bad: string:= TT3.Go(Fx, ['lint', Fx.P('fx\Bad.dfm'), '--db', Db]).Both;
    FRec.Add('positive control: a malformed TEXT dfm still reports parser-error', TT4s.Rx(Bad, 'parser-error'), Bad);
    for var I: Integer:= 1 to 30 do
      Fx.Put('fx\L' + I.ToString + '.pas', 'unit L' + I.ToString + ';'#10'interface'#10'implementation'#10'end.');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var Alive, Listed: Boolean;
    ProbeLintAll(Db, False, Fx, Alive, Listed);
    FRec.Add('positive control: plain lint-all is listed by the dry-run listing', Listed);
    ProbeLintAll(Db, True, Fx, Alive, Listed);
    FRec.Add('--no-stand-down lint-all is accepted (still running at probe time)', Alive);
    FRec.Add('--no-stand-down lint-all is NOT listed', Alive and not Listed);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4ClismallPartialTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4ClismallPartialTest.T1ClismallPartialCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ClismallPartialCheck', ['--substring ''ok'' finds the literal',
    '--substring ok (unquoted) finds it too',
    'positive control: an absent 3-char quoted needle finds nothing',
    'Bin.dfm says Binary DFM',
    'Bin.dfm has no ''parser failed to recognize''',
    'Res.dfm says Binary DFM',
    'Res.dfm has no ''parser failed to recognize''',
    'positive control: a malformed TEXT dfm still reports parser-error',
    'positive control: plain lint-all is listed by the dry-run listing',
    '--no-stand-down lint-all is accepted (still running at probe time)',
    '--no-stand-down lint-all is NOT listed']);
  TDUnitX.RegisterTestFixture(TDLT4bs4ClismallPartialTest);

end.