unit DLT.Misc.Lexer;

/// <summary>The preprocessor directive lexer through `dump-pp-lex`: directive chunks with their
/// spans and lines, text chunks between them, and the full-reconstruction invariant.</summary>
/// <remarks>Twin of tests\preprocess\run_lexer.ps1 (14 checks -> 14 tests, same expectations).
/// Category misc.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>One lexer chunk line: kind|dir|srcStart|srcEnd|line|value.</summary>
  TLexChunk = record
    Kind: string;
    Dir: string;
    SrcStart: Integer;
    SrcEnd: Integer;
    Line: Integer;
    Value: string;
  end;

  /// <summary>run_lexer.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscLexerTest = class
  strict private
    FWork: string;
    FBytes: TArray<Byte>;
    FChunks: TList<TLexChunk>;
    function Find(const pKind, pDir: string; out pChunk: TLexChunk): Boolean;
    function FindText(pStart, pEnd: Integer): Boolean;
  public
    /// <summary>Runs dump-pp-lex on simple_ifdef.pas and parses the chunk lines.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the chunk list and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The lexer emitted at least one chunk.</summary>
    [Test] procedure EmitsChunks;
    /// <summary>directive dir=ifdef present.</summary>
    [Test] procedure IfdefPresent;
    /// <summary>ifdef args=WIN64.</summary>
    [Test] procedure IfdefArgs;
    /// <summary>ifdef span = [31,45).</summary>
    [Test] procedure IfdefSpan;
    /// <summary>ifdef line = 2 (0-based).</summary>
    [Test] procedure IfdefLine;
    /// <summary>directive dir=else present.</summary>
    [Test] procedure ElsePresent;
    /// <summary>else span = [78,85).</summary>
    [Test] procedure ElseSpan;
    /// <summary>else line = 4.</summary>
    [Test] procedure ElseLine;
    /// <summary>directive dir=endif present.</summary>
    [Test] procedure EndifPresent;
    /// <summary>endif span = [118,126).</summary>
    [Test] procedure EndifSpan;
    /// <summary>endif line = 6.</summary>
    [Test] procedure EndifLine;
    /// <summary>text chunk [45,78) for the Win64 const line.</summary>
    [Test] procedure TextChunkWin64;
    /// <summary>text chunk [85,118) for the Other const line.</summary>
    [Test] procedure TextChunkOther;
    /// <summary>Concatenated chunk spans equal the whole file (no gaps or overlaps).</summary>
    [Test] procedure FullReconstruction;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.Misc,
  DLT.Paths,
  DLT.WorkDir;

function TDLMiscLexerTest.Find(const pKind, pDir: string; out pChunk: TLexChunk): Boolean;
begin
  Result:= False;
  pChunk:= Default(TLexChunk);
  for var C: TLexChunk in FChunks do
    if (C.Kind = pKind) and (C.Dir = pDir) then
    begin
      pChunk:= C;
      Exit(True);
    end;
end;

function TDLMiscLexerTest.FindText(pStart, pEnd: Integer): Boolean;
begin
  Result:= False;
  for var C: TLexChunk in FChunks do
    if (C.Kind = 'text') and (C.SrcStart = pStart) and (C.SrcEnd = pEnd) then
      Exit(True);
end;

procedure TDLMiscLexerTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('lexer');
  FChunks:= TList<TLexChunk>.Create;
  var F: string:= TDLPaths.Repo('tests\preprocess\fixtures\simple_ifdef.pas');
  FBytes:= TMisc.Bytes(F);
  for var Ln: string in TDLEngine.Run(['dump-pp-lex', '--file', F], FWork).StdOut.Split([#10]) do
  begin
    var Row: string:= Ln.TrimRight([#13]);
    if Row = '' then
      Continue;
    var P: TArray<string>:= Row.Split(['|'], 6);  // dl:ok magic-literal@0bdc -- REVIEWED 2026-12-03 DTEST1b: expected value or index of the old runner check, kept literal in the twin
    if Length(P) < 6 then  // dl:ok magic-literal@2de6 -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: the six chunk fields of the dump-pp-lex line format
      Continue;
    var C: TLexChunk;
    C.Kind:= P[0];
    C.Dir:= P[1];
    C.SrcStart:= StrToInt(P[2]);
    C.SrcEnd:= StrToInt(P[3]);
    C.Line:= StrToInt(P[4]);
    C.Value:= P[5];
    FChunks.Add(C);
  end;
end;

procedure TDLMiscLexerTest.TearDownFixture;
begin
  FChunks.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscLexerTest.EmitsChunks;
begin
  Assert.IsTrue(FChunks.Count > 0, 'lexer emitted at least one chunk');
end;

procedure TDLMiscLexerTest.IfdefPresent;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'ifdef', C), 'directive dir=ifdef present');
end;

procedure TDLMiscLexerTest.IfdefArgs;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'ifdef', C) and (C.Value = 'WIN64'), 'ifdef args=WIN64');
end;

procedure TDLMiscLexerTest.IfdefSpan;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'ifdef', C) and (C.SrcStart = 31) and (C.SrcEnd = 45), 'ifdef span = [31,45)');  // dl:ok magic-literal@e31b, large-magic-number@e31b -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: expected byte span of the old runner check
end;

procedure TDLMiscLexerTest.IfdefLine;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'ifdef', C) and (C.Line = 2), 'ifdef line = 2 (0-based)');
end;

procedure TDLMiscLexerTest.ElsePresent;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'else', C), 'directive dir=else present');
end;

procedure TDLMiscLexerTest.ElseSpan;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'else', C) and (C.SrcStart = 78) and (C.SrcEnd = 85), 'else span = [78,85)');  // dl:ok magic-literal@cd52, large-magic-number@cd52 -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: expected byte span of the old runner check
end;

procedure TDLMiscLexerTest.ElseLine;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'else', C) and (C.Line = 4), 'else line = 4 (0-based)');  // dl:ok magic-literal@9244 -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: expected line of the old runner check
end;

procedure TDLMiscLexerTest.EndifPresent;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'endif', C), 'directive dir=endif present');
end;

procedure TDLMiscLexerTest.EndifSpan;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'endif', C) and (C.SrcStart = 118) and (C.SrcEnd = 126), 'endif span = [118,126)');  // dl:ok magic-literal@e956, large-magic-number@e956 -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: expected byte span of the old runner check
end;

procedure TDLMiscLexerTest.EndifLine;
begin
  var C: TLexChunk;
  Assert.IsTrue(Find('directive', 'endif', C) and (C.Line = 6), 'endif line = 6 (0-based)');  // dl:ok magic-literal@a5db -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: expected line of the old runner check
end;

procedure TDLMiscLexerTest.TextChunkWin64;
begin
  Assert.IsTrue(FindText(45, 78), 'text chunk [45,78) for Win64 const line');  // dl:ok magic-literal@6bc2, large-magic-number@6bc2 -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: expected byte span of the old runner check
end;

procedure TDLMiscLexerTest.TextChunkOther;
begin
  Assert.IsTrue(FindText(85, 118), 'text chunk [85,118) for Other const line');  // dl:ok magic-literal@c8db, large-magic-number@c8db -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: expected byte span of the old runner check
end;

procedure TDLMiscLexerTest.FullReconstruction;
begin
  var Recon: TBytes:= nil;
  for var C: TLexChunk in FChunks do
    for var K: Integer:= C.SrcStart to C.SrcEnd - 1 do
      Recon:= Recon + [FBytes[K]];
  Assert.IsTrue(TMisc.SameBytes(Recon, FBytes), 'concatenated spans == whole file (no gaps/overlaps)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscLexerTest);

end.
