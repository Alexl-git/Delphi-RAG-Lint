unit DLT.T4fs4.LspRemoveUnusedImportsCodeActionGuard;

/// <summary>Twin of run_lsp_remove_unused_imports_code_action_guard.ps1: auto uses on save, the REMOVE half. textDocument/codeAction with
/// context.only = ['source.removeUnusedImports'] returns ONE source action that removes the dead imports, but only behind the drop gate (D2: the
/// buffer's hash equals the indexed hash AND the whole index is fresh). P1 fresh index, buffer = disk: one source action, its applied edit equals
/// `lint --fix --apply` byte for byte, gate line buffer=True fresh=True; P2 light bulb (no only): no source action, the quickfix makes the same
/// text; N1 unsaved ref into uDead: no source action; N2 stale index: none; N3 initialization section: reported at INFO, no source action;
/// N4 a {$IFNDEF} in the uses clause: none; N5 a unit used only by the sibling .dfm is neither reported nor removed.</summary>
/// <remarks>28 tests, 1:1 with the runner's Check lines. Scripted `lsp --db` sessions (stdin from a file, one spawned engine each); every N case
/// keeps its positive-control half. The gate lines are read from the child's stderr. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_remove_unused_imports_code_action_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspRemoveUnusedImportsCodeActionGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspRemoveUnusedImportsCodeActionGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  KIND = 'source.removeUnusedImports';
  CRLF = #13#10;
  ID_ACTION = 2;
  ID_SHUT = 99;
  SEV_INFO = 3;
  SEV_WARN = 2;
  RANGE_END_LINE = 200;
  TOUCH_MINUTES = 5;
  ID_P1A = 'P1 POSITIVE CONTROL: lint reports uDead as unused';
  ID_P1B = 'P1 fresh index, buffer = disk -> exactly one source.removeUnusedImports';
  ID_P1C = 'P1 gate line on stderr: buffer=True fresh=True';
  ID_P1D = 'P1 the edit removes uDead and keeps uOther';
  ID_P1E = 'P1 POSITIVE CONTROL: lint --fix changed the file';
  ID_P1F = 'P1 applied edit equals lint --fix output byte for byte';
  ID_P2A = 'P2 light bulb (no only) -> no source action';
  ID_P2B = 'P2 light bulb offers the Remove unused unit quickfix';
  ID_P2C = 'P2 quickfix makes the same text';
  ID_N1A = 'N1 fixture: the buffer differs from disk';
  ID_N1B = 'N1 buffer newer than index (DeadProc just typed) -> NO source action';
  ID_N1C = 'N1 POSITIVE CONTROL: the quickfix is still offered';
  ID_N1D = 'N1 gate line: buffer=False';
  ID_N2A = 'N2 stale index (sibling touched) -> NO source action';
  ID_N2B = 'N2 POSITIVE CONTROL: the quickfix is still offered';
  ID_N2C = 'N2 gate line: buffer=True fresh=False';
  ID_N3A = 'N3 POSITIVE CONTROL: uDead is still reported, at INFO severity (L-RULE 734663bb)';
  ID_N3B = 'N3 no warning-level finding for the init-section unit';
  ID_N3C = 'N3 initialization section -> NO source action';
  ID_N3D = 'N3 POSITIVE CONTROL: the gate was open (so only the exclusion stopped it)';
  ID_N4A = 'N4 POSITIVE CONTROL: lint reports uDead inside the {$IFNDEF}';
  ID_N4B = 'N4 {$ directive in the uses clause -> NO source action';
  ID_N4C = 'N4 POSITIVE CONTROL: the quickfix is still offered';
  ID_N4D = 'N4 gate line: directive=True';
  ID_N5A = 'N5 uWidgets (used by the .dfm only) is not reported';
  ID_N5B = 'N5 POSITIVE CONTROL: uDeadImport in the same clause IS reported';
  ID_N5C = 'N5 POSITIVE CONTROL: one source action (for uDeadImport)';
  ID_N5D = 'N5 the source action keeps uWidgets and drops uDeadImport';

type
  /// <summary>One codeAction session: every action (Got = False when unanswered) and stderr; owns its JSON.</summary>
  TCa = class
  public
    Own: TObjectList<TJSONValue>;
    Got: Boolean;
    All: TArray<TJSONObject>;
    Err: string;
    constructor Create;
    destructor Destroy; override;
    function SourceCount: Integer;
    function Quickfixes: TArray<TJSONObject>;
  end;

