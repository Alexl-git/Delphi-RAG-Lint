unit DLT.T4fs14.NestedRoutineRefs;

/// <summary>Calls made inside a NESTED (local) routine reach the reference index: the call to CalledOnlyFromNested and the call to the nested routine Guard are recorded, an export nobody calls has no refs, find-callers resolves the nested call site, unused-public-symbol does NOT call the nested-called export dead and still reports a genuinely uncalled export.</summary>
/// <remarks>Twin of run_nested_routine_refs.ps1: 6 checks, one test case each, same conditions. The runner counted refs through the engine's sqlite3.dll; the twin uses FireDAC SQLite (DLT.T4fs14.Common TT14Db) on the scratch index. find-callers and lint-all are read from stdout only (the runner discarded stderr) and lint-all runs from the database's folder. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_nested_routine_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14NestedRoutineRefsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1NestedRefsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

const
  IdRef1 = 'a call made INSIDE a nested routine is recorded';
  IdRef2 = 'a call to the nested routine itself is still recorded';
  IdRef3 = 'an export nobody calls has no refs';
  IdFc = 'find-callers resolves the nested call site';
  IdLint1 = 'the nested-called export is NOT called dead';
  IdLint2 = 'a genuinely uncalled export IS still reported';
  Source =
    'unit nestedrefs;'#10#10'interface'#10#10'function CalledOnlyFromNested(const A, B: string): Boolean;'#10'function NeverCalledAtAll(const A: string): Boolean;'#10#10 +
    'procedure Outer(const AText: string);'#10#10'implementation'#10#10'function CalledOnlyFromNested(const A, B: string): Boolean;'#10'begin'#10'  result:= A = B;'#10'end;'#10#10 +
    'function NeverCalledAtAll(const A: string): Boolean;'#10'begin'#10'  result:= A <> '''';'#10'end;'#10#10'procedure Outer(const AText: string);'#10#10 +
    '  function Guard(const AValue: string): Boolean;'#10'  begin'#10'    { the ONLY call site, and it is inside a nested routine }'#10'    result:= CalledOnlyFromNested(AValue, AText);'#10'  end;'#10#10 +
    'begin'#10'  if Guard(AText) then'#10'    Writeln(''same'');'#10'end;'#10#10'end.'#10;

function RefCount(const pDb, pName: string): Integer;
begin
  var Found: Boolean;
  Result:= StrToIntDef(TT14Db.Scalar(pDb, 'SELECT COUNT(*) FROM refs WHERE name_text LIKE ' + TT14Db.Q(pName) + ' COLLATE NOCASE', Found), -1);
end;

procedure TDLT4fs14NestedRoutineRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-nested');
  try
    Fx.Put('nestedrefs.pas', Source);
    var Db: string:= TT4fDb.Guard(Fx.P('nested.sqlite'));
    Fx.Run(['index', Fx.Work, '--db', Db, '--quiet']);
    var Called: Integer:= RefCount(Db, 'CalledOnlyFromNested');
    var Never: Integer:= RefCount(Db, 'NeverCalledAtAll');
    var Guard: Integer:= RefCount(Db, 'Guard');
    FRec.Add(IdRef1, Called >= 1, 'refs=' + IntToStr(Called));
    FRec.Add(IdRef2, Guard >= 1, 'refs=' + IntToStr(Guard));
    FRec.Add(IdRef3, Never = 0, 'refs=' + IntToStr(Never));

    Fx.OutOnly:= True;
    var Fc: TC4Res:= Fx.Run(['query', 'find-callers', '--name', 'CalledOnlyFromNested', '--db', Db]);
    FRec.Add(IdFc, C4Rx(Fc.Out, 'nestedrefs\.pas'), Fc.Out);

    // lint-all drops lint-report-<date>.txt into the caller's cwd: run from the DB's folder (the scratch folder)
    Fx.Cwd:= Fx.Work;
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db]);
    FRec.Add(IdLint1, not C4Rx(Lint.Out, 'unused-public-symbol: Exported routine CalledOnlyFromNested has no references'), Lint.Out);
    FRec.Add(IdLint2, C4Rx(Lint.Out, 'unused-public-symbol: Exported routine NeverCalledAtAll has no references'), 'else the fix just disabled the rule');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14NestedRoutineRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14NestedRoutineRefsTest.T1NestedRefsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NestedRefsCheck', [IdRef1, IdRef2, IdRef3, IdFc, IdLint1, IdLint2]);
  TDUnitX.RegisterTestFixture(TDLT4fs14NestedRoutineRefsTest);

end.
