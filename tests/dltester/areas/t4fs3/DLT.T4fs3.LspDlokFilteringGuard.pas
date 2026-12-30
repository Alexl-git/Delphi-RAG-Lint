unit DLT.T4fs3.LspDlokFilteringGuard;

/// <summary>Twin of run_lsp_dlok_filtering_guard.ps1: the LSP publishDiagnostics honours `// dl:ok &lt;rule&gt;@&lt;hash&gt;` (and the legacy `// drag-lint:ignore`) exactly as `lint --json` does (parity PLUS a fixed expected count), for the with-statement variants (none, hashed, other rule, placeholder, stale, no hash, legacy ignore, span end line), for a rule loaded twice from a nested rules\ copy, for the codeAction -> edit -> save -> republish round trip, for duplicate-code markers on the anchor / partner / stale, and for the bare-except and metric-rule round trips (a metric diagnostic WITHOUT data.metric gets no marker action).</summary>
/// <remarks>Same 49 checks as the runner (1:1). The runner's `lsp` / `lint` / `allow` calls carried no --db; here each fixture folder is indexed into its own scratch fx.sqlite and every call passes it (TT4fDb.Guard). LSP sessions are scripted (initialize, initialized, didOpen, [codeAction], shutdown, exit; stdin from a file; spawned private engine, or its scratch copy with rules\rules\ for the loaded-twice arm). Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_dlok_filtering_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspDlokFilteringGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every variant once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspDlokFilteringCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

type
  /// <summary>One fixture session: the exe to use, the rule being counted, whether `lsp --full-rules`.</summary>
  TCtx = record
    Fx: TC4Fx;
    Exe: string;
    Rule: string;
    Full: Boolean;
  end;

const
  Rule1 = 'with-statement';
  Base: array[0..16] of string = ('unit uDlOk;', '', 'interface', '', 'procedure A(X: TObject);', '', 'implementation', '', 'procedure A(X: TObject);', 'begin',
    '  with X do', '    Free;', '  with X do', '    Free;', 'end;', '', 'end.');
  Variants: array[0..8] of string = ('none (POSITIVE CONTROL)', 'hashed', 'other rule', 'placeholder', 'stale hash', 'no hash', 'legacy ignore', 'span end line',
    'rule loaded twice (POSITIVE CONTROL shape)');

/// <summary>Writes pName\uDlOk.pas (the base text with line pLine, 1-based, replaced by pText when pLine &gt; 0), indexes the folder into pName\fx.sqlite.</summary>
/// <returns>The path of the unit.</returns>
function NewFixture(pFx: TC4Fx; const pName: string; pLine: Integer; const pText: string): string;
begin
  var Ls: TStringList:= TStringList.Create;
  try
    for var S: string in Base do
      Ls.Add(S);
    if pLine > 0 then
      Ls[pLine - 1]:= pText;
    pFx.Put(pName + '\uDlOk.pas', Ls.Text);
  finally
    Ls.Free;
  end;
  TT4s1.Idx(pFx, pFx.P(pName), pFx.P(pName + '\fx.sqlite'));
  Result:= pFx.P(pName + '\uDlOk.pas');
end;

/// <summary>The index of a fixture file: the fx.sqlite beside it.</summary>
function DbOf(const pPas: string): string;
begin
  Result:= TT4fDb.Guard(TPath.Combine(ExtractFileDir(pPas), 'fx.sqlite'));
end;

/// <summary>One LSP session on pPas: initialize, didOpen of its current text, pExtra frames (JSON of requests), shutdown, exit.</summary>
function Lsp(const pCtx: TCtx; const pPas, pExtra: string): TT4fRpcResult;
begin
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(pPas)) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(TFile.ReadAllText(pPas, TEncoding.ASCII)) + '}}')) + pExtra + TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));  // dl:ok large-magic-number@182f -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
  var Args: TArray<string>:= ['lsp', '--db', DbOf(pPas)];
  if pCtx.Full then
    Args:= Args + ['--full-rules'];
  Result:= TT4fRpc.Script(pCtx.Exe, Args, Stdin, ExtractFileDir(pPas), True);
