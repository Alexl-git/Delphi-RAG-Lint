unit DLT.T4cs2.IndexParseErrorsSummary;

/// <summary>Twin of run_index_parse_errors_summary.ps1 (150 X3): the `index --all` section summary line must end with parse-errors=N, N = files parsed this run whose tree had ERROR/MISSING nodes. Fixture A: one clean unit gives parse-errors=0 (positive control: the field is present, not "absent == 0"); fixture B: the clean unit plus one broken unit gives a parse-error diagnostic and parse-errors=1, with the field order committed= ... [timing] parse-errors= kept.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine reading a scratch --config (one section into a scratch outDir; --jobs 1 --rebuild); no real DB is touched. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_parse_errors_summary.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexParseErrorsSummaryTest = class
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
    procedure T1ParseErrorsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common;

const
  ID_A_FOUND = 'A summary line found';
  ID_A_ZERO = 'A clean fixture: parse-errors=0 (field present)';
  ID_B_DIAG = 'B broken fixture sanity: parser reported a parse error diagnostic';
  ID_B_ONE = 'B broken fixture: parse-errors=1';
  ID_B_ORDER = 'B field order kept: committed= precedes the timing bracket';
  GOOD = 'unit uGood;'#10'interface'#10'type'#10'  TGood = class'#10'  public'#10'    procedure Work;'#10'  end;'#10'implementation'#10 +
    'procedure TGood.Work;'#10'begin'#10'end;'#10'end.'#10;
  BAD = 'unit uBad;'#10'interface'#10'type'#10'  TBad = class'#10'  public'#10'    procedure Work(;'#10'  end;'#10'implementation'#10 +
    'procedure TBad.Work;'#10'begin'#10'  if then ) end end;'#10'end.'#10;

/// <summary>The text of the runner's RunIdx: `index --all --config &lt;cfg&gt; --jobs 1 --rebuild` over one source folder, plus its summary line.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pName">Section tag (A or B).</param>
/// <param name="pSrc">Source folder.</param>
/// <param name="pLine">Receives the first line starting with === and holding files=.</param>
/// <returns>The merged output.</returns>
function RunIdx(pFx: TC4Fx; const pName, pSrc: string; out pLine: string): string;
begin
  var Out: string:= pFx.P('out-' + pName);
  TDirectory.CreateDirectory(Out);
  pFx.Put('cfg-' + pName + '.json', '{ "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 4096, "enginePath": "auto", "maxJobs": 1 }, "indexes": { "outDir": "' +
    Out.Replace('\', '\\') + '", "sections": [ { "name": "PE' + pName + '", "db": "pe.sqlite", "include": ["' + pSrc.Replace('\', '\\') + '"] } ] } }');
  Result:= TT3.Go(pFx, ['index', '--all', '--config', pFx.P('cfg-' + pName + '.json'), '--jobs', '1', '--rebuild']).Both;
  pLine:= '';
  for var L: string in Result.Split([#10]) do
    if C4Rx(L, '^===.* files=') then
    begin
      pLine:= L;
      Break;
    end;
end;

procedure TDLT4cs2IndexParseErrorsSummaryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2parseerr');
  try
    Fx.Put('srcA\uGood.pas', GOOD);
    var LineA: string;
    var TxtA: string:= RunIdx(Fx, 'A', Fx.P('srcA'), LineA);
    FRec.Add(ID_A_FOUND, LineA <> '', TxtA);
    FRec.Add(ID_A_ZERO, C4Rx(LineA, '\] parse-errors=0 skipped-non-unit=0 ===\s*$'), LineA);
    Fx.Put('srcB\uGood.pas', GOOD);
    Fx.Put('srcB\uBad.pas', BAD);
    var LineB: string;
    var TxtB: string:= RunIdx(Fx, 'B', Fx.P('srcB'), LineB);
    FRec.Add(ID_B_DIAG, C4Rx(TxtB, 'parse error \['), TxtB);
    FRec.Add(ID_B_ONE, C4Rx(LineB, '\] parse-errors=1 skipped-non-unit=0 ===\s*$'), LineB);
    FRec.Add(ID_B_ORDER, C4Rx(LineB, 'committed=\d+ \[[^\]]+\] parse-errors='), LineB);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexParseErrorsSummaryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexParseErrorsSummaryTest.T1ParseErrorsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ParseErrorsCheck', [ID_A_FOUND, ID_A_ZERO, ID_B_DIAG, ID_B_ONE, ID_B_ORDER]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexParseErrorsSummaryTest);

end.
