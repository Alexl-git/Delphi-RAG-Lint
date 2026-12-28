unit DLT.V280inbox28.ToolsMenu;

/// <summary>The command line an old IDE makes of --file $EDNAME --word "$CURTOKEN": the console and the engine find the file
/// whatever happened to the quotes, and the console says what it received when they cannot.</summary>
/// <remarks>Category v280inbox28. The console cases read raw command lines, no window opens. Every Control test passes with the
/// plain split as well.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Raw command lines over one unit in a folder with blanks.</summary>
  [TestFixture]
  [Category('v280inbox28')]
  TDLTV280ToolsMenuTest = class
  strict private
    FFx: TC4Fx;
    FUnit: string;
    procedure CheckLine(const pTail: string; const pWord: string = 'TFoo');
  public
    /// <summary>Writes the unit.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: the line as it should be, with and without quotes.</summary>
    [Test] procedure ControlGoodLine;
    /// <summary>Doubled quotes around a path with blanks.</summary>
    [Test] procedure DoubledQuotes;
    /// <summary>A path with blanks and no quotes, also as the last thing on the line.</summary>
    [Test] procedure UnquotedPathWithBlanks;
    /// <summary>One quote too many, before or behind the path.</summary>
    [Test] procedure StrayQuote;
    /// <summary>An empty word, quoted, unquoted at the end, and unquoted before another switch.</summary>
    [Test] procedure EmptyWord;
    /// <summary>A short 8.3 name becomes the name on the disk.</summary>
    [Test] procedure ShortName;
    /// <summary>No open file: nothing is asked for, and the switch behind is not taken for the file.</summary>
    [Test] procedure EmptyFile;
    /// <summary>Control: --file inside the command of --show is not the file of the console.</summary>
    [Test] procedure ControlFileInsideShow;
    /// <summary>A path that is not there: the lines name it, the raw command line and the parameter line; so does the message to
    /// an open window.</summary>
    [Test] procedure UnreadableSaysWhatArrived;
    /// <summary>The engine joins a path that a blank cut into several arguments behind --in.</summary>
    [Test] procedure EngineJoinsTheFile;
    /// <summary>Control: a missing file behind --in is still reported with the name as given.</summary>
    [Test] procedure ControlEngineMissingFile;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  DRagLint.Console.Handover,
  DRagLint.Console.Show;

const
  PROGRAM_PART = '"C:\drag lint\dl-console.exe" ';
  UNIT_TEXT = 'unit uFoo;'#13#10'interface'#13#10'type'#13#10'  TFoo = class'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10;

procedure TDLTV280ToolsMenuTest.Setup;
begin
  FFx := TC4Fx.Create('v280inbox28t');
  FFx.Put('my old project\uFoo.pas', UNIT_TEXT);
  FUnit := FFx.P('my old project\uFoo.pas');
end;

procedure TDLTV280ToolsMenuTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLTV280ToolsMenuTest.CheckLine(const pTail, pWord: string);
begin
  var Request: TDLRequest := RequestOfLine(PROGRAM_PART + pTail);
  Assert.AreEqual(FUnit, Request.FileName, pTail);
  Assert.AreEqual(pWord, Request.Word, pTail);
  Assert.AreEqual('', Request.Received, pTail);
end;

procedure TDLTV280ToolsMenuTest.ControlGoodLine;
begin
  CheckLine('--file "' + FUnit + '" --word "TFoo"');
  FFx.Put('plain\uFoo.pas', UNIT_TEXT);
  var Plain: string := FFx.P('plain\uFoo.pas');
  Assert.AreEqual(Plain, RequestOfLine(PROGRAM_PART + '--file ' + Plain + ' --word "TFoo"').FileName);
end;

procedure TDLTV280ToolsMenuTest.DoubledQuotes;
begin
  CheckLine('--file ""' + FUnit + '"" --word "TFoo"');
  CheckLine('--file ""' + FUnit + '"" --word ""TFoo""');
end;

procedure TDLTV280ToolsMenuTest.UnquotedPathWithBlanks;
begin
  CheckLine('--file ' + FUnit + ' --word "TFoo"');
  CheckLine('--word "TFoo" --file ' + FUnit);
