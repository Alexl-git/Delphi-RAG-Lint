unit DLT.T5as1.DocExceptionTransitive;

/// <summary>Transitive exception cref justification: delegation, helpers, depth bound, cycles, OS raisers, and the document writer for them (run_doc_exception_transitive.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_exception_transitive.ps1 (21 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5as1.Common;

type
  /// <summary>ddExceptionNotRaised on the transitive and transitive_osraise fixtures (run_doc_exception_transitive.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocExceptionTransitiveTest = class
  strict private
    FWork: string;
    FWorkOs: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages both fixtures and analyses every symbol once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('SANITY: engine produces findings for this fixture', 'c01')]
    [TestCase('RED-A: Go -- no ddExceptionNotRaised (singular delegates to the raising overload)', 'c02')]
    [TestCase('RED-B: ViaHelper -- no ddExceptionNotRaised (helper raises EBoom)', 'c03')]
    [TestCase('CONTROL-1: StillWrong -- ddExceptionNotRaised for ENever STILL reported', 'c04')]
    [TestCase('CONTROL-2: AncestorCref -- ancestor cref STILL reported (no subtype match)', 'c05')]
    [TestCase('CONTROL-3: Unresolved -- unresolved callee STILL reports EFoo (fail-safe)', 'c06')]
    [TestCase('RED-C: TwoHops -- no ddExceptionNotRaised (raise two hops down, within the bound)', 'c07')]
    [TestCase('RED-D: ThreeHops -- no ddExceptionNotRaised (raise exactly three hops down)', 'c08')]
    [TestCase('CONTROL-4: FourHops -- four-hop raise STILL reported (depth bound holds)', 'c09')]
    [TestCase('CONTROL-5: Ping -- Ping/Pong cycle raises nothing, ENever STILL reported', 'c10')]
    [TestCase('OS SANITY: engine produces findings for the OS fixture', 'c11')]
    [TestCase('RED-E: OsBare -- RaiseLastOSError justifies cref EOSError', 'c12')]
    [TestCase('RED-F: OsQualified -- System.SysUtils.RaiseLastOSError justifies it', 'c13')]
    [TestCase('RED-G: OsWin32 -- Win32Check justifies it', 'c14')]
    [TestCase('RED-H: OsCheck -- CheckOSError justifies it', 'c15')]
    [TestCase('CONTROL-6: OsNone -- no raiser call, EOSError STILL reported', 'c16')]
    [TestCase('CONTROL-7: AbortCref -- Abort is not in the table, EAbort STILL reported', 'c17')]
    [TestCase('CONTROL-8: TShadow.Run -- resolved same-name member, EOSError STILL reported', 'c18')]
    [TestCase('WRITER-1: document adds exception cref EOSError for a Win32Check caller', 'c19')]
    [TestCase('WRITER-C1: document adds NO EAbort cref for an Abort caller', 'c20')]
    [TestCase('WRITER-C2: the AbortWriter render is not empty (probe is live)', 'c21')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>Whether a ddExceptionNotRaised row names a type.</summary>
function HasEx(const pRows: TArray<TD1Drift>; const pType: string): Boolean;
begin
  Result:= False;
  for var R: TD1Drift in pRows do
    if (R.Kind = 'ddExceptionNotRaised') and TD1.M(R.Detail, TRegEx.Escape(pType)) then Exit(True);
end;

const
  { 2.5 DOCDRIFTEXC25: without a library a cref naming a class the project does not declare cannot be verified, so the controls
    on Exception / EOSError / EAbort attach this one. It has no raiser, and does not know Abort (CONTROL-7). }
  FakeRtl = 'unit System.SysUtils;'#13#10'interface'#13#10'type'#13#10'  Exception = class(TObject)'#13#10'  end;'#13#10 +
    '  EOSError = class(Exception);'#13#10'  EAbort = class(Exception);'#13#10'function IntToStr(AValue: Integer): string;'#13#10 +
    'implementation'#13#10'function IntToStr(AValue: Integer): string;'#13#10'begin'#13#10'  Result:= '''';'#13#10'end;'#13#10'end.'#13#10;

procedure TDLT5as1DocExceptionTransitiveTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src, SrcOs: string;
  FWork:= TFX.Stage('t5trans', ['tests\autodoc\fixtures\docdrift\transitive.pas'], Src);
  FWorkOs:= TFX.Stage('t5transos', ['tests\autodoc\fixtures\docdrift\transitive_osraise.pas'], SrcOs);
  var Db: string:= FWork + '\transitive.sqlite';
  var DbOs: string:= FWorkOs + '\os.sqlite';
  TD1.Idx(Src, Db, FWork);
  var LibSrc: string:= FWork + '\lib';
  TDirectory.CreateDirectory(LibSrc);
  TFile.WriteAllText(LibSrc + '\System.SysUtils.pas', FakeRtl, TEncoding.ASCII);
  var Lib: string:= FWork + '\lib.sqlite';
  TD1.Idx(LibSrc, Lib, FWork);
  var SW: TArray<TD1Drift>:= TD1.Drift(Db, FWork, 'transitive.StillWrong');
  FRec.Note('c01', Length(SW) >= 1);
  FRec.Note('c02', TD1.LacksKind(TD1.Drift(Db, FWork, 'transitive.Go'), 'ddExceptionNotRaised'));
  FRec.Note('c03', TD1.LacksKind(TD1.Drift(Db, FWork, 'transitive.ViaHelper'), 'ddExceptionNotRaised'));
  FRec.Note('c04', HasEx(SW, 'ENever'));
  FRec.Note('c05', HasEx(TD1.Drift(Db, FWork, 'transitive.AncestorCref', Lib), 'Exception'));
  FRec.Note('c06', HasEx(TD1.Drift(Db, FWork, 'transitive.Unresolved'), 'EFoo'));
  FRec.Note('c07', TD1.LacksKind(TD1.Drift(Db, FWork, 'transitive.TwoHops'), 'ddExceptionNotRaised'));
  FRec.Note('c08', TD1.LacksKind(TD1.Drift(Db, FWork, 'transitive.ThreeHops'), 'ddExceptionNotRaised'));
  FRec.Note('c09', HasEx(TD1.Drift(Db, FWork, 'transitive.FourHops'), 'EBoom'));
  FRec.Note('c10', HasEx(TD1.Drift(Db, FWork, 'transitive.Ping'), 'ENever'));
  TD1.Idx(SrcOs, DbOs, FWorkOs);
  var None: TArray<TD1Drift>:= TD1.Drift(DbOs, FWorkOs, 'transitive_osraise.OsNone', Lib);
  FRec.Note('c11', Length(None) >= 1);
  FRec.Note('c12', TD1.LacksKind(TD1.Drift(DbOs, FWorkOs, 'transitive_osraise.OsBare'), 'ddExceptionNotRaised'));
  FRec.Note('c13', TD1.LacksKind(TD1.Drift(DbOs, FWorkOs, 'transitive_osraise.OsQualified'), 'ddExceptionNotRaised'));
  FRec.Note('c14', TD1.LacksKind(TD1.Drift(DbOs, FWorkOs, 'transitive_osraise.OsWin32'), 'ddExceptionNotRaised'));
  FRec.Note('c15', TD1.LacksKind(TD1.Drift(DbOs, FWorkOs, 'transitive_osraise.OsCheck'), 'ddExceptionNotRaised'));
  FRec.Note('c16', HasEx(None, 'EOSError'));
  FRec.Note('c17', HasEx(TD1.Drift(DbOs, FWorkOs, 'transitive_osraise.AbortCref', Lib), 'EAbort'));
  FRec.Note('c18', HasEx(TD1.Drift(DbOs, FWorkOs, 'transitive_osraise.TShadow.Run'), 'EOSError'));
  var Wr: string:= TT5.DocFor('transitive_osraise.OsWriter', DbOs, FWorkOs);
  FRec.Note('c19', TD1.M(Wr, 'exception cref="EOSError"'), Wr);
  var Wa: string:= TT5.DocFor('transitive_osraise.AbortWriter', DbOs, FWorkOs);
  FRec.Note('c20', not TD1.M(Wa, 'exception cref="EAbort"'), Wa);
  FRec.Note('c21', Wa.Trim.Length > 0, 'AbortWriter render is empty');
end;

procedure TDLT5as1DocExceptionTransitiveTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWorkOs);
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocExceptionTransitiveTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocExceptionTransitiveTest);

end.
