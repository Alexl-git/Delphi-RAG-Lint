unit DLT.T5as3.StripParamkeep;

/// <summary>--strip keeps a marked summary and param that carry typed text and removes the marked returns (run_doc_p3_strip_paramkeep.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_strip_paramkeep.ps1 (8 tests, one per Check). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>document --unit --strip on a hand-edited marked block (run_doc_p3_strip_paramkeep.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3StripParamkeepTest = class
  strict private
    FWork: string;
    FRec: TT53Rec;
  public
    /// <summary>Stages strip_paramkeep.pas and drives the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('dry-run --strip exits 0', 'c02')]
    [TestCase('4. dry-run reports the exact counts (1 tag, 0 blocks)', 'c03')]
    [TestCase('strip --apply exits 0', 'c04')]
    [TestCase('1. marked <summary> SURVIVES with the typed text (D-4; apply and strip agree)', 'c05')]
    [TestCase('2. marked <returns> is REMOVED', 'c06')]
    [TestCase('3. marked <param> SURVIVES completely untouched (marker AND typed text intact)', 'c07')]
    [TestCase('5. second strip --apply is a no-op (byte-identical)', 'c08')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

procedure TDLT5as3StripParamkeepTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5paramkeep', ['tests\autodoc\fixtures\docp3\strip_paramkeep.pas'], Src);
  var Target: string:= Src + '\strip_paramkeep.pas';
  var Db: string:= FWork + '\stripparamkeep.sqlite';
  FRec.Note('c01', TD1.Idx(Src, Db, FWork) = 0);
  var Dry: TDLProcResult:= TD1.Spawn(['document', '--unit', Target, '--db', Db, '--strip'], FWork);
  FRec.Note('c02', Dry.ExitCode = 0);
  FRec.Note('c03', TD1.M(Dry.StdOut + Dry.StdErr, 'stripped:\s*1\s*tags?,\s*0\s*blocks'), Dry.StdOut + Dry.StdErr);
  FRec.Note('c04', TD1.Spawn(['document', '--unit', Target, '--db', Db, '--strip', '--apply'], FWork).ExitCode = 0);
  var Text: string:= TD1.Get(Target);
  FRec.Note('c05', TD1.M(Text, '<summary>') and Text.Contains('A developer typed this summary after the marker.'), Text);
  FRec.Note('c06', not TD1.M(Text, '<returns>'), Text);
  var Kept: Integer:= 0;
  for var L: string in TD1.Lines(Text) do
    if L.Trim = '/// <param name="AValue"><!-- drag-lint:auto -->A developer typed this param after the marker.</param>' then Inc(Kept);
  FRec.Note('c07', Kept = 1, Text);
  var After1: TBytes:= TFile.ReadAllBytes(Target);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--strip', '--apply'], FWork);
  FRec.Note('c08', TT53.BytesEqual(After1, Target));
end;

procedure TDLT5as3StripParamkeepTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3StripParamkeepTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3StripParamkeepTest);

end.
