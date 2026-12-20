unit DLT.V171renrefs.InlineConstSymbol;

/// <summary>An inline constant (`const C: Integer = 1;` in a body) has a symbol row: kind const, the routine as
/// parent, the declared type and the value as signature. Its reads bind to it, usages and rename work on it, and the
/// rules about constants do not take it for a compile-time constant.</summary>
/// <remarks>The parent is the routine, as for an inline var: the index has no block symbol, and the block of a
/// same-named pair is decided by position. The modifier `inline` tells readers that the value may be computed at run
/// time. Positive controls: the inline var, a routine's const section, and a loop whose value really is invariant.
/// Category v171renrefs.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The symbol row of an inline constant and its readers.</summary>
  [TestFixture]
  [Category('v171renrefs')]
  TDLV171InlineConstSymbolTest = class
  strict private
    FDir : string;
    FRoot: string;
    FDb  : string;
    FCfg : string;
    FLog : string;
    function Sql(const pQuery: string): string;
    function Verb(const pArgs: TArray<string>): string;
    function Findings(const pRule: string): string;
  public
    /// <summary>Writes the fixture unit to a scratch folder and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The symbol rows declared on a marked line: kind, qualified name, signature, modifiers, parent kind.</summary>
    /// <param name="pMarker">The comment that marks the fixture line.</param>
    /// <param name="pRow">The expected rows.</param>
    [Test]
    [TestCase('typed', 'TYPED|const>InlSym.Use.LTyped>Integer = 3>typed inline>function', '|')]
    [TestCase('untyped literal', 'UNTYPED|const>InlSym.Use.LUntyped>Integer = 4>inline>function', '|')]
    [TestCase('untyped expression', 'EXPR|const>InlSym.Use.LExpr>= FnA + 1>inline>function', '|')]
    [TestCase('generic type', 'GEN|const>InlSym.Use.LGen>TArray<Integer> = [1, 2]>typed inline>function', '|')]
    [TestCase('nested routine', 'INNER|const>InlSym.Use.Deep.LDeep>Integer = 9>inline>procedure', '|')]
    [TestCase('anonymous method', 'LAMBDA|const>InlSym.Use.LInLambda>Integer = 8>inline>function', '|')]
    [TestCase('control inline var', 'VARCTL|local_var>InlSym.Use.LVar>Integer>>function', '|')]
    [TestCase('control section constant', 'SECTION|const>InlSym.Use.CLoc>Integer = 5>>function', '|')]
    procedure SymbolRow(const pMarker, pRow: string);
    /// <summary>A read binds to the constant of its own block, or to the outer name where none covers it.</summary>
    /// <param name="pMarker">The line of the read.</param>
    /// <param name="pName">The name read.</param>
    /// <param name="pDeclMarker">The line of the declaration it must bind to.</param>
    [Test]
    [TestCase('first block', 'READONE,LSame,BLOCKONE')]
    [TestCase('second block', 'READTWO,LSame,BLOCKTWO')]
    [TestCase('after the inline const the inline one', 'READAFTER,CShadow,SHADOW')]
    [TestCase('the inline const over the routine const', 'READLOCIN,CLoc,LOCSHADOW')]
    [TestCase('after that block the routine const', 'SUM,CLoc,SECTION')]
    [TestCase('control routine const at the top', 'READLOCTOP,CLoc,SECTION')]
    [TestCase('control routine const in a nested routine', 'READLOCNESTED,CLoc,SECTION')]
    [TestCase('the initialiser of its own name', 'SHADOW,CShadow,UNITCONST')]
    procedure ReadBinds(const pMarker, pName, pDeclMarker: string);
    /// <summary>A read before the declaration does not bind to the inline constant (it is declined, as for an inline var).</summary>
    [Test] procedure ReadBeforeIsNotBound;
    /// <summary>A member call on a typed inline constant resolves to the type of its own block.</summary>
    /// <param name="pMarker">The line of the call.</param>
    /// <param name="pTarget">The routine it must reach.</param>
    [Test]
    [TestCase('first block', 'CALLONE,InlSym.TOne.Go')]
    [TestCase('second block', 'CALLTWO,InlSym.TTwo.Go')]
    procedure ReceiverIsTyped(const pMarker, pTarget: string);
    /// <summary>query --name finds the constant.</summary>
    [Test] procedure QueryFindsIt;
    /// <summary>usages of the constant counts its read.</summary>
    [Test] procedure UsagesCountsItsRead;
    /// <summary>rename --plan edits the declaration and the read, and refuses nothing.</summary>
    [Test] procedure RenameDecidesIt;
    /// <summary>A string built from a run-time inline constant is not a constant part.</summary>
    [Test] procedure RunTimeValueIsNoConstantPart;
    /// <summary>No rule of lint or lint-all reports an inline constant that is used and shadows nothing.</summary>
    [Test] procedure RulesAreSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.WorkDir,
  DLT.Engine;

