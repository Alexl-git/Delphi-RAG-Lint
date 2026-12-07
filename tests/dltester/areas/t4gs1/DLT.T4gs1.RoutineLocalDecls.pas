unit DLT.T4gs1.RoutineLocalDecls;

/// <summary>Twin of run_routine_local_decls.ps1: routine-local type and const sections are extracted (enum / enum_value / record / field / type / const symbols under the routine, type_use refs, nested routine consts) and a routine-local value binds to its own enum while the unit-level one is neither stolen nor blurred.</summary>
/// <remarks>Same 20 checks as the runner (one test per Check line). The unit under test is fixtures\ul.pas.txt (the runner here-string verbatim; the asserted line numbers refer to it). Indexed with `--library-db none` like the runner. The engine is SPAWNED (DLT.T3s1.Common). Category t4gs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_routine_local_decls.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs1')]
  TDLT4gs1RoutineLocalDeclsTest = class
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
    procedure T1RoutineLocalDeclsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4gs1.Common;

/// <summary>The runner's SymId: the id of the ONE symbol with that qualified name and kind, else 0.</summary>
function SymId(pFx: TC4Fx; const pQName, pKind: string): Int64;
begin
  var Q: TTwinRows:= TT3.Sql(pFx, pFx.Db, 'select id from symbols where qualified_name=''' + pQName + ''' and kind=''' + pKind + '''');  // dl:ok sql-injection-concat@c940 -- REVIEWED 2026-12-06 DTEST4G: query text built from literal fixture names of the runner, no external input
  Result:= (if Q.Count = 1 then StrToInt64Def(Q.Rows[0][0], 0) else 0);
end;

/// <summary>The runner's RefSym: the symbol_id (0 = unbound) of the ONE ref at that line, name and kind, else -1.</summary>
function RefSym(pFx: TC4Fx; pLine: Integer; const pName, pKind: string): Int64;
begin
  var Q: TTwinRows:= TT3.Sql(pFx, pFx.Db, 'select coalesce(symbol_id,0) sid from refs where start_line=' + IntToStr(pLine) + ' and name_text=''' + pName + ''' and kind=''' + pKind + '''');
  Result:= (if Q.Count = 1 then StrToInt64Def(Q.Rows[0][0], 0) else -1);
end;

/// <summary>Number of rows of a query.</summary>
function RowCount(pFx: TC4Fx; const pSql: string): Integer;
begin
  Result:= TT3.Sql(pFx, pFx.Db, pSql).Count;
end;

procedure TDLT4gs1RoutineLocalDeclsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs1local');
  try
    Fx.Put('ul.pas', TT4g.Fix('ul.pas.txt'));
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db, '--library-db', 'none']).ExitCode = 0);
    var UkA: Int64:= SymId(Fx, 'ul.TUnitKind.ukA', 'enum_value');
    FRec.Add('control: ul.TUnitKind.ukA indexed', UkA > 0);
    var N: Int64:= RefSym(Fx, 39, 'ukA', 'read');  // dl:ok large-magic-number@e180 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or timeout copied from the runner
    FRec.Add('control: body read of ukA binds', (N = UkA) and (UkA > 0), Format('sid=%d want=%d', [N, UkA]));
    FRec.Add('enum ul.Run.TLocalKind', SymId(Fx, 'ul.Run.TLocalKind', 'enum') > 0);
    var LkA: Int64:= SymId(Fx, 'ul.Run.TLocalKind.lkA', 'enum_value');
    FRec.Add('enum_value ul.Run.TLocalKind.lkA', LkA > 0);
    N:= RefSym(Fx, 38, 'lkA', 'read');  // dl:ok large-magic-number@e75d -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or timeout copied from the runner
    FRec.Add('body read of lkA binds to the local value', (N = LkA) and (LkA > 0), Format('sid=%d want=%d', [N, LkA]));
    FRec.Add('enum_value ul.Run.TLocalKind.lkB', SymId(Fx, 'ul.Run.TLocalKind.lkB', 'enum_value') > 0);
    FRec.Add('record ul.Run.TLocalRec', SymId(Fx, 'ul.Run.TLocalRec', 'record') > 0);
    FRec.Add('field ul.Run.TLocalRec.K', SymId(Fx, 'ul.Run.TLocalRec.K', 'field') > 0);
    FRec.Add('type ul.Run.TLocalAlias', SymId(Fx, 'ul.Run.TLocalAlias', 'type') > 0);
    var C: Integer:= RowCount(Fx, 'select id from refs where kind=''type_use'' and start_line=19 and name_text=''TLocalKind''');
    FRec.Add('local record field type emits type_use TLocalKind', C = 1, 'got ' + IntToStr(C));
    C:= RowCount(Fx, 'select id from refs where kind=''type_use'' and start_line=21 and name_text=''TBaseThing''');
    FRec.Add('local alias target emits type_use TBaseThing', C = 1, 'got ' + IntToStr(C));
    FRec.Add('const ul.Run.LOCAL_MAX', SymId(Fx, 'ul.Run.LOCAL_MAX', 'const') > 0);
    FRec.Add('const ul.Run.LOCAL_K', SymId(Fx, 'ul.Run.LOCAL_K', 'const') > 0);
    C:= RowCount(Fx, 'select id from refs where kind=''type_use'' and start_line=24 and name_text=''TLocalKind''');
    FRec.Add('typed local const emits type_use TLocalKind', C = 1, 'got ' + IntToStr(C));
    FRec.Add('nested routine const is ul.Run.Inner.LOCAL_MAX', SymId(Fx, 'ul.Run.Inner.LOCAL_MAX', 'const') > 0);
    C:= RowCount(Fx, 'select id from symbols where name=''LOCAL_MAX''');
    FRec.Add('exactly two LOCAL_MAX symbols (outer + nested)', C = 2, 'got ' + IntToStr(C));
    var UkB: Int64:= SymId(Fx, 'ul.TUnitKind.ukB', 'enum_value');
    N:= RefSym(Fx, 50, 'ukB', 'read');
    FRec.Add('read of ukB in Other binds to ul.TUnitKind.ukB', (N = UkB) and (UkB > 0), Format('sid=%d want=%d', [N, UkB]));
    var Q: TTwinRows:= TT3.Sql(Fx, Fx.Db, 'select coalesce(symbol_id,0) sid from refs where start_line=51 and name_text=''ukB''');
    FRec.Add('qualified ul.ukB in Other binds to the unit-level value',
      (Q.Count >= 1) and (StrToInt64Def(Q.Rows[0][0], 0) = UkB), Format('rows=%d', [Q.Count]));
    var LukB: Int64:= SymId(Fx, 'ul.Run.TLocalKind.ukB', 'enum_value');
    N:= RefSym(Fx, 43, 'ukB', 'read');  // dl:ok large-magic-number@ce77 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or timeout copied from the runner
    FRec.Add('read of ukB inside Run binds to the NEARER local value', (N = LukB) and (LukB > 0), Format('sid=%d want=%d', [N, LukB]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs1RoutineLocalDeclsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs1RoutineLocalDeclsTest.T1RoutineLocalDeclsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RoutineLocalDeclsCheck', ['index exits 0',
    'control: ul.TUnitKind.ukA indexed',
    'control: body read of ukA binds',
    'enum ul.Run.TLocalKind',
    'enum_value ul.Run.TLocalKind.lkA',
    'body read of lkA binds to the local value',
    'enum_value ul.Run.TLocalKind.lkB',
    'record ul.Run.TLocalRec',
    'field ul.Run.TLocalRec.K',
    'type ul.Run.TLocalAlias',
    'local record field type emits type_use TLocalKind',
    'local alias target emits type_use TBaseThing',
    'const ul.Run.LOCAL_MAX',
    'const ul.Run.LOCAL_K',
    'typed local const emits type_use TLocalKind',
    'nested routine const is ul.Run.Inner.LOCAL_MAX',
    'exactly two LOCAL_MAX symbols (outer + nested)',
    'read of ukB in Other binds to ul.TUnitKind.ukB',
    'qualified ul.ukB in Other binds to the unit-level value',
    'read of ukB inside Run binds to the NEARER local value']);
  TDUnitX.RegisterTestFixture(TDLT4gs1RoutineLocalDeclsTest);

end.