end;

/// <summary>The lines (1-based) of the LAST publishDiagnostics for the rule, joined by ','; 'NO-PUBLISH' when none was published.</summary>
function LspLines(const pCtx: TCtx; const pPas: string): string;
begin
  var R: TT4fRpcResult:= Lsp(pCtx, pPas, '');
  try
    var Pubs: TArray<TJSONObject>:= R.Notifications('textDocument/publishDiagnostics');
    if Length(Pubs) = 0 then
      Exit('NO-PUBLISH');
    Result:= '';
    for var D: TJSONValue in TT4s1.Arr(Pubs[High(Pubs)], 'params.diagnostics') do
      if TT4s1.Str(D, 'code') = pCtx.Rule then
        Result:= Result + (if Result = '' then '' else ',') + IntToStr(StrToIntDef(TT4s1.Str(D, 'range.start.line'), 0) + 1);
  finally
    R.Free;
  end;
end;

/// <summary>`lint --json` start_line values of the rule, joined by ','.</summary>
function CliLines(const pCtx: TCtx; const pPas: string; pRaw: PString = nil): string;
begin
  Result:= '';
  var Out: string:= TDLProcess.Run(pCtx.Exe, ['lint', pPas, '--json', '--db', DbOf(pPas)], ExtractFileDir(pPas), 180000).StdOut;  // dl:ok large-magic-number@c0a4, magic-literal@c0a4 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
  if pRaw <> nil then
    pRaw^:= Out;
  var Keep: TJSONValue;
  var Rows: TArray<TJSONValue>:= TT4s1.Rows(Out, Keep);
  try
    for var V: TJSONValue in Rows do
      if TT4s1.Str(V, 'rule') = pCtx.Rule then
        Result:= Result + (if Result = '' then '' else ',') + TT4s1.Str(V, 'start_line');
  finally
    Keep.Free;
  end;
end;

/// <summary>The runner's Verify: the count of published findings and parity with lint --json.</summary>
/// <returns>The published lines.</returns>
function Verify(pRec: TC4Rec; const pCtx: TCtx; const pName, pPas: string; pExpect: Integer): string;
begin
  Result:= LspLines(pCtx, pPas);
  var Cli: string:= CliLines(pCtx, pPas);
  var Det: string:= 'lsp=[' + Result + '] cli=[' + Cli + ']';
  var N: Integer:= (if (Result = '') or (Result = 'NO-PUBLISH') then 0 else Length(Result.Split([','])));
  pRec.Add(pName + ' : LSP publishes ' + IntToStr(pExpect) + ' ' + pCtx.Rule, (N = pExpect) and (Result <> 'NO-PUBLISH'), Det);
  pRec.Add(pName + ' : parity with lint --json', Result = Cli, Det);
end;

/// <summary>The first TextEdit of the first code action of request pId, nil when none.</summary>
function FirstEdit(pR: TT4fRpcResult; pId: Integer): TJSONValue;
begin
  Result:= nil;
  var Acts: TArray<TJSONValue>:= TT4s3.Elems(pR.ResultOf(pId));
  if Length(Acts) = 0 then
    Exit;
  var Ch: TJSONValue:= Acts[0].FindValue('edit.changes');
  if (Ch is TJSONObject) and (TJSONObject(Ch).Count > 0) then
  begin
    var Es: TArray<TJSONValue>:= TT4s3.Elems(TJSONObject(Ch).Pairs[0].JsonValue);
    if Length(Es) > 0 then
      Result:= Es[0];
  end;
end;

/// <summary>Applies the text edit to the file (replaces its start line with newText), CRLF ASCII.</summary>
procedure ApplyEdit(const pPas: string; pEdit: TJSONValue);
begin
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= TFile.ReadAllText(pPas, TEncoding.ASCII);
    Ls[StrToIntDef(TT4s1.Str(pEdit, 'range.start.line'), 0)]:= TT4s1.Str(pEdit, 'newText');
    TFile.WriteAllText(pPas, Ls.Text, TEncoding.ASCII);
  finally
    Ls.Free;
  end;
