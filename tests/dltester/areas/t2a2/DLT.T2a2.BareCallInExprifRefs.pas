unit DLT.T2a2.BareCallInExprifRefs;

/// <summary>A bare parameterless call used as a branch of a statement-level if/else (which the grammar reads as an
/// exprIf) reaches the reference index as exactly one CALL; an if-else condition and expression-position exprIf
/// operands are reads; a local of the same shape is never a call site; find-callers resolves the branches.</summary>
/// <remarks>Twin of tests\autotest\run_bare_call_in_exprif_refs.ps1 (30 checks -> 30 tests, same expectations; the
/// per-routine checks are TestCase rows). Category t2a2.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_bare_call_in_exprif_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2BareCallInExprifRefsTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FRefs: TDictionary<string, Integer>;
    function Cnt(const pName, pKind: string): Integer;
    function Total(const pName: string): Integer;
  public
    /// <summary>Writes the fixture, indexes it and reads the ref rows back.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Refs were read for the fixture.</summary>
    [Test] procedure RefsWereRead;
    /// <summary>CONTROLS (pass on the pre-fix engine): exactly one ref, kind call.</summary>
    /// <param name="pName">Routine name under test (the [TestCase] value).</param>
    [Test]
    [TestCase('ThenOnly', 'ThenOnly')]
    [TestCase('InBlock', 'InBlock')]
    [TestCase('WhileBody', 'WhileBody')]
    [TestCase('ForBody', 'ForBody')]
    [TestCase('ForInBody', 'ForInBody')]
    [TestCase('WithBody', 'WithBody')]
    [TestCase('CaseArm', 'CaseArm')]
    [TestCase('CaseElse', 'CaseElse')]
    [TestCase('RepBody', 'RepBody')]
    [TestCase('CallThen', 'CallThen')]
    procedure ControlIsOneCall(const pName: string);
    /// <summary>DEFECT: a bare call as a branch of a statement-level exprIf is exactly one call.</summary>
    /// <param name="pName">Routine name under test (the [TestCase] value).</param>
    [Test]
    [TestCase('StmtThen', 'StmtThen')]
    [TestCase('StmtElse', 'StmtElse')]
    [TestCase('NestA', 'NestA')]
    [TestCase('NestB', 'NestB')]
    [TestCase('NestC', 'NestC')]
    [TestCase('MixElse', 'MixElse')]
    [TestCase('CallMixElse', 'CallMixElse')]
    [TestCase('ArmThen', 'ArmThen')]
    [TestCase('ArmElse', 'ArmElse')]
    procedure BranchIsOneCall(const pName: string);
    /// <summary>Obj.DotThen in an exprIf branch is a call (3 sites).</summary>
    [Test] procedure DotThenIsThreeCalls;
    /// <summary>SIBLINGS: ifElse condition and expression-position exprIf operands are reads, not calls.</summary>
    /// <param name="pName">Routine name under test (the [TestCase] value).</param>
    [Test]
    [TestCase('CondIfElse', 'CondIfElse')]
    [TestCase('CondExpr', 'CondExpr')]
    [TestCase('ValA', 'ValA')]
    [TestCase('ValB', 'ValB')]
    [TestCase('LLocal', 'LLocal')]
    procedure SiblingIsReadNotCall(const pName: string);
    /// <summary>find-callers resolves the exprIf branches.</summary>
    /// <param name="pName">Routine name under test (the [TestCase] value).</param>
    [Test]
    [TestCase('StmtThen', 'StmtThen')]
    [TestCase('StmtElse', 'StmtElse')]
    [TestCase('NestC', 'NestC')]
    procedure FindCallersResolves(const pName: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir,
  DLT.FX,
  DLT.T2a2;

function TT2a2BareCallInExprifRefsTest.Cnt(const pName, pKind: string): Integer;
begin
  if not FRefs.TryGetValue(LowerCase(pName) + '|' + pKind, Result) then
    Result:= 0;
end;

function TT2a2BareCallInExprifRefsTest.Total(const pName: string): Integer;
begin
  Result:= 0;
  for var P: TPair<string, Integer> in FRefs do
    if P.Key.StartsWith(LowerCase(pName) + '|') then
      Inc(Result, P.Value);
end;

procedure TT2a2BareCallInExprifRefsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2exprif');
  FRefs:= TDictionary<string, Integer>.Create;
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uExprIf.pas'), TT2.Join([
    'unit uExprIf;',
    '',
    'interface',
    '',
    'type',
    '  TObj = class',
    '  public',
    '    procedure DotThen;',
    '  end;',
    '',
    'procedure Run(Obj: TObj; A, B: Integer);',
    '',
    'implementation',
    '',
    'procedure TObj.DotThen;',
    'begin',
    'end;',
    '',
    'procedure StmtThen; begin end;',
    'procedure StmtElse; begin end;',
    'procedure NestA; begin end;',
    'procedure NestB; begin end;',
    'procedure NestC; begin end;',
    'procedure MixElse; begin end;',
    'procedure CallThen(X: Integer); begin end;',
    'procedure CallMixElse; begin end;',
    'procedure ArmThen; begin end;',
    'procedure ArmElse; begin end;',
    'procedure ThenOnly; begin end;',
    'procedure InBlock; begin end;',
    'procedure WhileBody; begin end;',
    'procedure ForBody; begin end;',
    'procedure ForInBody; begin end;',
    'procedure WithBody; begin end;',
    'procedure CaseArm; begin end;',
    'procedure CaseElse; begin end;',
    'procedure RepBody; begin end;',
    'function CondIfElse: Boolean; begin Result:= True; end;',
    'function CondExpr: Boolean; begin Result:= True; end;',
    'function ValA: Integer; begin Result:= 1; end;',
    'function ValB: Integer; begin Result:= 2; end;',
    '',
    'procedure Run(Obj: TObj; A, B: Integer);',
    'var',
    '  N, I: Integer;',
    '  F, G, LLocal: Boolean;',
    '  L: TArray<Integer>;',
    'begin',
    '  F:= A > B;',
    '  G:= not F;',
    '  LLocal:= F;',
    '  L:= [];',
    '  { STATEMENT-position exprIf -- the defect }',
    '  if A = B then',
    '    StmtThen',
    '  else',
    '    StmtElse;',
    '  if F then NestA else if G then NestB else NestC;',
    '  if F then Obj.DotThen else MixElse;',
    '  if F then CallThen(1) else CallMixElse;',
    '  case A of',
    '    1: if F then ArmThen else ArmElse;',
    '  end;',
    '  { siblings: ifElse condition, EXPRESSION-position exprIf }',
    '  if CondIfElse then Obj.DotThen else Obj.DotThen;',
    '  N:= if CondExpr then ValA else ValB;',
    '  { a local in the same shape must NOT become a call site }',
    '  if LLocal then N:= 1 else N:= 2;',
    '  { controls -- already (statement (identifier)) }',
    '  if F then ThenOnly;',
    '  if F then begin InBlock end;',
    '  while F do WhileBody;',
    '  for I:= 1 to 2 do ForBody;',
    '  for I in L do ForInBody;',
    '  with Obj do WithBody;',
    '  case N of',
    '    1: CaseArm;',
    '  else',
    '    CaseElse;',
    '  end;',
    '  repeat RepBody until F;',
    'end;',
    '',
    'end.'
    ]));
  FDb:= TPath.Combine(FWork, 'exprif.sqlite');
  FIndexExit:= TDLEngine.Run(['index', FWork, '--db', FDb], FWork).ExitCode;
  var Res: TDLSqlResult:= TFX.Sql(FDb, FWork, 'select r.name_text as n, r.kind as k, count(*) as c from refs r ' +
    'join files f on f.id = r.file_id where f.path like ''%uExprIf.pas'' group by r.name_text, r.kind');
  for var I: Integer:= 0 to Res.RowCount - 1 do
    FRefs.AddOrSetValue(LowerCase(Res.Cell(I, 'n')) + '|' + Res.Cell(I, 'k'), StrToInt(Res.Cell(I, 'c')));