const
  CRLF = #13#10;
  UNIT_FILE = 'InlSym.pas';
  ROW_SQL = 'select s.kind || ''>'' || s.qualified_name || ''>'' || coalesce(s.signature, '''') || ''>'' || ' +
    'coalesce(s.modifiers, '''') || ''>'' || p.kind from symbols s join symbols p on p.id = s.parent_id where s.start_line = %d';
  BIND_SQL = 'select cast(s.start_line as text) from refs r join symbols s on s.id = r.symbol_id where r.start_line = %d ' +
    'and r.name_text = ''%s'' and r.kind = ''read''';
  CALL_SQL = 'select s.qualified_name from refs r join call_edges e on e.ref_id = r.id join symbols s on s.id = e.target_symbol_id ' +
    'where r.start_line = %d and r.name_text = ''Go''';
  PART_SQL = 'select part_kind from string_exprs where part_line = %d and part_text = ''LSqlText''';
  SRC =
    'unit InlSym;' + CRLF + 'interface' + CRLF +
    'const' + CRLF + '  CShadow = 1; { UNITCONST }' + CRLF +
    'type' + CRLF +
    '  TOne = class' + CRLF + '    procedure Go;' + CRLF + '  end;' + CRLF +
    '  TTwo = class' + CRLF + '    procedure Go;' + CRLF + '  end;' + CRLF +
    '  TProc = reference to procedure;' + CRLF +
    'function FnA: Integer;' + CRLF + 'function Use(A: TOne; B: TTwo): Integer;' + CRLF +
    'function Build(const AText: string): string;' + CRLF +
    'implementation' + CRLF +
    'procedure TOne.Go;' + CRLF + 'begin' + CRLF + 'end;' + CRLF +
    'procedure TTwo.Go;' + CRLF + 'begin' + CRLF + 'end;' + CRLF +
    'function FnA: Integer;' + CRLF + 'begin' + CRLF + '  Result:= 1;' + CRLF + 'end;' + CRLF +
    'function Build(const AText: string): string;' + CRLF + 'begin' + CRLF +
    '  const LSqlText = AText + ''x'';' + CRLF +
    '  Result:= ''select '' + LSqlText; { PART }' + CRLF + 'end;' + CRLF +
    'function Use(A: TOne; B: TTwo): Integer;' + CRLF +
    'const' + CRLF + '  CLoc = 5; { SECTION }' + CRLF +
    '  procedure Deep;' + CRLF + '  begin' + CRLF +
    '    Writeln(CLoc); { READLOCNESTED }' + CRLF + '    const LDeep = 9; { INNER }' + CRLF + '    Writeln(LDeep);' + CRLF + '  end;' + CRLF +
    'begin' + CRLF +
    '  Result:= CShadow; { READBEFORE }' + CRLF +
    '  Inc(Result, CLoc); { READLOCTOP }' + CRLF +
    '  const LTyped: Integer = 3; { TYPED }' + CRLF +
    '  const LUntyped = 4; { UNTYPED }' + CRLF +
    '  const LExpr = FnA + 1; { EXPR }' + CRLF +
    '  const LGen: TArray<Integer> = [1, 2]; { GEN }' + CRLF +
    '  var LVar: Integer:= 6; { VARCTL }' + CRLF +
    '  const CShadow = CShadow + 1; { SHADOW }' + CRLF +
    '  Result:= Result + CShadow; { READAFTER }' + CRLF +
    '  if LVar > 1 then' + CRLF + '  begin' + CRLF +
    '    const CLoc = 50; { LOCSHADOW }' + CRLF +
    '    Inc(Result, CLoc); { READLOCIN }' + CRLF +
    '  end;' + CRLF +
    '  if LVar > 0 then' + CRLF + '  begin' + CRLF +
    '    const LSame: TOne = A; { BLOCKONE }' + CRLF +
    '    LSame.Go; { CALLONE }' + CRLF +
    '    if LSame <> nil then Inc(Result); { READONE }' + CRLF +
    '  end' + CRLF + '  else' + CRLF + '  begin' + CRLF +
    '    const LSame: TTwo = B; { BLOCKTWO }' + CRLF +
    '    LSame.Go; { CALLTWO }' + CRLF +
    '    if LSame <> nil then Inc(Result); { READTWO }' + CRLF +
    '  end;' + CRLF +
    '  var LProc: TProc:=' + CRLF + '    procedure' + CRLF + '    begin' + CRLF +
    '      const LInLambda = 8; { LAMBDA }' + CRLF + '      Writeln(LInLambda);' + CRLF + '    end;' + CRLF +
    '  LProc();' + CRLF + '  Deep;' + CRLF +
    '  Result:= Result + LTyped + LUntyped + LExpr + LGen[0] + CLoc; { SUM }' + CRLF +
    'end;' + CRLF + 'end.' + CRLF;

