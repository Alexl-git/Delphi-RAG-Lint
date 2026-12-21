unit DLT.T5as3.StripStatic;

/// <summary>document --strip: whole-file result pinned for the unit scope, the --qname scope leaves other regions alone, --strip with --stubs is refused (run_doc_p3_strip_static.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_strip_static.ps1 (15 tests, one per Check). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>Three strip scenarios on strip_static.pas (run_doc_p3_strip_static.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3StripStaticTest = class
  strict private
    FWorkA: string;
    FWorkB: string;
    FRec: TT53Rec;
  public
    /// <summary>Stages the fixture twice and drives scenarios A, B and C once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('Scenario A: index exits 0', 'c01')]
    [TestCase('Scenario A: dry-run exits 0', 'c02')]
    [TestCase('Scenario A: dry-run reports the exact counts (4 tags, 2 blocks)', 'c03')]
    [TestCase('Scenario A: strip --apply exits 0', 'c04')]
    [TestCase('Scenario A: whole-file strip result is byte-identical to the hand-computed expected text', 'c05')]
    [TestCase('Scenario B: index exits 0', 'c06')]
    [TestCase('Scenario B: --qname --strip --apply exits 0', 'c07')]
    [TestCase('Scenario B: reports the exact counts (2 tags, 0 blocks - GapDoc only)', 'c08')]
    [TestCase('Scenario B: GapDoc marked <summary> line is gone', 'c09')]
    [TestCase('Scenario B: GapDoc marked <param> line is gone', 'c10')]
    [TestCase('Scenario B: GapDoc decl survives (scope did not delete the declaration itself)', 'c11')]
    [TestCase('Scenario B: an UNRELATED region (FenceOnly fence) is completely untouched', 'c12')]
    [TestCase('Scenario B: LegacyParam legacy AUTO_PARAM line is completely untouched', 'c13')]
    [TestCase('Scenario B: MultiLineReturns two-line marked tag is completely untouched', 'c14')]
    [TestCase('Scenario C: --strip + --stubs exits 2', 'c15')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>Joins lines with CRLF and a closing CRLF (the runner's expected-text normalisation).</summary>
function CrlfJoin(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

/// <summary>The hand-computed whole-file result of strip scenario A.</summary>
function ExpectedAfterA: string;
begin
  Result:= CrlfJoin([
    'unit strip_static;', '', 'interface', '',
    '/// <summary>Hand summary that survives.</summary>',
    'function FenceOnly: Integer;', '',
    '/// <summary>Hand summary that survives too.</summary>',
    '/// <remarks>', '/// Hand prose that survives.', '/// </remarks>',
    'function FenceWithProse: Integer;', '',
    '/// <summary>Hand summary.</summary>',
    'function LegacyParam(AValue: Integer): Integer;', '',
    '/// <summary>Hand summary for multi-line returns.</summary>',
    'function MultiLineReturns: Integer;', '',
    '/// <summary>Hand summary only, untouched.</summary>',
    '/// <remarks>', '/// </remarks>',
    'function UntouchedEmptyRemarks: Integer;', '',
    '/// <summary>Hand summary only, untouched too.</summary>',
    '/// <remarks>', '///', '/// </remarks>',
    'function UntouchedBareLineRemarks: Integer;', '', '',
    'function GapDoc(AValue: Integer): Integer;', '',
    'implementation', '',
    'function FenceOnly: Integer;', 'begin', '  Result := 1;', 'end;', '',
    'function FenceWithProse: Integer;', 'begin', '  Result := 2;', 'end;', '',
    'function LegacyParam(AValue: Integer): Integer;', 'begin', '  Result := AValue;', 'end;', '',
    'function MultiLineReturns: Integer;', 'begin', '  Result := 3;', 'end;', '',
    'function UntouchedEmptyRemarks: Integer;', 'begin', '  Result := 4;', 'end;', '',
    'function UntouchedBareLineRemarks: Integer;', 'begin', '  Result := 5;', 'end;', '',
    'function GapDoc(AValue: Integer): Integer;', 'begin', '  Result := AValue + 1;', 'end;', '',
    'end.']);
end;

procedure TDLT5as3StripStaticTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  const Fx: string = 'tests\autodoc\fixtures\docp3\strip_static.pas';
  var SrcA, SrcB: string;
  FWorkA:= TFX.Stage('t5stripstatica', [Fx], SrcA);
  var TargetA: string:= SrcA + '\strip_static.pas';
  var DbA: string:= FWorkA + '\a.sqlite';
  FRec.Note('c01', TD1.Idx(SrcA, DbA, FWorkA) = 0);
  var Dry: TDLProcResult:= TD1.Spawn(['document', '--unit', TargetA, '--db', DbA, '--strip'], FWorkA);
  FRec.Note('c02', Dry.ExitCode = 0);
  FRec.Note('c03', TD1.M(Dry.StdOut + Dry.StdErr, 'stripped:\s*4\s*tags,\s*2\s*blocks'), Dry.StdOut + Dry.StdErr);
  FRec.Note('c04', TD1.Spawn(['document', '--unit', TargetA, '--db', DbA, '--strip', '--apply'], FWorkA).ExitCode = 0);
  var ActualA: string:= TD1.Get(TargetA);
  FRec.Note('c05', ActualA = ExpectedAfterA, 'actual length=' + ActualA.Length.ToString + ' expected length=' + ExpectedAfterA.Length.ToString);
  FWorkB:= TFX.Stage('t5stripstaticb', [Fx], SrcB);
  var TargetB: string:= SrcB + '\strip_static.pas';
  var DbB: string:= FWorkB + '\b.sqlite';
  FRec.Note('c06', TD1.Idx(SrcB, DbB, FWorkB) = 0);
  var Q: TDLProcResult:= TD1.Spawn(['document', '--qname', 'strip_static.GapDoc', '--db', DbB, '--strip', '--apply'], FWorkB);
  FRec.Note('c07', Q.ExitCode = 0);
  FRec.Note('c08', TD1.M(Q.StdOut + Q.StdErr, 'stripped:\s*2\s*tags,\s*0\s*blocks'), Q.StdOut + Q.StdErr);
  var TextB: string:= TD1.Get(TargetB);
  FRec.Note('c09', not TextB.Contains('/// <summary><!-- drag-lint:auto --></summary>'));
  FRec.Note('c10', not TextB.Contains('/// <param name="AValue"><!-- drag-lint:auto --></param>'));
  FRec.Note('c11', TD1.M(TextB, 'function GapDoc\(AValue: Integer\): Integer;'));
  FRec.Note('c12', TextB.Contains('<!-- drag-lint:auto BEGIN -->') and TextB.Contains('Some facts line here.') and TextB.Contains('<!-- drag-lint:auto END -->'));
  FRec.Note('c13', TextB.Contains('/// <param name="AValue">Hand desc.</param> <!-- drag-lint:auto param -->'));
  FRec.Note('c14', TextB.Contains('/// <returns><!-- drag-lint:auto -->Observed: a mined case that') and TextB.Contains('/// spans two physical lines.</returns>'));
  FRec.Note('c15', TD1.Spawn(['document', '--unit', TargetA, '--db', DbA, '--strip', '--stubs'], FWorkA).ExitCode = 2);
end;

procedure TDLT5as3StripStaticTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWorkB);
  TDLWorkDir.Drop(FWorkA);
  FRec.Free;
end;

procedure TDLT5as3StripStaticTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3StripStaticTest);

end.