end;

procedure TDLTV280ToolsMenuTest.StrayQuote;
begin
  CheckLine('--file ' + FUnit + '" --word "TFoo"');
  CheckLine('--file "' + FUnit + ' --word "TFoo"');
  CheckLine('--word "TFoo" --file ' + FUnit + '"');
end;

procedure TDLTV280ToolsMenuTest.EmptyWord;
begin
  CheckLine('--file ' + FUnit + ' --word ""', '');
  CheckLine('--file "' + FUnit + '" --word', '');
  CheckLine('--file "' + FUnit + '" --word "', '');
  CheckLine('--word --file "' + FUnit + '"', '');
  Assert.AreEqual('--help', string.Join(' ', Copy(ParamsOf(PROGRAM_PART + '--word --help'), 1)), 'a switch is no word');
end;

procedure TDLTV280ToolsMenuTest.ShortName;
var
  Buffer: array[0..MAX_PATH] of Char;
begin
  var Size: DWORD := GetShortPathName(PChar(FUnit), Buffer, Length(Buffer));
  Assert.IsTrue(Size > 0, 'no short name');
  var Short: string := Buffer;
  Assert.Contains(Short, '~', 'this drive makes no short names');
  CheckLine('--file ' + Short + ' --word "TFoo"');
end;

procedure TDLTV280ToolsMenuTest.EmptyFile;
begin
  for var Tail: string in ['--file  --word "TFoo"', '--file "" --word "TFoo"', '--file "" --word ""', '--file'] do
  begin
    var Request: TDLRequest := RequestOfLine(PROGRAM_PART + Tail);
    Assert.AreEqual('', Request.FileName, Tail);
    Assert.IsFalse(Request.Any, Tail);
  end;
end;

procedure TDLTV280ToolsMenuTest.ControlFileInsideShow;
begin
  var Request: TDLRequest := RequestOfLine(PROGRAM_PART + '--show "outline --file C:\x y.pas --json"');
  Assert.AreEqual('', Request.FileName);
  Assert.AreEqual('outline --file C:\x y.pas --json', Request.Show);
end;

procedure TDLTV280ToolsMenuTest.UnreadableSaysWhatArrived;
begin
  var Line: string := PROGRAM_PART + '--file ""C:\no such\place.pas"" --word "TFoo"';
  var Request: TDLRequest := RequestOfLine(Line);
  Assert.AreEqual('C:\no such\place.pas', Request.FileName);
  var Text: string := string.Join('|', UnreadableFileLines(Request));
  Assert.Contains(Text, 'received: ' + Line);
  Assert.Contains(Text, '--file $EDNAME --line $ROW --column $COL');
  var Wire: string := PackRequest(Request);
  var Data: TCopyDataStruct;
  Data.dwData := HANDOVER_ID;
  Data.cbData := Length(Wire) * SizeOf(Char);
  Data.lpData := PChar(Wire);
  var Arrived: TDLRequest;
  Assert.IsTrue(UnpackRequest(Data, Arrived));
  Assert.AreEqual(Line, Arrived.Received);
end;

procedure TDLTV280ToolsMenuTest.EngineJoinsTheFile;
begin
  var Db: string := FFx.P('a.sqlite');
  FFx.Run(['index', FFx.P('my old project'), '--db', Db, '--library-db', 'none']);
  Assert.Contains(FFx.Run(['outline', '--in', FUnit, '--db', Db]).Out, 'TFoo', 'whole');
  var Cut: TArray<string> := ['outline', '--in'];
  Cut := Cut + FUnit.Split([' ']);
  Cut := Cut + ['--db', Db];
  Assert.Contains(FFx.Run(Cut).Out, 'TFoo', 'cut');
end;

procedure TDLTV280ToolsMenuTest.ControlEngineMissingFile;
begin
  Assert.Contains(FFx.Run(['outline', '--in', FFx.P('no such.pas'), 'more', '--db', FFx.P('a.sqlite')]).Out, FFx.P('no such.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280ToolsMenuTest);

end.