end;

procedure TT2a2BareCallInExprifRefsTest.TearDownFixture;
begin
  FRefs.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2BareCallInExprifRefsTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TT2a2BareCallInExprifRefsTest.RefsWereRead;
begin
  Assert.IsTrue(Total('thenonly') > 0, 'names=' + IntToStr(FRefs.Count));
end;

procedure TT2a2BareCallInExprifRefsTest.ControlIsOneCall(const pName: string);
begin
  Assert.IsTrue((Cnt(pName, 'call') = 1) and (Total(pName) = 1), pName + ': call=' + IntToStr(Cnt(pName, 'call')) + ' total=' + IntToStr(Total(pName)));
end;

procedure TT2a2BareCallInExprifRefsTest.BranchIsOneCall(const pName: string);
begin
  Assert.IsTrue((Cnt(pName, 'call') = 1) and (Total(pName) = 1), pName + ': call=' + IntToStr(Cnt(pName, 'call')) + ' total=' + IntToStr(Total(pName)));
end;

procedure TT2a2BareCallInExprifRefsTest.DotThenIsThreeCalls;
begin
  Assert.AreEqual(3, Cnt('DotThen', 'call'), 'DotThen call sites');
end;

procedure TT2a2BareCallInExprifRefsTest.SiblingIsReadNotCall(const pName: string);
begin
  Assert.IsTrue((Cnt(pName, 'read') >= 1) and (Cnt(pName, 'call') = 0), pName + ': read=' + IntToStr(Cnt(pName, 'read')) + ' call=' + IntToStr(Cnt(pName, 'call')));
end;

procedure TT2a2BareCallInExprifRefsTest.FindCallersResolves(const pName: string);
begin
  var Out_: string:= TDLEngine.Run(['query', 'find-callers', '--name', pName, '--db', FDb], FWork).StdOut;
  Assert.IsTrue(TT2.Rx(Out_, 'uExprIf\.pas'), Out_);
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BareCallInExprifRefsTest);

end.
