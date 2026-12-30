unit DLT.V314codepage.Clients;

/// <summary>Stage 4 of the code page design: the language server, the MCP server and the command line give the same answers for a file in a
/// declared page.</summary>
/// <remarks>Japanese, because a letter takes two bytes: a client that reads the page of the PC gives other columns. Category v314codepage.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A program whose .cfg names the page 932, with a comment before a call.</summary>
  [TestFixture]
  [Category('v314codepage')]
  TDLTV314ClientsTest = class
  strict private
    FWork: string;
    FIndex: string;
    function PathOf(const pName: string): string;
  public
    /// <summary>Writes and indexes the program.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rename of the editor reaches a call behind a Japanese comment in a file that is not open, at the column of the letter.</summary>
    [Test] procedure Rename_InTheEditor;
    /// <summary>The bundle of a symbol shows the comment with its letters, from the MCP server as from the command line.</summary>
    [Test] procedure Bundle_McpAsCommandLine;
    /// <summary>A command that opens no index reads the page of the project it is given: in a form of Delphi 7 a new Russian name stands as numbers
    /// of bytes, and a Polish one is refused; nothing is written then.</summary>
    [Test] procedure FontReplace_WithoutAnIndex;
    /// <summary>The name for a new constant: a letter of the page is written as its byte, another one is refused with file, line and letter,
    /// and the run ends with exit code 1, as text and as JSON.</summary>
    [Test] procedure ExtractConstant_AName;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  DRagLint.Core.Encoding,
  DLT.Engine,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common,
  DLT.WorkDir;

const
  EOL = #13#10;
  JAPANESE = 932;
  WORD_OF_THREE = #$65E5#$672C#$8A9E;
  PAY_UNIT = 'unit Pay;' + EOL + 'interface' + EOL + 'procedure PayNow;' + EOL + 'implementation' + EOL + 'procedure PayNow;' + EOL + 'begin' + EOL +
    '  Writeln(1);' + EOL + 'end;' + EOL + 'end.' + EOL;
  DECLARED_AT = 2;
  AT_NAME = 10;
  CALLER_UNIT = 'unit Caller;' + EOL + 'interface' + EOL + 'procedure CallIt;' + EOL + 'implementation' + EOL + 'uses Pay;' + EOL + 'procedure CallIt;' + EOL +
    'begin' + EOL + '  { ' + WORD_OF_THREE + ' } PayNow;' + EOL + 'end;' + EOL + 'end.' + EOL;
  CALLED_AT = 7;
  AT_CALL = 10;
  PROGRAM_TEXT = 'program App;' + EOL + 'uses Pay in ''Pay.pas'', Caller in ''Caller.pas'';' + EOL + 'begin' + EOL + '  CallIt;' + EOL + 'end.' + EOL;

