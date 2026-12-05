unit DLT.T2c1.CommentFactsFixture;

/// <summary>The comment_facts rows of tests\fixtures\comment-facts-151\src (every comment kind, directives that
/// are NOT comments, a comment inside generic args, // and { inside string literals, a nested (* { } *), a
/// multi-line string, a trailing ///, a dl:ok marker and a dl:bk bookmark) as the engine STORES them.</summary>
/// <remarks>Twin of tests\autotest\run_comment_facts_fixture.ps1 (F1..F5 -> 5 tests, same expectations):
/// F1 rows equal expected-comment-facts.tsv (compared row by row, in order); F2 text equals
/// Substring(start_offset, end_offset - start_offset) on every row; F3 line / col (1-based UTF-8 bytes
/// from the line start) match the offset; F4 every /// next-declaration anchor names a symbol with a
/// symbol_docs row; F5 no directive row and no row inside a string literal. Fixtures are read from the
/// repo (tests\fixtures\comment-facts-151), copied to scratch, indexed once. Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_comment_facts_fixture.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cCommentFactsFixtureTest = class
  strict private
    FWork: string;
    FRows: TDLSqlResult;
    function Esc(const pText: string): string;
  public
    /// <summary>Copies the fixture, indexes it and reads the comment_facts rows once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>F1. The rows equal expected-comment-facts.tsv.</summary>
    [Test] procedure F1RowsEqualExpected;
    /// <summary>F2. Every row maps back: text equals Substring(start, end - start).</summary>
    [Test] procedure F2RowsMapBackToText;
    /// <summary>F3. line / col (UTF-8 bytes) match the offset.</summary>
    [Test] procedure F3LineAndColumnMatchOffset;
    /// <summary>F4. /// next-declaration anchors carry a symbol_docs row.</summary>
    [Test] procedure F4DocAnchorsHaveDocRows;
    /// <summary>F5. No directive rows, no rows inside string literals.</summary>
    [Test] procedure F5NoDirectiveOrStringRows;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Math,
  DLT.Engine,
  DLT.FX,
  DLT.Paths,
  DLT.WorkDir;

