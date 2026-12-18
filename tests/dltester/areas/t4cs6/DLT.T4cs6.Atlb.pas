unit DLT.T4cs6.Atlb;

/// <summary>Twin of run_v152_ATLB.ps1 (1.52 lane ATLB): hides-ancestor-virtual fires on a component constructor that hides the ancestor's virtual one (positive control: --disable removes it); the rule catalog has no component-create-without-override and has debug-display-placeholder; member-could-be-private (default OFF) fires on every "{ (+) }" line and stays silent on every "{ (-) }" line of UOwn / UShared, is not reported without --rule, reports UShared once its dl:shared marker is removed, and reports UsedElsewhere once no other file references it.</summary>
/// <remarks>17 runner checks -> 17 tests, 1:1; the per-marker check ids are built from the fixture's marker lines at registration. Fixtures tests\lint\hides-ancestor-virtual-component-ctor.pas (linted in place) and tests\autotest\fixtures\v152-ATLB (copied, three private indexes a / b / c). The engine is spawned. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_ATLB.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6AtlbTest = class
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
    procedure T4cs6Atlb_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_CTOR_OFF = 'component ctor: positive control -- rule disabled, no finding';
  ID_NOT_CATALOG = 'component-create-without-override is NOT a catalog id (refused duplicate)';
  ID_IS_CATALOG = 'debug-display-placeholder is a catalog id (1.52 BK-ATTRRULES, on the attributes fact; run_v152_BK-ATTRRULES.ps1)';
  ID_INDEXED = 'fixture folder indexed';
  ID_DEFAULT_OFF = 'default OFF: no member-could-be-private finding without --rule';
  ID_CTRL_SHARED = 'control: UShared without dl:shared is reported';
  ID_CTRL_USED = 'control: UsedElsewhere reported once no other file references it';
  UNITS: array[0..1] of string = ('UOwn.pas', 'UShared.pas');
  RULE = 'member-could-be-private';
  RULE_CTOR = 'hides-ancestor-virtual';
  CTOR_REL = 'tests\lint\hides-ancestor-virtual-component-ctor.pas';
  FIX_REL = 'tests\autotest\fixtures\v152-ATLB';

function CtorId(pLine: Integer): string;
begin
  Result:= 'component ctor: hides-ancestor-virtual fires at line ' + IntToStr(pLine);
end;

function MarkId(const pUnit: string; pPlus: Boolean; pLine: Integer): string;
begin
  Result:= pUnit + ': ' + RULE + (if pPlus then ' fires at line ' else ' silent at line ') + IntToStr(pLine);
end;

