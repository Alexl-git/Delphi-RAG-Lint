unit DLT.T2e2.EnumOrdinalOverflow;

/// <summary>An enum whose last member is $7FFFFFFF / $7fffffff / 2147483647 indexes without an EIntOverflow skip, every member keeps its ordinal, and a control enum (ctA, ctB = 128, ctC) keeps reset-then-continue numbering.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (18 Checks -> 18 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_enum_ordinal_overflow.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fEnumOrdinalOverflowTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>uOvfMax.pas carries the upper-case hex form exactly once.</summary>
    [Test] procedure FixtureHasUpperHexOnce;
    /// <summary>uOvfMax.pas carries the lower-case hex form exactly once.</summary>
    [Test] procedure FixtureHasLowerHexOnce;
    /// <summary>uOvfMax.pas carries the decimal form exactly once.</summary>
    [Test] procedure FixtureHasDecimalOnce;
    /// <summary>uCtl.pas carries none of the three forms.</summary>
    [Test] procedure ControlHasNoHazard;
    /// <summary>index exits 0 and the DB exists.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>No EIntOverflow SKIP for uOvfMax.pas.</summary>
    [Test] procedure NoOverflowSkipForOvfMax;
    /// <summary>No SKIP of any kind for uCtl.pas.</summary>
    [Test] procedure NoSkipForCtl;
    /// <summary>ctA -> 0.</summary>
    [Test] procedure CtA;
    /// <summary>ctB -> 128.</summary>
    [Test] procedure CtB;
    /// <summary>ctC -> 129 (reset then continue).</summary>
    [Test] procedure CtC;
    /// <summary>--exact does not match a symbol that does not exist.</summary>
    [Test] procedure ExactDoesNotMatchMissing;
    /// <summary>ohA -> 0 (members before the terminal one survive).</summary>
    [Test] procedure OhA;
    /// <summary>ohB -> 5.</summary>
    [Test] procedure OhB;
    /// <summary>ohForce -> 2147483647 (upper-case hex).</summary>
    [Test] procedure OhForce;
    /// <summary>olForce -> 2147483647 (lower-case hex).</summary>
    [Test] procedure OlForce;
    /// <summary>odOnly -> 2147483647 (decimal).</summary>
    [Test] procedure OdOnly;
    /// <summary>OvfMarkerConst is present (the whole file committed).</summary>
    [Test] procedure MarkerConstPresent;
    /// <summary>The uOvfMax unit row is present.</summary>
    [Test] procedure UnitRowPresent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2e2.Common;

function CountOf(const pHay, pNeedle: string): Integer;
begin
  Result:= 0;
  var P: Integer:= Pos(pNeedle, pHay);
  while P > 0 do
    begin
      Inc(Result);
      P:= Pos(pNeedle, pHay, P + 1);
    end;
end;

function SigIs(const pDb, pName, pExpected: string; out pWhy: string): Boolean;
begin
  var N: Integer;
  var Sig: string:= TT2f.QueryField(pDb, pName, 'signature', N);
  pWhy:= pName + ': hits=' + IntToStr(N) + ' signature=' + Sig;
  Result:= (N = 1) and (Sig = pExpected);
end;