const
  QUERY_TEXT = 'SELECT f.path AS path, c.ordinal, c.start_offset, c.end_offset, c.line, c.col, c.end_line, c.kind, c.text, '
    + 'c.anchor_kind, COALESCE(s.qualified_name, '''') AS anchor, c.anchor_symbol_id AS anchor_id, '
    + '(SELECT COUNT(*) FROM symbol_docs d WHERE d.symbol_id = c.anchor_symbol_id) AS anchor_docs '
    + 'FROM comment_facts c JOIN files f ON f.id = c.file_id LEFT JOIN symbols s ON s.id = c.anchor_symbol_id '
    + 'ORDER BY f.path, c.ordinal';

function TDLT2cCommentFactsFixtureTest.Esc(const pText: string): string;
begin
  Result:= pText.Replace(#13, '\r').Replace(#10, '\n').Replace(#9, '\t');
end;

procedure TDLT2cCommentFactsFixtureTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('cffixture');
  var Dst: string:= TPath.Combine(FWork, 'src');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\comment-facts-151\src'), Dst);
  var Db: string:= TPath.Combine(FWork, 'cf.sqlite');
  TDLEngine.Run(['index', Dst, '--db', Db], FWork);
  FRows:= TFX.Sql(Db, FWork, QUERY_TEXT);
end;

procedure TDLT2cCommentFactsFixtureTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cCommentFactsFixtureTest.F1RowsEqualExpected;
begin
  var Want: TArray<string>:= nil;
  for var L: string in TFile.ReadAllLines(TDLPaths.Repo('tests\fixtures\comment-facts-151\expected-comment-facts.tsv')) do
    if (L <> '') and not L.StartsWith('#') then
      Want:= Want + [L];
  var Actual: TArray<string>:= nil;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    Actual:= Actual + [TPath.GetFileName(FRows.Cell(I, 'path')) + #9 + FRows.Cell(I, 'ordinal') + #9 + FRows.Cell(I, 'line') + #9
      + FRows.Cell(I, 'col') + #9 + FRows.Cell(I, 'end_line') + #9 + FRows.Cell(I, 'kind') + #9 + FRows.Cell(I, 'anchor_kind') + #9
      + FRows.Cell(I, 'anchor') + #9 + Esc(FRows.Cell(I, 'text'))];
  Assert.IsTrue(FRows.RowCount > 0, 'comment_facts has rows');
  Assert.AreEqual(Length(Want), Length(Actual), 'row count (expected vs actual)');
  for var I: Integer:= 0 to High(Want) do
    Assert.AreEqual(Want[I], Actual[I], 'row ' + IntToStr(I));
end;

procedure TDLT2cCommentFactsFixtureTest.F2RowsMapBackToText;
begin
  Assert.IsTrue(FRows.RowCount > 0, 'comment_facts has rows');
  for var I: Integer:= 0 to FRows.RowCount - 1 do
  begin
    var T: string:= TFile.ReadAllText(FRows.Cell(I, 'path'), TEncoding.UTF8);
    var S: Integer:= StrToInt(FRows.Cell(I, 'start_offset'));
    var E: Integer:= StrToInt(FRows.Cell(I, 'end_offset'));
    Assert.IsTrue(InRange(E, S, Length(T)), Format('row %s offsets [%d,%d) inside the file', [FRows.Cell(I, 'ordinal'), S, E]));
    Assert.AreEqual(FRows.Cell(I, 'text'), T.Substring(S, E - S), Format('row %s [%d,%d) text', [FRows.Cell(I, 'ordinal'), S, E]));
  end;
end;

procedure TDLT2cCommentFactsFixtureTest.F3LineAndColumnMatchOffset;
begin
  Assert.IsTrue(FRows.RowCount > 0, 'comment_facts has rows');
  for var I: Integer:= 0 to FRows.RowCount - 1 do
  begin
    var T: string:= TFile.ReadAllText(FRows.Cell(I, 'path'), TEncoding.UTF8);
    var S: Integer:= StrToInt(FRows.Cell(I, 'start_offset'));
    var Line: Integer:= 1;
    var LineStart: Integer:= 0;
    var P: Integer:= 0;
    while P < S do
    begin
      if T.Chars[P] = #13 then
      begin
        Inc(Line);
        if (P + 1 < Length(T)) and (T.Chars[P + 1] = #10) then
          Inc(P);
        LineStart:= P + 1;
      end
      else if T.Chars[P] = #10 then
      begin
        Inc(Line);
        LineStart:= P + 1;
      end;
      Inc(P);
    end;
    var Col: Integer:= 1 + TEncoding.UTF8.GetByteCount(T.Substring(LineStart, S - LineStart));
    Assert.AreEqual(Line, StrToInt(FRows.Cell(I, 'line')), 'row ' + FRows.Cell(I, 'ordinal') + ' line');
    Assert.AreEqual(Col, StrToInt(FRows.Cell(I, 'col')), 'row ' + FRows.Cell(I, 'ordinal') + ' col');
  end;
end;

procedure TDLT2cCommentFactsFixtureTest.F4DocAnchorsHaveDocRows;
begin
  var DocRows: Integer:= 0;
  var Undoc: Integer:= 0;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if (FRows.Cell(I, 'kind') = '///') and (FRows.Cell(I, 'anchor_kind') = 'next-declaration') then
    begin
      Inc(DocRows);
      if StrToInt(FRows.Cell(I, 'anchor_docs')) < 1 then
        Inc(Undoc);
    end;
  Assert.IsTrue(DocRows >= 2, Format('at least 2 /// next-declaration rows (%d)', [DocRows]));
  Assert.AreEqual(0, Undoc, '/// next-declaration rows without a symbol_docs row');
end;

procedure TDLT2cCommentFactsFixtureTest.F5NoDirectiveOrStringRows;
begin
  Assert.IsTrue(FRows.RowCount > 0, 'comment_facts has rows');
  var Dir: Integer:= 0;
  var InStr: Integer:= 0;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
  begin
    var T: string:= FRows.Cell(I, 'text');
    if T.StartsWith('{$') or T.StartsWith('(*$') then
      Inc(Dir);
    if T.Contains('example.com') or T.Contains('still a string') or T.Contains('multi // line') then
      Inc(InStr);
  end;
  Assert.AreEqual(0, Dir, 'directive rows');
  Assert.AreEqual(0, InStr, 'rows inside string literals');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cCommentFactsFixtureTest);

end.
