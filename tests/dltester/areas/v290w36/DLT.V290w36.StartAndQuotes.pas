unit DLT.V290w36.StartAndQuotes;

/// <summary>2.9 W3-6: a wait before the index database is open is named and has an end, and an argument can hold a
/// double quote while every path that ends in a backslash is read as before.</summary>
/// <remarks>The wait is made by the test seam DRAGLINT_TEST_START_HANG. The expected lists of the plain cases are what
/// System.ParamStr gives for the same line.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The start of an index run and the reader of the command line.</summary>
  [TestFixture]
  [Category('v290w36')]
  TDLTV290w36StartAndQuotesTest = class
  public
    /// <summary>A start that waits for ever writes what it waits for and ends with exit code 8; no database, no lock file.</summary>
    [Test] procedure EndlessWaitIsNamedAndEnds;
    /// <summary>With no wait nothing is written about waiting, and the next start works after the ended one.</summary>
    [Test] procedure PlainStartSaysNothing;
    /// <summary>A step that takes long but goes on to the next one is not ended.</summary>
    [Test] procedure NoteComesBeforeTheEnd;
    /// <summary>Lines without an escaped quote: the arguments are those of System.ParamStr.</summary>
    [Test] procedure PathsBeforeAQuoteStayAsTheyWere;
    /// <summary>Lines with an escaped quote: read by the rule of CommandLineToArgvW.</summary>
    [Test] procedure EscapedQuotesAreRead;
    /// <summary>query --text with quotes in the phrase finds the literal that holds them.</summary>
    [Test] procedure TheEngineReceivesAQuote;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DRagLint.Core.CmdArgs;

const
  EXIT_STALLED = 8;
  HANG_AT      = 'taking the lock';
  WAITING      = 'waiting for ';
  SEP          = '|';
  CT_UNIT      = '''
    unit Texts;

    interface

    const
      GREETING = 'say "hi there" twice';

    implementation

    end.
    ''';

type
  /// <summary>One command line behind the program and the arguments it means, joined with SEP.</summary>
  TLine = record
    Line: string;
    Args: string;
  end;

