unit DLT.V250taintguard26.Rules;

/// <summary>TAINTGUARD26 (2.5): taint-sql-injection drops a value that a whitelist guard checked before the SQL sink. Each
/// check indexes a one-unit project whose CLI argument (ParamStr) reaches `Q.SQL.Text` in ExecSql and counts the
/// taint-sql-injection findings of lint-all. FIX checks are guarded shapes and must report 0; TP checks are the positive
/// controls and must keep reporting 1.</summary>
/// <remarks>A guard is `if not G(X) then Exit | raise | begin .. Exit; end` (or `not (G1(X) and G2(Y))`) where G is a
/// project Boolean function of one parameter whose body only admits letters, digits, `_`, `$`, `.` (a CharInSet loop
/// that exits False, or an anchored TRegEx.IsMatch pattern), on the same value with no assignment between guard and
/// sink (a value read through a local is not followed). Controls: guard on another variable, guard without exit, guard without `not`, a predicate that restricts no
/// character, a predicate whose set admits a quote, an assignment after the guard. The engine is TT3.Exe
/// (DLTESTER_ENGINE_EXE selects it). Category v250taintguard26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check.</summary>
  [TestFixture]
  [Category('v250taintguard26')]
  TDLV250TaintGuard26Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check id.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250TaintGuard26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  CRLF = #13#10;
  EXIT_STMT = 'Exit;';

type
  TCheck = record
    Id: string;
    Guard: string;
    Expr: string;
    Want: Integer;
  end;

{ The fixture: four predicates (two restricting, two not), ExecSql with the guard text pGuard before the sink that splices
  pExpr after FROM, and RunSql passing two CLI arguments. }
function Fixture(const pGuard, pExpr: string): string;
begin
  Result:= 'unit TaintFx;' + CRLF + 'interface' + CRLF + 'procedure RunSql;' + CRLF + 'implementation' + CRLF
    + 'uses System.SysUtils, System.RegularExpressions, FireDAC.Comp.Client;' + CRLF
    + 'function PlainIdent(const AName: string): Boolean;' + CRLF + 'begin' + CRLF + '  Result:= AName <> '''';' + CRLF
    + '  for var LCh: Char in AName do' + CRLF
    + '    if not CharInSet(LCh, [''A''..''Z'', ''0''..''9'', ''_'', ''$'']) then Exit(False);' + CRLF + 'end;' + CRLF
    + 'function IsIdentRx(const AName: string): Boolean;' + CRLF + 'begin' + CRLF
    + '  Result:= TRegEx.IsMatch(AName, ''^[A-Za-z_][A-Za-z0-9_]*$'');' + CRLF + 'end;' + CRLF
    + 'function LooksFine(const AName: string): Boolean;' + CRLF + 'begin' + CRLF + '  Result:= AName <> '''';' + CRLF + 'end;' + CRLF
    + 'function AllowsQuote(const AName: string): Boolean;' + CRLF + 'begin' + CRLF + '  Result:= True;' + CRLF
    + '  for var LCh: Char in AName do' + CRLF
    + '    if not CharInSet(LCh, [''A''..''Z'', '''''''']) then Exit(False);' + CRLF + 'end;' + CRLF
    + 'procedure ExecSql(pTable, pOther: string);' + CRLF + 'var' + CRLF + '  Q: TFDQuery;' + CRLF
    + 'begin' + CRLF + pGuard + CRLF
    + '  Q:= TFDQuery.Create(nil);' + CRLF + '  Q.SQL.Text:= ''SELECT 1 FROM '' + ' + pExpr + ';' + CRLF + 'end;' + CRLF
    + 'procedure RunSql;' + CRLF + 'begin' + CRLF + '  ExecSql(ParamStr(1), ParamStr(2));' + CRLF + 'end;' + CRLF + 'end.' + CRLF;
end;

function Checks: TArray<TCheck>;

  procedure Add(var pList: TArray<TCheck>; const pId, pGuard, pExpr: string; pWant: Integer);
  begin
    var LCheck: TCheck;
    LCheck.Id:= pId;
    LCheck.Guard:= pGuard;
    LCheck.Expr:= pExpr;
    LCheck.Want:= pWant;
    pList:= pList + [LCheck];
  end;