/// <summary>The runner's Get-Findings for lint-all of one DB, plus the rule's start lines per file.</summary>
function RuleFinds(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TTwinKit.FindsOf(TT3.Go(pFx, A + ['--json']).StdOut);
end;

/// <summary>Index the scratch folder into a fresh DB and return the exit code.</summary>
function IndexInto(pFx: TC4Fx; const pDb: string): Integer;
begin
  Result:= TT3.Go(pFx, ['index', pFx.Work, '--db', pDb]).ExitCode;
end;

procedure TDLT4cs6AtlbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6atlb');
  try
    var Ctor: string:= TDLPaths.Repo(CTOR_REL);
    var Got: TArray<Integer>:= TT4cs6.Lines(TTwinKit.FindsOf(TT3.Go(Fx, ['lint', Ctor, '--rule', RULE_CTOR, '--json']).StdOut), RULE_CTOR);
    for var L: Integer in TT4cs6.MarkerLines(Ctor, True) do
      FRec.Add(CtorId(L), TT4cs6.Has(Got, L), 'got: ' + TT4cs6.Show(Got));
    var Off: TArray<Integer>:= TT4cs6.Lines(TTwinKit.FindsOf(TT3.Go(Fx, ['lint', Ctor, '--rule', RULE_CTOR, '--disable', RULE_CTOR, '--json']).StdOut), RULE_CTOR);
    FRec.Add(ID_CTOR_OFF, Length(Off) = 0, TT4cs6.Show(Off));
    var Cat: string:= TT3.Go(Fx, ['rules', '--json']).StdOut;
    FRec.Add(ID_NOT_CATALOG, not Cat.Contains('component-create-without-override'), 'listed');
    FRec.Add(ID_IS_CATALOG, Cat.Contains('debug-display-placeholder'), 'not listed');

    var Src: string:= TDLPaths.Repo(FIX_REL);
    for var F: string in TDirectory.GetFiles(Src, '*.pas') do
      TFile.Copy(F, Fx.P(ExtractFileName(F)), True);
    FRec.Add(ID_INDEXED, IndexInto(Fx, Fx.P('a.sqlite')) = 0, 'index exit <> 0');
    var Fnd: TArray<TTwinFind>:= RuleFinds(Fx, Fx.P('a.sqlite'), ['--rule', RULE]);
    for var U: string in UNITS do
    begin
      var G: TArray<Integer>:= TT4cs6.Lines(Fnd, RULE, U);
      for var L: Integer in TT4cs6.MarkerLines(Fx.P(U), True) do
        FRec.Add(MarkId(U, True, L), TT4cs6.Has(G, L), 'got: ' + TT4cs6.Show(G));
      for var L: Integer in TT4cs6.MarkerLines(Fx.P(U), False) do
        FRec.Add(MarkId(U, False, L), not TT4cs6.Has(G, L), 'got: ' + TT4cs6.Show(G));
    end;
    var All: TArray<Integer>:= TT4cs6.Lines(RuleFinds(Fx, Fx.P('a.sqlite'), []), RULE);
    FRec.Add(ID_DEFAULT_OFF, Length(All) = 0, TT4cs6.Show(All));

    var Shared: string:= Fx.P('UShared.pas');
    TFile.WriteAllText(Shared, TRegEx.Replace(TFile.ReadAllText(Shared), '//\s*dl:shared[^'#13#10']*', ''));
    IndexInto(Fx, Fx.P('b.sqlite'));
    var Minus: TArray<Integer>:= TT4cs6.MarkerLines(TDLPaths.Repo(FIX_REL + '\UShared.pas'), False);
    var SharedLine: Integer:= Minus[0];
    var F2: TArray<Integer>:= TT4cs6.Lines(RuleFinds(Fx, Fx.P('b.sqlite'), ['--rule', RULE]), RULE, 'UShared.pas');
    FRec.Add(ID_CTRL_SHARED, TT4cs6.Has(F2, SharedLine), 'line ' + IntToStr(SharedLine) + ' got: ' + TT4cs6.Show(F2));

    TFile.Delete(Fx.P('UOther.pas'));
    var Own: string:= Fx.P('UOwn.pas');
    var OwnLine: Integer:= TT4cs6.LineOf(Own, 'procedure UsedElsewhere;');
    TFile.WriteAllText(Own, TRegEx.Replace(TFile.ReadAllText(Own), 'procedure TOwn\.Run;\r?\nbegin', 'procedure TOwn.Run;'#13#10'begin'#13#10'  UsedElsewhere;'));
    IndexInto(Fx, Fx.P('c.sqlite'));
    var F3: TArray<Integer>:= TT4cs6.Lines(RuleFinds(Fx, Fx.P('c.sqlite'), ['--rule', RULE]), RULE, 'UOwn.pas');
    FRec.Add(ID_CTRL_USED, TT4cs6.Has(F3, OwnLine), 'line ' + IntToStr(OwnLine) + ' got: ' + TT4cs6.Show(F3));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6AtlbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6AtlbTest.T4cs6Atlb_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids: the fixed ones plus one per marker line of the fixtures.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var L: Integer in TT4cs6.MarkerLines(TDLPaths.Repo(CTOR_REL), True) do
    Result:= Result + [CtorId(L)];
  Result:= Result + [ID_CTOR_OFF, ID_NOT_CATALOG, ID_IS_CATALOG, ID_INDEXED];
  for var U: string in UNITS do
  begin
    for var L: Integer in TT4cs6.MarkerLines(TDLPaths.Repo(FIX_REL + '\' + U), True) do
      Result:= Result + [MarkId(U, True, L)];
    for var L: Integer in TT4cs6.MarkerLines(TDLPaths.Repo(FIX_REL + '\' + U), False) do
      Result:= Result + [MarkId(U, False, L)];
  end;
  Result:= Result + [ID_DEFAULT_OFF, ID_CTRL_SHARED, ID_CTRL_USED];
end;

// positive-control: member-could-be-private

initialization
  TC4Registry.Add('T4cs6Atlb_Check', AllIds);  // dl:ok heavy-initialization@777b -- REVIEWED 2026-12-07 LINT168: DUnitX fixture registration: the initialization section reads the runner fixture once to build the expected-result registry, this is test code that only the DLTester1 runner links
  TDUnitX.RegisterTestFixture(TDLT4cs6AtlbTest);

end.
