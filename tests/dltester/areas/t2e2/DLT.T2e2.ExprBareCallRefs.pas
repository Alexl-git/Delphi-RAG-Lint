unit DLT.T2e2.ExprBareCallRefs;

/// <summary>A bare parameterless call in expression position (if not X, while X, X * 2, (X), case X of) records a ref, find-callers resolves it and the routine is not reported dead; a never-called export is still reported; a local variable in the same shape is recorded as a read, not a call.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (11 Checks -> 11 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_expr_bare_call_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fExprBareCallRefsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>if not X then records a ref.</summary>
    [Test] procedure UnaryOperandRef;
    /// <summary>while X do records a ref.</summary>
    [Test] procedure WhileConditionRef;
    /// <summary>X * 2 records a ref.</summary>
    [Test] procedure BinaryOperandRef;
    /// <summary>if (X) then records a ref.</summary>
    [Test] procedure ParensRef;
    /// <summary>case X of records a ref.</summary>
    [Test] procedure CaseSelectorRef;
    /// <summary>An export nobody calls has no refs.</summary>
    [Test] procedure UncalledExportHasNoRefs;
    /// <summary>A local variable in a condition is recorded.</summary>
    [Test] procedure LocalConditionRecorded;
    /// <summary>A local variable in a condition is not a call site.</summary>
    [Test] procedure LocalConditionNotACall;
    /// <summary>find-callers resolves all five routines.</summary>
    [Test] procedure FindCallersResolvesAll;
    /// <summary>None of the five is reported dead.</summary>
    [Test] procedure NotCalledDead;
    /// <summary>A genuinely uncalled export is still reported.</summary>
    [Test] procedure UncalledStillReported;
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
  DLT.WorkDir;

function RefCount(const pDb, pWhere: string): Integer;
begin
  var Q: TDLSqlResult:= TT2e.Sql(pDb, 'SELECT COUNT(*) AS n FROM refs WHERE ' + pWhere);  // dl:ok sql-injection-concat@8dd3 -- REVIEWED 2026-12-03 DTEST2e-B: SELECT on a scratch test DB; the concatenated part is a fixed identifier or number chosen by this test
  Result:= StrToIntDef(Q.Cell(0, 'n'), -1);
end;

