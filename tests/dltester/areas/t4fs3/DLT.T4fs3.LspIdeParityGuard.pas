unit DLT.T4fs3.LspIdeParityGuard;

/// <summary>Twin of run_lsp_ide_parity_guard.ps1: the findings the IDE plugin's live gutter gets (`lint &lt;file&gt; --db`) and the ones `lsp --db --full-rules` publishes to VS Code's Problems tab are the SAME set of (line, rule, message); plain `lsp --db` is a documented SUBSET; a dl:ok marker drops the reviewed line in both views.</summary>
/// <remarks>Same 8 checks as the runner (1:1; the runner's -MeasureDb mode, which asserts nothing, is not twinned). Two scripted LSP sessions (initialize, didSave, shutdown, exit; stdin from a file, spawned private engine) and spawned `lint` calls on a scratch fixture DB; DRAGLINT_CONTEXT_DEFAULTS points at an empty `{}` file for the whole fixture, as the runner. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_ide_parity_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspIdeParityGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the lint and LSP views once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspIdeParityCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Body =
    'unit FxParity;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TA = class'#13#10'    constructor Create;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'constructor TA.Create;'#13#10'begin'#13#10'  Writeln(1);'#13#10'end;'#13#10#13#10'procedure Go(const S: string);'#13#10'begin'#13#10'  Exit;'#13#10'  Writeln(S);'#13#10'end;'#13#10#13#10 +
    'procedure Reviewed(const S: string);'#13#10'begin'#13#10'  Exit;'#13#10'  Writeln(S); // dl:ok code-after-exit -- fixture: the reviewed one'#13#10'end;'#13#10#13#10'end.';

/// <summary>A sorted unique key list of '(line)|(rule)|(message)' keys.</summary>
function NewKeys: TStringList;
begin
  Result:= TStringList.Create;
  Result.Sorted:= True;
  Result.Duplicates:= dupIgnore;
end;

/// <summary>The plugin's view: `lint pPas --db pDb` parsed the way TryParseFindingLine reads the text report.</summary>
function IdeKeys(pFx: TC4Fx; const pPas: string): TStringList;
begin
  Result:= NewKeys;
  for var L: string in TT3.Go(pFx, ['lint', pPas, '--db', TT4fDb.Guard(pFx.Db)]).StdOut.Replace(#13#10, #10).Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s+\[\w+\]\s+([a-z0-9\-]+):\s(.*)$');
    if M.Success then
      Result.Add(M.Groups[1].Value + '|' + M.Groups[2].Value + '|' + M.Groups[3].Value.Trim);
  end;
end;

/// <summary>VS Code's view: the LAST publishDiagnostics of an `lsp --db` session, line made 1-based.</summary>
function LspKeys(pFx: TC4Fx; const pPas: string; const pFlags: array of string): TStringList;
begin
  Result:= NewKeys;
  var Uri: string:= TT4fRpc.FileUri(pPas);
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));  // dl:ok large-magic-number@9dc4 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
  var Args: TArray<string>:= ['lsp', '--db', TT4fDb.Guard(pFx.Db)];
  for var F: string in pFlags do
    Args:= Args + [F];
  var R: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, Args, Stdin, pFx.Work, True);
  try
    var Last: TArray<TJSONObject>:= R.Notifications('textDocument/publishDiagnostics');
    if Length(Last) > 0 then
      for var D: TJSONValue in TT4s1.Arr(Last[High(Last)], 'params.diagnostics') do
        Result.Add(IntToStr(StrToIntDef(TT4s1.Str(D, 'range.start.line'), 0) + 1) + '|' + TT4s1.Str(D, 'code') + '|' + TT4s1.Str(D, 'message').Trim);
  finally
    R.Free;
  end;
end;

/// <summary>The keys of pA that are not in pB, joined by ' ;; '.</summary>
function OnlyIn(pA, pB: TStringList): string;
begin
  Result:= '';
  for var K: string in pA do
    if pB.IndexOf(K) < 0 then
      Result:= Result + (if Result = '' then '' else ' ;; ') + K;
end;

/// <summary>How many keys of pK match the regex pRx.</summary>
function CountMatch(pK: TStringList; const pRx: string): Integer;
begin
  Result:= 0;
  for var K: string in pK do
    if TRegEx.IsMatch(K, pRx) then
      Inc(Result);
end;

procedure TDLT4fs3LspIdeParityGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-idepar');
  SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(Fx.P('context-defaults.json')));
  var Ide, Full, Plain, Open: TStringList;
  Ide:= nil;
  Full:= nil;
  Plain:= nil;
  Open:= nil;
  try
    Fx.Put('context-defaults.json', '{}');
    Fx.Put('src\FxParity.pas', Body);
    Fx.Put('nomarker\FxParity.pas', TRegEx.Replace(Body, ' // dl:ok[^'#13']*', ''));
    TT4s1.Idx(Fx, Fx.P('src'), '');
    TDLProcess.PlainDefaults:= True;  { the language server runs with the defaults, so the other view does too }
    Ide:= IdeKeys(Fx, Fx.P('src\FxParity.pas'));
    Full:= LspKeys(Fx, Fx.P('src\FxParity.pas'), ['--full-rules']);
    Plain:= LspKeys(Fx, Fx.P('src\FxParity.pas'), []);
    Open:= IdeKeys(Fx, Fx.P('nomarker\FxParity.pas'));
    FRec.Add('setup: the IDE view has findings', Ide.Count >= 2, 'n=' + IntToStr(Ide.Count));
    FRec.Add('setup: the rule under test fires', CountMatch(Ide, '\|code-after-exit\|') = 1);
    FRec.Add('parity: nothing only in the IDE view', OnlyIn(Ide, Full) = '', OnlyIn(Ide, Full));
    FRec.Add('parity: nothing only in lsp --full-rules', OnlyIn(Full, Ide) = '', OnlyIn(Full, Ide));
    FRec.Add('dl:ok: both views drop the reviewed line', CountMatch(Ide, '^26\|code-after-exit\|') + CountMatch(Full, '^26\|code-after-exit\|') = 0, Ide.CommaText);
    FRec.Add('control: without the marker it fires', CountMatch(Open, '^26\|code-after-exit\|') = 1, Open.CommaText);
    FRec.Add('control: plain lsp IS a smaller set', OnlyIn(Ide, Plain) <> '', 'misses=' + IntToStr(CountMatch(Ide, '.') - CountMatch(Plain, '.')));
    FRec.Add('subset: plain lsp adds nothing of its own', OnlyIn(Plain, Ide) = '', OnlyIn(Plain, Ide));
  finally
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
    TDLProcess.PlainDefaults:= False;
    Ide.Free;
    Full.Free;
    Plain.Free;
    Open.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspIdeParityGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspIdeParityGuardTest.T1LspIdeParityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspIdeParityCheck', ['setup: the IDE view has findings', 'setup: the rule under test fires', 'parity: nothing only in the IDE view',
    'parity: nothing only in lsp --full-rules', 'dl:ok: both views drop the reviewed line', 'control: without the marker it fires',
    'control: plain lsp IS a smaller set', 'subset: plain lsp adds nothing of its own']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspIdeParityGuardTest);

end.
