unit DLT.V170proxytwins.MergeHover;

/// <summary>Twin of run_lsp_proxy_merge_hover_guard.ps1: `lsp --proxy --merge-hover` (merge plan A4, spec criteria 15 and 16). Theirs +
/// ours -> MarkupContent markdown theirs LF LF --- LF LF ours (range kept, a MarkedString normalised first); theirs null -> ours alone;
/// neither / ours empty -> the plain relay byte for byte; over budget -> theirs + the "analysing" placeholder, the late part cached per
/// position and served to the VS Code companion's second request; position-less hovers relayed untouched; a burst of hovers all merged;
/// theirs an error -> ours alone as a result. Since 1.71 theirs must carry a declaration link (area v171hoverlink).</summary>
/// <remarks>38 tests, 1:1 with the runner's Check lines. "Ours" is captured by case 3 first and every later value must equal
/// theirs + separator + EXACTLY that text. String equality is PowerShell's -eq (case-insensitive). Category v170proxytwins.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_merge_hover_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins')]
  TDLV170MergeHoverTest = class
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
    procedure T1MergeHoverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.LspProxy,
  DLT.V170proxytwins.Common;

const
  ID_STUB = 'LspStubServer.exe built';
  ID_INDEX = 'built the fixture index';
  ID_3A = 'reply for id 7 present';
  ID_3B = 'kind is markdown and the value names FIrst';
  ID_3C = 'no separator: ours alone';
  ID_3D = 'Content-Length is exact';
  ID_1A = 'value = theirs + separator + ours, exactly';
  ID_1B = 'range kept';
  ID_2_PRE = 'MarkedString ';
  ID_2_SUF = ': MarkupContent markdown = normalised theirs + separator + ours';
  ID_2_NOLINK = 'MarkedString object: no declaration link, forwarded unchanged';
  ID_4A = 'neither: ON = plain relay';
  ID_4B = 'neither: the result is null';
  ID_5 = 'ours empty: ON = plain relay';
  ID_6A = 'OFF (--db, no --merge-hover) = plain relay, byte for byte';
  ID_6B = 'ON differs from the plain relay (positive control)';
  ID_7A = 'over budget: value = theirs + separator + placeholder';
  ID_7B = 'over budget: range kept';
  ID_7C = 'it was the budget (stderr names it)';
  ID_8A = 'two position-less hovers: no merge-hover stderr line';
  ID_8B = 'positive control: the later hover 7 in the same session still merges';
  ID_8C = 'both position-less hovers got DelphiLSP''s reply, unmerged';
  ID_9A = 'all 56 hovers answered';
  ID_9B = 'positive control: some hovers merged';
  ID_9C = 'no over-budget line';
  ID_9D = 'no reply unmerged (1.71: a hover is queued when its reply arrives, so a burst cannot overflow the queue)';
  ID_10A = 'first hover: the placeholder';
  ID_10B = 'second hover: theirs + separator + ours (from the cache, inside a 10 ms budget)';
  ID_11A = 'fast step (id 7): the placeholder';
  ID_11B = 'whole step (id 8): exactly one reply, drag-lint''s part alone';
  ID_11C = 'control: the stub log saw the fast-step hover';
  ID_11D = 'DelphiLSP never saw draglint/deferHover nor the whole-step request';
  ID_12A = 'fast step (id 7): a hover (not null) whose content is the placeholder alone';
  ID_12B = 'whole step (id 8): drag-lint''s part';
  ID_13A = 'CONTROL: the plain relay forwards the stub''s error reply for id 7';
  ID_13B = 'error + ours: a result (not an error) whose value is drag-lint''s part';
  ID_13C = 'error + ours: stderr names the error once';
  ID_13D = 'error + nothing of ours: ON = plain relay (the error as is)';
  SHAPES: array[0..2] of string = ('string', 'object', 'array');
  SHAPE_R: array[0..2] of string = ('{"contents":"@LINK@ THEIRS-STR"}', '{"contents":{"language":"pascal","value":"var X: Integer"}}',
    '{"contents":["@LINK@ A-PART",{"language":"pascal","value":"B-PART"}]}');
  SHAPE_W: array[0..2] of string = ('@LINK@ THEIRS-STR', '', '@LINK@ A-PART'#10#10'```pascal'#10'B-PART'#10'```');
  LINK_MARK = '@LINK@';
  SHAPE_NO_LINK = 1;   // a code-only MarkedString has no declaration link: 1.71 appends nothing
  SEP = #10#10'---'#10#10;
  PLACEHOLDER = '_drag-lint: analysing..._';
  THEIRS1_T = '{"contents":{"kind":"markdown","value":"@LINK@ THEIRS-MD"},"range":{"start":{"line":13,"character":6},"end":{"line":13,"character":11}}}';
  THEIRS_MD_T = '@LINK@ THEIRS-MD';
  FIELD_DECL = 8;  // FIrst: Integer
  BUDGET_MS = '20000';
  TIGHT_MS = '10';
  QUEUE_MS = '4000';
  DELAY_MS = '200';
  GATED = 'DRAGLINT_MERGE_TEST_HOVER_AFTER_REPLY=1';
  REQ_ID = 7;
  FIELD_LINE = 13;
  FIELD_COL = 8;
  RANGE_COL = 6;
  MANY_FIRST = 101;
  MANY_LAST = 156;
  MANY_COUNT = 56;
  NOPOS_A = 5;
  NOPOS_B = 6;
  CACHE_GAP_MS = 6000;
  COMPANION_GAP_MS = 3000;
  ID_SECOND = 9;
  ID_WHOLE = 8;

type
  { The runner's Reply7 / ReplyN: a hover reply and the kind / value of its MarkupContent. }
  THov = record
    Found: Boolean;
    Frame: TDLProxyFrame;
    Result: TJSONValue;
    Kind, Value: string;
    function IsNull: Boolean;
  end;

function THov.IsNull: Boolean;
begin
  Result:= Self.Result is TJSONNull;
end;

function HovOf(pJ: TJSONObject; const pFrame: TDLProxyFrame): THov;
begin
  Result:= Default(THov);
  if pJ = nil then
    Exit;
  Result.Found:= True;
  Result.Frame:= pFrame;
  Result.Result:= pJ.GetValue('result');
  var Contents: TJSONValue:= TPxJ.At(Result.Result, ['contents']);
  if Contents is TJSONObject then
  begin
    Result.Kind:= TPxJ.Str(TJSONObject(Contents).GetValue('kind'));
    Result.Value:= TPxJ.Str(TJSONObject(Contents).GetValue('value'));
  end;
end;

function Reply7(pCtx: TPxCtx; const pOut: TBytes): THov;
var
  F: TDLProxyFrame;
begin
  var J: TJSONObject:= pCtx.Reply(pOut, REQ_ID, True, F);
  Result:= HovOf(J, F);
end;

// ReplyN: every reply with a result to pId.
function ReplyN(pCtx: TPxCtx; const pOut: TBytes; pId: Integer): TArray<THov>;
var
  Fs: TArray<TDLProxyFrame>;
begin
  Result:= nil;
  var Js: TArray<TJSONObject>:= pCtx.Replies(pOut, pId, Fs);
  for var I: Integer:= 0 to High(Js) do  // dl:ok index-possibly-out-of-range@b8a1 -- REVIEWED 2026-12-18 PROXYTWINS:
    if Js[I].GetValue('result') <> nil then
      Result:= Result + [HovOf(Js[I], Fs[I])];
end;

function Show(const pS: string): string;
begin
  Result:= pS.Replace(#10, '\n');
end;

function RangeCol(const pH: THov): Integer;
begin
  Result:= TPxJ.Int(TPxJ.At(pH.Result, ['range', 'start', 'character']));
end;

function ErrCount(const pRun: TDLProxyRun; const pRx: string): Integer;
begin
  Result:= 0;
  for var L: string in TRegEx.Split(pRun.ErrText, '\r?\n') do
    if TRegEx.IsMatch(L, pRx, [roIgnoreCase]) then
      Inc(Result);
end;

procedure TDLV170MergeHoverTest.SetupFixture;  // dl:ok cyclomatic-complexity@0fa6 -- REVIEWED 2026-12-18 PROXYTWINS: a twin runs its runner script top to bottom in one SetupFixture so the check order and the shared session state stay 1:1 with the runner; splitting would scatter that order
var
  HoverAt: TFunc<Integer, string, TBytes>;
  Script: TFunc<string, string, TArray<string>>;
  NoPos: TFunc<Integer, TBytes>;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170pxhov', FRec);
  try
    C.Check(ID_STUB, C.Stub <> '', C.Stub);
    if C.Stub = '' then
      Exit;
    var Src: string:= C.P('src');
    TDirectory.CreateDirectory(Src);
    var UnitPath: string:= TPath.Combine(Src, 'Hx.pas');
    var Text: string:= string.Join(#13#10, ['unit Hx;', '', 'interface', '', 'type', '  TFoo = class', '  public', '    FIrst: Integer;', '  end;',
      '', 'implementation', '', 'procedure Use; var Foo: TFoo; begin', '  Foo.FIrst:= 1;', 'end;', '', 'end.', '']);
    TFile.WriteAllText(UnitPath, Text, TEncoding.ASCII);
    var Db: string:= C.P('hx.sqlite');
    C.Index(Src, Db);
    C.Check(ID_INDEX, TFile.Exists(Db));
    var Uri: string:= TDLProxyWire.Uri(UnitPath);
    var DidOpen: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"' + Uri +
      '","languageId":"pascal","version":1,"text":' + TDLProxyWire.JStr(Text) + '}}}');
    HoverAt:= function(pId: Integer; pPos: string): TBytes
      begin
        Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":' + IntToStr(pId) + ',"method":"textDocument/hover","params":{"textDocument":{"uri":"' +
          Uri + '"},"position":' + pPos + '}}');
      end;
    var FieldPos: string:= '{"line":' + IntToStr(FIELD_LINE) + ',"character":' + IntToStr(FIELD_COL) + '}';
    var FieldReq: TBytes:= TDLProxyWire.Cat([DidOpen, HoverAt(REQ_ID, FieldPos)]);  // "  Foo.FI|rst:= 1;"
    var EmptyReq: TBytes:= TDLProxyWire.Cat([DidOpen, HoverAt(REQ_ID, '{"line":1,"character":0}')]);  // the empty line 1  // dl:ok duplicate-code@57a7 -- REVIEWED 2026-12-18 PROXYTWINS: each twin mirrors its own runner setup (stub script, argument sets) line for line; a shared helper would hide which runner each twin pins
    Script:= function(pResult, pDelay: string): TArray<string>
      var
        L: string;
      begin
        Result:= [C.Script(['textDocument/hover'#9 + pDelay + #9 + pResult], L)[0]];  // the runner sets DRAGLINT_STUB_SCRIPT only
      end;
    var Plain: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', C.Stub];
    var Off: TArray<string>:= ['lsp', '--proxy', '--db', Db, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    var OnA: TArray<string>:= ['lsp', '--proxy', '--merge-hover', '--db', Db, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    var Tight: TArray<string>:= ['lsp', '--proxy', '--merge-hover', '--db', Db, '--merge-budget-ms', TIGHT_MS, '--delphi-lsp', C.Stub];
    // 1.71: DelphiLSP's declaration link chooses the symbol, so every scripted hover starts with one
    var DeclLink: string:= Format('[Hx.pas:%d](%s#%d)', [FIELD_DECL, Uri, FIELD_DECL]);
    var THEIRS1: string:= THEIRS1_T.Replace(LINK_MARK, DeclLink);
    var THEIRS_MD: string:= THEIRS_MD_T.Replace(LINK_MARK, DeclLink);
    // (3, criterion 16a) first: it captures drag-lint's own text
    var M3: THov:= Reply7(C, C.Run(OnA, Script('null', '0'), FieldReq).Out);
    var Ours: string:= M3.Value;
    C.Check(ID_3A, M3.Found);
    C.Check(ID_3B, M3.Found and SameText(M3.Kind, 'markdown') and TRegEx.IsMatch(Ours, 'FIrst', [roIgnoreCase]), 'value=' + Show(Ours));
    C.Check(ID_3C, (Ours <> '') and not Ours.StartsWith('---') and not Ours.Contains(SEP));
    C.Check(ID_3D, M3.Found and (M3.Frame.Declared = M3.Frame.Actual) and (M3.Frame.Declared = TEncoding.UTF8.GetByteCount(M3.Frame.Body)));
    if Ours = '' then
      Ours:= '<no drag-lint hover captured>';
    // (1, criterion 15) both
    var Env1: TArray<string>:= Script(THEIRS1, '0');
    var R1: TDLProxyRun:= C.Run(OnA, Env1, FieldReq);
    var P1: TDLProxyRun:= C.Run(Plain, Env1, FieldReq);
    var M1: THov:= Reply7(C, R1.Out);
    C.Check(ID_1A, M1.Found and SameText(M1.Kind, 'markdown') and SameText(M1.Value, THEIRS_MD + SEP + Ours), 'value=' + Show(M1.Value));
    C.Check(ID_1B, M1.Found and (RangeCol(M1) = RANGE_COL));
    // (2) MarkedString shapes
    for var I: Integer:= 0 to High(SHAPES) do
    begin
      var Env2: TArray<string>:= Script(SHAPE_R[I].Replace(LINK_MARK, DeclLink), '0');
      var R2: TDLProxyRun:= C.Run(OnA, Env2, FieldReq);
      var M2: THov:= Reply7(C, R2.Out);
      if I = SHAPE_NO_LINK then
        C.Check(ID_2_NOLINK, TDLProxyWire.Same(R2.Out, C.Run(Plain, Env2, FieldReq).Out), 'value=' + Show(M2.Value))
      else
        C.Check(ID_2_PRE + SHAPES[I] + ID_2_SUF, M2.Found and SameText(M2.Kind, 'markdown') and
          SameText(M2.Value, SHAPE_W[I].Replace(LINK_MARK, DeclLink) + SEP + Ours), 'value=' + Show(M2.Value));
    end;
    // (4, criterion 16b) neither
    var Env4: TArray<string>:= Script('null', '0');
    var R4: TDLProxyRun:= C.Run(OnA, Env4, EmptyReq);
    var P4: TDLProxyRun:= C.Run(Plain, Env4, EmptyReq);
    C.Check(ID_4A, TDLProxyWire.Same(R4.Out, P4.Out), Format('on=%d plain=%d', [Length(R4.Out), Length(P4.Out)]));
    var M4: THov:= Reply7(C, R4.Out);
    C.Check(ID_4B, M4.Found and M4.IsNull);
    // (5) ours empty, theirs present
    var Env5: TArray<string>:= Script(THEIRS1, '0');
    var R5: TDLProxyRun:= C.Run(OnA, Env5, EmptyReq);
    var P5: TDLProxyRun:= C.Run(Plain, Env5, EmptyReq);
    C.Check(ID_5, TDLProxyWire.Same(R5.Out, P5.Out), Format('on=%d plain=%d', [Length(R5.Out), Length(P5.Out)]));
    // (6) OFF vs ON
    var R6: TDLProxyRun:= C.Run(Off, Env1, FieldReq);
    C.Check(ID_6A, TDLProxyWire.Same(R6.Out, P1.Out), Format('off=%d plain=%d', [Length(R6.Out), Length(P1.Out)]));
    C.Check(ID_6B, (Length(R1.Out) > 0) and not TDLProxyWire.Same(R1.Out, P1.Out), Format('on=%d plain=%d', [Length(R1.Out), Length(P1.Out)]));
    // (7) budget, ours gated behind theirs
    var R7: TDLProxyRun:= C.Run(Tight, Script(THEIRS1, DELAY_MS) + [GATED], FieldReq);
    var M7: THov:= Reply7(C, R7.Out);
    C.Check(ID_7A, M7.Found and SameText(M7.Kind, 'markdown') and SameText(M7.Value, THEIRS_MD + SEP + PLACEHOLDER), 'value=' + Show(M7.Value));
    C.Check(ID_7B, M7.Found and (RangeCol(M7) = RANGE_COL));
    C.Check(ID_7C, TRegEx.IsMatch(R7.ErrText, 'merge-hover over its 10 ms budget', [roIgnoreCase]), 'err=' + R7.ErrText);
    // (8) no position
    NoPos:= function(pId: Integer): TBytes
      begin
        Result:= HoverAt(pId, '{}');
      end;
    var R8: TDLProxyRun:= C.Run(OnA, Script(THEIRS1, '0'), TDLProxyWire.Cat([NoPos(NOPOS_A), NoPos(NOPOS_B), FieldReq]));
    var E8: Integer:= ErrCount(R8, 'merge-hover');
    C.Check(ID_8A, E8 = 0, Format('lines=%d err=%s', [E8, R8.ErrText]));
    var M8: THov:= Reply7(C, R8.Out);
    C.Check(ID_8B, M8.Found and SameText(M8.Value, THEIRS_MD + SEP + Ours), 'value=' + Show(M8.Value));
    var N8: Integer:= 0;
    for var O: TJSONObject in C.Objects(R8.Out) do
    begin
      var Id: Integer:= TPxJ.Int(O.GetValue('id'));
      if ((Id = NOPOS_A) or (Id = NOPOS_B)) and (O.GetValue('result') <> nil) and SameText(TPxJ.Str(TPxJ.At(O, ['result', 'contents', 'value'])), THEIRS_MD) then
        Inc(N8);
    end;
    C.Check(ID_8C, N8 = 2, 'n=' + IntToStr(N8));
    // (9) a burst of hovers
    var Many: TBytes:= DidOpen;
    for var Id: Integer:= MANY_FIRST to MANY_LAST do
      Many:= Many + HoverAt(Id, FieldPos);
    var R9: TDLProxyRun:= C.Run(['lsp', '--proxy', '--merge-hover', '--db', Db, '--merge-budget-ms', QUEUE_MS, '--delphi-lsp', C.Stub], Script(THEIRS1, '0'), Many);
    var Rep9, Unmerged: Integer;
    Rep9:= 0;
    Unmerged:= 0;
    for var O: TJSONObject in C.Objects(R9.Out) do
      if (TPxJ.Int(O.GetValue('id')) >= MANY_FIRST) and (O.GetValue('result') <> nil) then
      begin
        Inc(Rep9);
        if SameText(TPxJ.Str(TPxJ.At(O, ['result', 'contents', 'value'])), THEIRS_MD) then
          Inc(Unmerged);
      end;
    C.Check(ID_9A, Rep9 = MANY_COUNT, 'n=' + IntToStr(Rep9));
    C.Check(ID_9B, Rep9 - Unmerged > 0, 'merged=' + IntToStr(Rep9 - Unmerged));
    C.Check(ID_9C, not TRegEx.IsMatch(R9.ErrText, 'merge-hover over its', [roIgnoreCase]), Format('unmerged=%d err=%s', [Unmerged, R9.ErrText]));
    C.Check(ID_9D, Unmerged = 0, 'unmerged=' + IntToStr(Unmerged));
    // (10) the late drag-lint part is cached per position
    var R10: TDLProxyRun:= C.Run(Tight, Script(THEIRS1, DELAY_MS) + [GATED], FieldReq, HoverAt(ID_SECOND, FieldPos), CACHE_GAP_MS);
    var A10: TArray<THov>:= ReplyN(C, R10.Out, REQ_ID);
    var B10: TArray<THov>:= ReplyN(C, R10.Out, ID_SECOND);
    C.Check(ID_10A, (Length(A10) = 1) and SameText(A10[0].Value, THEIRS_MD + SEP + PLACEHOLDER), 'value=' + (if Length(A10) > 0 then Show(A10[0].Value) else ''));
    C.Check(ID_10B, (Length(B10) = 1) and SameText(B10[0].Value, THEIRS_MD + SEP + Ours), 'value=' + (if Length(B10) > 0 then Show(B10[0].Value) else ''));
    // (11) draglint/deferHover + two hovers at one position
    var Defer: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"draglint/deferHover","params":{"textDocument":{"uri":"' + Uri + '"},"position":' +
      FieldPos + '}}');
    var Log11: string:= C.P('stub11.log');
    var R11: TDLProxyRun:= C.Run(Tight, Script(THEIRS1, DELAY_MS) + [GATED, 'DRAGLINT_STUB_LOG=' + Log11],
      TDLProxyWire.Cat([DidOpen, Defer, HoverAt(REQ_ID, FieldPos), HoverAt(ID_WHOLE, FieldPos)]));
    var Seen11: string:= if TFile.Exists(Log11) then TFile.ReadAllText(Log11) else '';
    var A11: TArray<THov>:= ReplyN(C, R11.Out, REQ_ID);
    var B11: TArray<THov>:= ReplyN(C, R11.Out, ID_WHOLE);
    C.Check(ID_11A, (Length(A11) = 1) and SameText(A11[0].Value, THEIRS_MD + SEP + PLACEHOLDER), 'value=' + (if Length(A11) > 0 then Show(A11[0].Value) else ''));
    C.Check(ID_11B, (Length(B11) = 1) and SameText(B11[0].Value, Ours), Format('n=%d value=%s', [Length(B11), (if Length(B11) > 0 then Show(B11[0].Value) else '')]));
    C.Check(ID_11C, Seen11.Contains('textDocument/hover'));
    C.Check(ID_11D, not Seen11.Contains('draglint/deferHover') and (TRegEx.Matches(Seen11, 'textDocument/hover').Count = 1), 'log=' + Show(Seen11));
    // (12) theirs null + over budget + companion
    var R12: TDLProxyRun:= C.Run(Tight, Script('null', DELAY_MS) + [GATED], TDLProxyWire.Cat([DidOpen, Defer, HoverAt(REQ_ID, FieldPos)]),
      HoverAt(ID_WHOLE, FieldPos), COMPANION_GAP_MS);
    var A12: TArray<THov>:= ReplyN(C, R12.Out, REQ_ID);
    var B12: TArray<THov>:= ReplyN(C, R12.Out, ID_WHOLE);
    C.Check(ID_12A, (Length(A12) = 1) and not A12[0].IsNull and SameText(A12[0].Value, PLACEHOLDER),
      Format('n=%d value=%s', [Length(A12), (if Length(A12) > 0 then Show(A12[0].Value) else '')]));
    C.Check(ID_12B, (Length(B12) = 1) and SameText(B12[0].Value, Ours), Format('n=%d value=%s', [Length(B12), (if Length(B12) > 0 then Show(B12[0].Value) else '')]));
    // (13) theirs an ERROR reply (an unscripted hover)
    var ErrScript: string:= C.P('script-err.tsv');
    TDLProxyWire.WriteScript(ErrScript, ['textDocument/none'#9'0'#9'null']);
    var EnvE: TArray<string>:= ['DRAGLINT_STUB_SCRIPT=' + ErrScript];
    var P13: TDLProxyRun:= C.Run(Plain, EnvE, FieldReq);
    C.Check(ID_13A, TRegEx.IsMatch(P13.OutText, '"id":7,"error"', [roIgnoreCase]));
    var R13: TDLProxyRun:= C.Run(OnA, EnvE, FieldReq);
    var M13: THov:= Reply7(C, R13.Out);
    C.Check(ID_13B, M13.Found and SameText(M13.Kind, 'markdown') and SameText(M13.Value, Ours), 'value=' + Show(M13.Value));
    C.Check(ID_13C, ErrCount(R13, 'answered a hover with an error') = 1);
    var R13b: TDLProxyRun:= C.Run(OnA, EnvE, EmptyReq);
    var P13b: TDLProxyRun:= C.Run(Plain, EnvE, EmptyReq);
    C.Check(ID_13D, TDLProxyWire.Same(R13b.Out, P13b.Out), Format('on=%d plain=%d', [Length(R13b.Out), Length(P13b.Out)]));
  finally
    C.Free;
  end;
end;

procedure TDLV170MergeHoverTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170MergeHoverTest.T1MergeHoverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1MergeHoverCheck', [ID_STUB, ID_INDEX, ID_3A, ID_3B, ID_3C, ID_3D, ID_1A, ID_1B, ID_2_PRE + 'string' + ID_2_SUF,
    ID_2_NOLINK, ID_2_PRE + 'array' + ID_2_SUF, ID_4A, ID_4B, ID_5, ID_6A, ID_6B, ID_7A, ID_7B, ID_7C, ID_8A, ID_8B, ID_8C,
    ID_9A, ID_9B, ID_9C, ID_9D, ID_10A, ID_10B, ID_11A, ID_11B, ID_11C, ID_11D, ID_12A, ID_12B, ID_13A, ID_13B, ID_13C, ID_13D]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170MergeHoverTest);

end.