const
  PLAIN: array[0..14] of TLine = (
    (Line: 'index "C:\dir\" --db "D:\x y\"'     ; Args: 'index|C:\dir\|--db|D:\x y\'),
    (Line: '"C:\dir\"'                          ; Args: 'C:\dir\'),
    (Line: '"C:\"'                              ; Args: 'C:\'),
    (Line: '"\"'                                ; Args: '\'),
    (Line: '"C:\a\";"D:\b\"'                    ; Args: 'C:\a\;D:\b\'),
    (Line: '"C:\dir\"file.txt'                  ; Args: 'C:\dir\file.txt'),
    (Line: '"C:\dir\"sub\"a b\" --x'            ; Args: 'C:\dir\sub\a b\|--x'),
    (Line: '--db="C:\dir\" "D:\e\"'             ; Args: '--db=C:\dir\|D:\e\'),
    (Line: '"src\" "lib\" "..\" ".\"'           ; Args: 'src\|lib\|..\|.\'),
    (Line: '"\\server\share\" x'                ; Args: '\\server\share\|x'),
    (Line: '"C:\dir\\" --x'                     ; Args: 'C:\dir\\|--x'),
    (Line: '\"Program Files\" x'                ; Args: '\Program Files\|x'),
    (Line: 'a "" b'                             ; Args: 'a|b'),
    (Line: '"C:\dir\""'                         ; Args: 'C:\dir\'),
    (Line: '--group "x y'                       ; Args: '--group|x y'));

  ESCAPED: array[0..9] of TLine = (
    (Line: '--note "a \"b\" c" --x'             ; Args: '--note|a "b" c|--x'),
    (Line: '"\"all\"" z'                        ; Args: '"all"|z'),
    (Line: '"size 5\"" z'                       ; Args: 'size 5"|z'),
    (Line: '"{\"a\":\"b\"}"'                    ; Args: '{"a":"b"}'),
    (Line: '"say \"hi there\" twice" "C:\d\"'   ; Args: 'say "hi there" twice|C:\d\'),
    (Line: '"C:\d\" "say \"x\"" "D:\e f\"'      ; Args: 'C:\d\|say "x"|D:\e f\'),
    (Line: '"in \"C:\my dir\\\" now"'           ; Args: 'in "C:\my dir\" now'),
    (Line: '"see \"x\" in C:\d\\"  y'           ; Args: 'see "x" in C:\d\|y'),
    (Line: '--note="a \"b\" c"'                 ; Args: '--note=a "b" c'),
    (Line: '"where [name]=\"x\" and 1=1"'       ; Args: 'where [name]="x" and 1=1'));

function ArgsOf(const pLine: string; out pEscaped: Boolean): string;
begin
  var All: TArray<string>:= SplitCommandLine('"C:\Program Files\dl\drag-lint.exe" ' + pLine, pEscaped);
  Result:= string.Join(SEP, Copy(All, 1, Length(All)));
end;

function RunWith(const pEnv: TArray<string>; const pArgs: TArray<string>): TDLProcResult;
begin
  for var E: string in pEnv do SetEnvironmentVariable(PChar(E.Split(['='])[0]), PChar(E.Split(['='])[1]));
  try
    Result:= TDLProcess.Run(TT3.Exe, pArgs, '');
  finally
    for var E: string in pEnv do SetEnvironmentVariable(PChar(E.Split(['='])[0]), nil);
  end;
end;

function IndexArgs(pFx: TC4Fx): TArray<string>;
begin
  pFx.Put('src\Texts.pas', CT_UNIT);
  Result:= ['index', pFx.P('src'), '--db', pFx.P('d.sqlite'), '--library-db', 'none'];
end;

procedure TDLTV290w36StartAndQuotesTest.EndlessWaitIsNamedAndEnds;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w36start');
  try
    var R: TDLProcResult:= RunWith(['DRAGLINT_TEST_START_HANG=' + HANG_AT, 'DRAGLINT_TEST_START_NOTE_MS=1000', 'DRAGLINT_TEST_START_LIMIT_MS=4000'],
      IndexArgs(Fx));
    Assert.AreEqual(EXIT_STALLED, R.ExitCode, R.Both);
    Assert.IsTrue(ContainsText(R.StdErr, WAITING) and ContainsText(R.StdErr, 'while ' + HANG_AT), 'the note: ' + R.StdErr);
    Assert.IsTrue(ContainsText(R.StdErr, 'ERROR: index: nothing moved') and ContainsText(R.StdErr, 'exit code 8'), 'the end: ' + R.StdErr);
    Assert.IsFalse(TFile.Exists(Fx.P('d.sqlite')), 'no database');
    Assert.IsFalse(TFile.Exists(Fx.P('d.sqlite.indexing.lock')), 'no lock file');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290w36StartAndQuotesTest.PlainStartSaysNothing;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w36start');
  try
    var Args: TArray<string>:= IndexArgs(Fx);
    var Ended: TDLProcResult:= RunWith(['DRAGLINT_TEST_START_HANG=opening the database', 'DRAGLINT_TEST_START_LIMIT_MS=2000'], Args);
    Assert.AreEqual(EXIT_STALLED, Ended.ExitCode, Ended.Both);
    var R: TDLProcResult:= RunWith([], Args);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(TFile.Exists(Fx.P('d.sqlite')), 'the lock of the ended start is gone');
    Assert.IsFalse(ContainsText(R.Both, 'the run ends after'), R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290w36StartAndQuotesTest.NoteComesBeforeTheEnd;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w36start');
  try
    var R: TDLProcResult:= RunWith(['DRAGLINT_TEST_START_HANG=loading sqlite3.dll', 'DRAGLINT_TEST_START_NOTE_MS=500', 'DRAGLINT_TEST_START_LIMIT_MS=3000'],
      IndexArgs(Fx));
    var Note: Integer:= R.StdErr.IndexOf(WAITING);
    Assert.IsTrue((Note >= 0) and (Note < R.StdErr.IndexOf('nothing moved')), R.Both);
    Assert.IsTrue(ContainsText(R.StdErr, 'loading sqlite3.dll'), R.StdErr);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290w36StartAndQuotesTest.PathsBeforeAQuoteStayAsTheyWere;
var
  IsEsc: Boolean;
begin
  for var L: TLine in PLAIN do
  begin
    Assert.AreEqual(L.Args, ArgsOf(L.Line, IsEsc), False, L.Line);
    Assert.IsFalse(IsEsc, 'read as System.ParamStr reads it: ' + L.Line);
  end;
end;

procedure TDLTV290w36StartAndQuotesTest.EscapedQuotesAreRead;
var
  IsEsc: Boolean;
begin
  for var L: TLine in ESCAPED do
  begin
    Assert.AreEqual(L.Args, ArgsOf(L.Line, IsEsc), False, L.Line);
    Assert.IsTrue(IsEsc, L.Line);
  end;
end;

procedure TDLTV290w36StartAndQuotesTest.TheEngineReceivesAQuote;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w36quote');
  try
    var R: TDLProcResult:= RunWith([], IndexArgs(Fx));
    Assert.AreEqual(0, R.ExitCode, R.Both);
    R:= RunWith([], ['query', '--text', 'say "hi there" twice', '--substring', '--db', Fx.P('d.sqlite'), '--json']);
    Assert.IsTrue(ContainsText(R.StdOut, 'Texts.pas'), R.Both);
    R:= RunWith([], ['query', '--text', 'say "hi you" twice', '--substring', '--db', Fx.P('d.sqlite'), '--json']);
    Assert.IsFalse(ContainsText(R.StdOut, 'Texts.pas'), R.Both);
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290w36StartAndQuotesTest);

end.
