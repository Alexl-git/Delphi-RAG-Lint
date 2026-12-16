unit DLT.V169sqlcrash.LargeAnswer;

/// <summary>SQL-CRASH (1.69): the sql verb built its whole answer as ONE Delphi string and died with EIntOverflow
/// once that passed 2^30 characters, with an access violation once it passed 2^31. The answer is now written in blocks (EmitInBlocks), so its size has no
/// limit; its bytes are the ones the one-string answer had.</summary>
/// <remarks>T1 is the real size, made cheap: one wide row (40 cells of 25000 characters) pads every row of the grid,
/// and stdout goes to NUL. T4..T7 test the block writer with a small injected block size. Category v169sqlcrash.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Large answers of the sql verb, and the block writer behind them.</summary>
  [TestFixture]
  [Category('v169sqlcrash')]
  TDLTV169SqlCrashLargeAnswerTest = class
  strict private
    FFx: TC4Fx;
    class function GridQuery(pRows, pCols, pWide: Integer): string;
  public
    /// <summary>Indexes a one-unit project: the verb needs an index to run against.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>T1: a text grid of 1.1 * 10^9 characters (past 2^30) is written, exit 0.</summary>
    [Test] procedure T1GridPastTheStringLimitExitsZero;
    /// <summary>T2: the same grid with 5 rows, to a file: every line is complete (control of T1).</summary>
    [Test] procedure T2SmallGridIsComplete;
    /// <summary>T3: a JSON answer with quotes, line breaks, NULL, a blob, a real and a non-ASCII character is byte
    /// for byte what TJSONObject.Format(2) writes for the same document; so is an answer without rows.</summary>
    [Test] procedure T3JsonIsTheFormattedDocument;
    /// <summary>T4: blocks never exceed the block size and join to the document.</summary>
    [Test] procedure T4BlocksAreBoundedAndComplete;
    /// <summary>T5: a surrogate pair on a block boundary stays in one block.</summary>
    [Test] procedure T5SurrogatePairIsNotSplit;
    /// <summary>T6: a document of several blocks is written to a file whole.</summary>
    [Test] procedure T6FileOfSeveralBlocksIsWhole;
    /// <summary>T7: a source that fails midway raises and leaves no partial file.</summary>
    [Test] procedure T7FailureLeavesNoPartialFile;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.OutputEncoding,
  DLT.Process,
  DLT.T3s1.Common;

const
  WIDE_CELL    = 25000;    { FireDAC refuses a computed text value over 32767 characters }
  WIDE_COLS    = 40;
  BIG_ROWS     = 1100;     { * WIDE_COLS * WIDE_CELL = 1.1e9 characters; 2^30 is 1.074e9 }
  SMALL_ROWS   = 5;
  SMALL_WIDE   = 50;
  GRID_EXTRA   = 3;        { header, rule, footer }
  SMALL_BLOCK  = 8;
  BLOCK_PIECES = 100;
  PIECE_SPREAD = 20;       { piece lengths vary below this }
  FILE_PIECES  = 3;
  JSON_ROWS    = 3;
  BIG_TIMEOUT_MS = 300000;

type
  ESourceFailed = class(Exception);

