unit DLT.V170proxytwins.MergeCompletion;

/// <summary>Twin of run_lsp_proxy_merge_completion_guard.ps1: `lsp --proxy --merge-completion` (merge plan A3). Both lists non-empty ->
/// the union, DelphiLSP's items first, no duplicate (label, kind); theirs [] / null -> drag-lint's alone; ours empty or over budget -> the
/// plain relay byte for byte; OFF -> the plain relay; a bogus --db -> the relay unharmed plus one stderr line; the decoy FIx only for a bare
/// identifier; position-less requests relayed untouched; a file no index owns offers its own declarations; a --db list with one missing
/// path still merges.</summary>
/// <remarks>29 tests, 1:1 with the runner's Check lines. Category v170proxytwins.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_merge_completion_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins')]
  TDLV170MergeCompletionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MergeCompletionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  DLT.Process,
  DLT.LspProxy,
  DLT.V170proxytwins.Common;

const
  ID_STUB = 'LspStubServer.exe built';
  ID_INDEX = 'built the fixture index';
  ID_DECOY = 'positive control: the index holds the decoy FIx';
  ID_1A = 'reply for id 7 present';
  ID_1B = 'theirs first, in order';
  ID_1C = 'drag-lint item appended: FIeld2 under kind 5 (same label, other kind: legitimately twice)';
  ID_1D = 'no duplicate (label, kind): FIrst|5 exactly once';
  ID_1E = 'no duplicate pair anywhere';
  ID_1F = 'Content-Length is exact';
  ID_1G = '(7) decoy FIx absent from the member list';
  ID_2A = 'theirs []: FIrst|5 and FIeld2|5 present';
  ID_2B = 'theirs []: nothing but drag-lint items';
  ID_2C = 'theirs null: FIrst|5 and FIeld2|5 present';
  ID_2D = 'theirs null: nothing but drag-lint items';
  ID_3 = 'ours empty: ON = plain relay';
  ID_4A = 'over budget: ON = plain relay';
  ID_4B = 'it was the budget that declined (stderr names it), not an empty contribution';
  ID_5A = 'OFF (--db, no --merge-completion) = plain relay, byte for byte';
  ID_5B = 'ON differs from the plain relay (positive control)';
  ID_5C = 'ON carries a drag-lint item (FIeld2|5)';
  ID_6A = 'bogus --db: ON = plain relay';
  ID_6B = 'exactly one stderr line, and it names the merge';
  ID_7 = 'bare "FI": FIx offered (the index and the tap serve it)';
  ID_8A = 'two position-less requests: no stderr line about them';
  ID_8B = 'positive control: the later request 7 in the same session still merges';
  ID_8C = 'replies 5 and 6 relayed with theirs only (3 items each)';
  ID_9 = 'unowned file: LooseCount offered (StoresForFile, as plain lsp does)';
  ID_10A = 'exactly one stderr line names the missing path';
  ID_10B = 'positive control: the good index still merges';
  REQ_ID = 7;
  NOPOS_A = 5;
  NOPOS_B = 6;
  THEIRS_ITEMS = 3;
  MEMBER_LINE = 25;
  MEMBER_COL = 8;
  BARE_LINE = 26;
  BARE_COL = 16;
  BUDGET_MS = '20000';
  TIGHT_MS = '10';
  DELAY_MS = '200';
  THEIRS1 = '{"isIncomplete":false,"items":[{"label":"FIrst","kind":5},{"label":"FIeld2","kind":10},{"label":"StubOnly","kind":3}]}';