function NameRefs(const pDb, pName: string): Integer;
begin
  Result:= RefCount(pDb, 'name_text LIKE ''' + pName + ''' COLLATE NOCASE');
end;

procedure TDLT2fExprBareCallRefsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('exprref');
  TT2e.Put(TPath.Combine(FWork, 'exprrefs.pas'), '''
    unit exprrefs;
    interface
    function LoopsBackIntoScan: Boolean;
    function KeepGoing: Boolean;
    function ItemLimit: Integer;
    function GuardedByParens: Boolean;
    function SelectorSource: Integer;
    function NeverCalledAtAll: Boolean;
    procedure Outer;
    implementation
    function LoopsBackIntoScan: Boolean;
    begin
      result:= True;
    end;
    function KeepGoing: Boolean;
    begin
      result:= False;
    end;
    function ItemLimit: Integer;
    begin
      result:= 7;
    end;
    function GuardedByParens: Boolean;
    begin
      result:= True;
    end;
    function SelectorSource: Integer;
    begin
      result:= 1;
    end;
    function NeverCalledAtAll: Boolean;
    begin
      result:= False;
    end;
    procedure Outer;
    var
      N     : Integer;
      LLocal: Boolean;
    begin
      LLocal:= False;
      { each of these is the ONLY call site of its routine, and every one of them is
        a bare parameterless call sitting in EXPRESSION position }
      if not LoopsBackIntoScan then
        Writeln('a');
      while KeepGoing do
        Writeln('b');
      N:= ItemLimit * 2;
      if (GuardedByParens) then
        Writeln('c');
      case SelectorSource of
        0: Writeln('d');
      end;
      { a plain local read in the same shape -- must NOT become a call site }
      if not LLocal then
        Writeln(N);
    end;
    end.
    ''');
  var Db: string:= TPath.Combine(FWork, 'expr.sqlite');
  TT2e.Eng(['index', FWork, '--db', Db, '--quiet'], FWork);
  FO.Rec('UnaryOperandRef', NameRefs(Db, 'LoopsBackIntoScan') >= 1, 'refs=' + IntToStr(NameRefs(Db, 'LoopsBackIntoScan')));
  FO.Rec('WhileConditionRef', NameRefs(Db, 'KeepGoing') >= 1, 'refs=' + IntToStr(NameRefs(Db, 'KeepGoing')));
  FO.Rec('BinaryOperandRef', NameRefs(Db, 'ItemLimit') >= 1, 'refs=' + IntToStr(NameRefs(Db, 'ItemLimit')));
  FO.Rec('ParensRef', NameRefs(Db, 'GuardedByParens') >= 1, 'refs=' + IntToStr(NameRefs(Db, 'GuardedByParens')));
  FO.Rec('CaseSelectorRef', NameRefs(Db, 'SelectorSource') >= 1, 'refs=' + IntToStr(NameRefs(Db, 'SelectorSource')));
  FO.Rec('UncalledExportHasNoRefs', NameRefs(Db, 'NeverCalledAtAll') = 0, 'refs=' + IntToStr(NameRefs(Db, 'NeverCalledAtAll')));
  FO.Rec('LocalConditionRecorded', NameRefs(Db, 'LLocal') >= 1, 'refs=' + IntToStr(NameRefs(Db, 'LLocal')));
  FO.Rec('LocalConditionNotACall', RefCount(Db, 'name_text LIKE ''LLocal'' COLLATE NOCASE AND kind = ''call''') = 0, 'call-kind refs on LLocal');
  var Missing: string:= '';
  var Alive: string:= '';
  var Lint: string:= TT2e.Eng(['lint-all', '--db', Db]).Both;
  for var N: string in ['LoopsBackIntoScan', 'KeepGoing', 'ItemLimit', 'GuardedByParens', 'SelectorSource'] do
    begin
      if not TT2e.Eng(['query', 'find-callers', '--name', N, '--db', Db]).StdOut.Contains('exprrefs.pas') then
        Missing:= Missing + N + ' ';
      if Lint.Contains('unused-public-symbol: Exported routine ' + N + ' has no references') then
        Alive:= Alive + N + ' ';
    end;
  FO.Rec('FindCallersResolvesAll', Missing = '', 'find-callers misses: ' + Missing);
  FO.Rec('NotCalledDead', Alive = '', 'reported dead: ' + Alive);
  FO.Rec('UncalledStillReported', Lint.Contains('unused-public-symbol: Exported routine NeverCalledAtAll has no references'), 'else the fix just disabled the rule');
end;

procedure TDLT2fExprBareCallRefsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fExprBareCallRefsTest.UnaryOperandRef;
begin
  FO.Expect('UnaryOperandRef');
end;

procedure TDLT2fExprBareCallRefsTest.WhileConditionRef;
begin
  FO.Expect('WhileConditionRef');
end;

procedure TDLT2fExprBareCallRefsTest.BinaryOperandRef;
begin
  FO.Expect('BinaryOperandRef');
end;

procedure TDLT2fExprBareCallRefsTest.ParensRef;
begin
  FO.Expect('ParensRef');
end;

procedure TDLT2fExprBareCallRefsTest.CaseSelectorRef;
begin
  FO.Expect('CaseSelectorRef');
end;

procedure TDLT2fExprBareCallRefsTest.UncalledExportHasNoRefs;
begin
  FO.Expect('UncalledExportHasNoRefs');
end;

procedure TDLT2fExprBareCallRefsTest.LocalConditionRecorded;
begin
  FO.Expect('LocalConditionRecorded');
end;

procedure TDLT2fExprBareCallRefsTest.LocalConditionNotACall;
begin
  FO.Expect('LocalConditionNotACall');
end;

procedure TDLT2fExprBareCallRefsTest.FindCallersResolvesAll;
begin
  FO.Expect('FindCallersResolvesAll');
end;

procedure TDLT2fExprBareCallRefsTest.NotCalledDead;
begin
  FO.Expect('NotCalledDead');
end;

procedure TDLT2fExprBareCallRefsTest.UncalledStillReported;
begin
  FO.Expect('UncalledStillReported');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fExprBareCallRefsTest);

end.
