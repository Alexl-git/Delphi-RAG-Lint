unit DLT.T5bs2.LhTypes;

/// <summary>Twin of run_lh_types.ps1: exception-escapes-thread, network-client-without-timeout and wait-while-holding-lock with the full index (exactly the TRIGGER lines), with ref_types dropped from a copy of the index and with no index (the last two answer as the old logic).</summary>
/// <remarks>All 13 Checks of the runner, one test each. The ref_types-dropped arm copies the index DB and drops the table through TT5.Exec (FireDAC, a writable handle; the engine sql verb is read-only). The engine is SPAWNED (TT3.Go). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lh_types.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2LhTypesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the twinned arms once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LhTypesCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T5bs1.Common,
  DLT.T5bs2.Common;

const
  CTL = 'the control DB really has no ref_types';

type
  TLhCase = record
    Rule: string;
    Tag: string;
    Today: TArray<string>;
  end;

function Markers(const pFile: string; const pPrefixes: array of string): TArray<Integer>;
begin
  Result:= nil;
  for var S: string in pPrefixes do
    Result:= Result + TT5.MarkerLines(pFile, '// ' + S);
  Result:= TT5.Sorted(Result);
end;

function LhCase(const pRule, pTag: string; const pToday: TArray<string>): TLhCase;
begin
  Result.Rule:= pRule;
  Result.Tag:= pTag;
  Result.Today:= pToday;
end;

procedure TDLT5bs2LhTypesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2lhtypes');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\lh-types', 'src');
    var Use: string:= Fx.P('src\uLhUse.pas');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Fx.Db, Old, True);
    DLT.T5bs1.Common.TT5.Exec(Old, 'DROP TABLE ref_types');
    FRec.Add(CTL, TT3.Sql(Fx, Old, 'SELECT name FROM sqlite_master WHERE name = ''ref_types''').Count = 0);
    var Cases: TArray<TLhCase>:= [
      LhCase('exception-escapes-thread', 'THREAD', ['CONTROL-LH-THREAD']),
      LhCase('network-client-without-timeout', 'NET', []),
      LhCase('wait-while-holding-lock', 'LOCK', ['TRIGGER-LH-LOCK', 'CONTROL-LH-LOCK'])];
    for var C: TLhCase in Cases do
    begin
      var R: string:= C.Rule;
      var Want: TArray<Integer>:= Markers(Use, ['TRIGGER-LH-' + C.Tag]);
      FRec.Add(R + ' has a trigger and a control in the fixture', (Length(Want) > 0) and (Length(Markers(Use, ['CONTROL-LH-' + C.Tag])) > 0));
      var Full: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', R]), R, '*uLhUse*');
      FRec.Add(R + ' with the index fires exactly on the TRIGGER lines', TT5.Show(Full) = TT5.Show(Want), 'got [' + TT5.Show(Full) + '] want [' + TT5.Show(Want) + ']');
      var WantToday: TArray<Integer>:= Markers(Use, C.Today);
      var NoTbl: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', Old, '--rule', R]), R, '*uLhUse*');
      FRec.Add(R + ' with ref_types dropped answers as today', TT5.Show(NoTbl) = TT5.Show(WantToday), 'got [' + TT5.Show(NoTbl) + '] want [' + TT5.Show(WantToday) + ']');
      var NoIdx: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint', Use, '--rule', R]), R, '*uLhUse*');
      FRec.Add(R + ' with no index answers as today', TT5.Show(NoIdx) = TT5.Show(WantToday), 'got [' + TT5.Show(NoIdx) + '] want [' + TT5.Show(WantToday) + ']');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2LhTypesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2LhTypesTest.T1LhTypesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LhTypesCheck', [CTL,
    'exception-escapes-thread has a trigger and a control in the fixture', 'exception-escapes-thread with the index fires exactly on the TRIGGER lines', 'exception-escapes-thread with ref_types dropped answers as today', 'exception-escapes-thread with no index answers as today',
    'network-client-without-timeout has a trigger and a control in the fixture', 'network-client-without-timeout with the index fires exactly on the TRIGGER lines', 'network-client-without-timeout with ref_types dropped answers as today', 'network-client-without-timeout with no index answers as today',
    'wait-while-holding-lock has a trigger and a control in the fixture', 'wait-while-holding-lock with the index fires exactly on the TRIGGER lines', 'wait-while-holding-lock with ref_types dropped answers as today', 'wait-while-holding-lock with no index answers as today']);
  TDUnitX.RegisterTestFixture(TDLT5bs2LhTypesTest);

end.
