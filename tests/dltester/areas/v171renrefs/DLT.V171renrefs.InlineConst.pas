unit DLT.V171renrefs.InlineConst;

/// <summary>An inline constant whose whole initialiser is a bare name (`const C: Integer = CPt;`, `const C = FnA;`)
/// stores a `read` ref for that name, as the inline `var` form does, and usages, find-callers and rename see it.</summary>
/// <remarks>The grammar gives the statement its own node, constInline, with the value as a direct child; no arm of the
/// parser read it. Positive controls: the inline var, a section constant and an expression initialiser, which always
/// held a ref. Guard against a double row: an initialiser that is its own node, and the constant's own name, gain
/// nothing. Category v171renrefs.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Refs of an inline constant's initialiser.</summary>
  [TestFixture]
  [Category('v171renrefs')]
  TDLV171InlineConstTest = class
  strict private
    FDir: string;
    FDb : string;
    FLog: string;
    function RowsAt(const pMarker, pName: string): string;
    function Verb(const pArgs: TArray<string>): string;
  public
    /// <summary>Writes the fixture unit to a scratch folder and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Exactly one bound read row per bare-name occurrence.</summary>
    /// <param name="pMarker">The comment that marks the fixture line.</param>
    /// <param name="pName">The name read there.</param>
    /// <param name="pRows">The expected rows: kind and bound symbol, joined by ';'.</param>
    [Test]
    [TestCase('typed constant', 'TYPED,CPt,read>InlRef.CPt')]
    [TestCase('untyped constant', 'UNTYPED,CPt,read>InlRef.CPt')]
    [TestCase('typed function', 'TYPEDFN,FnA,read>InlRef.FnA')]
    [TestCase('untyped function', 'UNTYPEDFN,FnA,read>InlRef.FnA')]
    [TestCase('a comment before the value', 'COMMENTED,CPt,read>InlRef.CPt')]
    [TestCase('in a nested block', 'NESTED,CPt,read>InlRef.CPt')]
    [TestCase('control inline var', 'VARCTL,CPt,read>InlRef.CPt')]
    [TestCase('control inline var function', 'VARFN,FnA,read>InlRef.FnA')]
    [TestCase('control section constant', 'SECTION,CPt,read>InlRef.CPt')]
    [TestCase('control expression', 'EXPR,CPt,read>InlRef.CPt')]
    [TestCase('control array elements', 'ARR,CPt,read>InlRef.CPt;read>InlRef.CPt')]
    [TestCase('control parentheses', 'PAREN,CPt,read>InlRef.CPt')]
    [TestCase('control qualified name', 'QUAL,CPt,member-access>InlRef.CPt')]
    [TestCase('no row for the declared name', 'TYPED,LTyped,')]
    [TestCase('no second row for the type', 'TYPED,Integer,type_use>')]
    procedure InitialiserRows(const pMarker, pName, pRows: string);
    /// <summary>usages CPt counts the inline constants' reads with the control reads.</summary>
    [Test] procedure UsagesSeesIt;
    /// <summary>find-callers FnA lists the inline constants as it lists the inline var.</summary>
    [Test] procedure FindCallersSeesIt;
    /// <summary>rename --plan of CPt leaves no occurrence without a ref.</summary>
    [Test] procedure RenameDecidesIt;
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
  UNIT_FILE = 'InlRef.pas';
  CONTROL_READS = 7;      { SECTION, VARCTL, EXPR, ARR twice, PAREN, QUAL }
  INLINE_CONST_READS = 4; { TYPED, UNTYPED, COMMENTED, NESTED }
  SRC =
    'unit InlRef;' + CRLF + 'interface' + CRLF +
    'const' + CRLF + '  CPt = 3;' + CRLF + '  CSec: Integer = CPt; { SECTION }' + CRLF +
    'function FnA: Integer;' + CRLF + 'function Use: Integer;' + CRLF + 'implementation' + CRLF +
    'function FnA: Integer;' + CRLF + 'begin' + CRLF + '  Result:= 1;' + CRLF + 'end;' + CRLF +
    'function Use: Integer;' + CRLF + 'begin' + CRLF +
    '  const LTyped: Integer = CPt; { TYPED }' + CRLF +
    '  const LUntyped = CPt; { UNTYPED }' + CRLF +
    '  const LTypedFn: Integer = FnA; { TYPEDFN }' + CRLF +
    '  const LUntypedFn = FnA; { UNTYPEDFN }' + CRLF +
    '  const LCommented = (* why *) CPt; { COMMENTED }' + CRLF +
    '  var LVar: Integer:= CPt; { VARCTL }' + CRLF +
    '  var LVarFn:= FnA; { VARFN }' + CRLF +
    '  const LExpr = CPt + 1; { EXPR }' + CRLF +
    '  const LArr: TArray<Integer> = [CPt, CPt]; { ARR }' + CRLF +
    '  const LParen = (CPt); { PAREN }' + CRLF +
    '  const LQual = InlRef.CPt; { QUAL }' + CRLF +
    '  if LVar > 0 then' + CRLF + '  begin' + CRLF +
    '    const LNested = CPt; { NESTED }' + CRLF +
    '    LVar:= LNested;' + CRLF + '  end;' + CRLF +
    '  Result:= LTyped + LUntyped + LTypedFn + LUntypedFn + LCommented + LVar + LVarFn + LExpr + LArr[0] + LParen + LQual;' + CRLF +
    'end;' + CRLF + 'end.' + CRLF;