procedure TDLTV169SqlCrashLargeAnswerTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169sqlcrash');
  FFx.Put('SqlBigU.pas', 'unit SqlBigU;'#13#10#13#10'interface'#13#10#13#10'procedure P;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure P;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10);
  FFx.Put('SqlBig.dpr', 'program SqlBig;'#13#10#13#10'uses'#13#10'  SqlBigU in ''SqlBigU.pas'';'#13#10#13#10 +
    'begin'#13#10'  P;'#13#10'end.'#13#10);
  Assert.AreEqual(0, TT3.Go(FFx, ['index', '--project', FFx.P('SqlBig.dpr'), '--db', FFx.Db]).ExitCode, 'index');
end;

procedure TDLTV169SqlCrashLargeAnswerTest.TearDownFixture;
begin
  FFx.Free;
end;

class function TDLTV169SqlCrashLargeAnswerTest.GridQuery(pRows, pCols, pWide: Integer): string;
begin
  { hex(zeroblob(n)) is 2n characters; only the first row is wide, so the DATA stays small }
  var Cols: TArray<string>:= nil;
  SetLength(Cols, pCols + 1);
  for var I: Integer:= 1 to pCols do
    Cols[I - 1]:= 'CASE WHEN x = 1 THEN hex(zeroblob(' + IntToStr(pWide div 2) + ')) ELSE ''a'' END AS w' + IntToStr(I);
  Cols[pCols]:= 'x AS num';
  Result:= 'WITH RECURSIVE n(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM n WHERE x < ' + IntToStr(pRows) + ') SELECT ' +
    string.Join(', ', Cols) + ' FROM n';
end;

procedure TDLTV169SqlCrashLargeAnswerTest.T1GridPastTheStringLimitExitsZero;
begin
  FFx.Put('big.sql', GridQuery(BIG_ROWS, WIDE_COLS, WIDE_CELL));
  { a batch file, for the redirection to NUL: captured, the answer would be 1.1 GB }
  FFx.Put('big.bat', '@"' + TT3.Exe + '" sql --in "' + FFx.P('big.sql') + '" --db "' + FFx.Db + '" --limit 0 --timeout-ms ' +
    IntToStr(BIG_TIMEOUT_MS) + ' >NUL'#13#10'@exit /b %ERRORLEVEL%'#13#10);
  var R: TDLProcResult:= TDLProcess.Run(FFx.P('big.bat'), [], FFx.Work, BIG_TIMEOUT_MS);
  Assert.AreEqual(0, R.ExitCode, 'exit code; stderr: ' + R.StdErr.Trim);
end;

procedure TDLTV169SqlCrashLargeAnswerTest.T2SmallGridIsComplete;
begin
  var R: TDLProcResult:= TT3.Go(FFx, ['sql', '--query', GridQuery(SMALL_ROWS, 1, SMALL_WIDE), '--db', FFx.Db, '--output', FFx.P('small.txt')]);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Lines: TArray<string>:= FFx.Text('small.txt').TrimRight.Split([sLineBreak]);
  Assert.AreEqual<Integer>(SMALL_ROWS + GRID_EXTRA, Length(Lines), 'lines');
  Assert.AreEqual('w1'.PadRight(SMALL_WIDE) + '  num', Lines[0]);
  Assert.AreEqual(StringOfChar('-', SMALL_WIDE) + '  ---', Lines[1]);
  Assert.AreEqual(StringOfChar('0', SMALL_WIDE) + '  1', Lines[2]);
  Assert.AreEqual('a' + StringOfChar(' ', SMALL_WIDE - 1) + '  5', Lines[SMALL_ROWS + 1]);
  Assert.StartsWith('5 row(s) in ', Lines[SMALL_ROWS + 2]);
end;

procedure TDLTV169SqlCrashLargeAnswerTest.T3JsonIsTheFormattedDocument;

  procedure Check(const pQuery: string; pRows: Integer);
  begin
    FFx.Put('a.sql', pQuery); { a file: the quotes of the query do not survive a command line }
    var R: TDLProcResult:= TT3.Go(FFx, ['sql', '--in', FFx.P('a.sql'), '--db', FFx.Db, '--json', '--output', FFx.P('a.json'), '--output-encoding', 'utf8']);
    Assert.AreEqual(0, R.ExitCode, R.StdErr);
    var Got: string:= TFile.ReadAllText(FFx.P('a.json'), TEncoding.UTF8);
    var Doc: TJSONObject:= TJSONObject.ParseJSONValue(Got) as TJSONObject;
    try
      Assert.IsNotNull(Doc, 'the answer parses');
      Assert.AreEqual<Integer>(pRows, Doc.GetValue<TJSONArray>('rows').Count, 'rows');
      Assert.AreEqual(pRows, Doc.GetValue<Integer>('row_count'), 'row_count');
      Assert.AreEqual(Doc.Format(2), Got);
    finally
      Doc.Free;
    end;
  end;

begin
  Check('SELECT 1 AS a, ''q"\'' || char(13, 10, 9, 233) AS b, NULL AS c, x''0102'' AS d, 1.5 AS e ' +
    'UNION ALL SELECT 2, ''two'', 3, x''03'', 2.5 UNION ALL SELECT 3, '''', NULL, NULL, 0.25', JSON_ROWS);
  Check('SELECT 1 AS a WHERE 0', 0);
end;

procedure TDLTV169SqlCrashLargeAnswerTest.T4BlocksAreBoundedAndComplete;
begin
  var Blocks: Integer:= 0;
  var Longest: Integer:= 0;
  var Joined: string:= '';
  var Expected: string:= '';
  for var I: Integer:= 1 to BLOCK_PIECES do Expected:= Expected + StringOfChar('x', I mod PIECE_SPREAD) + I.ToString;
  EmitInBlocks(procedure(const pEmit: TTextEmit)
    begin
      for var I: Integer:= 1 to BLOCK_PIECES do pEmit(StringOfChar('x', I mod PIECE_SPREAD) + I.ToString);
    end,
    procedure(const pBlock: string)
    begin
      Inc(Blocks);
      if Length(pBlock) > Longest then Longest:= Length(pBlock);
      Joined:= Joined + pBlock;
    end, SMALL_BLOCK);
  Assert.AreEqual(Expected, Joined, 'the blocks join to the document');
  Assert.AreEqual(SMALL_BLOCK, Longest, 'longest block');
  Assert.AreEqual((Length(Expected) + SMALL_BLOCK - 1) div SMALL_BLOCK, Blocks, 'number of blocks');
end;

procedure TDLTV169SqlCrashLargeAnswerTest.T5SurrogatePairIsNotSplit;
const
  PAIR = #$D83D#$DE00;
begin
  var Doc: string:= StringOfChar('x', SMALL_BLOCK - 1) + PAIR + 'tail';
  var Joined: TBytes:= nil;
  var Blocks: Integer:= 0;
  EmitInBlocks(procedure(const pEmit: TTextEmit)
    begin
      pEmit(Doc);
    end,
    procedure(const pBlock: string)
    begin
      Inc(Blocks);
      Joined:= Joined + TEncoding.UTF8.GetBytes(pBlock);
    end, SMALL_BLOCK);
  Assert.AreEqual(2, Blocks, 'the pair sits on a block boundary');
  Assert.AreEqual(Doc, TEncoding.UTF8.GetString(Joined));
end;

procedure TDLTV169SqlCrashLargeAnswerTest.T6FileOfSeveralBlocksIsWhole;
begin
  var Piece: string:= StringOfChar('p', TEXT_BLOCK_CHARS - 1) + #13#10;
  WriteOutputFile(FFx.P('blocks.txt'), procedure(const pEmit: TTextEmit)
    begin
      for var I: Integer:= 1 to FILE_PIECES do pEmit(Piece);
    end);
  Assert.AreEqual(Piece + Piece + Piece, FFx.Text('blocks.txt'));
end;

procedure TDLTV169SqlCrashLargeAnswerTest.T7FailureLeavesNoPartialFile;
begin
  var Path: string:= FFx.P('partial.txt');
  var Seen: Boolean:= False;
  Assert.WillRaise(procedure
    begin
      WriteOutputFile(Path, procedure(const pEmit: TTextEmit)
        begin
          pEmit(StringOfChar('p', TEXT_BLOCK_CHARS));
          { ascii mode runs the source twice; fail while WRITING, when the file exists }
          if not TFile.Exists(Path) then Exit;
          Seen:= True;
          raise ESourceFailed.Create('midway');
        end);
    end, ESourceFailed);
  Assert.IsTrue(Seen, 'the source failed while the file was being written');
  Assert.IsFalse(TFile.Exists(Path), 'the partial file is gone');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169SqlCrashLargeAnswerTest);

end.
