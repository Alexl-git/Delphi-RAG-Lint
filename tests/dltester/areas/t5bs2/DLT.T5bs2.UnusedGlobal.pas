unit DLT.T5bs2.UnusedGlobal;

/// <summary>Twin of run_unused_global.ps1: the unused-global project rule fires on exactly the TRIGGER lines (ON by default), every CONTROL stays silent, --rule / --disable work, and removing each lone use makes its symbol fire.</summary>
/// <remarks>One test per Check of the runner. Marker lines are read from the repo fixture (as the runner's LineOf does). The engine is SPAWNED (TT3.Go). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_global.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2UnusedGlobalTest = class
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
    procedure T1UnusedGlobalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

const
  CRule = 'unused-global';
  CFile = 'uUnusedGlobal.pas';
  CWant = 8;
  CTriggers: array[0..7] of string = ('TRIGGER-INTF-CONST', 'TRIGGER-INTF-VAR', 'TRIGGER-INTF-TYPE', 'TRIGGER-IMPL-CONST',
    'TRIGGER-IMPL-VAR', 'TRIGGER-IMPL-TYPE', 'TRIGGER-IMPL-RECORD', 'TRIGGER-IMPL-ROUTINE');
  CControls: array[0..12] of string = ('CONTROL-INTF-OTHERUNIT', 'CONTROL-INTF-OWNIMPL', 'CONTROL-INTF-CLASS', 'CONTROL-IMPL-NESTED',
    'CONTROL-IMPL-INIT', 'CONTROL-IMPL-VIATYPED', 'CONTROL-IMPL-READ', 'CONTROL-IMPL-VARREAD',
    'CONTROL-IMPL-RECUSED', 'CONTROL-IMPL-ROUTINE-CALLED', 'CONTROL-IMPL-ROUTINE-ADDR',
    'CONTROL-IMPL-ROUTINE-FORWARD', 'CONTROL-INTF-ROUTINE');
  CSwapUser: array[0..4] of Boolean = (False, False, False, False, True);
  CSwapOld: array[0..4] of string = ('VImplUsed:= CImplNested;', 'VImplUsed:= CImplInit;', '(CBase, 6)', '  ImplRoutineCalled;', 'N:= GIntfOtherUnit;');
  CSwapNew: array[0..4] of string = ('VImplUsed:= 0;', 'VImplUsed:= 0;', '(5, 6)', '  ;', 'N:= 0;');
  CRearmed: array[0..4] of string = ('CONTROL-IMPL-NESTED', 'CONTROL-IMPL-INIT', 'CONTROL-IMPL-VIATYPED', 'CONTROL-INTF-OTHERUNIT', 'CONTROL-IMPL-ROUTINE-CALLED');

procedure TDLT5bs2UnusedGlobalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2unusedglobal');
  try
    { the names stand in the interface part (2.18) }
    Fx.Put('drag-lint-lint.json', '{"params":{"unused-global":{"sections":"all"}}}');
    var Fixture: string:= TDLPaths.Repo('tests\lint-project\unused-global\' + CFile);
    TT5.CopySrc(Fx, 'tests\lint-project\unused-global', 'src');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));  // dl:ok duplicate-code@038f -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins

    var All: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db]);
    FRec.Add('run 1 is not vacuous (lint-all returned findings)', Length(All) > 0, 'total=' + IntToStr(Length(All)));
    var A: TArray<TTwinFind>:= TT5.OfRule(All, CRule);
    FRec.Add('run 1 ON by default: exactly 8 findings', Length(A) = CWant, 'count=' + IntToStr(Length(A)));
    for var T: string in CTriggers do
    begin
      var L: Integer:= TT5.LineOf(Fixture, T);
      FRec.Add(T + ' fires', TT5.CountAt(A, L, CFile) = 1, 'line=' + IntToStr(L));
    end;
    for var C: string in CControls do
    begin
      var L: Integer:= TT5.LineOf(Fixture, C);
      FRec.Add(C + ' stays silent', TT5.CountAt(A, L, CFile) = 0, 'line=' + IntToStr(L));
    end;

    FRec.Add('run 2 --rule: same 8 findings', Length(TT5.OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', CRule]), CRule)) = CWant);  // dl:ok duplicate-code@35b7 -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
    var R2d: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--disable', CRule]);
    FRec.Add('run 2 --disable: no finding of the rule', Length(TT5.OfRule(R2d, CRule)) = 0, 'total=' + IntToStr(Length(R2d)));

    for var I: Integer:= Low(CSwapOld) to High(CSwapOld) do
    begin
      var Sc: string:= Fx.P(if CSwapUser[I] then 'src\uUnusedGlobalUser.pas' else 'src\' + CFile);
      var T: string:= TFile.ReadAllText(Sc, TEncoding.ASCII);
      FRec.Add('fixture spells ''' + CSwapOld[I] + '''', T.Contains(CSwapOld[I]));
      TFile.WriteAllText(Sc, T.Replace(CSwapOld[I], CSwapNew[I]), TEncoding.ASCII);
    end;
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var C3: TArray<TTwinFind>:= TT5.OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', CRule]), CRule);
    for var C: string in CRearmed do
      FRec.Add('run 3 lone use removed -> ' + C + ' fires', TT5.CountAt(C3, TT5.LineOf(Fixture, C), CFile) = 1);
    FRec.Add('run 3 still-used symbols stay silent', (TT5.CountAt(C3, TT5.LineOf(Fixture, 'CONTROL-IMPL-READ'), CFile) = 0) and (TT5.CountAt(C3, TT5.LineOf(Fixture, 'CONTROL-INTF-OWNIMPL'), CFile) = 0));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2UnusedGlobalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2UnusedGlobalTest.T1UnusedGlobalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['index exits 0', 'run 1 is not vacuous (lint-all returned findings)', 'run 1 ON by default: exactly 8 findings'];
  for var T: string in CTriggers do
    Result:= Result + [T + ' fires'];
  for var C: string in CControls do
    Result:= Result + [C + ' stays silent'];
  Result:= Result + ['run 2 --rule: same 8 findings', 'run 2 --disable: no finding of the rule'];
  for var S: string in CSwapOld do
    Result:= Result + ['fixture spells ''' + S + ''''];
  for var C: string in CRearmed do
    Result:= Result + ['run 3 lone use removed -> ' + C + ' fires'];
  Result:= Result + ['run 3 still-used symbols stay silent'];
end;

initialization
  TC4Registry.Add('T1UnusedGlobalCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT5bs2UnusedGlobalTest);

end.
