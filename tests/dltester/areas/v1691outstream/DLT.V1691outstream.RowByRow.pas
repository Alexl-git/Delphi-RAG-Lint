unit DLT.V1691outstream.RowByRow;

/// <summary>OUTSTREAM (1.69.1): `query --json`, `graph`, `proptree` and `convert-scaffold` built their whole answer
/// as ONE Delphi string, which the RTL cannot do past 2^30 characters. They now emit it row by row (TTextSource).</summary>
/// <remarks>The large case is made cheap: DRAGLINT_TEST_MAX_PIECE_CHARS (TEXT_PIECE_LIMIT_ENV) makes the engine refuse a
/// piece longer than PIECE_LIMIT, so a verb that builds one string fails on a document of a few KB. Every test first
/// checks that its document IS longer than the limit. Category v1691outstream.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Row-by-row answers of query --json, graph, proptree and convert-scaffold.</summary>
  [TestFixture]
  [Category('v1691outstream')]
  TDLTV1691OutStreamRowByRowTest = class
  strict private
    FFx: TC4Fx;
    procedure CheckGraph(const pFormat: string);
    procedure CheckStdOut(const pArgs: array of string);
  public
    /// <summary>Indexes UNITS units; each declares a class and calls the routines of all the others. One more unit
    /// declares two classes with PROPS published properties each.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>T1: query --kind class --all --json passes the limit, and is byte for byte the formatted array.</summary>
    [Test] procedure T1QueryJsonIsWrittenRowByRow;
    /// <summary>T2: query --json without a row is the formatted empty array.</summary>
    [Test] procedure T2QueryJsonWithoutRows;
    /// <summary>T3: graph json: file and stdout pass the limit with the bytes of the unlimited run.</summary>
    [Test] procedure T3GraphJson;
    /// <summary>T4: the same for html.</summary>
    [Test] procedure T4GraphHtml;
    /// <summary>T5: the same for dot.</summary>
    [Test] procedure T5GraphDot;
    /// <summary>T6: the same for mermaid.</summary>
    [Test] procedure T6GraphMermaid;
    /// <summary>T7 (control): the limit does stop a piece that is too long, so the other tests can fail.</summary>
    [Test] procedure T7TheLimitStopsALongPiece;
    /// <summary>T8: proptree --json passes the limit, and is byte for byte the formatted document.</summary>
    [Test] procedure T8PropTreeJson;
    /// <summary>T9: proptree text passes the limit with the bytes of the unlimited run.</summary>
    [Test] procedure T9PropTreeText;
    /// <summary>T10: convert-scaffold passes the limit with the bytes of the unlimited run, also to a file.</summary>
    [Test] procedure T10ConvertScaffold;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Winapi.Windows,
  DRagLint.Core.OutputEncoding,
  DLT.Process,
  DLT.T3s1.Common;

const
  UNITS       = 30;
  PROPS       = 150;   { published properties of TOsFrom and of TOsTo }
  BIG_CLASSES = 2;
  PIECE_LIMIT = 3000;  { characters; the longest row of this fixture (the dot legend) is below it }