type
  { The runner's Reply7: the items of the completion reply for id 7. }
  TReply7 = record
    Found, IsNull: Boolean;
    Frame: TDLProxyFrame;
    Items: TArray<TJSONValue>;
  end;

function Reply7(pCtx: TPxCtx; const pOut: TBytes): TReply7;
begin
  Result:= Default(TReply7);
  var J: TJSONObject:= pCtx.Reply(pOut, REQ_ID, True, Result.Frame);
  if J = nil then
    Exit;
  Result.Found:= True;
  var R: TJSONValue:= J.GetValue('result');
  Result.IsNull:= R is TJSONNull;
  var A: TJSONArray:= if R is TJSONObject then TPxJ.Arr(TJSONObject(R).GetValue('items')) else TPxJ.Arr(R);
  if A <> nil then
    for var V: TJSONValue in A do
      Result.Items:= Result.Items + [V];
end;

function Labels(const pItems: TArray<TJSONValue>): TArray<string>;
begin
  Result:= nil;
  for var V: TJSONValue in pItems do
    if V is TJSONObject then
      Result:= Result + [TPxJ.Str(TJSONObject(V).GetValue('label'))];
end;

function Pairs(const pItems: TArray<TJSONValue>): TArray<string>;
begin
  Result:= nil;
  for var V: TJSONValue in pItems do
    if V is TJSONObject then
    begin
      var K: TJSONValue:= TJSONObject(V).GetValue('kind');
      Result:= Result + [TPxJ.Str(TJSONObject(V).GetValue('label')) + '|' + (if K = nil then '' else K.Value)];
    end;
end;

// PowerShell -contains / -eq: case-insensitive.
function Has(const pList: TArray<string>; const pWhat: string): Boolean;
begin
  for var S: string in pList do
    if SameText(S, pWhat) then
      Exit(True);
  Result:= False;
end;

function CountOf(const pList: TArray<string>; const pWhat: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if SameText(S, pWhat) then
      Inc(Result);
end;

function Unique(const pList: TArray<string>): Boolean;
begin
  for var I: Integer:= 0 to High(pList) do
    for var K: Integer:= I + 1 to High(pList) do
      if SameText(pList[I], pList[K]) then
        Exit(False);
  Result:= True;
end;

// The stderr lines (CR LF split) of a run, without the note every verb prints for a --db that is not there.
function ErrLines(const pRun: TDLProxyRun): TArray<string>;
begin
  Result:= nil;
  for var L: string in TRegEx.Split(pRun.ErrText, '\r?\n') do
    if not L.TrimLeft.StartsWith('NOTE: --db does not exist') then
      Result:= Result + [L];
end;

procedure TDLV170MergeCompletionTest.SetupFixture;  // dl:ok cyclomatic-complexity@39a9 -- REVIEWED 2026-12-18 PROXYTWINS: a twin runs its runner script top to bottom in one SetupFixture so the check order and the shared session state stay 1:1 with the runner; splitting would scatter that order
var
  CompReq: TFunc<Integer, Integer, TBytes>;
  Script: TFunc<string, string, TArray<string>>;
  NoPos: TFunc<Integer, TBytes>;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170pxcomp', FRec);
  try
    C.Check(ID_STUB, C.Stub <> '', C.Stub);
    if C.Stub = '' then
      Exit;
    // Line 25 (0-based) is "  Use;" on DISK and "  Foo.FI := 1;" in the didOpen BUFFER; line 26 is the bare-identifier line in both.
    var Src: string:= C.P('src');
    TDirectory.CreateDirectory(Src);
    var UnitPath: string:= TPath.Combine(Src, 'Fx.pas');
    var Head: TArray<string>:= ['unit Fx;', '', 'interface', '', 'type', '  TFoo = class', '  public', '    FIrst: Integer;', '    FIeld2: Integer;',
      '  end;', '', 'procedure Use;', '', 'implementation', '', 'type', '  THidden = class', '  private', '    FIx: Integer;', '  end;', '',
      'procedure Use;', 'var', '  Foo: TFoo;', 'begin'];
    var Tail: TArray<string>:= ['  Foo.FIrst:= FIx;', 'end;', '', 'end.', ''];
    var DiskText: string:= string.Join(#13#10, Head + ['  Use;'] + Tail);
    var BufText: string:= string.Join(#13#10, Head + ['  Foo.FI := 1;'] + Tail);
    TFile.WriteAllText(UnitPath, DiskText, TEncoding.ASCII);
    var Db: string:= C.P('fx.sqlite');
    C.Index(Src, Db);
    C.Check(ID_INDEX, TFile.Exists(Db));
    var Q: string:= TDLProcess.Run(C.Exe, ['query', '--name', 'FIx', '--db', Db], C.P('')).StdOut;
    C.Check(ID_DECOY, ContainsText(Q, 'FIx'));
    var Uri: string:= TDLProxyWire.Uri(UnitPath);
    var DidOpen: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"' + Uri +
      '","languageId":"pascal","version":1,"text":' + TDLProxyWire.JStr(BufText) + '}}}');
    CompReq:= function(pLine, pCh: Integer): TBytes
      begin
        Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":7,"method":"textDocument/completion","params":{"textDocument":{"uri":"' + Uri +
          '"},"position":{"line":' + IntToStr(pLine) + ',"character":' + IntToStr(pCh) + '}}}');
      end;
    var MemberReq: TBytes:= CompReq(MEMBER_LINE, MEMBER_COL);  // "  Foo.FI| := 1;" (buffer)
    var BareReq: TBytes:= CompReq(BARE_LINE, BARE_COL);   // "  Foo.FIrst:= FI|x;"
    Script:= function(pResult, pDelay: string): TArray<string>
      var
        L: string;
      begin
        Result:= [C.Script(['textDocument/completion'#9 + pDelay + #9 + pResult], L)[0]];  // the runner sets DRAGLINT_STUB_SCRIPT only
      end;
    var Plain: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', C.Stub];
    var Off: TArray<string>:= ['lsp', '--proxy', '--db', Db, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    var OnA: TArray<string>:= ['lsp', '--proxy', '--merge-completion', '--db', Db, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    var Tight: TArray<string>:= ['lsp', '--proxy', '--merge-completion', '--db', Db, '--merge-budget-ms', TIGHT_MS, '--delphi-lsp', C.Stub];
    var Bogus: TArray<string>:= ['lsp', '--proxy', '--merge-completion', '--db', C.P('no-such.sqlite'), '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    // (1) union
    var In1: TBytes:= TDLProxyWire.Cat([DidOpen, MemberReq]);
    var Env1: TArray<string>:= Script(THEIRS1, '0');
    var R1: TDLProxyRun:= C.Run(OnA, Env1, In1);
    var P1: TDLProxyRun:= C.Run(Plain, Env1, In1);
    var M1: TReply7:= Reply7(C, R1.Out);
    var Pr1: TArray<string>:= Pairs(M1.Items);
    var Show1: string:= 'items=' + string.Join(',', Pr1);
    C.Check(ID_1A, M1.Found);
    C.Check(ID_1B, (Length(Pr1) >= THEIRS_ITEMS) and SameText(Pr1[0], 'FIrst|5') and SameText(Pr1[1], 'FIeld2|10') and SameText(Pr1[2], 'StubOnly|3'), Show1);
    C.Check(ID_1C, (CountOf(Pr1, 'FIeld2|5') = 1) and (CountOf(Labels(M1.Items), 'FIeld2') = 2), Show1);
    C.Check(ID_1D, CountOf(Pr1, 'FIrst|5') = 1, Show1);
    C.Check(ID_1E, (Length(Pr1) > 0) and Unique(Pr1));
    C.Check(ID_1F, M1.Found and (M1.Frame.Declared = M1.Frame.Actual) and (M1.Frame.Declared = TEncoding.UTF8.GetByteCount(M1.Frame.Body)));
    C.Check(ID_1G, M1.Found and not Has(Labels(M1.Items), 'FIx'));
    // (2) theirs [] / null
    var Ids2: TArray<string>:= [ID_2A, ID_2B, ID_2C, ID_2D];
    var Ts: TArray<string>:= ['[]', 'null'];
    for var I: Integer:= 0 to High(Ts) do
    begin
      var M2: TReply7:= Reply7(C, C.Run(OnA, Script(Ts[I], '0'), In1).Out);
      var Pr2: TArray<string>:= if M2.Found and not M2.IsNull then Pairs(M2.Items) else nil;
      C.Check(Ids2[2 * I], Has(Pr2, 'FIrst|5') and Has(Pr2, 'FIeld2|5'), 'items=' + string.Join(',', Pr2));
      C.Check(Ids2[2 * I + 1], (Length(Pr2) >= 2) and not Has(Pr2, 'StubOnly|3') and not Has(Labels(M2.Items), 'FIx'), 'items=' + string.Join(',', Pr2));
    end;
    // (3) ours empty (no didOpen: the disk line has no dot)
    var Env3: TArray<string>:= Script(THEIRS1, '0');
    var R3: TDLProxyRun:= C.Run(OnA, Env3, MemberReq);
    var P3: TDLProxyRun:= C.Run(Plain, Env3, MemberReq);
    C.Check(ID_3, TDLProxyWire.Same(R3.Out, P3.Out), Format('on=%d plain=%d', [Length(R3.Out), Length(P3.Out)]));
    // (4) budget
    var Env4: TArray<string>:= Script(THEIRS1, DELAY_MS);
    var R4: TDLProxyRun:= C.Run(Tight, Env4, In1);
    var P4: TDLProxyRun:= C.Run(Plain, Env4, In1);
    C.Check(ID_4A, TDLProxyWire.Same(R4.Out, P4.Out), Format('on=%d plain=%d', [Length(R4.Out), Length(P4.Out)]));
    C.Check(ID_4B, TRegEx.IsMatch(R4.ErrText, 'merge-completion over its 10 ms budget', [roIgnoreCase]), 'err=' + R4.ErrText);
    // (5) OFF vs ON
    var R5: TDLProxyRun:= C.Run(Off, Env1, In1);
    C.Check(ID_5A, TDLProxyWire.Same(R5.Out, P1.Out), Format('off=%d plain=%d', [Length(R5.Out), Length(P1.Out)]));
    C.Check(ID_5B, (Length(R1.Out) > 0) and not TDLProxyWire.Same(R1.Out, P1.Out), Format('on=%d plain=%d', [Length(R1.Out), Length(P1.Out)]));
    C.Check(ID_5C, Has(Pr1, 'FIeld2|5'));
    // (6) bogus --db
    var R6: TDLProxyRun:= C.Run(Bogus, Env1, In1);
    C.Check(ID_6A, TDLProxyWire.Same(R6.Out, P1.Out), Format('on=%d plain=%d', [Length(R6.Out), Length(P1.Out)]));
    var E6: TArray<string>:= nil;
    for var L: string in ErrLines(R6) do
      if (L.Trim <> '') and not SameText(L.Trim, 'STUB-STDERR-LINE') and
        not TRegEx.IsMatch(L, 'control channel listening|no project settings sent to DelphiLSP', [roIgnoreCase]) then
        E6:= E6 + [L];
    C.Check(ID_6B, (Length(E6) = 1) and TRegEx.IsMatch(E6[0], 'merge disabled', [roIgnoreCase]), Format('lines=%d err=%s', [Length(E6), R6.ErrText]));
    // (7) the decoy surfaces for a bare identifier
    var M7: TReply7:= Reply7(C, C.Run(OnA, Script('[]', '0'), TDLProxyWire.Cat([DidOpen, BareReq])).Out);
    var L7: TArray<string>:= if M7.Found and not M7.IsNull then Labels(M7.Items) else nil;
    C.Check(ID_7, Has(L7, 'FIx'), 'labels=' + string.Join(',', L7));
    // (8) requests without line / character
    NoPos:= function(pId: Integer): TBytes
      begin
        Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":' + IntToStr(pId) + ',"method":"textDocument/completion","params":{"textDocument":{"uri":"' +
          Uri + '"},"position":{}}}');
      end;
    var R8: TDLProxyRun:= C.Run(OnA, Script(THEIRS1, '0'), TDLProxyWire.Cat([NoPos(NOPOS_A), NoPos(NOPOS_B), DidOpen, MemberReq]));
    var M8: TReply7:= Reply7(C, R8.Out);
    var E8: Integer:= 0;
    for var L: string in ErrLines(R8) do
      if TRegEx.IsMatch(L, 'could not record', [roIgnoreCase]) then
        Inc(E8);
    C.Check(ID_8A, E8 = 0, Format('lines=%d err=%s', [E8, R8.ErrText]));
    C.Check(ID_8B, M8.Found and Has(Pairs(M8.Items), 'FIeld2|5'));
    var N8: TArray<Integer>:= nil;
    for var O: TJSONObject in C.Objects(R8.Out) do
    begin
      var Id: Integer:= TPxJ.Int(O.GetValue('id'));
      if ((Id = NOPOS_A) or (Id = NOPOS_B)) and (O.GetValue('result') <> nil) then
      begin
        var It: TJSONArray:= TPxJ.Arr(TPxJ.At(O, ['result', 'items']));
        N8:= N8 + [if It = nil then 1 else It.Count];  // @($null).Count is 1
      end;
    end;
    var All3: Boolean:= Length(N8) = 2;
    var Counts: string:= '';
    for var N: Integer in N8 do
    begin
      All3:= All3 and (N = THEIRS_ITEMS);
      Counts:= Counts + (if Counts = '' then '' else ',') + IntToStr(N);
    end;
    C.Check(ID_8C, All3, 'counts=' + Counts);
    // (9) a file outside every index
    var Loose: string:= C.P('loose\Lx.pas');
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Loose));
    var LooseText: string:= string.Join(#13#10, ['unit Lx;', '', 'interface', '', 'implementation', '', 'var', '  LooseCount: Integer;', '',
      'procedure Run;', 'begin', '  LooseCount:= LooseC + 1;', 'end;', '', 'end.', '']);
    TFile.WriteAllText(Loose, LooseText, TEncoding.ASCII);
    var LooseUri: string:= TDLProxyWire.Uri(Loose);
    var LooseOpen: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"' + LooseUri +
      '","languageId":"pascal","version":1,"text":' + TDLProxyWire.JStr(LooseText) + '}}}');
    var LooseReq: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":7,"method":"textDocument/completion","params":{"textDocument":{"uri":"' +
      LooseUri + '"},"position":{"line":11,"character":21}}}');
    var M9: TReply7:= Reply7(C, C.Run(OnA, Script('[]', '0'), TDLProxyWire.Cat([LooseOpen, LooseReq])).Out);
    var L9: TArray<string>:= if M9.Found and not M9.IsNull then Labels(M9.Items) else nil;
    C.Check(ID_9, Has(L9, 'LooseCount'), 'labels=' + string.Join(',', L9));
    // (10) --db good --db missing
    var Mix: TArray<string>:= ['lsp', '--proxy', '--merge-completion', '--db', Db, '--db', C.P('gone-a3fix.sqlite'), '--merge-budget-ms', BUDGET_MS,
      '--delphi-lsp', C.Stub];
    var R10: TDLProxyRun:= C.Run(Mix, Env1, In1);
    var M10: TReply7:= Reply7(C, R10.Out);
    var E10: Integer:= 0;
    for var L: string in ErrLines(R10) do
      if L.Contains('gone-a3fix.sqlite') then
        Inc(E10);
    C.Check(ID_10A, E10 = 1, Format('lines=%d err=%s', [E10, R10.ErrText]));
    C.Check(ID_10B, M10.Found and Has(Pairs(M10.Items), 'FIeld2|5'));
  finally
    C.Free;
  end;
end;

procedure TDLV170MergeCompletionTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170MergeCompletionTest.T1MergeCompletionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1MergeCompletionCheck', [ID_STUB, ID_INDEX, ID_DECOY, ID_1A, ID_1B, ID_1C, ID_1D, ID_1E, ID_1F, ID_1G, ID_2A, ID_2B, ID_2C,
    ID_2D, ID_3, ID_4A, ID_4B, ID_5A, ID_5B, ID_5C, ID_6A, ID_6B, ID_7, ID_8A, ID_8B, ID_8C, ID_9, ID_10A, ID_10B]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170MergeCompletionTest);

end.