procedure TDLT2fEnumOrdinalOverflowTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('enumovf');
  var OvfPath: string:= TPath.Combine(FWork, 'uOvfMax.pas');
  var CtlPath: string:= TPath.Combine(FWork, 'uCtl.pas');
  TT2e.Put(OvfPath, '''
    unit uOvfMax;
    interface
    const
      OvfMarkerConst = 1;
    type
      TOvfHexUpper = (ohA, ohB = 5, ohForce = $7FFFFFFF);
      TOvfHexLower = (olForce = $7fffffff);
      TOvfDecimal  = (odOnly = 2147483647);
    implementation
    end.
    ''');
  TT2e.Put(CtlPath, '''
    unit uCtl;
    interface
    type
      TCtl = (ctA, ctB = 128, ctC);
    implementation
    end.
    ''');
  var OvfText: string:= TFile.ReadAllText(OvfPath);
  var CtlText: string:= TFile.ReadAllText(CtlPath);
  FO.Rec('FixtureHasUpperHexOnce', CountOf(OvfText, '$7FFFFFFF') = 1, 'count=' + IntToStr(CountOf(OvfText, '$7FFFFFFF')));
  FO.Rec('FixtureHasLowerHexOnce', CountOf(OvfText, '$7fffffff') = 1, 'count=' + IntToStr(CountOf(OvfText, '$7fffffff')));
  FO.Rec('FixtureHasDecimalOnce', CountOf(OvfText, '2147483647') = 1, 'count=' + IntToStr(CountOf(OvfText, '2147483647')));
  FO.Rec('ControlHasNoHazard', (CountOf(CtlText, '$7FFFFFFF') = 0) and (CountOf(CtlText, '$7fffffff') = 0) and (CountOf(CtlText, '2147483647') = 0), 'control contains the hazard');
  var Db: string:= TPath.Combine(FWork, 'enumovf.sqlite');
  var Ix: TDLRunResult:= TT2e.Idx(FWork, Db);
  FO.Rec('IndexExitsZero', (Ix.ExitCode = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Ix.ExitCode));
  var SkipOvf: Integer:= TRegEx.Matches(Ix.Both, 'SKIP[^\r\n]*uOvfMax\.pas: EIntOverflow').Count;
  var SkipCtl: Integer:= TRegEx.Matches(Ix.Both, 'SKIP[^\r\n]*uCtl\.pas').Count;
  FO.Rec('NoOverflowSkipForOvfMax', SkipOvf = 0, 'found ' + IntToStr(SkipOvf) + ' EIntOverflow SKIP lines');
  FO.Rec('NoSkipForCtl', SkipCtl = 0, 'found ' + IntToStr(SkipCtl));
  var Why: string;
  FO.Rec('CtA', SigIs(Db, 'ctA', '0', Why), Why);
  FO.Rec('CtB', SigIs(Db, 'ctB', '128', Why), Why);
  FO.Rec('CtC', SigIs(Db, 'ctC', '129', Why), Why);
  var N: Integer;
  TT2f.QueryField(Db, 'NoSuchSymbolZq', 'signature', N);
  FO.Rec('ExactDoesNotMatchMissing', N = 0, 'hits=' + IntToStr(N));
  FO.Rec('OhA', SigIs(Db, 'ohA', '0', Why), Why);
  FO.Rec('OhB', SigIs(Db, 'ohB', '5', Why), Why);
  FO.Rec('OhForce', SigIs(Db, 'ohForce', '2147483647', Why), Why);
  FO.Rec('OlForce', SigIs(Db, 'olForce', '2147483647', Why), Why);
  FO.Rec('OdOnly', SigIs(Db, 'odOnly', '2147483647', Why), Why);
  TT2f.QueryField(Db, 'OvfMarkerConst', 'signature', N);
  FO.Rec('MarkerConstPresent', N = 1, 'hits=' + IntToStr(N));
  TT2f.QueryField(Db, 'uOvfMax', 'signature', N);
  FO.Rec('UnitRowPresent', N = 1, 'hits=' + IntToStr(N));
end;

procedure TDLT2fEnumOrdinalOverflowTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fEnumOrdinalOverflowTest.FixtureHasUpperHexOnce;
begin
  FO.Expect('FixtureHasUpperHexOnce');
end;

procedure TDLT2fEnumOrdinalOverflowTest.FixtureHasLowerHexOnce;
begin
  FO.Expect('FixtureHasLowerHexOnce');
end;

procedure TDLT2fEnumOrdinalOverflowTest.FixtureHasDecimalOnce;
begin
  FO.Expect('FixtureHasDecimalOnce');
end;

procedure TDLT2fEnumOrdinalOverflowTest.ControlHasNoHazard;
begin
  FO.Expect('ControlHasNoHazard');
end;

procedure TDLT2fEnumOrdinalOverflowTest.IndexExitsZero;
begin
  FO.Expect('IndexExitsZero');
end;

procedure TDLT2fEnumOrdinalOverflowTest.NoOverflowSkipForOvfMax;
begin
  FO.Expect('NoOverflowSkipForOvfMax');
end;

procedure TDLT2fEnumOrdinalOverflowTest.NoSkipForCtl;
begin
  FO.Expect('NoSkipForCtl');
end;

procedure TDLT2fEnumOrdinalOverflowTest.CtA;
begin
  FO.Expect('CtA');
end;

procedure TDLT2fEnumOrdinalOverflowTest.CtB;
begin
  FO.Expect('CtB');
end;

procedure TDLT2fEnumOrdinalOverflowTest.CtC;
begin
  FO.Expect('CtC');
end;

procedure TDLT2fEnumOrdinalOverflowTest.ExactDoesNotMatchMissing;
begin
  FO.Expect('ExactDoesNotMatchMissing');
end;

procedure TDLT2fEnumOrdinalOverflowTest.OhA;
begin
  FO.Expect('OhA');
end;

procedure TDLT2fEnumOrdinalOverflowTest.OhB;
begin
  FO.Expect('OhB');
end;

procedure TDLT2fEnumOrdinalOverflowTest.OhForce;
begin
  FO.Expect('OhForce');
end;

procedure TDLT2fEnumOrdinalOverflowTest.OlForce;
begin
  FO.Expect('OlForce');
end;

procedure TDLT2fEnumOrdinalOverflowTest.OdOnly;
begin
  FO.Expect('OdOnly');
end;

procedure TDLT2fEnumOrdinalOverflowTest.MarkerConstPresent;
begin
  FO.Expect('MarkerConstPresent');
end;

procedure TDLT2fEnumOrdinalOverflowTest.UnitRowPresent;
begin
  FO.Expect('UnitRowPresent');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fEnumOrdinalOverflowTest);

end.