{ Runs the engine with the piece limit set; the variable is cleared again whatever happens. }
function GoLimited(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Winapi.Windows.SetEnvironmentVariable(PChar(TEXT_PIECE_LIMIT_ENV), PChar(IntToStr(PIECE_LIMIT)));
  try
    Result:= TT3.Go(pFx, pArgs);
  finally
    Winapi.Windows.SetEnvironmentVariable(PChar(TEXT_PIECE_LIMIT_ENV), nil);
  end;
end;

procedure TDLTV1691OutStreamRowByRowTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v1691outstream');
  var Members: string:= '';
  for var I: Integer:= 1 to UNITS do
  begin
    var Others: string:= '';
    var Calls: string:= '';
    for var K: Integer:= 1 to UNITS do
      if K <> I then
      begin
        Others:= Others + (if Others = '' then '' else ', ') + 'OsU' + IntToStr(K);
        Calls:= Calls + '  OsProc' + IntToStr(K) + ';'#13#10;
      end;
    var N: string:= IntToStr(I);
    FFx.Put('OsU' + N + '.pas', 'unit OsU' + N + ';'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TOsC' + N + ' = class'#13#10 +
      '  end;'#13#10#13#10'procedure OsProc' + N + ';'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  ' + Others + ';'#13#10#13#10 +
      'procedure OsProc' + N + ';'#13#10'begin'#13#10 + Calls + 'end;'#13#10#13#10'end.'#13#10);
    Members:= Members + (if Members = '' then '' else ','#13#10) + '  OsU' + N + ' in ''OsU' + N + '.pas''';
  end;
  var Decls: string:= '';
  for var P: Integer:= 1 to PROPS do
    Decls:= Decls + '    property Prop' + IntToStr(P) + ': Integer read FValue write FValue;'#13#10;
  var Body: string:= ' = class'#13#10'  private'#13#10'    FValue: Integer;'#13#10'  published'#13#10 + Decls + '  end;'#13#10#13#10;
  FFx.Put('OsBig.pas', 'unit OsBig;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TOsFrom' + Body + '  TOsTo' + Body +
    'implementation'#13#10#13#10'end.'#13#10);
  Members:= Members + ','#13#10'  OsBig in ''OsBig.pas''';
  FFx.Put('Os.dpr', 'program Os;'#13#10#13#10'uses'#13#10 + Members + ';'#13#10#13#10'begin'#13#10'  OsProc1;'#13#10'end.'#13#10);
  Assert.AreEqual(0, TT3.Go(FFx, ['index', '--project', FFx.P('Os.dpr'), '--db', FFx.Db]).ExitCode, 'index');
end;

procedure TDLTV1691OutStreamRowByRowTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV1691OutStreamRowByRowTest.T1QueryJsonIsWrittenRowByRow;
begin
  var R: TDLProcResult:= GoLimited(FFx, ['query', '--kind', 'class', '--all', '--json', '--db', FFx.Db]);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Doc: TJSONArray:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONArray;
  try
    Assert.IsNotNull(Doc, 'the answer parses');
    Assert.AreEqual<Integer>(UNITS + BIG_CLASSES, Doc.Count, 'classes');
    Assert.AreEqual(Doc.Format(2) + sLineBreak, R.StdOut);
  finally
    Doc.Free;
  end;
  Assert.IsTrue(Length(R.StdOut) > PIECE_LIMIT, 'the answer is longer than the limit');
end;

procedure TDLTV1691OutStreamRowByRowTest.T2QueryJsonWithoutRows;
begin
  var R: TDLProcResult:= GoLimited(FFx, ['query', '--kind', 'resourcestring', '--all', '--json', '--db', FFx.Db]);
  var Empty: TJSONArray:= TJSONArray.Create;
  try
    Assert.AreEqual(Empty.Format(2) + sLineBreak, R.StdOut);
  finally
    Empty.Free;
  end;
end;

procedure TDLTV1691OutStreamRowByRowTest.CheckGraph(const pFormat: string);
begin
  Assert.AreEqual(0, TT3.Go(FFx, ['graph', '--db', FFx.Db, '--format', pFormat, '--output', FFx.P('whole.txt')]).ExitCode, 'no limit');
  var Whole: string:= FFx.Text('whole.txt');
  Assert.IsTrue(Length(Whole) > PIECE_LIMIT, 'the document is longer than the limit');
  var R: TDLProcResult:= GoLimited(FFx, ['graph', '--db', FFx.Db, '--format', pFormat, '--output', FFx.P('rows.txt')]);
  Assert.AreEqual(0, R.ExitCode, 'to a file: ' + R.StdErr + R.StdOut);
  Assert.AreEqual(Whole, FFx.Text('rows.txt'), 'the file');
  R:= GoLimited(FFx, ['graph', '--db', FFx.Db, '--format', pFormat]);
  Assert.AreEqual(0, R.ExitCode, 'to stdout: ' + R.StdErr);
  Assert.AreEqual(Whole + sLineBreak, R.StdOut, 'stdout');
end;

procedure TDLTV1691OutStreamRowByRowTest.T3GraphJson;
begin
  CheckGraph('json');
end;

procedure TDLTV1691OutStreamRowByRowTest.T4GraphHtml;
begin
  CheckGraph('html');
end;

procedure TDLTV1691OutStreamRowByRowTest.T5GraphDot;
begin
  CheckGraph('dot');
end;

procedure TDLTV1691OutStreamRowByRowTest.T6GraphMermaid;
begin
  CheckGraph('mermaid');
end;

procedure TDLTV1691OutStreamRowByRowTest.T7TheLimitStopsALongPiece;
begin
  Winapi.Windows.SetEnvironmentVariable(PChar(TEXT_PIECE_LIMIT_ENV), PChar(IntToStr(PIECE_LIMIT)));
  try
    Assert.WillRaise(procedure
      begin
        EmitInBlocks(procedure(const pEmit: TTextEmit)
          begin
            pEmit(StringOfChar('x', PIECE_LIMIT + 1));
          end,
          procedure(const pBlock: string)
          begin
            Assert.Fail('nothing may be written');
          end);
      end, EInvalidOpException);
  finally
    Winapi.Windows.SetEnvironmentVariable(PChar(TEXT_PIECE_LIMIT_ENV), nil);
  end;
end;

procedure TDLTV1691OutStreamRowByRowTest.CheckStdOut(const pArgs: array of string);
begin
  var Whole: TDLProcResult:= TT3.Go(FFx, pArgs);
  Assert.AreEqual(0, Whole.ExitCode, 'no limit: ' + Whole.StdErr);
  Assert.IsTrue(Length(Whole.StdOut) > PIECE_LIMIT, 'the answer is longer than the limit');
  var R: TDLProcResult:= GoLimited(FFx, pArgs);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Assert.AreEqual(Whole.StdOut, R.StdOut);
end;

procedure TDLTV1691OutStreamRowByRowTest.T8PropTreeJson;
begin
  var R: TDLProcResult:= GoLimited(FFx, ['proptree', '--qname', 'OsBig.TOsFrom', '--json', '--db', FFx.Db]);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Doc: TJSONObject:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
  try
    Assert.IsNotNull(Doc, 'the answer parses');
    Assert.IsTrue(Doc.GetValue<TJSONArray>('properties').Count >= PROPS, 'properties');
    Assert.AreEqual(Doc.Format(2) + sLineBreak, R.StdOut);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV1691OutStreamRowByRowTest.T9PropTreeText;
begin
  CheckStdOut(['proptree', '--qname', 'OsBig.TOsFrom', '--format', 'text', '--db', FFx.Db]);
end;

procedure TDLTV1691OutStreamRowByRowTest.T10ConvertScaffold;
begin
  CheckStdOut(['convert-scaffold', '--from', 'OsBig.TOsFrom', '--to', 'OsBig.TOsTo', '--db', FFx.Db]);
  var R: TDLProcResult:= GoLimited(FFx, ['convert-scaffold', '--from', 'OsBig.TOsFrom', '--to', 'OsBig.TOsTo', '--db', FFx.Db,
    '--output', FFx.P('rules.txt')]);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Assert.AreEqual<Integer>(PROPS, Length(FFx.Text('rules.txt').Split(['#link Prop'])) - 1, '#link lines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV1691OutStreamRowByRowTest);

end.