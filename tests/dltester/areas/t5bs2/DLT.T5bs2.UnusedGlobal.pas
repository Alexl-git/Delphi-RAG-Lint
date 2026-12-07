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
  cRule = 'unused-global';
  cFile = 'uUnusedGlobal.pas';
  cWant = 8;
  cTriggers: array[0..7] of string = ('TRIGGER-INTF-CONST', 'TRIGGER-INTF-VAR', 'TRIGGER-INTF-TYPE', 'TRIGGER-IMPL-CONST',
    'TRIGGER-IMPL-VAR', 'TRIGGER-IMPL-TYPE', 'TRIGGER-IMPL-RECORD', 'TRIGGER-IMPL-ROUTINE');
  cControls: array[0..12] of string = ('CONTROL-INTF-OTHERUNIT', 'CONTROL-INTF-OWNIMPL', 'CONTROL-INTF-CLASS', 'CONTROL-IMPL-NESTED',
    'CONTROL-IMPL-INIT', 'CONTROL-IMPL-VIATYPED', 'CONTROL-IMPL-READ', 'CONTROL-IMPL-VARREAD',
    'CONTROL-IMPL-RECUSED', 'CONTROL-IMPL-ROUTINE-CALLED', 'CONTROL-IMPL-ROUTINE-ADDR',
    'CONTROL-IMPL-ROUTINE-FORWARD', 'CONTROL-INTF-ROUTINE');
  cSwapUser: array[0..4] of Boolean = (False, False, False, False, True);
  cSwapOld: array[0..4] of string = ('VImplUsed:= CImplNested;', 'VImplUsed:= CImplInit;', '(CBase, 6)', '  ImplRoutineCalled;', 'N:= GIntfOtherUnit;');
  cSwapNew: array[0..4] of string = ('VImplUsed:= 0;', 'VImplUsed:= 0;', '(5, 6)', '  ;', 'N:= 0;');
  cRearmed: array[0..4] of string = ('CONTROL-IMPL-NESTED', 'CONTROL-IMPL-INIT', 'CONTROL-IMPL-VIATYPED', 'CONTROL-INTF-OTHERUNIT', 'CONTROL-IMPL-ROUTINE-CALLED');

procedure TDLT5bs2UnusedGlobalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2unusedglobal');
  try
    var Fixture: string:= TDLPaths.Repo('tests\lint-project\unused-global\' + cFile);
    TT5.CopySrc(Fx, 'tests\lint-project\unused-global', 'src');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));

    var All: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db]);
    FRec.Add('run 1 is not vacuous (lint-all returned findings)', Length(All) > 0, 'total=' + IntToStr(Length(All)));
    var A: TArray<TTwinFind>:= TT5.OfRule(All, cRule);
    FRec.Add('run 1 ON by default: exactly 8 findings', Length(A) = cWant, 'count=' + IntToStr(Length(A)));
    for var T: string in cTriggers do
    begin
      var L: Integer:= TT5.LineOf(Fixture, T);
      FRec.Add(T + ' fires', TT5.CountAt(A, L, cFile) = 1, 'line=' + IntToStr(L));
    end;
    for var C: string in cControls do
    begin
      var L: Integer:= TT5.LineOf(Fixture, C);
      FRec.Add(C + ' stays silent', TT5.CountAt(A, L, cFile) = 0, 'line=' + IntToStr(L));
    end;

    FRec.Add('run 2 --rule: same 8 findings', Length(TT5.OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', cRule]), cRule)) = cWant);
    var R2d: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--disable', cRule]);
    FRec.Add('run 2 --disable: no finding of the rule', Length(TT5.OfRule(R2d, cRule)) = 0, 'total=' + IntToStr(Length(R2d)));

    for var I: Integer:= Low(cSwapOld) to High(cSwapOld) do
    begin
      var Sc: string:= Fx.P(if cSwapUser[I] then 'src\uUnusedGlobalUser.pas' else 'src\' + cFile);
      var T: string:= TFile.ReadAllText(Sc, TEncoding.ASCII);
      FRec.Add('fixture spells ''' + cSwapOld[I] + '''', T.Contains(cSwapOld[I]));
      TFile.WriteAllText(Sc, T.Replace(cSwapOld[I], cSwapNew[I]), TEncoding.ASCII);
    end;
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var C3: TArray<TTwinFind>:= TT5.OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', cRule]), cRule);
    for var C: string in cRearmed do
      FRec.Add('run 3 lone use removed -> ' + C + ' fires', TT5.CountAt(C3, TT5.LineOf(Fixture, C), cFile) = 1);
    FRec.Add('run 3 still-used symbols stay silent', (TT5.CountAt(C3, TT5.LineOf(Fixture, 'CONTROL-IMPL-READ'), cFile) = 0) and (TT5.CountAt(C3, TT5.LineOf(Fixture, 'CONTROL-INTF-OWNIMPL'), cFile) = 0));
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
  for var T: string in cTriggers do
    Result:= Result + [T + ' fires'];
  for var C: string in cControls do
    Result:= Result + [C + ' stays silent'];
  Result:= Result + ['run 2 --rule: same 8 findings', 'run 2 --disable: no finding of the rule'];
  for var S: string in cSwapOld do
    Result:= Result + ['fixture spells ''' + S + ''''];
  for var C: string in cRearmed do
    Result:= Result + ['run 3 lone use removed -> ' + C + ' fires'];
  Result:= Result + ['run 3 still-used symbols stay silent'];
end;

initialization
  TC4Registry.Add('T1UnusedGlobalCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT5bs2UnusedGlobalTest);

end.