end;

/// <summary>A codeAction request frame (id 2) for diagnostic pDiag (JSON object) on pUri.</summary>
function CodeActionFrame(const pUri, pDiag, pRange: string): string;
begin
  Result:= TT4fRpc.Frame(TT4fRpc.Msg(2, 'textDocument/codeAction', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '},"range":' + pRange + ',"context":{"diagnostics":[' + pDiag + ']}}'));
end;

/// <summary>The runner's Invoke-CodeActionRoundTrip: take the REAL published diagnostic, request the action, apply the edit, save, expect the next publish to drop the finding.</summary>
procedure RoundTrip(pRec: TC4Rec; var pCtx: TCtx; const pName, pPas, pRule: string);
begin
  pCtx.Rule:= pRule;
  var R1: TT4fRpcResult:= Lsp(pCtx, pPas, '');
  var Diag: TJSONValue:= nil;
  var DiagJson, RangeJson: string;
  try
    var Pubs: TArray<TJSONObject>:= R1.Notifications('textDocument/publishDiagnostics');
    if Length(Pubs) > 0 then
      for var D: TJSONValue in TT4s1.Arr(Pubs[High(Pubs)], 'params.diagnostics') do
        if (Diag = nil) and (TT4s1.Str(D, 'code') = pRule) then
        begin
          Diag:= D;
          DiagJson:= D.ToString;
          RangeJson:= D.FindValue('range').ToString;
        end;
    pRec.Add(pName + ' : the finding is published', Diag <> nil);
  finally
    R1.Free;
  end;
  if DiagJson = '' then
    Exit;
  var R2: TT4fRpcResult:= Lsp(pCtx, pPas, CodeActionFrame(TT4fRpc.FileUri(pPas), DiagJson, RangeJson));
  try
    var Edit: TJSONValue:= FirstEdit(R2, 2);
    pRec.Add(pName + ' : codeAction returned a text edit', Edit <> nil, (if Edit <> nil then TT4s1.Str(Edit, 'newText') else 'no edit'));
    if Edit <> nil then
    begin
      ApplyEdit(pPas, Edit);
      Verify(pRec, pCtx, pName + ' (after save)', pPas, 0);
    end;
  finally
    R2.Free;
  end;
end;

/// <summary>The duplicate-code routine text.</summary>
function DupRoutine(const pName: string): string;
begin
  Result:= 'function ' + pName + '(const ASource: TSourceRec): Boolean;'#13#10'var'#13#10'  LTotal, LScaled: Integer;'#13#10'  LRatio: Double;'#13#10'  LTarget: TTarget;'#13#10 +
    '  LBuffer: TStringBuilder;'#13#10'  LStatus: string;'#13#10'begin'#13#10'  Result := True;'#13#10'  LTotal := 0;'#13#10'  LBuffer := TStringBuilder.Create;'#13#10 +
    '  LTotal := LTotal + ComputeWeight(ASource.Alpha, ASource.Beta);'#13#10'  if LTotal > FUpperBound then LTotal := FUpperBound;'#13#10 +
    '  LScaled := Round(LTotal * FScaleFactor) + FOffsetBase;'#13#10'  LBuffer.Append(Format(''%s=%d'', [ASource.Caption, LScaled]));'#13#10 +
    '  if not TryResolveTarget(ASource.Handle, LTarget) then Exit(False);'#13#10'  LTarget.Rebind(LScaled, FUpperBound - LTotal);'#13#10 +
    '  FHistory.Add(TSample.Create(LTarget.Id, LScaled, Now));'#13#10'  while FHistory.Count > FRetentionLimit do FHistory.Delete(0);'#13#10 +
    '  LRatio := LScaled / (FUpperBound + FOffsetBase + 1);'#13#10'  if LRatio < FMinimumRatio then FlagUnderflow(ASource.Caption, LRatio);'#13#10 +
    '  LStatus := DescribeRatio(LRatio, FMinimumRatio, FUpperBound);'#13#10'  FLogger.Trace(''rebind'', LStatus, LTarget.Id, LScaled, LRatio);'#13#10 +
    '  LBuffer.Free;'#13#10'end;';