begin
  Result:= nil;
  Add(Result, 'fix g1 if not PlainIdent(pTable) then Exit before the sink: 0', '  if not PlainIdent(pTable) then ' + EXIT_STMT, 'pTable', 0);
  Add(Result, 'fix g2 if not PlainIdent(pTable) then raise: 0',
    '  if not PlainIdent(pTable) then raise Exception.Create(''bad name'');', 'pTable', 0);
  Add(Result, 'fix g3 if not (PlainIdent(pOther) and PlainIdent(pTable)) then begin .. Exit; end: 0',
    '  if not (PlainIdent(pOther) and PlainIdent(pTable)) then' + CRLF + '  begin' + CRLF + '    Q:= nil;' + CRLF + '    Exit;' + CRLF + '  end;',
    'pTable', 0);
  Add(Result, 'fix g4 anchored TRegEx identifier predicate IsIdentRx: 0', '  if not IsIdentRx(pTable) then ' + EXIT_STMT, 'pTable', 0);
  Add(Result, 'fix g5 guarded value through Format(''"%s"'', [pTable]): 0', '  if not PlainIdent(pTable) then ' + EXIT_STMT,
    'Format(''"%s"'', [pTable])', 0);
  Add(Result, 'tp t1 POSITIVE CONTROL: guard on ANOTHER variable (pOther) still fires: 1', '  if not PlainIdent(pOther) then ' + EXIT_STMT,
    'pTable', 1);
  Add(Result, 'tp t2 POSITIVE CONTROL: guard without exit still fires: 1', '  if not PlainIdent(pTable) then Q:= nil;', 'pTable', 1);
  Add(Result, 'tp t3 POSITIVE CONTROL: guard without not (if PlainIdent(X) then Exit) still fires: 1',
    '  if PlainIdent(pTable) then ' + EXIT_STMT, 'pTable', 1);
  Add(Result, 'tp t4 POSITIVE CONTROL: predicate that restricts no character (LooksFine) still fires: 1',
    '  if not LooksFine(pTable) then ' + EXIT_STMT, 'pTable', 1);
  Add(Result, 'tp t5 POSITIVE CONTROL: predicate whose set admits a quote (AllowsQuote) still fires: 1',
    '  if not AllowsQuote(pTable) then ' + EXIT_STMT, 'pTable', 1);
  Add(Result, 'tp t6 POSITIVE CONTROL: pTable re-assigned from pOther after the guard still fires: 1',
    '  if not PlainIdent(pTable) then ' + EXIT_STMT + CRLF + '  pTable:= pOther;', 'pTable', 1);
  Add(Result, 'tp t7 POSITIVE CONTROL: guard joined by or still fires: 1',
    '  if not (PlainIdent(pTable) or PlainIdent(pOther)) then ' + EXIT_STMT, 'pTable', 1);
end;

{ Indexes the fixture in its own folder and counts the taint-sql-injection findings of lint-all; -1 when the engine crashed. }
function TaintHits(pFx: TC4Fx; const pDir: string; const pCheck: TCheck): Integer;
begin
  pFx.Put(pDir + '\TaintFx.pas', Fixture(pCheck.Guard, pCheck.Expr));
  pFx.Put('empty.json', '{}');
  var LDb: string:= pFx.P(pDir + '.sqlite');
  pFx.Index(pFx.P(pDir), LDb);
  var Out1: string:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', LDb, '--rule', 'taint-sql-injection', '--config', pFx.P('empty.json'),
    '--quiet'], pFx.Work).Both;
  { a crashed run reports no finding: count it as a failure, never as a clean 0 }
  Result:= if Out1.Contains('FATAL') then -1 else TRegEx.Matches(Out1, '\[\w+\]\s+taint-sql-injection:').Count;
end;

procedure TDLV250TaintGuard26Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250-taintguard26');
  try
    var LNo: Integer:= 0;
    for var LCheck: TCheck in Checks do
    begin
      Inc(LNo);
      var N: Integer:= TaintHits(Fx, 'g' + IntToStr(LNo), LCheck);
      FRec.Add(LCheck.Id, N = LCheck.Want, 'hits=' + IntToStr(N) + ' want=' + IntToStr(LCheck.Want));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV250TaintGuard26Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV250TaintGuard26Test.V250TaintGuard26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var LIds: TArray<string>:= nil;
  for var LCheck: TCheck in Checks do LIds:= LIds + [LCheck.Id];
  TC4Registry.Add('V250TaintGuard26Check', LIds);
  TDUnitX.RegisterTestFixture(TDLV250TaintGuard26Test);
end.
