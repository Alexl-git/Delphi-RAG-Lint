unit DLT.T4e5.V1521Smalls;

/// <summary>Twin of run_v1521_smalls.ps1: 1.52.1 SMALLS: noreturn shown in hover (md + json) and the autodoc facts block; find-callees --name (bare, ambiguous, unknown, usage error, --help); query --text across two literals is the documented limit; uses-fix leaves no draglint_usesfix* directory in TEMP.</summary>
/// <remarks>18 runner checks -> 18 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Every engine call runs as a spawned child with TEMP and TMP pointed at a scratch folder (as the runner does) and the old values restored after. The uses-fix call (item 4) shadow-compiles, so it goes through TT4eDcc.GatedRun (machine-wide gate, max 3 dcc); the other calls are index / hover / document / find-callees / query. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1521_smalls.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5V1521SmallsTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1521SmallsCheck(const pId: string);
  end;

implementation

uses
  DLT.Temp,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e5.Common;

const
  KEYS: array[0..17] of string = (
  'F0',
  'A1',
  'A2',
  'A3',
  'A4',
  'B1',
  'B2',
  'B3',
  'B4',
  'B5',
  'B6',
  'B7',
  'B8',
  'C1',
  'C2',
  'C3',
  'D1',
  'D2');
  CHECKS: array[0..17] of string = (
  'fixture indexed',
  '1a hover md shows noreturn',
  '1b hover json facts carry noreturn',
  '1c control: Plain has no noreturn',
  '1d autodoc facts block shows noreturn',
  '2a --name Plain exit 0',
  '2b --name Plain lists uNr.Fail',
  '2c --qname unchanged: exit 0, lists uNr.Fail, no header',
  '2d ambiguous --name: both candidates headed',
  '2e ambiguous --name: both callees listed',
  '2f unknown --name exits 1 (not the usage error 2)',
  '2g neither --name nor --qname is still a usage error',
  '2h --help lists find-callees --name',
  '3a a phrase inside ONE literal matches',
  '3b documented limit: a phrase spanning two literals does not match',
  '3c --help states the one-literal limit',
  '4a uses-fix ran',
  '4b no draglint_usesfix* dir left in TEMP');

