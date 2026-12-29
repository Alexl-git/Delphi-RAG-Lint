unit DLT.T4fs3.LspFixCodeActionGuard;

/// <summary>Twin of run_lsp_fix_code_action_guard.ps1: textDocument/codeAction offers "Fix: &lt;rule&gt;" quick-fixes (mixed-case-hex, length-zero-compare, deprecated-rtl-function) beside "Mark as reviewed", on the requested line only; applying the action's edit gives byte for byte what `lint --fix --fix-line --fix-rule --apply` writes and the finding is gone on a re-lint; the BUFFER, not the disk, decides (a stale span declines); a rule off the allowlist keeps only "Mark as reviewed"; a risky fix and another server's diagnostic never get a Fix.</summary>
/// <remarks>Same 38 checks as the runner (1:1; the runner's ApplyEdit check is named per rule here, and its loop over the three rules is unrolled). Eleven scripted LSP sessions (didOpen [+ codeAction]; stdin from a file, spawned private engine, `--full-rules` as the VS Code extension runs it, one plain) and spawned `lint` calls on a scratch fixture DB; the CLI side works on scratch copies. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_fix_code_action_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspFixCodeActionGuardTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckRule(pFx: TC4Fx; const pRule, pNeedle, pWant, pDiags: string);
    procedure CheckBuffer(pFx: TC4Fx; const pDiags: string);
    procedure CheckAllowlist(pFx: TC4Fx);
  public
    /// <summary>Runs the sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspFixCodeActionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  SrcLf =
    'unit uFx;'#10#10'interface'#10#10'function Probe(const S: string; P: PChar): Integer;'#10#10'implementation'#10#10'function Probe(const S: string; P: PChar): Integer;'#10 +
    'var'#10'  Str: string;'#10'begin'#10'  Result:= $Ff;'#10'  Str:= S;'#10'  if Length(Str) = 0 then Result:= 0;'#10'  Str:= StrPas(P);'#10'  if Str = S then Str:= Str;'#10'end;'#10#10'end.'#10;
  ActionId = 11;
  Rules: array[0..2] of string = ('mixed-case-hex', 'length-zero-compare', 'deprecated-rtl-function');
  Needles: array[0..2] of string = ('Result:= $Ff', 'if Length(Str) = 0', 'StrPas(P)');
  Wants: array[0..2] of string = ('$FF', 'if Str = ''''', 'Str:= string(P)');

var
  GBody: string;
  GUri: string;

/// <summary>The didOpen notification of pText.</summary>
function OpenReq(const pText: string): TT4fLspReq;
begin
  Result:= TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(GUri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(pText) + '}}');
end;

/// <summary>A codeAction request on pLine (0-based) with the diagnostics JSON array pDiags as context.</summary>
function ActionReq(pLine: Integer; const pDiags: string): TT4fLspReq;
begin
  Result:= TT4fLspReq.Req('textDocument/codeAction', '{"textDocument":{"uri":' + TT4fRpc.JStr(GUri) + '},"range":{"start":{"line":' + IntToStr(pLine) +
    ',"character":0},"end":{"line":' + IntToStr(pLine) + ',"character":0}},"context":{"diagnostics":' + pDiags + '}}');
end;

/// <summary>A session on pFx: didOpen of pText plus pExtraReqs, with the given extra args.</summary>
function Session(pFx: TC4Fx; const pReqs: array of TT4fLspReq; const pExtra: array of string): TT4fRpcResult;
begin
  Result:= TT4fRpc.LspSession(TT3.Exe, pFx.Work, pFx.Db, pReqs, pExtra);
end;

/// <summary>The "title" of every code action of request ActionId, joined by ' | '.</summary>
function Titles(pR: TT4fRpcResult): string;
begin
  Result:= TT4s3.Join(TT4s3.Elems(pR.ResultOf(ActionId)), 'title');
  Result:= Result.Replace(',', ' | ');
end;

/// <summary>True when the titles list contains the exact title pTitle.</summary>
function HasTitle(pR: TT4fRpcResult; const pTitle: string): Boolean;
begin
  Result:= False;
  for var V: TJSONValue in TT4s3.Elems(pR.ResultOf(ActionId)) do
    if TT4s1.Str(V, 'title') = pTitle then
      Exit(True);
end;

/// <summary>The code action titled pTitle, nil when none.</summary>
function ActionOf(pR: TT4fRpcResult; const pTitle: string): TJSONValue;
begin
  Result:= nil;
  for var V: TJSONValue in TT4s3.Elems(pR.ResultOf(ActionId)) do
    if TT4s1.Str(V, 'title') = pTitle then
      Exit(V);
end;

/// <summary>The TextEdit array of an action's edit.changes[uri].</summary>
function EditsOf(pAct: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  if pAct is TJSONObject then
  begin
    var E: TJSONValue:= TJSONObject(pAct).GetValue('edit');
    if E is TJSONObject then
    begin
      var C: TJSONValue:= TJSONObject(E).GetValue('changes');
      if C is TJSONObject then
        Result:= TT4s3.Elems(TJSONObject(C).GetValue(GUri));
    end;
  end;
end;

/// <summary>Applies one LSP TextEdit to CRLF text.</summary>
function ApplyEdit(const pText: string; pEdit: TJSONValue): string;
begin
  var Ls: TArray<string>:= pText.Split([#13#10]);
  var Ln: Integer:= StrToIntDef(TT4s1.Str(pEdit, 'range.start.line'), 0);
  var From: Integer:= StrToIntDef(TT4s1.Str(pEdit, 'range.start.character'), 0);
  var To_: Integer:= StrToIntDef(TT4s1.Str(pEdit, 'range.end.character'), 0);
  Ls[Ln]:= Ls[Ln].Substring(0, From) + TT4s1.Str(pEdit, 'newText') + Ls[Ln].Substring(To_);
  Result:= string.Join(#13#10, Ls);
end;

/// <summary>0-based line of the first line of pText (CRLF) containing pNeedle.</summary>
function LineOf(const pText, pNeedle: string): Integer;
begin
  Result:= TT4s1.Line0(pText, pNeedle);
end;

procedure TDLT4fs3LspFixCodeActionGuardTest.CheckRule(pFx: TC4Fx; const pRule, pNeedle, pWant, pDiags: string);
begin
  var Line: Integer:= LineOf(GBody, pNeedle);
  var R: TT4fRpcResult:= Session(pFx, [OpenReq(GBody), ActionReq(Line, pDiags)], ['--full-rules']);
  try
    { 2.7: the fix of deprecated-rtl-function is certain place by place only, and the title says so }
  var Act: TJSONValue:= ActionOf(R, 'Fix: ' + pRule + (if pRule = 'deprecated-rtl-function' then ' (possible fix: the result can change for some input)' else ''));
    FRec.Add(pRule + ': a Fix action is offered', Act <> nil, 'titles=' + Titles(R));
    FRec.Add(pRule + ': Mark as reviewed still there', HasTitle(R, 'Mark as reviewed: ' + pRule));
    if Act = nil then
      Exit;
    FRec.Add(pRule + ': kind quickfix', TT4s1.Str(Act, 'kind') = 'quickfix');
    var Edits: TArray<TJSONValue>:= EditsOf(Act);
    FRec.Add(pRule + ': one edit, on the document''s URI', Length(Edits) = 1);
    if Length(Edits) <> 1 then
      Exit;
    FRec.Add(pRule + ': the edit stays on one line', TT4s1.Str(Edits[0], 'range.end.line') = TT4s1.Str(Edits[0], 'range.start.line'));
    var Applied: string:= ApplyEdit(GBody, Edits[0]);
    FRec.Add(pRule + ': the edit does the job', Applied.Contains(pWant), Applied.Split([#13#10])[Line]);
    // The bytes: what the batch fixer writes for this one finding.
    pFx.Put('cli-' + pRule + '\uFx.pas', GBody);
    var Copy: string:= pFx.P('cli-' + pRule + '\uFx.pas');
    TT3.Go(pFx, ['lint', '--in', Copy, '--db', TT4fDb.Guard(pFx.Db), '--fix', '--fix-line', IntToStr(Line + 1), '--fix-rule', pRule, '--apply', '--no-backup', '--no-compile-gate']);
    var CliText: string:= TFile.ReadAllText(Copy, TEncoding.ASCII);
    FRec.Add(pRule + ': byte-identical to lint --fix --apply', CliText = Applied, 'cli=[' + CliText.Split([#13#10])[Line] + '] lsp=[' + Applied.Split([#13#10])[Line] + ']');
    var Keep: TJSONValue;
    var Relint: TArray<TJSONValue>:= TT4s1.Rows(TT3.Go(pFx, ['lint', Copy, '--db', TT4fDb.Guard(pFx.Db), '--json']).StdOut, Keep);
    try
      var Gone: Boolean:= True;
      for var V: TJSONValue in Relint do
        if TT4s1.Str(V, 'rule') = pRule then
          Gone:= False;
      FRec.Add(pRule + ': re-lint sees it gone, and still sees the others', Gone and (Length(Relint) >= 1), 'rules=' + TT4s3.Join(Relint, 'rule'));
    finally
      Keep.Free;
    end;
  finally
    R.Free;
  end;
end;

procedure TDLT4fs3LspFixCodeActionGuardTest.CheckBuffer(pFx: TC4Fx; const pDiags: string);
begin
  var Line: Integer:= LineOf(GBody, 'Result:= $Ff');
  var Stale: string:= GBody.Replace('Result:= $Ff', 'Result:= 255');
  var Rs: TT4fRpcResult:= Session(pFx, [OpenReq(Stale), ActionReq(Line, pDiags)], ['--full-rules']);
  try
    FRec.Add('stale span: no Fix action', ActionOf(Rs, 'Fix: mixed-case-hex') = nil, 'titles=' + Titles(Rs));
    FRec.Add('stale span: answered, no error', (Rs.Response(ActionId) <> nil) and (Rs.ErrorOf(ActionId) = nil));
  finally
    Rs.Free;
  end;
  var Ro: TT4fRpcResult:= Session(pFx, [OpenReq(GBody.Replace('Result:= $Ff', 'Result:= $fF')), ActionReq(Line, pDiags)], ['--full-rules']);
  try
    var Acto: TJSONValue:= ActionOf(Ro, 'Fix: mixed-case-hex');
    var Ed: TArray<TJSONValue>:= EditsOf(Acto);
    FRec.Add('the buffer is what the edit reads', (Acto <> nil) and (Length(Ed) > 0) and (TT4s1.Str(Ed[0], 'newText') = '$FF'), 'titles=' + Titles(Ro));
  finally
    Ro.Free;
  end;
  var Rr: TT4fRpcResult:= Session(pFx, [OpenReq(GBody), ActionReq(Line + 1, pDiags)], ['--full-rules']);
  try
    FRec.Add('another line requested: no Fix action for this finding', ActionOf(Rr, 'Fix: mixed-case-hex') = nil);
  finally
    Rr.Free;
  end;
end;

procedure TDLT4fs3LspFixCodeActionGuardTest.CheckAllowlist(pFx: TC4Fx);
begin
  var Line: Integer:= LineOf(GBody, 'if Str = S then Str:= Str');
  var Rng: string:= '"range":{"start":{"line":' + IntToStr(Line) + ',"character":2},"end":{"line":' + IntToStr(Line) + ',"character":20}},"severity":2,';
  var Ra: TT4fRpcResult:= Session(pFx, [OpenReq(GBody), ActionReq(Line, '[{' + Rng + '"source":"drag-lint","code":"self-assignment","message":"self"},{' + Rng +
    '"source":"drag-lint","code":"bare-except","message":"risky"}]')], ['--full-rules']);
  try
    FRec.Add('POSITIVE CONTROL: Mark as reviewed offered for the unlisted rule', HasTitle(Ra, 'Mark as reviewed: self-assignment'), 'titles=' + Titles(Ra));
    FRec.Add('no Fix action for a rule off the list', not HasTitle(Ra, 'Fix: self-assignment'));
    FRec.Add('no Fix action for a risky fix', not HasTitle(Ra, 'Fix: bare-except'));
  finally
    Ra.Free;
  end;
  var Rf: TT4fRpcResult:= Session(pFx, [OpenReq(GBody), ActionReq(Line, '[{' + Rng + '"source":"DelphiLSP","code":"mixed-case-hex","message":"not ours"}]')], ['--full-rules']);
  try
    FRec.Add('a diagnostic another server published: no Fix action', not HasTitle(Rf, 'Fix: mixed-case-hex'));
  finally
    Rf.Free;
  end;
end;

procedure TDLT4fs3LspFixCodeActionGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-fixca');
  try
    GBody:= SrcLf.Replace(#10, #13#10);
    Fx.Put('src\uFx.pas', SrcLf);
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["deprecated-rtl-function", "length-zero-compare"] }'); { OFF by default since 2.12 }
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    GUri:= TT4fRpc.FileUri(Fx.P('src\uFx.pas'));
    var First: TT4fRpcResult:= Session(Fx, [OpenReq(GBody)], ['--full-rules']);
    var Diags: TJSONArray:= TJSONArray.Create;
    try
      for var N: TJSONObject in First.Notifications('textDocument/publishDiagnostics') do
        if TT4s1.Str(N, 'params.uri').EndsWith('uFx.pas') then
        begin
          Diags.Free;
          Diags:= TJSONArray(TJSONObject(N.GetValue('params')).GetValue('diagnostics').Clone);
        end;
      var All: string:= Diags.ToString;
      var Hex: Integer:= 0;
      for var D: TJSONValue in Diags do
        if TT4s1.Str(D, 'code') = 'mixed-case-hex' then
          Inc(Hex);
      for var I: Integer:= 0 to High(Rules) do
      begin
        var Cnt: Integer:= 0;
        for var D: TJSONValue in Diags do
          if TT4s1.Str(D, 'code') = Rules[I] then
            Inc(Cnt);
        FRec.Add(Rules[I] + ': the server publishes it', Cnt = 1, 'count=' + IntToStr(Cnt));
        if Cnt = 1 then
          CheckRule(Fx, Rules[I], Needles[I], Wants[I], All);
      end;
      var Plain: TT4fRpcResult:= Session(Fx, [OpenReq(GBody)], []);
      try
        var PlainDiags: string:= '[]';
        var PlainHex: Integer:= 0;
        var PN: TArray<TJSONObject>:= Plain.Notifications('textDocument/publishDiagnostics');
        for var N: TJSONObject in PN do
          if TT4s1.Str(N, 'params.uri').EndsWith('uFx.pas') then
          begin
            PlainDiags:= TJSONObject(N.GetValue('params')).GetValue('diagnostics').ToString;
            PlainHex:= 0;
            for var D: TJSONValue in TT4s3.Elems(TJSONObject(N.GetValue('params')).GetValue('diagnostics')) do
              if TT4s1.Str(D, 'code') = 'mixed-case-hex' then
                Inc(PlainHex);
          end;
        FRec.Add('plain lsp publishes mixed-case-hex', PlainHex = 1, 'count=' + IntToStr(PlainHex));
        var Rp: TT4fRpcResult:= Session(Fx, [OpenReq(GBody), ActionReq(LineOf(GBody, 'Result:= $Ff'), PlainDiags)], []);
        try  // dl:ok nested-try-depth@8d35 -- REVIEWED 2026-12-08 DTEST4F: scratch folder, session result and per-arm result each need their own try-finally; splitting the arm across routines would scatter the runner's check order
          FRec.Add('plain lsp offers Fix: mixed-case-hex', ActionOf(Rp, 'Fix: mixed-case-hex') <> nil, 'titles=' + Titles(Rp));
        finally
          Rp.Free;
        end;
      finally
        Plain.Free;
      end;
      if Hex = 1 then
      begin
        var HexOnly: string:= '[';
        for var D: TJSONValue in Diags do
          if TT4s1.Str(D, 'code') = 'mixed-case-hex' then
            HexOnly:= HexOnly + D.ToString;  // dl:ok concat-in-loop@3004 -- REVIEWED 2026-12-08 DTEST4F: a handful of strings built for a failure message or id list
        CheckBuffer(Fx, HexOnly + ']');
      end;
      CheckAllowlist(Fx);
    finally
      Diags.Free;
      First.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspFixCodeActionGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspFixCodeActionGuardTest.T1LspFixCodeActionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspFixCodeActionCheck', ['fixture indexed',
    'mixed-case-hex: the server publishes it', 'mixed-case-hex: a Fix action is offered', 'mixed-case-hex: Mark as reviewed still there', 'mixed-case-hex: kind quickfix',
    'mixed-case-hex: one edit, on the document''s URI', 'mixed-case-hex: the edit stays on one line', 'mixed-case-hex: the edit does the job',
    'mixed-case-hex: byte-identical to lint --fix --apply', 'mixed-case-hex: re-lint sees it gone, and still sees the others',
    'length-zero-compare: the server publishes it', 'length-zero-compare: a Fix action is offered', 'length-zero-compare: Mark as reviewed still there',
    'length-zero-compare: kind quickfix', 'length-zero-compare: one edit, on the document''s URI', 'length-zero-compare: the edit stays on one line',
    'length-zero-compare: the edit does the job', 'length-zero-compare: byte-identical to lint --fix --apply', 'length-zero-compare: re-lint sees it gone, and still sees the others',
    'deprecated-rtl-function: the server publishes it', 'deprecated-rtl-function: a Fix action is offered', 'deprecated-rtl-function: Mark as reviewed still there',
    'deprecated-rtl-function: kind quickfix', 'deprecated-rtl-function: one edit, on the document''s URI', 'deprecated-rtl-function: the edit stays on one line',
    'deprecated-rtl-function: the edit does the job', 'deprecated-rtl-function: byte-identical to lint --fix --apply',
    'deprecated-rtl-function: re-lint sees it gone, and still sees the others',
    'plain lsp publishes mixed-case-hex', 'plain lsp offers Fix: mixed-case-hex', 'stale span: no Fix action', 'stale span: answered, no error',
    'the buffer is what the edit reads', 'another line requested: no Fix action for this finding',
    'POSITIVE CONTROL: Mark as reviewed offered for the unlisted rule', 'no Fix action for a rule off the list', 'no Fix action for a risky fix',
    'a diagnostic another server published: no Fix action']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspFixCodeActionGuardTest);

end.