function TDLTV314ClientsTest.PathOf(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLTV314ClientsTest.SetupFixture;
begin
  FWork := TDLWorkDir.New('v314codepage');
  FIndex:= PathOf('App.sqlite');
  TFile.WriteAllText(PathOf('Pay.pas'), PAY_UNIT, TEncoding.ASCII);
  TFile.WriteAllBytes(PathOf('Caller.pas'), TSourcePage.Shared(JAPANESE).GetBytes(CALLER_UNIT));
  TFile.WriteAllText(PathOf('App.dpr'), PROGRAM_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(PathOf('App.cfg'), '--codepage:932' + EOL, TEncoding.ASCII);
  var Run:= TDLEngine.Run(['index', '--project', PathOf('App.dpr'), '--db', FIndex, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

procedure TDLTV314ClientsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV314ClientsTest.Rename_InTheEditor;
begin
  var Position: string:= TT4fRpc.PosParams(TT4fRpc.FileUri(PathOf('Pay.pas')), DECLARED_AT, AT_NAME);
  var Run: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, FWork, FIndex,
    [TT4fLspReq.Req('textDocument/rename', Position.Substring(0, Position.Length - 1) + ',"newName":"PayLater"}')], []);
  try
    var Said: TJSONValue:= Run.ResultOf(T4F_LSP_ID_FIRST);
    Assert.IsNotNull(Said, Run.Proc.StdErr);
    Assert.Contains(Said.ToString, 'Caller.pas', True);
    Assert.Contains(Said.ToString, Format('"start":{"line":%d,"character":%d}', [CALLED_AT, AT_CALL]));
  finally
    Run.Free;
  end;
end;

procedure TDLTV314ClientsTest.Bundle_McpAsCommandLine;
begin
  var Line:= TDLEngine.Run(['context', '--task', 'modify Caller.CallIt', '--db', FIndex, '--format', 'markdown', '--output-encoding', 'utf8'], FWork);
  Assert.Contains(Line.Both, WORD_OF_THREE);
  var Run: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, FWork, FIndex, [TT4s7.CallLine(1, 'get_context_bundle', '{"qname":"Caller.CallIt"}')], []);
  try
    Assert.IsNotNull(Run.ResultOf(1), Run.Proc.Both);
    { the text is JSON itself, which writes these letters as numbers }
    var Bundle: TJSONValue:= TJSONObject.ParseJSONValue(Run.ResultOf(1).GetValue<string>('content[0].text'));
    try
      Assert.IsNotNull(Bundle, 'no JSON');
      Assert.Contains(Bundle.GetValue<string>('slice[2].text'), '{ ' + WORD_OF_THREE + ' } PayNow;');
    finally
      Bundle.Free;
    end;
  finally
    Run.Free;
  end;
end;

const
  CYRILLIC = 1251;
  POLISH_NAME = #$0141'odz';
  RUSSIAN_NAME = #$0421#$0447#$0435#$0442;

{ One letter for a byte. }
function Raw(const pPath: string): string;
begin
  Result:= '';
  for var One: Byte in TFile.ReadAllBytes(pPath) do Result:= Result + Char(One);
end;

procedure TDLTV314ClientsTest.FontReplace_WithoutAnIndex;
const
  FORM = 'object Form1: TForm1' + EOL + '  Caption = #207#235#224#242' + EOL + '  Font.Name = ''MS Sans Serif''' + EOL + 'end' + EOL;
  UNIT_TEXT = 'unit Main;' + EOL + 'interface' + EOL + 'uses Forms;' + EOL + 'type' + EOL + '  TForm1 = class(TForm)' + EOL + '  end;' + EOL + 'implementation' + EOL +
    '{$R *.dfm}' + EOL + 'end.' + EOL;
begin
  var Folder: string:= PathOf('fonts');
  TDirectory.CreateDirectory(Folder);
  var Main: string:= TPath.Combine(Folder, 'Old.dpr');
  var FormFile: string:= TPath.Combine(Folder, 'Main.dfm');
  TFile.WriteAllText(TPath.Combine(Folder, 'Old.cfg'), '--codepage:1251' + EOL, TEncoding.ASCII);
  TFile.WriteAllText(Main, 'program Old;' + EOL + 'uses Main in ''Main.pas'';' + EOL + 'begin' + EOL + 'end.' + EOL, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Folder, 'Main.pas'), UNIT_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(FormFile, FORM, TEncoding.ASCII);
  var Run:= TDLEngine.Run(['font-replace', '--project', Main, '--from', 'MS Sans Serif', '--to', POLISH_NAME, '--apply'], Folder);
  Assert.AreEqual(FORM, Raw(FormFile), Run.Both);
  Assert.AreNotEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'U+0141');
  Assert.Contains(Run.Both, 'Main.dfm');
  Assert.Contains(Run.Both, 'line 3');
  Run:= TDLEngine.Run(['font-replace', '--project', Main, '--from', 'MS Sans Serif', '--to', RUSSIAN_NAME, '--apply'], Folder);
  Assert.AreEqual(FORM.Replace('''MS Sans Serif''', '#209#247#229#242'), Raw(FormFile), Run.Both);
end;

procedure TDLTV314ClientsTest.ExtractConstant_AName;
const
  UNIT_TEXT = 'unit Names;' + EOL + 'interface' + EOL + 'procedure P;' + EOL + 'implementation' + EOL + 'procedure P;' + EOL + 'begin' + EOL +
    '  Writeln(''pay now'');' + EOL + '  Writeln(''pay now'');' + EOL + 'end;' + EOL + 'end.' + EOL;

  function Extract(const pName: string; const pMore: TArray<string> = nil): TDLRunResult;
  begin
    var Args: TArray<string>:= ['lint', '--in', PathOf('cyr\Names.pas'), '--enable', 'extract-constant', '--fix', '--fix-rule', 'extract-constant',
      '--fix-line', '7', '--name', pName, '--apply', '--no-compile-gate', '--no-backup'];
    Result:= TDLEngine.Run(Args + pMore, PathOf('cyr'));
  end;

begin
  TDirectory.CreateDirectory(PathOf('cyr\_D-RAG'));
  TFile.WriteAllText(PathOf('cyr\_D-RAG\drag-lint-project.json'), '{"schemaVersion":1,"source":{"codePage":1251}}', TEncoding.ASCII);
  TFile.WriteAllText(PathOf('cyr\Names.pas'), UNIT_TEXT, TEncoding.ASCII);
  var Run:= Extract('c' + POLISH_NAME);
  Assert.AreEqual(UNIT_TEXT, Raw(PathOf('cyr\Names.pas')), Run.Both);
  Assert.Contains(Run.Both, 'U+0141');
  Assert.Contains(Run.Both, 'Names.pas');
  Assert.Contains(Run.Both, 'line 7', 'the line of the constant in the new text');
  Assert.DoesNotContain(Run.Both, '1 certain (applied)');
  Assert.AreEqual(1, Run.ExitCode, 'refused: ' + Run.Both);
  Run:= Extract('c' + POLISH_NAME, ['--json']);
  Assert.AreEqual(UNIT_TEXT, Raw(PathOf('cyr\Names.pas')), Run.Both);
  Assert.AreEqual(1, Run.ExitCode, 'refused, --json: ' + Run.Both);
  Assert.DoesNotContain(Run.Both, '"applied":true');
  Run:= Extract('c' + RUSSIAN_NAME);
  Assert.AreEqual(0, Run.ExitCode, 'written: ' + Run.Both);
  var Name: string:= '';
  for var One: Byte in TSourcePage.Shared(CYRILLIC).GetBytes(RUSSIAN_NAME) do Name:= Name + Char(One);
  Assert.Contains(Raw(PathOf('cyr\Names.pas')), 'Writeln(c' + Name + ');', Run.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314ClientsTest);

end.