unit DLT.T2j1.Ext;

/// <summary>Twin of run_v156_EXTC1_mustwrites.ps1 (1.56 lane EXT-C1, B5): the must-write facts per routine, read as symbol_facts.must_writes through `sql --json` over tests\fixtures\v156-extc1 (24 routines, each proven case beside an unproven twin).</summary>
/// <remarks>Same expectations as the runner; a missing facts row or a non-exact (case-sensitive) value is red. The engine runs in-process; category t2j1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_EXTC1_mustwrites.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1ExtC1Test = class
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
    procedure J1ExtC1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.TwinKit;

const
  Routines: array[0..47] of string = (
    'Create', 'FA,FObj', 'Always', 'FA,pOut,Result', 'Conditional', 'Result', 'BothBranches', 'FA,Result',
    'EarlyExit', '', 'ExitValue', 'Result', 'RaisePath', 'FA', 'TryExceptBody', '',
    'TryExceptBoth', 'FA', 'Swallow', '', 'TryFinally', 'FA,FB', 'Loops', 'FB',
    'NilWrite', '', 'SelfDot', 'FA', 'Shadow', 'FB', 'WithOpaque', '',
    'Partial', 'pVar', 'Lambda', 'FB', 'CaseNoElse', '', 'CaseElse', 'FA',
    'AfterSwallow', 'FA', 'OldStyle', 'Result', 'FreeOut', 'pOut', 'FreeOutMaybe', '');

procedure TDLT2j1ExtC1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jextc1');
  try
    Fx.CopyFixture('tests\fixtures\v156-extc1');
    var Rc: Integer:= TTwinKit.Eng(Fx, ['index', Fx.Work, '--db', Fx.Db]).ExitCode;
    var Rows: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT s.name AS n, COALESCE(f.must_writes, '''') AS mw FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ORDER BY s.name');
    var Got: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var I: Integer:= 0 to Rows.Count - 1 do
        Got.AddOrSetValue(Rows.Cell(I, 'n'), Rows.Cell(I, 'mw'));
      FRec.Add('VACUITY', (Rc = 0) and (Rows.Count >= 24), 'the fixture was not indexed or has no facts rows (rc ' + IntToStr(Rc) + ', rows ' + IntToStr(Rows.Count) + ')');  // dl:ok magic-literal@35a0 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
      for var K: Integer:= 0 to High(Routines) div 2 do
      begin
        var R: array[0..1] of string;
        R[0]:= Routines[K * 2];
        R[1]:= Routines[K * 2 + 1];
        var Val: string;
        var Has: Boolean:= Got.TryGetValue(R[0], Val);
        if not Has then
          Val:= '<no facts row>';
        FRec.Add(R[0], Has and (Val = R[1]), 'must_writes of ' + R[0] + ' = ''' + R[1] + ''' wanted, got ''' + Val + '''');
      end;
    finally
      Got.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2j1ExtC1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1ExtC1Test.J1ExtC1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= ['VACUITY'];
  for var K: Integer:= 0 to High(Routines) div 2 do
    Ids:= Ids + [Routines[K * 2]];
  TC4Registry.Add('J1ExtC1Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT2j1ExtC1Test);

end.