function LineOf(const pMarker: string): Integer;
begin
  Result:= 0;
  var LText: TArray<string>:= SRC.Split([CRLF]);
  for var I: Integer:= 0 to High(LText) do
    if LText[I].Contains('{ ' + pMarker + ' }') then Exit(I + 1);
  Assert.Fail('marker ' + pMarker + ' is not in the fixture');
end;

procedure TDLV171InlineConstSymbolTest.SetupFixture;
begin
  FDir := TDLWorkDir.New('v171inlsym');
  FRoot:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(FRoot);
  TFile.WriteAllText(TPath.Combine(FRoot, UNIT_FILE), SRC, TEncoding.ASCII);
  FCfg:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(FCfg, '{}', TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, 'is.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', FRoot, '--db', FDb, '--library-db', 'none'], FDir);
  FLog:= R.StdOut + R.StdErr;
end;

procedure TDLV171InlineConstSymbolTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV171InlineConstSymbolTest.Verb(const pArgs: TArray<string>): string;
begin
  var LArgs: TArray<string>:= pArgs + ['--db', FDb];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  Result:= R.StdOut + R.StdErr;
end;

function TDLV171InlineConstSymbolTest.Sql(const pQuery: string): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(['sql', '--db', FDb, '--query', pQuery, '--json', '--limit', '0'], FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(LRoot is TJSONObject, 'sql gave no JSON: ' + R.StdOut + R.StdErr + FLog);
    var LRows: TJSONArray:= TJSONObject(LRoot).GetValue<TJSONArray>('rows');
    var LText: TArray<string>;
    SetLength(LText, LRows.Count);
    for var I: Integer:= 0 to LRows.Count - 1 do
      LText[I]:= (LRows.Items[I] as TJSONArray).Items[0].Value;
    Result:= string.Join(';', LText);
  finally
    LRoot.Free;
  end;
end;

function TDLV171InlineConstSymbolTest.Findings(const pRule: string): string;
begin
  Result:= TDLEngine.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--rule', pRule, '--quiet', '--config',
    FCfg], FDir).StdOut;
end;

procedure TDLV171InlineConstSymbolTest.SymbolRow(const pMarker, pRow: string);
begin
  Assert.AreEqual(pRow, Sql(Format(ROW_SQL, [LineOf(pMarker)])));
end;

procedure TDLV171InlineConstSymbolTest.ReadBinds(const pMarker, pName, pDeclMarker: string);
begin
  Assert.AreEqual(LineOf(pDeclMarker).ToString, Sql(Format(BIND_SQL, [LineOf(pMarker), pName])));
end;

procedure TDLV171InlineConstSymbolTest.ReadBeforeIsNotBound;
begin
  Assert.AreNotEqual(LineOf('SHADOW').ToString, Sql(Format(BIND_SQL, [LineOf('READBEFORE'), 'CShadow'])));
end;

procedure TDLV171InlineConstSymbolTest.ReceiverIsTyped(const pMarker, pTarget: string);
begin
  Assert.AreEqual(pTarget, Sql(Format(CALL_SQL, [LineOf(pMarker)])));
end;

procedure TDLV171InlineConstSymbolTest.QueryFindsIt;
begin
  Assert.Contains(Verb(['query', '--name', 'LTyped']), 'InlSym.Use.LTyped');
end;

procedure TDLV171InlineConstSymbolTest.UsagesCountsItsRead;
begin
  Assert.Contains(Verb(['usages', '--name', 'InlSym.Use.LVar']), 'reads: 2 ', 'POSITIVE CONTROL: the inline var');
  Assert.Contains(Verb(['usages', '--name', 'InlSym.Use.LTyped']), 'reads: 1 ');
end;

procedure TDLV171InlineConstSymbolTest.RenameDecidesIt;
begin
  var LOut: string:= Verb(['rename', '--kind', 'symbol', '--name', 'InlSym.Use.LTyped', '--to', 'LRenamed', '--plan']);
  Assert.Contains(LOut, Format('L%d:', [LineOf('TYPED')]));
  Assert.Contains(LOut, Format('L%d:', [LineOf('SUM')]));
  Assert.Contains(LOut, 'undecided: 0');
end;

procedure TDLV171InlineConstSymbolTest.RunTimeValueIsNoConstantPart;
begin
  Assert.AreEqual('ident', Sql(Format(PART_SQL, [LineOf('PART')])));
end;

procedure TDLV171InlineConstSymbolTest.RulesAreSilent;
begin
  for var LRule: string in ['unused-public-symbol', 'unused-local', 'write-only-local', 'local-shadows-field', 'duplicate-global-decl', 'unused-global'] do
    Assert.DoesNotContain(Findings(LRule), 'LTyped', LRule);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171InlineConstSymbolTest);

end.