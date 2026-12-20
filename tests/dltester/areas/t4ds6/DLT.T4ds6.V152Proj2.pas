unit DLT.T4ds6.V152Proj2;

/// <summary>Twin of run_v152_PROJ2.ps1: unit-used-by-no-unit ships default ON (catalog row project-wide / warning / enabled) and reports a dpr-only unit, a form nobody opens, and a form with only a registration; a self-registering DI unit, a form opened by name, the unit the program creates, used units and an unlisted shared unit stay silent; lint-all --project reports an unlisted closure unit outside the project root under unit-not-in-dpr exactly once.</summary>
/// <remarks>All 13 checks (1:1). Fixture tests\lint\unit-used-by-no-unit copied to a scratch folder, project App.dproj indexed with --project into a scratch DB; hermetic engine (no machine drag-lint.json), as the runner's Get-HermeticEngine. Spawned engine, stdout only. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_PROJ2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V152Proj2Test = class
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
    procedure T1V152Proj2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

/// <summary>Findings of lint-all --project with extra arguments, on the hermetic engine.</summary>
function LintAll(pFx: TC4Fx; const pDb, pProj: string; const pExtra: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb, '--project', pProj];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TT3.Finds(pFx, A, True);
end;

/// <summary>Unit names (file name without extension) of the findings of one rule, in output order.</summary>
function UnitsOf(const pAll: TArray<TTwinFind>; const pRule: string): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [ChangeFileExt(F.FileName, '')];
end;

/// <summary>How many times a name occurs in a list (case-insensitive, like PowerShell -eq).</summary>
function Occ(const pList: TArray<string>; const pName: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if SameText(S, pName) then
      Inc(Result);
end;

procedure TDLT4ds6V152Proj2Test.SetupFixture;
const
  CRule = 'unit-used-by-no-unit';
  CDeadUnits = 3;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6proj2');
  try
    Fx.CopyFixture('tests\lint\unit-used-by-no-unit');
    var Proj: string:= Fx.P('app\App.dproj');
    var Db: string:= Fx.P('app.sqlite');
    var Cat: TJSONValue:= TT46.Parse(TT3.Go(Fx, ['rules', '--json'], True).StdOut);
    var Row: TJSONObject:= nil;
    for var O: TJSONObject in C4Objs(Cat, 'rules') do
      if SameText(C4Str(O, 'id'), CRule) then
        Row:= O;
    FRec.Add('C1 catalog row: project-wide, warning, default ON', (Row <> nil) and (C4Str(Row, 'category') = 'project-wide') and (C4Str(Row, 'default_severity') = 'warning') and C4IsTrue(Row, 'default_enabled'), 'row');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Proj, '--db', Db], True);
    if Ix.ExitCode <> 0 then
      raise ET46Fixture.Create('index failed: ' + Ix.Both);
    var U: TArray<string>:= UnitsOf(LintAll(Fx, Db, Proj, ['--rule', CRule]), CRule);
    var Us: string:= string.Join(',', U);
    FRec.Add('F1 UDeadUnit fires', Occ(U, 'UDeadUnit') = 1, Us);
    FRec.Add('F2 UDeadForm (form nobody opens) fires', Occ(U, 'UDeadForm') = 1, Us);
    FRec.Add('F3 UDeadFormInit (form + init, unopened) fires', Occ(U, 'UDeadFormInit') = 1, Us);
    FRec.Add('N1 UDiReg (self-registering DI unit) silent', Occ(U, 'UDiReg') = 0, Us);
    FRec.Add('N2 UNamedForm (opened by name) silent', Occ(U, 'UNamedForm') = 0, Us);
    FRec.Add('N3 UMain (program code creates the form) silent', Occ(U, 'UMain') = 0, Us);
    FRec.Add('N4 UUsed / UShared silent', (Occ(U, 'UUsed') = 0) and (Occ(U, 'UShared') = 0), Us);
    FRec.Add('N5 exactly three findings', Length(U) = CDeadUnits, 'n=' + IntToStr(Length(U)));
    var Ua: TArray<string>:= UnitsOf(LintAll(Fx, Db, Proj, []), CRule);
    FRec.Add('D1 default run reports UDeadUnit (rule ON by default)', Occ(Ua, 'UDeadUnit') = 1, string.Join(',', Ua));
    var Uo: TArray<string>:= UnitsOf(LintAll(Fx, Db, Proj, ['--rule', CRule, '--disable', CRule]), CRule);
    FRec.Add('P1 positive control: --disable silences F1-F3', Length(Uo) = 0, 'n=' + IntToStr(Length(Uo)));
    var Hits: Integer:= 0;
    var All: TArray<TTwinFind>:= LintAll(Fx, Db, Proj, ['--rule', 'unit-not-in-dpr']);
    for var F: TTwinFind in All do
      if (F.Rule = 'unit-not-in-dpr') and F.Msg.Contains('"UShared"') then
        Inc(Hits);
    FRec.Add('O1 unit-not-in-dpr reports UShared (outside the root) once', Hits = 1, 'n=' + IntToStr(Length(All)));
    Hits:= 0;
    All:= LintAll(Fx, Db, Proj, ['--rule', 'unit-not-in-dpr', '--disable', 'unit-not-in-dpr']);
    for var F: TTwinFind in All do
      if F.Msg.Contains('"UShared"') then
        Inc(Hits);
    FRec.Add('P2 positive control: --disable unit-not-in-dpr -> UShared not reported', Hits = 0, 'n=' + IntToStr(Length(All)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V152Proj2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V152Proj2Test.T1V152Proj2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: unit-used-by-no-unit

initialization
  TC4Registry.Add('T1V152Proj2Check', ['C1 catalog row: project-wide, warning, default ON',
    'F1 UDeadUnit fires',
    'F2 UDeadForm (form nobody opens) fires',
    'F3 UDeadFormInit (form + init, unopened) fires',
    'N1 UDiReg (self-registering DI unit) silent',
    'N2 UNamedForm (opened by name) silent',
    'N3 UMain (program code creates the form) silent',
    'N4 UUsed / UShared silent',
    'N5 exactly three findings',
    'D1 default run reports UDeadUnit (rule ON by default)',
    'P1 positive control: --disable silences F1-F3',
    'O1 unit-not-in-dpr reports UShared (outside the root) once',
    'P2 positive control: --disable unit-not-in-dpr -> UShared not reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V152Proj2Test);

end.