constructor TCa.Create;
begin
  inherited Create;
  Own:= TObjectList<TJSONValue>.Create(True);
end;

destructor TCa.Destroy;
begin
  Own.Free;
  inherited Destroy;
end;

function TCa.SourceCount: Integer;
begin
  Result:= 0;
  for var A: TJSONObject in All do
    if A.GetValue<string>('kind', '') = KIND then
      Inc(Result);
end;

function TCa.Quickfixes: TArray<TJSONObject>;
begin
  Result:= nil;
  for var A: TJSONObject in All do
    if (A.GetValue<string>('kind', '') = 'quickfix') and TS2.Rx(A.GetValue<string>('title', ''), '^Remove unused unit') then
      Result:= Result + [A];
end;

/// <summary>The runners' Emit: lines joined and CRLF-terminated.</summary>
procedure Emit(pFx: TC4Fx; const pName: string; const pLines: array of string);
begin
  pFx.Put(pName, string.Join(#10, pLines) + #10);
end;

/// <summary>The runners' Index-Case: `index pDir --db pDir\app.sqlite`.</summary>
function IndexCase(pFx: TC4Fx; const pDir: string): string;
begin
  Result:= TPath.Combine(pDir, 'app.sqlite');
  TS2.Index(pFx, pDir, Result);
end;

/// <summary>The runners' Get-LintDiags: `lint unit --db --json --rule unused-unit-in-uses` mapped to LSP diagnostics (JSON texts of the objects),
/// the way TLspCompletion.DiagnosticsFromLintJson maps it.</summary>
function GetLintDiags(pFx: TC4Fx; const pDir, pDb, pUnit: string): TArray<string>;
begin
  Result:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TS2.Txt(pFx, ['lint', TPath.Combine(pDir, pUnit), '--db', TT4fDb.Guard(pDb), '--json', '--rule', 'unused-unit-in-uses']));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if V.GetValue<string>('rule', '') = 'unused-unit-in-uses' then
          Result:= Result + ['{"range":{"start":{"line":' + IntToStr(V.GetValue<Integer>('start_line', 1) - 1) + ',"character":' + IntToStr(V.GetValue<Integer>('start_col', 1) - 1) +
            '},"end":{"line":' + IntToStr(V.GetValue<Integer>('end_line', 1) - 1) + ',"character":' + IntToStr(V.GetValue<Integer>('end_col', 1) - 1) + '}},"severity":' +
            IntToStr(if V.GetValue<string>('severity', '') = 'info' then SEV_INFO else SEV_WARN) + ',"source":"drag-lint","code":' + TT4fRpc.JStr(V.GetValue<string>('rule', '')) +
            ',"message":' + TT4fRpc.JStr(V.GetValue<string>('message', '')) + '}'];
  finally
    J.Free;
  end;
end;

/// <summary>Counts diagnostics whose message names pUnit (quoted) at pSeverity (0 = any).</summary>
function CountFor(const pDiags: TArray<string>; const pUnit: string; pSeverity: Integer): Integer;
begin
  Result:= 0;
  for var D: string in pDiags do
  begin
    var O: TJSONObject:= TJSONObject.ParseJSONValue(D) as TJSONObject;
    try
      if TS2.Rx(O.GetValue<string>('message', ''), '''' + pUnit + '''') and ((pSeverity = 0) or (O.GetValue<Integer>('severity', 0) = pSeverity)) then
        Inc(Result);
    finally
      O.Free;
    end;
  end;
end;

/// <summary>The runners' Invoke-CodeAction: open pUnit with pText, ask codeAction over the whole file; pOnly = '' sends no `only`.</summary>
function InvokeCodeAction(pFx: TC4Fx; const pDir, pDb, pUnit, pText: string; const pDiags: TArray<string>; pOnly: Boolean): TCa;
begin
  Result:= TCa.Create;
  var Uri: string:= TS4.Uri(TPath.Combine(pDir, pUnit));
  var Ctx: string:= '{"diagnostics":[' + string.Join(',', pDiags) + ']' + (if pOnly then ',"only":["' + KIND + '"]' else '') + '}';
  var Stdin: string:= TS4.Hdr + TS4.Open(Uri, pText) + TT4fRpc.Frame(TT4fRpc.Msg(ID_ACTION, 'textDocument/codeAction',
    '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"range":{"start":{"line":0,"character":0},"end":{"line":' + IntToStr(RANGE_END_LINE) +
    ',"character":0}},"context":' + Ctx + '}')) + TS4.Tail(ID_SHUT);
  var R: TT4fRpcResult:= TS4.Lsp(pFx, ['--db', TT4fDb.Guard(pDb)], Stdin);
  try
    Result.Err:= R.Proc.StdErr;
    Result.Got:= R.Response(ID_ACTION) <> nil;
    var Res: TJSONValue:= R.ResultOf(ID_ACTION);
    if Res is TJSONArray then
      for var V: TJSONValue in TJSONArray(Res) do
        if V is TJSONObject then
        begin
          var C: TJSONObject:= TJSONObject(V.Clone);
          Result.Own.Add(C);
          Result.All:= Result.All + [C];
        end;
  finally
    R.Free;
  end;
end;

/// <summary>The runners' Apply-Action: every TextEdit of an action (LSP line/character, 0-based) applied back to front.</summary>
function ApplyAction(const pText: string; pAction: TJSONObject): string;
type
  TEdit = record
    A, B: Integer;
    New: string;
  end;
begin
  var Starts: TArray<Integer>:= [0];
  for var K: Integer:= 1 to pText.Length do
    if pText[K] = #10 then
      Starts:= Starts + [K];
  var Edits: TArray<TEdit>:= nil;
  for var P: TJSONPair in pAction.GetValue<TJSONObject>('edit.changes') do
    for var V: TJSONValue in (P.JsonValue as TJSONArray) do
    begin
      var E: TEdit;
      E.A:= Starts[V.GetValue<Integer>('range.start.line')] + V.GetValue<Integer>('range.start.character');
      E.B:= Starts[V.GetValue<Integer>('range.end.line')] + V.GetValue<Integer>('range.end.character');
      E.New:= V.GetValue<string>('newText', '');
      Edits:= Edits + [E];
    end;
  TArray.Sort<TEdit>(Edits, TComparer<TEdit>.Construct(function(const L, R: TEdit): Integer
    begin
      Result:= R.A - L.A;
    end));
  Result:= pText;
  for var E: TEdit in Edits do
    Result:= Result.Substring(0, E.A) + E.New + Result.Substring(E.B);
end;

procedure TDLT4fs4LspRemoveUnusedImportsCodeActionGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4ru');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    var DeadUnit: TArray<string>:= ['unit uDead;', 'interface', 'procedure DeadProc;', 'implementation', 'procedure DeadProc;', 'begin', 'end;', 'end.'];
    var OtherUnit: TArray<string>:= ['unit uOther;', 'interface', 'procedure OtherProc;', 'implementation', 'procedure OtherProc;', 'begin', 'end;', 'end.'];
    var HostUnit: TArray<string>:= ['unit uHost;', 'interface', 'implementation', 'uses', '  uDead,', '  uOther;', 'procedure Run;', 'begin', '  OtherProc;', 'end;', 'end.'];
    // ---- P1 / P2 / N1 / N2: one fixture, the index built once
    var A: string:= Fx.P('a');
    Emit(Fx, 'a\uDead.pas', DeadUnit);
    Emit(Fx, 'a\uOther.pas', OtherUnit);
    Emit(Fx, 'a\uHost.pas', HostUnit);
    var DbA: string:= IndexCase(Fx, A);
    var Disk: string:= Fx.Text('a\uHost.pas');
    var Diags: TArray<string>:= GetLintDiags(Fx, A, DbA, 'uHost.pas');
    FRec.Add(ID_P1A, CountFor(Diags, 'uDead', 0) = 1, 'n=' + IntToStr(Length(Diags)));
    var P1: TCa:= InvokeCodeAction(Fx, A, DbA, 'uHost.pas', Disk, Diags, True);
    var Applied: string:= '';
    var HaveApplied: Boolean:= False;
    try
      FRec.Add(ID_P1B, P1.SourceCount = 1, 'n=' + IntToStr(P1.SourceCount));
      FRec.Add(ID_P1C, TS2.Rx(P1.Err, 'uses-on-save: drop gate buffer=True fresh=True directive=False'));
      if P1.SourceCount = 1 then
      begin
        var Src: TJSONObject:= nil;
        for var X: TJSONObject in P1.All do
          if X.GetValue<string>('kind', '') = KIND then
            Src:= X;
        Applied:= ApplyAction(Disk, Src);
        HaveApplied:= True;
        FRec.Add(ID_P1D, not Applied.Contains('uDead') and Applied.Contains('uOther;'), Applied.Replace(CRLF, '\n'));
        // parity: the same fixture through `lint --fix --apply` in its own directory
        // (--no-compile-gate: no .dproj here; the LSP edit itself is never gated, so parity compares the fixer bytes only)
        var A2: string:= Fx.P('a2');
        Emit(Fx, 'a2\uDead.pas', DeadUnit);
        Emit(Fx, 'a2\uOther.pas', OtherUnit);
        Emit(Fx, 'a2\uHost.pas', HostUnit);
        var DbA2: string:= IndexCase(Fx, A2);
        TS2.Go(Fx, ['lint', TPath.Combine(A2, 'uHost.pas'), '--db', TT4fDb.Guard(DbA2), '--fix', '--apply', '--no-backup', '--no-compile-gate', '--rule', 'unused-unit-in-uses']);
        var Fixed: string:= Fx.Text('a2\uHost.pas');
        FRec.Add(ID_P1E, Fixed <> Disk);
        FRec.Add(ID_P1F, Applied = Fixed, Fixed.Replace(CRLF, '\n'));
      end;
    finally
      P1.Free;
    end;
    var P2: TCa:= InvokeCodeAction(Fx, A, DbA, 'uHost.pas', Disk, Diags, False);
    try
      var Q2: TArray<TJSONObject>:= P2.Quickfixes;
      FRec.Add(ID_P2A, P2.Got and (P2.SourceCount = 0));
      FRec.Add(ID_P2B, Length(Q2) = 1, 'n=' + IntToStr(Length(Q2)));
      if (Length(Q2) = 1) and HaveApplied then
        FRec.Add(ID_P2C, ApplyAction(Disk, Q2[0]) = Applied);
    finally
      P2.Free;
    end;
    var Typed: string:= Disk.Replace('  OtherProc;' + CRLF, '  OtherProc;' + CRLF + '  DeadProc;' + CRLF);
    FRec.Add(ID_N1A, Typed <> Disk);
    var N1: TCa:= InvokeCodeAction(Fx, A, DbA, 'uHost.pas', Typed, Diags, True);
    try
      FRec.Add(ID_N1B, N1.Got and (N1.SourceCount = 0));
      FRec.Add(ID_N1C, Length(N1.Quickfixes) = 1);
      FRec.Add(ID_N1D, TS2.Rx(N1.Err, 'drop gate buffer=False'));
    finally
      N1.Free;
    end;
    TFile.SetLastWriteTime(Fx.P('a\uOther.pas'), IncMinute(Now, TOUCH_MINUTES));
    var N2: TCa:= InvokeCodeAction(Fx, A, DbA, 'uHost.pas', Disk, Diags, True);
    try
      FRec.Add(ID_N2A, N2.Got and (N2.SourceCount = 0));
      FRec.Add(ID_N2B, Length(N2.Quickfixes) = 1);
      FRec.Add(ID_N2C, TS2.Rx(N2.Err, 'drop gate buffer=True fresh=False'));
    finally
      N2.Free;
    end;
    // ---- N3: an initialization section
    var C: string:= Fx.P('c');
    Emit(Fx, 'c\uDead.pas', ['unit uDead;', 'interface', 'procedure DeadProc;', 'implementation', 'procedure DeadProc;', 'begin', 'end;', 'initialization', '  DeadProc;', 'end.']);
    Emit(Fx, 'c\uOther.pas', OtherUnit);
    Emit(Fx, 'c\uHost.pas', HostUnit);
    var DbC: string:= IndexCase(Fx, C);
    var DiagsC: TArray<string>:= GetLintDiags(Fx, C, DbC, 'uHost.pas');
    var N3: TCa:= InvokeCodeAction(Fx, C, DbC, 'uHost.pas', Fx.Text('c\uHost.pas'), DiagsC, True);
    try
      { 2.4 UNUSEDUNIT24 (O-FP4): ids kept for PARITY; the init-section unit is a POSSIBLE warning now (never INFO), and
        N3C -- no source action -- is the guard that matters }
      FRec.Add(ID_N3A, CountFor(DiagsC, 'uDead', SEV_WARN) = 1, 'n=' + IntToStr(Length(DiagsC)));
      FRec.Add(ID_N3B, CountFor(DiagsC, 'uDead', SEV_INFO) = 0);
      FRec.Add(ID_N3C, N3.Got and (N3.SourceCount = 0));
      FRec.Add(ID_N3D, TS2.Rx(N3.Err, 'drop gate buffer=True fresh=True'));
    finally
      N3.Free;
    end;
    // ---- N4: a directive inside the uses clause
    var D: string:= Fx.P('d');
    Emit(Fx, 'd\uDead.pas', DeadUnit);
    Emit(Fx, 'd\uOther.pas', OtherUnit);
    Emit(Fx, 'd\uHost.pas', ['unit uHost;', 'interface', 'implementation', 'uses', '  {$IFNDEF DL_NEVER_DEFINED}', '  uDead,', '  {$ENDIF}', '  uOther;', 'procedure Run;',
      'begin', '  OtherProc;', 'end;', 'end.']);
    var DbD: string:= IndexCase(Fx, D);
    var DiagsD: TArray<string>:= GetLintDiags(Fx, D, DbD, 'uHost.pas');
    FRec.Add(ID_N4A, CountFor(DiagsD, 'uDead', 0) = 1, 'n=' + IntToStr(Length(DiagsD)));
    var N4: TCa:= InvokeCodeAction(Fx, D, DbD, 'uHost.pas', Fx.Text('d\uHost.pas'), DiagsD, True);  // dl:ok duplicate-code@19cc -- REVIEWED 2026-12-08 DTEST4F: parallel per-case sessions transcribed from the runner; sharing the block would hide which case a check belongs to
    try
      FRec.Add(ID_N4B, N4.Got and (N4.SourceCount = 0));
      FRec.Add(ID_N4C, Length(N4.Quickfixes) = 1);
      FRec.Add(ID_N4D, TS2.Rx(N4.Err, 'drop gate buffer=True fresh=True directive=True'));
    finally
      N4.Free;
    end;
    // ---- N5: a unit used only by the sibling .dfm (B6)
    var E: string:= Fx.P('e');
    Emit(Fx, 'e\uWidgets.pas', ['unit uWidgets;', 'interface', 'type', '  TMyWidget = class', '  end;', 'implementation', 'end.']);
    Emit(Fx, 'e\uDeadImport.pas', ['unit uDeadImport;', 'interface', 'procedure Nothing;', 'implementation', 'procedure Nothing;', 'begin', 'end;', 'end.']);
    Emit(Fx, 'e\uMainForm.pas', ['unit uMainForm;', 'interface', 'uses', '  uWidgets,', '  uDeadImport;', 'type', '  TfrmMain = class', '  end;', 'implementation', 'end.']);
    Emit(Fx, 'e\uMainForm.dfm', ['object frmMain: TfrmMain', '  Left = 0', '  object Widget1: TMyWidget', '    Left = 8', '  end', 'end']);
    var DbE: string:= IndexCase(Fx, E);
    var DiagsE: TArray<string>:= GetLintDiags(Fx, E, DbE, 'uMainForm.pas');
    FRec.Add(ID_N5A, CountFor(DiagsE, 'uWidgets', 0) = 0);
    FRec.Add(ID_N5B, CountFor(DiagsE, 'uDeadImport', 0) = 1, 'n=' + IntToStr(Length(DiagsE)));
    var FormText: string:= Fx.Text('e\uMainForm.pas');
    var N5: TCa:= InvokeCodeAction(Fx, E, DbE, 'uMainForm.pas', FormText, DiagsE, True);
    try
      FRec.Add(ID_N5C, N5.SourceCount = 1, 'n=' + IntToStr(N5.SourceCount));
      if N5.SourceCount = 1 then
      begin
        var Src5: TJSONObject:= nil;
        for var X: TJSONObject in N5.All do
          if X.GetValue<string>('kind', '') = KIND then
            Src5:= X;
        var T5: string:= ApplyAction(FormText, Src5);
        FRec.Add(ID_N5D, T5.Contains('uWidgets;') and not T5.Contains('uDeadImport'), T5.Replace(CRLF, '\n'));
      end;
    finally
      N5.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspRemoveUnusedImportsCodeActionGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspRemoveUnusedImportsCodeActionGuardTest.T1LspRemoveUnusedImportsCodeActionGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspRemoveUnusedImportsCodeActionGuardCheck', [ID_P1A, ID_P1B, ID_P1C, ID_P1D, ID_P1E, ID_P1F, ID_P2A, ID_P2B, ID_P2C, ID_N1A, ID_N1B,
    ID_N1C, ID_N1D, ID_N2A, ID_N2B, ID_N2C, ID_N3A, ID_N3B, ID_N3C, ID_N3D, ID_N4A, ID_N4B, ID_N4C, ID_N4D, ID_N5A, ID_N5B, ID_N5C, ID_N5D]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspRemoveUnusedImportsCodeActionGuardTest);

end.