end;

/// <summary>Writes pName\uDup.pas (the two clone routines), indexes the folder.</summary>
function NewDupFixture(pFx: TC4Fx; const pName: string): string;
begin
  pFx.Put(pName + '\uDlOk.pas', 'unit uDup;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses System.SysUtils;'#13#10#13#10 + DupRoutine('One') + #13#10#13#10 +
    DupRoutine('Two') + #13#10#13#10'end.'#13#10);
  TT4s1.Idx(pFx, pFx.P(pName), pFx.P(pName + '\fx.sqlite'));
  Result:= pFx.P(pName + '\uDlOk.pas');
end;

/// <summary>`allow pPas --fix-line pLine --fix-rule pRule --apply` (the CLI's own marker writer).</summary>
procedure Allow(const pCtx: TCtx; const pPas: string; pLine: Integer; const pRule: string);
begin
  TDLProcess.Run(pCtx.Exe, ['allow', pPas, '--fix-line', IntToStr(pLine), '--fix-rule', pRule, '--apply', '--db', DbOf(pPas)], ExtractFileDir(pPas), 180000);  // dl:ok large-magic-number@8920, magic-literal@8920 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
end;

/// <summary>The 1-based line pN of the file's text.</summary>
function LineText(const pPas: string; pN: Integer): string;
begin
  Result:= TFile.ReadAllText(pPas, TEncoding.ASCII).Replace(#13#10, #10).Split([#10])[pN - 1];
end;

/// <summary>The part of SetupFixture that exercises the with-statement variants and the loaded-twice arm.</summary>
procedure RunWith(pRec: TC4Rec; var pCtx: TCtx; const pWrong: string; const pHashHex: string; const pHashedFile: string);
begin
  Verify(pRec, pCtx, 'none (POSITIVE CONTROL)', NewFixture(pCtx.Fx, 'none', 0, ''), 2);
  var HashedPub: string:= Verify(pRec, pCtx, 'hashed', pHashedFile, 1);
  pRec.Add('hashed : the UNMARKED line 13 is still published (not a blanket drop)', (',' + HashedPub + ',').Contains(',13,'), 'lsp=[' + HashedPub + ']');
  Verify(pRec, pCtx, 'other rule', NewFixture(pCtx.Fx, 'other', 11, '  with X do  // dl:ok empty-except@' + pHashHex), 2);
  Verify(pRec, pCtx, 'placeholder', NewFixture(pCtx.Fx, 'placeholder', 11, '  with X do  // dl:ok with-statement@0000'), 2);
  Verify(pRec, pCtx, 'stale hash', NewFixture(pCtx.Fx, 'stale', 11, '  with X do  // dl:ok with-statement@' + pWrong), 2);
  Verify(pRec, pCtx, 'no hash', NewFixture(pCtx.Fx, 'nohash', 11, '  with X do  // dl:ok with-statement'), 1);
  Verify(pRec, pCtx, 'legacy ignore', NewFixture(pCtx.Fx, 'ignore', 11, '  with X do  // drag-lint:ignore with-statement'), 1);
  Verify(pRec, pCtx, 'span end line', NewFixture(pCtx.Fx, 'span', 12, '    Free;  // dl:ok with-statement@' + pHashHex), 1);
end;

/// <summary>I1: duplicate-code (clone) findings honour a marker on EITHER end.</summary>
procedure RunDup(pRec: TC4Rec; var pCtx: TCtx; const pWrong: string);
begin
  pCtx.Rule:= 'duplicate-code';
  var DupNone: string:= NewDupFixture(pCtx.Fx, 'dupnone');
  var Raw: string;
  var Cli0: string:= CliLines(pCtx, DupNone, @Raw);
  pRec.Add('SETUP: lint reports exactly one duplicate-code finding', (Cli0 <> '') and not Cli0.Contains(','), 'cli=[' + Cli0 + ']');
  if (Cli0 = '') or Cli0.Contains(',') then
    Exit;
  var Anchor: Integer:= StrToInt(Cli0);
  Verify(pRec, pCtx, 'dup none (POSITIVE CONTROL)', DupNone, 1);
  var DupA: string:= NewDupFixture(pCtx.Fx, 'dupanchor');
  Allow(pCtx, DupA, Anchor, pCtx.Rule);
  pRec.Add('SETUP: allow wrote the anchor marker', TRegEx.IsMatch(LineText(DupA, Anchor), 'dl:ok duplicate-code@[0-9a-f]{4}'));
  Verify(pRec, pCtx, 'dup marker on the ANCHOR end', DupA, 0);
  var Partner: Integer:= 0;
  var M: TMatch:= TRegEx.Match(Raw, 'also at [^"]*?:(\d+)');
  if M.Success then
    Partner:= StrToInt(M.Groups[1].Value);
  pRec.Add('SETUP: the partner line is known', Partner > 0, 'partner=' + IntToStr(Partner));
  if Partner <= 0 then
    Exit;
  var DupB: string:= NewDupFixture(pCtx.Fx, 'duppartner');
  Allow(pCtx, DupB, Partner, pCtx.Rule);
  pRec.Add('SETUP: allow wrote the partner marker', TRegEx.IsMatch(LineText(DupB, Partner), 'dl:ok duplicate-code@[0-9a-f]{4}'));
  Verify(pRec, pCtx, 'dup marker on the PARTNER end', DupB, 0);
  var DupS: string:= NewDupFixture(pCtx.Fx, 'dupstale');
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= TFile.ReadAllText(DupS, TEncoding.ASCII);
    Ls[Partner - 1]:= Ls[Partner - 1] + '  // dl:ok duplicate-code@' + pWrong;
    TFile.WriteAllText(DupS, Ls.Text, TEncoding.ASCII);
  finally
    Ls.Free;
  end;
  Verify(pRec, pCtx, 'dup STALE partner hash suppresses nothing', DupS, 1);
end;

/// <summary>The routine fixture of the I2 round trips (a try..except with a bare except and ten parameters).</summary>
function NewRoutineFixture(pFx: TC4Fx; const pName: string): string;
begin
  pFx.Put(pName + '\uP.pas', 'unit uP;'#10#10'interface'#10#10'procedure A(X: TObject; B, C, D, E, F, G, H, I, J: Integer);'#10#10'implementation'#10#10 +
    'procedure A(X: TObject; B, C, D, E, F, G, H, I, J: Integer);'#10'begin'#10'  try'#10'    X.Free;'#10'  except'#10'    X := nil;'#10'  end;'#10'end;'#10#10'end.'#10);
  TT4s1.Idx(pFx, pFx.P(pName), pFx.P(pName + '\fx.sqlite'));
  Result:= pFx.P(pName + '\uP.pas');
end;

/// <summary>I2: codeAction hashes the way verification does (bare-except, a metric rule) and a metric diagnostic WITHOUT data.metric gets no marker action.</summary>
procedure RunI2(pRec: TC4Rec; var pCtx: TCtx);
begin
  pCtx.Fx.Put('cabare\drag-lint-lint.json', '{ "enabled": ["bare-except"] }');
  pCtx.Fx.Put('cametric\drag-lint-lint.json', '{ "enabled": ["too-many-parameters"] }'); { OFF by default since 2.13 }
  RoundTrip(pRec, pCtx, 'bare-except (anchor on the lone except)', NewRoutineFixture(pCtx.Fx, 'cabare'), 'bare-except');
  pCtx.Full:= True;  // routine-metric rules reach the gutter only through the full-rules path
  RoundTrip(pRec, pCtx, 'metric rule too-many-parameters', NewRoutineFixture(pCtx.Fx, 'cametric'), 'too-many-parameters');
  pCtx.Rule:= 'too-many-parameters';
  var Nm: string:= NewRoutineFixture(pCtx.Fx, 'canometric');
  var Rng: string:= '{"start":{"line":8,"character":0},"end":{"line":8,"character":9}}';
  var R: TT4fRpcResult:= Lsp(pCtx, Nm, CodeActionFrame(TT4fRpc.FileUri(Nm), '{"range":' + Rng + ',"severity":3,"source":"drag-lint","code":"too-many-parameters","message":"too many parameters"}', Rng));
  try
    var Acts: TArray<TJSONValue>:= TT4s3.Elems(R.ResultOf(2));
    var Marks: Integer:= 0;
    for var A: TJSONValue in Acts do
      if TT4s1.Str(A, 'command.command') <> 'drag-lint.disableRule' then
        Inc(Marks);
    pRec.Add('metric rule without data.metric : NO marker action offered', (R.Response(2) <> nil) and (Marks = 0));
    pRec.Add('metric rule without data.metric : unit + project disable still offered', Length(Acts) - Marks = 2);
  finally
    R.Free;
  end;
end;

procedure TDLT4fs3LspDlokFilteringGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-dlok');
  try
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["with-statement"] }'); { OFF by default since 2.12 }
    var Ctx: TCtx;
    Ctx.Fx:= Fx;
    Ctx.Exe:= TT3.Exe;
    Ctx.Rule:= Rule1;
    Ctx.Full:= False;
    var HashedFile: string:= NewFixture(Fx, 'hashed', 0, '');
    Allow(Ctx, HashedFile, 11, Rule1);  // dl:ok magic-literal@3374 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var M: TMatch:= TRegEx.Match(LineText(HashedFile, 11), 'dl:ok with-statement@([0-9a-f]{4})');  // dl:ok magic-literal@6dbb -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    FRec.Add('SETUP: allow --apply wrote a hashed marker on line 11', M.Success, LineText(HashedFile, 11));  // dl:ok magic-literal@6a0c -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var HashHex: string:= if M.Success then M.Groups[1].Value else '';  // no marker: the SETUP check above failed; the hash checks then fail on ''
    var Wrong: string:= (if HashHex = 'beef' then 'cafe' else 'beef');
    RunWith(FRec, Ctx, Wrong, HashHex, HashedFile);
    // a rule loaded TWICE: the engine staged with a nested rules\rules\ copy
    var DupDir: string:= Fx.P('dup-engine');
    var DupExe: string:= TT4s1.EngineCopy(DupDir);
    var ExeDir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(TT3.Exe));
    var NestedRules: string:= TPath.Combine(TPath.Combine(DupDir, 'rules'), 'rules');
    for var F: string in TDirectory.GetFiles(TPath.Combine(ExeDir, 'rules'), '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(NestedRules, F.Substring(TPath.Combine(ExeDir, 'rules').Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
    FRec.Add('SETUP: the staged engine holds the rule twice', Length(TDirectory.GetFiles(TPath.Combine(DupDir, 'rules'), Rule1 + '.scm', TSearchOption.soAllDirectories)) = 2);
    var RealExe: string:= Ctx.Exe;
    Ctx.Exe:= DupExe;
    Verify(FRec, Ctx, 'rule loaded twice (POSITIVE CONTROL shape)', NewFixture(Fx, 'duprule', 0, ''), 2);
    Verify(FRec, Ctx, 'rule loaded twice, hashed marker', HashedFile, 1);
    Ctx.Exe:= RealExe;
    // the plugin path: codeAction -> apply edit -> save -> republish
    var CaFile: string:= NewFixture(Fx, 'codeaction', 0, '');
    var CaDiag: string:= '{"range":{"start":{"line":10,"character":2},"end":{"line":11,"character":9}},"severity":3,"source":"drag-lint","code":"with-statement",' +
      '"message":"''with'' statement makes symbol scope ambiguous"}';
    var R: TT4fRpcResult:= Lsp(Ctx, CaFile, CodeActionFrame(TT4fRpc.FileUri(CaFile), CaDiag, '{"start":{"line":10,"character":2},"end":{"line":11,"character":9}}'));
    try
      var Edit: TJSONValue:= FirstEdit(R, 2);
      FRec.Add('codeAction returned a text edit', Edit <> nil, (if Edit <> nil then TT4s1.Str(Edit, 'newText') else 'no edit'));
      if Edit <> nil then
      begin
        ApplyEdit(CaFile, Edit);
        var Ca: string:= Verify(FRec, Ctx, 'codeaction (after save)', CaFile, 1);
        FRec.Add('codeaction : the other finding (line 13) is still published', (',' + Ca + ',').Contains(',13,'), 'lsp=[' + Ca + ']');
      end;
    finally
      R.Free;
    end;
    RunDup(FRec, Ctx, Wrong);
    Ctx.Full:= False;
    RunI2(FRec, Ctx);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspDlokFilteringGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspDlokFilteringGuardTest.T1LspDlokFilteringCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;


/// <summary>The two check ids Verify adds for one variant.</summary>
procedure AddV(var pIds: TArray<string>; const pName: string; pExpect: Integer; const pRule: string);
begin
  pIds:= pIds + [pName + ' : LSP publishes ' + IntToStr(pExpect) + ' ' + pRule, pName + ' : parity with lint --json'];
end;

/// <summary>Every check id of the runner, in its order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['SETUP: allow --apply wrote a hashed marker on line 11'];
  AddV(Result, 'none (POSITIVE CONTROL)', 2, Rule1);
  AddV(Result, 'hashed', 1, Rule1);
  Result:= Result + ['hashed : the UNMARKED line 13 is still published (not a blanket drop)'];
  AddV(Result, 'other rule', 2, Rule1);
  AddV(Result, 'placeholder', 2, Rule1);
  AddV(Result, 'stale hash', 2, Rule1);
  AddV(Result, 'no hash', 1, Rule1);
  AddV(Result, 'legacy ignore', 1, Rule1);
  AddV(Result, 'span end line', 1, Rule1);
  Result:= Result + ['SETUP: the staged engine holds the rule twice'];
  AddV(Result, 'rule loaded twice (POSITIVE CONTROL shape)', 2, Rule1);
  AddV(Result, 'rule loaded twice, hashed marker', 1, Rule1);
  Result:= Result + ['codeAction returned a text edit'];
  AddV(Result, 'codeaction (after save)', 1, Rule1);
  Result:= Result + ['codeaction : the other finding (line 13) is still published', 'SETUP: lint reports exactly one duplicate-code finding'];
  AddV(Result, 'dup none (POSITIVE CONTROL)', 1, 'duplicate-code');
  Result:= Result + ['SETUP: allow wrote the anchor marker'];
  AddV(Result, 'dup marker on the ANCHOR end', 0, 'duplicate-code');
  Result:= Result + ['SETUP: the partner line is known', 'SETUP: allow wrote the partner marker'];
  AddV(Result, 'dup marker on the PARTNER end', 0, 'duplicate-code');
  AddV(Result, 'dup STALE partner hash suppresses nothing', 1, 'duplicate-code');
  Result:= Result + ['bare-except (anchor on the lone except) : the finding is published', 'bare-except (anchor on the lone except) : codeAction returned a text edit'];
  AddV(Result, 'bare-except (anchor on the lone except) (after save)', 0, 'bare-except');
  Result:= Result + ['metric rule too-many-parameters : the finding is published', 'metric rule too-many-parameters : codeAction returned a text edit'];
  AddV(Result, 'metric rule too-many-parameters (after save)', 0, 'too-many-parameters');
  Result:= Result + ['metric rule without data.metric : NO marker action offered', 'metric rule without data.metric : unit + project disable still offered'];
end;

initialization
  TC4Registry.Add('T1LspDlokFilteringCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspDlokFilteringGuardTest);

end.