function Eng(pFx: TC4Fx; const pTmp: string; const pArgs: array of string; pGated: Boolean = False): TDLProcResult;  // dl:ok boolean-flag-parameter@8ef8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var OldTemp: string:= TPath.Combine(TDLTemp.Run.Root, 'tmp');  // the run's redirected TEMP = TMP
  var OldTmp: string:= OldTemp;
  SetEnvironmentVariable('TEMP', PChar(pTmp));
  SetEnvironmentVariable('TMP', PChar(pTmp));
  try
    if pGated then  // dl:ok ifthen-to-if-expression@d2fa -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner IfThen shape one-to-one
      Result:= TT4eDcc.GatedRun(TT3.Exe, pArgs, pFx.Work)
    else
      Result:= TT3.Go(pFx, pArgs);
  finally
    SetEnvironmentVariable('TEMP', PChar(OldTemp));
    SetEnvironmentVariable('TMP', PChar(OldTmp));
  end;
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5V1521SmallsTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5V1521SmallsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5v1521');
  try
    Fx.Put('src\uNr.pas', TT5.L(['unit uNr;', '', 'interface', '', '/// <summary>Dies.</summary>', 'procedure Fail(const AText: string); noreturn;', '', '/// <summary>Plain.</summary>', 'procedure Plain(const AText: string);', '',
      'implementation', '', 'procedure Fail(const AText: string);', 'begin', '  raise Exception.Create(AText);', 'end;', '', 'procedure Plain(const AText: string);', 'begin', '  Fail(AText);', 'end;', '', 'end.']));
    Fx.Put('src\uAmb.pas', TT5.L(['unit uAmb;', '', 'interface', '', 'type', '  TA = class', '    procedure Run;', '    procedure HelperA;', '  end;', '  TB = class', '    procedure Run;', '    procedure HelperB;', '  end;', '',
      'implementation', '', 'procedure TA.HelperA;', 'begin', 'end;', '', 'procedure TA.Run;', 'begin', '  HelperA;', 'end;', '', 'procedure TB.HelperB;', 'begin', 'end;', '', 'procedure TB.Run;', 'begin', '  HelperB;', 'end;', '', 'end.']));
    Fx.Put('src\uMl.pas', TT5.L(['unit uMl;', '', 'interface', '', 'procedure Say;', '', 'implementation', '', 'procedure Say;', 'begin', '  Writeln(''Usage: tool --db PATH '' +', '    ''[--json] '' +', '    ''(show every row of the table)'');', 'end;', '', 'end.']));
    Fx.Put('src\uDropMe.pas', TT5.L(['unit uDropMe;', 'interface', 'type', '  TDropMe = class', '    procedure Nope;', '  end;', 'implementation', 'procedure TDropMe.Nope;', 'begin', 'end;', 'end.']));
    Fx.Put('src\uKeepMe.pas', TT5.L(['unit uKeepMe;', 'interface', 'type', '  TKeepMe = class', '    procedure Stay;', '  end;', 'implementation', 'procedure TKeepMe.Stay;', 'begin', 'end;', 'end.']));
    Fx.Put('src\uMain.pas', TT5.L(['unit uMain;', '', 'interface', '', 'uses', '  uDropMe,', '  uKeepMe;', '', 'type', '  TMain = class', '    FKeep: TKeepMe;', '    procedure Run;', '  end;', '', 'implementation', '', 'procedure TMain.Run;', 'begin', 'end;', '', 'end.']));
    Fx.Put('src\App.dproj', TT5.L(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '  <ItemGroup>', '    <DCCReference Include="uMain.pas"/>', '    <DCCReference Include="uDropMe.pas"/>', '    <DCCReference Include="uKeepMe.pas"/>', '  </ItemGroup>', '</Project>']));
    var Tmp: string:= Fx.P('tmp');
    System.IOUtils.TDirectory.CreateDirectory(Tmp);
    var Db: string:= Fx.P('s.sqlite');
    Eng(Fx, Tmp, ['index', Fx.P('src'), '--db', Db]);
    Chk('F0', FileExists(Db), Db);
    var H: TDLProcResult:= Eng(Fx, Tmp, ['hover', '--qname', 'uNr.Fail', '--db', Db, '--format', 'md']);
    Chk('A1', C4Rx(H.StdOut, 'Directives: noreturn'), H.StdOut);
    var Hj: TDLProcResult:= Eng(Fx, Tmp, ['hover', '--qname', 'uNr.Fail', '--db', Db, '--format', 'json']);
    Chk('A2', C4Rx(Hj.StdOut, '"facts":\[[^\]]*noreturn'), Hj.StdOut);
    var Hp: TDLProcResult:= Eng(Fx, Tmp, ['hover', '--qname', 'uNr.Plain', '--db', Db, '--format', 'md']);
    Chk('A3', not C4Rx(Hp.StdOut, 'noreturn'), Hp.StdOut);
    var D: TDLProcResult:= Eng(Fx, Tmp, ['document', '--qname', 'uNr.Fail', '--db', Db]);
    Chk('A4', C4Rx(D.StdOut, 'Directives: noreturn'), D.StdOut);
    var C: TDLProcResult:= Eng(Fx, Tmp, ['find-callees', '--name', 'Plain', '--db', Db]);
    Chk('B1', C.ExitCode = 0, 'exit=' + IntToStr(C.ExitCode) + ' out=' + C.StdOut + ' err=' + C.StdErr);
    Chk('B2', C4Rx(C.StdOut, 'uNr\.Fail'), C.StdOut);
    var Q: TDLProcResult:= Eng(Fx, Tmp, ['find-callees', '--qname', 'uNr.Plain', '--db', Db]);
    Chk('B3', (Q.ExitCode = 0) and C4Rx(Q.StdOut, 'uNr\.Fail') and not Q.StdOut.Contains('#'), Q.StdOut);
    var A: TDLProcResult:= Eng(Fx, Tmp, ['find-callees', '--name', 'Run', '--db', Db]);
    Chk('B4', C4Rx(A.StdOut, '# uAmb\.TA\.Run') and C4Rx(A.StdOut, '# uAmb\.TB\.Run'), A.StdOut);
    Chk('B5', C4Rx(A.StdOut, 'uAmb\.TA\.HelperA') and C4Rx(A.StdOut, 'uAmb\.TB\.HelperB'), A.StdOut);
    var N: TDLProcResult:= Eng(Fx, Tmp, ['find-callees', '--name', 'NoSuchRoutineAnywhere', '--db', Db]);
    Chk('B6', N.ExitCode = 1, 'exit=' + IntToStr(N.ExitCode));
    var U: TDLProcResult:= Eng(Fx, Tmp, ['find-callees', '--db', Db]);
    Chk('B7', U.ExitCode = 2, 'exit=' + IntToStr(U.ExitCode));
    var Hl: TDLProcResult:= Eng(Fx, Tmp, ['find-callees', '--help']);
    Chk('B8', C4Rx(Hl.StdOut, 'find-callees --qname <Foo\.Bar> \| --name'), Hl.StdOut);
    var T1: TDLProcResult:= Eng(Fx, Tmp, ['query', '--text', 'show every row of the table', '--db', Db]);
    Chk('C1', C4Rx(T1.StdOut, '1 match'), T1.StdOut);
    var T2: TDLProcResult:= Eng(Fx, Tmp, ['query', '--text', '[--json] (show every', '--db', Db]);
    Chk('C2', C4Rx(T2.StdOut, '0 match|^\s*$') or not C4Rx(T2.StdOut, 'uMl\.pas'), T2.StdOut);
    var Th: TDLProcResult:= Eng(Fx, Tmp, ['--help']);
    Chk('C3', C4Rx(Th.StdOut, 'one string literal'));
    var R: TDLProcResult:= Eng(Fx, Tmp, ['uses-fix', Fx.P('src\uMain.pas'), '--project', Fx.P('src\App.dproj'), '--db', Db, '--remove-unused', '--format', 'json'], True);
    var Left: Integer:= Length(System.IOUtils.TDirectory.GetDirectories(Tmp, 'draglint_usesfix*'));
    Chk('D1', C4Rx(R.StdOut, 'uDropMe'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
    Chk('D2', Left = 0, IntToStr(Left) + ' left');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5V1521SmallsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5V1521SmallsTest.T1V1521SmallsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1V1521SmallsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5V1521SmallsTest);

end.
