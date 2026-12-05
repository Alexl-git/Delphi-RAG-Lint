unit DLT.T2f1.IndexFileFailureExit;

/// <summary>A file whose store phase RAISES (test seam DRAGLINT_INDEX_TEST_FAIL_FILE) makes `index` say so and exit 1: the ERROR line
/// names the file on STDERR, the Done. summary says "1 file(s) FAILED to index", the healthy sibling is indexed and the failed file
/// has no rows; `index --all --jobs 1` names the failing section in the FAILED sections roll-up and counts committed = attempted - 1;
/// the clean corpus (positive control) exits 0 with no failure note.</summary>
/// <remarks>Twin of tests\autotest\run_index_file_failure_exit.ps1 (P1 x3, F1 x4, F2 x2, A1 x5, A0 x2 = 16 tests). NOT twinned: the A2 arm
/// (`index --all --jobs 2`, one child engine process per section; a second engine). The runs happen once, in the fixture set-up;
/// the seam variable is set only around each run. Category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_file_failure_exit.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFileFailureExitTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure F1FileFailureCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.T2f1.Common;

const
  SEAM = 'DRAGLINT_INDEX_TEST_FAIL_FILE';

function UnitSrc(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'type'#10'  T' + pName + ' = class'#10'  public'#10'    procedure Work;'#10'  end;'#10 +
    'implementation'#10'procedure T' + pName + '.Work;'#10'begin'#10'end;'#10'end.'#10;
end;

function Seamed(pFx: TC4Fx; const pArgs: array of string; const pFailFile: string): TDLRunResult;
begin
  TT2f.SetEnv(SEAM, pFailFile);
  try
    Result:= TT2f.Eng(pFx, pArgs);
  finally
    TT2f.SetEnv(SEAM, '');
  end;
end;

/// <summary>attempted / committed of a "=== Name" section line, -1 when the line is missing.</summary>
procedure Committed(const pText, pName: string; out pAttempted, pCommitted: Integer);
begin
  pAttempted:= -1;
  pCommitted:= -1;
  var M: TMatch:= TRegEx.Match(pText, '(?m)^=== ' + TRegEx.Escape(pName) + '\b.*?\sattempted=(\d+)\s+up-to-date=(\d+)\s+committed=(\d+)\s+\[', [roIgnoreCase]);
  if M.Success then
  begin
    pAttempted:= StrToInt(M.Groups[1].Value);
    pCommitted:= StrToInt(M.Groups[3].Value);
  end;
end;

procedure TDLT2f1IndexFileFailureExitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1filefail');
  try
    Fx.Put('srcbad\uHealthyA.pas', UnitSrc('uHealthyA'));
    Fx.Put('srcbad\uBroken.pas', UnitSrc('uBroken'));
    Fx.Put('srcgood\uHealthyB.pas', UnitSrc('uHealthyB'));
    var Bad: string:= Fx.P('srcbad');
    var R: TDLRunResult:= Seamed(Fx, ['index', Bad, '--db', Fx.P('p1.sqlite')], '');
    FRec.Add('P1a', R.ExitCode = 0, Format('exit %d'#10'%s', [R.ExitCode, R.StdErr]));
    FRec.Add('P1b', not C4Rx(R.Both, 'ERROR indexing'), R.Both);
    FRec.Add('P1c', C4Rx(R.StdOut, '(?m)^Done\. ') and not C4Rx(R.StdOut, 'FAILED to index'), R.StdOut);
    var DbF: string:= Fx.P('f1.sqlite');
    R:= Seamed(Fx, ['index', Bad, '--db', DbF], 'uBroken.pas');
    FRec.Add('F1a', R.ExitCode = 1, 'exit ' + IntToStr(R.ExitCode));
    FRec.Add('F1b', C4Rx(R.StdErr, 'ERROR indexing .*uBroken\.pas'), 'stderr: ' + R.StdErr);
    FRec.Add('F1c', not C4Rx(R.StdOut, 'ERROR indexing'), R.StdOut);
    FRec.Add('F1d', C4Rx(R.StdOut, '(?m)^Done\. .*1 file\(s\) FAILED to index'), R.StdOut);
    var Q: string:= TT2f.Eng(Fx, ['query', '--name', 'TuHealthyA', '--db', DbF, '--exact']).Both;
    FRec.Add('F2a', C4Rx(Q, '(?m)^class\s+TuHealthyA\b'), Q);
    Q:= TT2f.Eng(Fx, ['query', '--name', 'TuBroken', '--db', DbF, '--exact']).Both;
    FRec.Add('F2b', not C4Rx(Q, '(?m)^class\s+TuBroken\b'), Q);
    TDirectory.CreateDirectory(Fx.P('out'));
    Fx.Put('all.json', '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 4096, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": {'#10'    "outDir": "' + Fx.P('out').Replace('\', '\\') + '",'#10'    "sections": ['#10 +
      '      { "name": "WithBroken", "db": "withbroken.sqlite", "include": ["' + Bad.Replace('\', '\\') + '"] },'#10 +
      '      { "name": "AllGood",    "db": "allgood.sqlite",    "include": ["' + Fx.P('srcgood').Replace('\', '\\') + '"] }'#10'    ]'#10'  }'#10'}'#10);
    R:= Seamed(Fx, ['index', '--all', '--config', Fx.P('all.json'), '--jobs', '1', '--rebuild'], 'uBroken.pas');
    var Roll: string:= TRegEx.Match(R.StdErr, '(?m)^FAILED sections.*$').Value;
    FRec.Add('A1a', R.ExitCode = 1, 'exit ' + IntToStr(R.ExitCode));
    FRec.Add('A1b', C4Rx(Roll, 'WithBroken'), 'roll-up: [' + Roll + ']'#10'stderr: ' + R.StdErr);
    FRec.Add('A1c', not C4Rx(Roll, 'AllGood'), 'roll-up: [' + Roll + ']');
    var Att, Com: Integer;
    Committed(R.StdOut, 'WithBroken', Att, Com);
    FRec.Add('A1d', (Att = 2) and (Com = 1), Format('WithBroken attempted=%d committed=%d', [Att, Com]));
    Committed(R.StdOut, 'AllGood', Att, Com);
    FRec.Add('A1e', (Att = 1) and (Com = 1), Format('AllGood attempted=%d committed=%d', [Att, Com]));
    R:= Seamed(Fx, ['index', '--all', '--config', Fx.P('all.json'), '--jobs', '1', '--rebuild'], '');
    FRec.Add('A0a', (R.ExitCode = 0) and not C4Rx(R.StdErr, 'FAILED sections'), Format('exit %d stderr: %s', [R.ExitCode, R.StdErr]));
    Committed(R.StdOut, 'WithBroken', Att, Com);
    FRec.Add('A0b', (Att = 2) and (Com = 2), Format('WithBroken attempted=%d committed=%d', [Att, Com]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFileFailureExitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFileFailureExitTest.F1FileFailureCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FileFailureCheck', ['P1a', 'P1b', 'P1c', 'F1a', 'F1b', 'F1c', 'F1d', 'F2a', 'F2b', 'A1a', 'A1b', 'A1c', 'A1d', 'A1e', 'A0a', 'A0b']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFileFailureExitTest);

end.
