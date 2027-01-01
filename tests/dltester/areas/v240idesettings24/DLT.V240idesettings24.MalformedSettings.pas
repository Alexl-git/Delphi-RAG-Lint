unit DLT.V240idesettings24.MalformedSettings;

/// <summary>2.4 IDESETTINGS24: a malformed _D-RAG\drag-lint-project.json is reported on the LSP / IDE path the way the
/// CLI reports it ("drag-lint: settings ignored: ..."), as a window/showMessage warning, and the published diagnostics
/// stay the ones the CLI prints for the same file (the settings are ignored on both paths).</summary>
/// <remarks>Category v240idesettings24. One fixture folder per measurement, indexed into its own scratch DB; the LSP
/// session is didOpen (+ didSave) + shutdown on the tree engine.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>LSP warning for a malformed project settings file; LSP counts = CLI counts.</summary>
  [TestFixture]
  [Category('v240idesettings24')]
  TDLV240IdeSettings24Test = class
  public
    /// <summary>A malformed settings file: the LSP sends ONE window/showMessage warning (type 2) carrying the CLI's
    /// "settings ignored" text and the settings file name, also after a later didSave of the same file, and publishes
    /// the CLI's unprofiled count (RED on 2.3 / houseprofb24: the LSP was silent).</summary>
    [Test] procedure MalformedSettingsWarnsOnce;
    /// <summary>Control: a well-formed settings file sends no "settings ignored" message, so the test above cannot
    /// pass by matching some other notice; its counts follow the profile as the CLI's do.</summary>
    [Test] procedure WellFormedSettingsSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Engine,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  RULES = '{"enabled":["missing-begin-end","nil-comparison"],"params":{"missing-begin-end":{"bodies":"all"}}}';
  MALFORMED = '{"lint":{"profile":"compact-house",}';
  WELLFORMED = '{"lint":{"profile":"compact-house"}}';
  { a window/showMessage text that carries the CLI's warning and names the settings file }
  WARN_PATTERN = '^drag-lint: settings ignored: .*drag-lint-project\.json';
  RULE = 'missing-begin-end';

  FIXTURE: array[0..14] of string = (
    'unit Mal;',
    '',
    'interface',
    '',
    'implementation',
    '',
    'procedure P(A: Integer; O: TObject);',
    'begin',
    '  if A > 4 then Inc(A);',
    '  if A > 5 then',
    '    Inc(A);',
    '  if O <> nil then Exit;',
    'end;',
    '',
    'end.');

type
  /// <summary>What one LSP + CLI measurement saw.</summary>
  TMeasure = record
    LspWarnings: Integer;  { window/showMessage "settings ignored" notifications }
    LspCount   : Integer;  { RULE codes in the LAST publishDiagnostics }
    CliCount   : Integer;  { RULE findings of `lint --json` }
    CliWarned  : Boolean;  { the CLI printed "settings ignored" on stderr }
    LspOut     : string;   { the session's stdout, for failure messages }
  end;

/// <summary>Counts of RULE codes in the last publishDiagnostics notification of pRes; -1 when none was sent.</summary>
function LastPublishCount(pRes: TT4fRpcResult): Integer;
begin
  var LAll: TArray<TJSONObject>:= pRes.Notifications('textDocument/publishDiagnostics');
  if Length(LAll) = 0 then Exit(-1);
  Result:= TRegEx.Matches(LAll[High(LAll)].ToJSON, '"' + RULE + '"').Count;
end;

/// <summary>window/showMessage warnings (type 2) of pRes that match WARN_PATTERN.</summary>
function SettingsWarnings(pRes: TT4fRpcResult): Integer;
begin
  Result:= 0;
  var LWarn: TRegEx:= TRegEx.Create(WARN_PATTERN);
  for var N: TJSONObject in pRes.Notifications('window/showMessage') do
  begin
    if (N.GetValue<Integer>('params.type', 0) = 2) and LWarn.IsMatch(N.GetValue<string>('params.message', '')) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Lints the fixture through the LSP (didOpen, then a didSave when pSave) and the CLI in a fresh folder.</summary>
/// <param name="pSettings">The _D-RAG\drag-lint-project.json text.</param>
/// <param name="pSave">True: one didSave of the same file follows the didOpen.</param>
function Measure(const pSettings: string; pSave: Boolean): TMeasure;
begin
  Result:= Default(TMeasure);
  var LDir: string:= TDLWorkDir.New('v240idesettings24');
  try
    var LFile: string:= TPath.Combine(LDir, 'Mal.pas');
    var LDb: string:= TPath.Combine(LDir, 'mal.sqlite');
    var LText: string:= string.Join(#13#10, FIXTURE) + #13#10;
    TFile.WriteAllText(LFile, LText, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(LDir, 'drag-lint-lint.json'), RULES, TEncoding.ASCII);
    TDirectory.CreateDirectory(TPath.Combine(LDir, '_D-RAG'));
    TFile.WriteAllText(TPath.Combine(TPath.Combine(LDir, '_D-RAG'), 'drag-lint-project.json'), pSettings, TEncoding.ASCII);
    var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
    Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
    var LUri: string:= TT4fRpc.JStr(TT4fRpc.FileUri(LFile));
    var LStdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}'))
      + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))
      + TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + LUri
        + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(LText) + '}}'));
    var LSave: string:= if pSave then TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', '{"textDocument":{"uri":' + LUri + '}}')) else '';
    LStdin:= LStdin + LSave + TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
    var LSession: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp', '--db', TT4fDb.Guard(LDb)], LStdin, LDir, True);
    try
      Result.LspOut     := LSession.Proc.StdOut;
      Result.LspWarnings:= SettingsWarnings(LSession);
      Result.LspCount   := LastPublishCount(LSession);
    finally
      LSession.Free;
    end;
    var LCli: TDLRunResult:= TDLEngine.Run(['lint', LFile, '--json', '--db', LDb], LDir);
    Result.CliCount := TRegEx.Matches(LCli.StdOut, '"' + RULE + '"').Count;
    Result.CliWarned:= LCli.StdErr.Contains('drag-lint: settings ignored: ');
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV240IdeSettings24Test.MalformedSettingsWarnsOnce;
begin
  var M: TMeasure:= Measure(MALFORMED, True);
  Assert.IsTrue(M.CliWarned, 'CLI control: lint warns "settings ignored" for the malformed file');
  Assert.AreEqual(2, M.CliCount, 'CLI control: the profile is ignored, both bodies fire');
  Assert.AreEqual(1, M.LspWarnings, 'LSP: exactly one window/showMessage "settings ignored" (didOpen + didSave): ' + M.LspOut);
  Assert.AreEqual(M.CliCount, M.LspCount, 'LSP publishes the CLI count (settings ignored on both paths)');
end;

procedure TDLV240IdeSettings24Test.WellFormedSettingsSilent;
begin
  var M: TMeasure:= Measure(WELLFORMED, False);
  Assert.IsFalse(M.CliWarned, 'CLI control: no warning for a well-formed file');
  Assert.AreEqual(1, M.CliCount, 'CLI control: compact-house applies, the same-line body is exempt');
  Assert.AreEqual(0, M.LspWarnings, 'LSP: no "settings ignored" message for a well-formed file');
  Assert.AreEqual(M.CliCount, M.LspCount, 'LSP = CLI under the profile');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240IdeSettings24Test);

end.
