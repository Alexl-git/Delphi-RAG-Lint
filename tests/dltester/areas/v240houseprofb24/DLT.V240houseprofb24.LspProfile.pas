unit DLT.V240houseprofb24.LspProfile;

/// <summary>2.4 HOUSEPROFB24: the project setting lint.profile (compact-house) applies on the LSP path exactly as
/// `lint --profile compact-house` does in the CLI.</summary>
/// <remarks>Category v240houseprofb24. One fixture folder, indexed into its own scratch DB; the LSP session is didOpen +
/// shutdown on the tree engine, its published codes are counted per rule.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>LSP lint of a fixture under the house profile equals the CLI count; no profile keeps the default counts.</summary>
  [TestFixture]
  [Category('v240houseprofb24')]
  TDLV240HouseProfB24Test = class
  public
    /// <summary>With lint.profile = compact-house in _D-RAG\drag-lint-project.json the LSP publishes the CLI --profile counts of missing-begin-end and
    /// nil-comparison (RED on 2.3: the LSP ignored the profile and published more).</summary>
    [Test] procedure LspEqualsCliUnderProfile;
    /// <summary>Control: the same config without lint.profile publishes the unprofiled counts (same-line bodies and
    /// nil comparisons are findings), so the test cannot pass with the rules off.</summary>
    [Test] procedure NoProfileKeepsDefaults;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Engine,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  RULES = '"enabled":["missing-begin-end","nil-comparison"],"params":{"missing-begin-end":{"bodies":"all"}}';

  FIXTURE: array[0..14] of string = (
    'unit House;',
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

/// <summary>Counts of one rule in a text (code / rule id occurrences).</summary>
function CountOf(const pText, pRule: string): Integer;
begin
  Result:= TRegEx.Matches(pText, '"' + pRule + '"').Count;
end;

/// <summary>Lints the fixture through the LSP (didOpen) and the CLI (--profile pCliProfile) in a fresh folder.</summary>
/// <param name="pConfig">drag-lint-lint.json text.</param>
/// <param name="pCliProfile">The CLI profile name, '' for none.</param>
/// <param name="pRule">The rule to count.</param>
/// <param name="pLsp">Count published by the LSP.</param>
/// <param name="pCli">Count printed by `lint --json`.</param>
procedure Measure(const pConfig, pCliProfile, pRule: string; out pLsp, pCli: Integer);
begin
  var LDir: string:= TDLWorkDir.New('v240houseprofb24');
  try
    var LFile: string:= TPath.Combine(LDir, 'House.pas');
    var LDb: string:= TPath.Combine(LDir, 'hp.sqlite');
    var LText: string:= string.Join(#13#10, FIXTURE) + #13#10;
    TFile.WriteAllText(LFile, LText, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(LDir, 'drag-lint-lint.json'), pConfig, TEncoding.ASCII);
    if pCliProfile <> '' then
    begin
      TDirectory.CreateDirectory(TPath.Combine(LDir, '_D-RAG'));
      TFile.WriteAllText(TPath.Combine(TPath.Combine(LDir, '_D-RAG'), 'drag-lint-project.json'), '{"lint":{"profile":"' + pCliProfile + '"}}', TEncoding.ASCII);
    end;
    var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
    Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
    var LStdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}'))
      + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))
      + TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(LFile))
        + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(LText) + '}}'))
      + TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
    var LSession: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp', '--db', TT4fDb.Guard(LDb)], LStdin, LDir, True);
    try
      pLsp:= CountOf(LSession.Proc.StdOut, pRule);
    finally
      LSession.Free;
    end;
    var LArgs: TArray<string>:= ['lint', LFile, '--json', '--db', LDb];
    if pCliProfile <> '' then LArgs:= LArgs + ['--profile', pCliProfile];
    var LCli: TDLRunResult:= TDLEngine.Run(LArgs, LDir);
    pCli:= CountOf(LCli.StdOut, pRule);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV240HouseProfB24Test.LspEqualsCliUnderProfile;
begin
  var LLsp, LCli: Integer;
  Measure('{' + RULES + '}', 'compact-house', 'nil-comparison', LLsp, LCli);
  Assert.AreEqual(0, LCli, 'CLI: nil-comparison silent under compact-house');
  Assert.AreEqual(LCli, LLsp, 'LSP nil-comparison = CLI');
  Measure('{' + RULES + '}', 'compact-house', 'missing-begin-end', LLsp, LCli);
  Assert.IsTrue(LCli >= 1, 'CLI: the next-line body still fires (positive control)');
  Assert.AreEqual(LCli, LLsp, 'LSP missing-begin-end = CLI');
end;

procedure TDLV240HouseProfB24Test.NoProfileKeepsDefaults;
begin
  var LLsp, LCli: Integer;
  Measure('{' + RULES + '}', '', 'nil-comparison', LLsp, LCli);
  Assert.IsTrue(LCli >= 1, 'CLI control: nil-comparison fires without a profile');
  Assert.AreEqual(LCli, LLsp, 'LSP = CLI without a profile');
  Measure('{' + RULES + '}', '', 'missing-begin-end', LLsp, LCli);
  Assert.AreEqual(2, LCli, 'CLI control: both bodies fire without a profile');
  Assert.AreEqual(LCli, LLsp, 'LSP = CLI without a profile');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240HouseProfB24Test);

end.
