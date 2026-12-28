unit DLT.V311chart.Messages;

/// <summary>What `ask` says when an index is missing, the index beside a project, and that no text names a place only the makers have.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartMessagesTest = class
  strict private
    FFx: TTripFx;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`--project` takes the index beside the project, `--in` the one beside the project of a unit; the manifest names neither.</summary>
    [Test] procedure TheIndexBesideTheProjectIsTaken;
    /// <summary>Without an index the text gives the command that builds it.</summary>
    [Test] procedure WithoutAnIndexTheCommandIsNamed;
    /// <summary>A question that needs a server index names the options and a file of the user, not a folder of the makers.</summary>
    [Test] procedure AMissingPairNamesAPlaceOfTheUser;
    /// <summary>No text of the program sends the reader to a file that only the source tree has.</summary>
    [Test] procedure NoTextNamesAFileOfTheSourceTree;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

procedure TDLV311chartMessagesTest.SetupFixture;
begin
  FFx:= TTripFx.Make('v311msg');
end;

procedure TDLV311chartMessagesTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV311chartMessagesTest.TheIndexBesideTheProjectIsTaken;
begin
  TDirectory.CreateDirectory(FFx.At('one\_D-RAG'));
  var Beside: string:= FFx.At('one\_D-RAG\OrderBook.sqlite');
  TFile.Copy(FFx.At('one.sqlite'), Beside, True);
  try
    var T: string:= FFx.Run(['ask', 'who-calls', '--target', 'SaveParts', '--project', FFx.At('one\OrderBook.dpr'), '--plain', '--out-root', FFx.At('out')]);
    Assert.Contains(T, 'INDEX ' + Beside);
    Assert.Contains(T, 'TfrmParts.PartsAfterPost @uParts.pas:');
    T:= FFx.Run(['ask', 'round-trip', '--target', 'frmParts.edtPart', '--in', FFx.At('one\uParts.pas'), '--plain', '--out-root', FFx.At('out')]);
    Assert.Contains(T, 'INDEX ' + Beside);
    Assert.Contains(T, 'note -- one index:');
  finally
    TFile.Delete(Beside);
  end;
end;

procedure TDLV311chartMessagesTest.WithoutAnIndexTheCommandIsNamed;
begin
  var Project: string:= FFx.At('cs\client\OrderClient.dpr');
  var T: string:= FFx.Run(['ask', 'who-calls', '--target', 'LoadTable', '--project', Project, '--plain'], 2);
  Assert.Contains(T, 'build it: drag-lint index --project "' + Project + '" --db "' + FFx.At('cs\client\_D-RAG\OrderClient.sqlite') + '"');
end;

procedure TDLV311chartMessagesTest.AMissingPairNamesAPlaceOfTheUser;
begin
  var T: string:= FFx.Run(['ask', 'lands-where', '--target', 'frmOrders.edtStreet', '--db', FFx.At('client.sqlite'), '--plain'], 2);
  Assert.Contains(T, 'pass --server-db and --sql-db');
  Assert.Contains(T, '"pairs"');
  Assert.DoesNotContain(T, 'charts\report-pairs');
end;

procedure TDLV311chartMessagesTest.NoTextNamesAFileOfTheSourceTree;
const
  INSIDE = '''[^''\r\n]*(docs\\INBOX|docs\\wiki\\|build\\stage-engine|docs\\GLYPH|docs\\CLI-FLAG|C:\\Projects\\Delphi)[^''\r\n]*''';
begin
  Assert.IsTrue(TRegEx.IsMatch('Writeln(''see docs\INBOX-one.md'');', INSIDE), 'the check finds nothing');
  var Seen: Integer:= 0;
  var Bad: string:= '';
  for var Folder: string in TArray<string>.Create('src\charts', 'src\report', 'src\cli') do
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(Folder), '*.pas') do
    begin
      Inc(Seen);
      { a comment is not shown to anybody }
      var Code: string:= TRegEx.Replace(TFile.ReadAllText(F, TEncoding.ANSI), '(?s)(''(?:[^''\r\n]|'''')*'')|//[^\r\n]*|\{.*?\}|\(\*.*?\*\)', '$1');
      for var M: TMatch in TRegEx.Matches(Code, INSIDE) do
        Bad:= Bad + ExtractFileName(F) + ': ' + M.Value + sLineBreak;
    end;
  Assert.IsTrue(Seen > 50, 'the sources were not found');
  Assert.AreEqual('', Bad);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartMessagesTest);
end.