function LineOf(const pMarker: string): Integer;
begin
  Result:= 0;
  var LText: TArray<string>:= SRC.Split([CRLF]);
  for var I: Integer:= 0 to High(LText) do
    if LText[I].Contains('{ ' + pMarker + ' }') then Exit(I + 1);
  Assert.Fail('marker ' + pMarker + ' is not in the fixture');
end;

procedure TDLV171InlineConstTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v171renrefs');
  var LRoot: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LRoot);
  TFile.WriteAllText(TPath.Combine(LRoot, UNIT_FILE), SRC, TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, 'ir.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', LRoot, '--db', FDb, '--library-db', 'none'], FDir);
  FLog:= R.StdOut + R.StdErr;
end;

procedure TDLV171InlineConstTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV171InlineConstTest.Verb(const pArgs: TArray<string>): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs + ['--db', FDb], FDir);
  Result:= R.StdOut + R.StdErr;
end;

function TDLV171InlineConstTest.RowsAt(const pMarker, pName: string): string;
begin
  var LQuery: string:= Format('select r.kind || ''>'' || coalesce(s.qualified_name, '''') from refs r left join symbols s ' +
    'on s.id = r.symbol_id where r.start_line = %d and r.name_text = ''%s'' order by r.start_col', [LineOf(pMarker), pName]);
  var R: TDLRunResult:= TDLEngine.Run(['sql', '--db', FDb, '--query', LQuery, '--json', '--limit', '0'], FDir);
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

procedure TDLV171InlineConstTest.InitialiserRows(const pMarker, pName, pRows: string);
begin
  Assert.AreEqual(pRows, RowsAt(pMarker, pName));
end;

procedure TDLV171InlineConstTest.UsagesSeesIt;
begin
  var LOut: string:= Verb(['usages', '--name', 'CPt']);
  Assert.Contains(LOut, Format('reads: %d ', [CONTROL_READS + INLINE_CONST_READS]));
end;

procedure TDLV171InlineConstTest.FindCallersSeesIt;
begin
  var LOut: string:= Verb(['query', 'find-callers', '--name', 'FnA']);
  Assert.Contains(LOut, Format('%s:%d', [UNIT_FILE, LineOf('VARFN')]), 'POSITIVE CONTROL: the inline var');
  Assert.Contains(LOut, Format('%s:%d', [UNIT_FILE, LineOf('TYPEDFN')]));
end;

procedure TDLV171InlineConstTest.RenameDecidesIt;
begin
  var LOut: string:= Verb(['rename', '--kind', 'symbol', '--name', 'InlRef.CPt', '--to', 'CPoint', '--plan']);
  Assert.Contains(LOut, Format('L%d:', [LineOf('VARCTL')]), 'POSITIVE CONTROL: the inline var');
  Assert.Contains(LOut, Format('L%d:', [LineOf('TYPED')]));
  Assert.DoesNotContain(LOut, 'no-ref-occurrence');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171InlineConstTest);

end.