unit DLT.V170proxytwins.MergeNavigation;

/// <summary>Twin of run_lsp_proxy_merge_navigation_guard.ps1: `lsp --proxy --merge-navigation` (L-PROXY-HIERARCHY). The type and call
/// hierarchy, typeDefinition, documentHighlight and foldingRange are answered by the proxy for every provider DelphiLSP does not advertise:
/// initialize gains the five providers (references / workspace symbol not), one that is advertised stays DelphiLSP's (false = not
/// advertised, an options object = advertised), each of the nine requests gets ONE reply equal to plain `lsp --db`'s and is not forwarded,
/// nothing of the capture leaks (no id 0), a cancel for an answered id is dropped, --merge-definition alone adds none of them, no index
/// answers [].</summary>
/// <remarks>63 tests, 1:1 with the runner's Check lines. Every request frame is written only after the reply to the previous request
/// (TDLProxyWire.InvokeSeq, the runner's Invoke-Raw). Category v170proxytwins.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_merge_navigation_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins')]
  TDLV170MergeNavigationTest = class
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
    procedure T1MergeNavigationCheck(const pId: string);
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
  ID_1OWN = 'DelphiLSP''s own capabilities kept';
  ID_1REF = 'referencesProvider NOT added: that is --merge-definition''s';
  ID_1LEN = 'Content-Length is exact';
  ID_2 = 'all present: ON = plain relay, byte for byte';
  ID_3TH = 'prepareTypeHierarchy answers TMid';
  ID_3CH = 'prepareCallHierarchy answers Callee';
  ID_3SUP = 'supertypes(TMid) = [TBase]';
  ID_3SUB = 'subtypes(TMid) = []';
  ID_3INC = 'incomingCalls(Callee) names Caller';
  ID_3TD = 'typeDefinition(Mid) lands on TMid''s line';
  ID_3HL = 'documentHighlight(Mid) has several occurrences';
  ID_3FR = 'foldingRange is not empty';
  ID_3ID0 = 'nothing leaked from the capture: no reply with id 0';
  ID_3HOV = 'positive control: the hover sent after them IS in the stub log';
  ID_3PL = 'positive control: the plain relay DOES forward them';
  ID_4A = 'an options object ({}) is advertised: kept';
  ID_4B = 'typeDefinitionProvider false: replaced by true';
  ID_4C = 'callHierarchyProvider absent: added';
  ID_4D = 'foldingRange forwarded: DelphiLSP''s reply comes back';
  ID_4E = 'prepareTypeHierarchy forwarded (a follow-up shares its provider)';
  ID_4F = 'typeDefinition answered here (false was not advertised)';
  ID_4G = 'documentHighlight answered here';
  ID_5A = 'exactly ONE $/cancelRequest reached DelphiLSP';
  ID_5B = 'foldingRange id 51 still answered exactly once';
  ID_6A = 'foldingRangeProvider NOT added';
  ID_6B = 'referencesProvider still added: its own contract';
  ID_6C = 'foldingRange forwarded';
  ID_7A = 'typeDefinition answered once with []';
  ID_7B = 'and not forwarded';
  SUF_ONE = ': exactly one reply';
  SUF_LOG = ': absent from the stub log';
  SUF_SAME = ': same result as plain lsp';
  SUF_ADDED = ' added (true)';
  BUDGET_MS = '20000';
  HOVER_DELAY = '300';
  INIT_NONE = '{"capabilities":{"hoverProvider":true,"definitionProvider":true}}';
  INIT_ALL = '{"capabilities":{"typeHierarchyProvider":true,"callHierarchyProvider":true,"typeDefinitionProvider":true,"documentHighlightProvider":true,"foldingRangeProvider":true}}';
  INIT_SOME = '{"capabilities":{"typeHierarchyProvider":true,"foldingRangeProvider":{},"typeDefinitionProvider":false}}';
  NAV_CAPS: array[0..4] of string = ('typeHierarchyProvider', 'callHierarchyProvider', 'typeDefinitionProvider', 'documentHighlightProvider',
    'foldingRangeProvider');
  NINE: array[0..8] of string = ('textDocument/prepareTypeHierarchy', 'textDocument/prepareCallHierarchy', 'typeHierarchy/supertypes',
    'typeHierarchy/subtypes', 'callHierarchy/incomingCalls', 'callHierarchy/outgoingCalls', 'textDocument/typeDefinition',
    'textDocument/documentHighlight', 'textDocument/foldingRange');
  FIRST_ID = 21;
  ID_TH = 21;
  ID_CH = 22;
  ID_SUP = 23;
  ID_SUB = 24;
  ID_INC = 25;
  ID_TD = 27;
  ID_HL = 28;
  ID_FR = 29;
  ID_HOVER3 = 30;
  ID_FOLD4 = 41;
  ID_TD4 = 42;
  ID_PREP4 = 43;
  ID_HL4 = 44;
  ID_FOLD5 = 51;
  ID_HOVER5 = 52;
  ID_FOLD6 = 61;
  ID_HOVER6 = 62;
  ID_TD7 = 71;

// @(x).Count of PowerShell: the elements of an array, 1 for any other value (null included).
function PsCount(pV: TJSONValue): Integer;
begin
  Result:= if pV is TJSONArray then TJSONArray(pV).Count else 1;
end;

// @(x)[0]: the first element of an array, the value itself otherwise.
function PsFirst(pV: TJSONValue): TJSONValue;
begin
  Result:= if pV is not TJSONArray then pV else if TJSONArray(pV).Count > 0 then TJSONArray(pV).Items[0] else nil;
end;

function ResultText(pJ: TJSONObject): string;
begin
  Result:= TPxJ.Show(pJ.GetValue('result'));
end;

function IdsOfThisTest: TArray<string>;
begin
  Result:= [ID_STUB, ID_INDEX];
  for var Cap: string in NAV_CAPS do
    Result:= Result + [Cap + SUF_ADDED];
  Result:= Result + [ID_1OWN, ID_1REF, ID_1LEN, ID_2, ID_3TH, ID_3CH];
  for var M: string in NINE do
    Result:= Result + [M + SUF_ONE, M + SUF_LOG, M + SUF_SAME];
  Result:= Result + [ID_3SUP, ID_3SUB, ID_3INC, ID_3TD, ID_3HL, ID_3FR, ID_3ID0, ID_3HOV, ID_3PL, ID_4A, ID_4B, ID_4C, ID_4D, ID_4E, ID_4F, ID_4G,
    ID_5A, ID_5B, ID_6A, ID_6B, ID_6C, ID_7A, ID_7B];
end;

procedure TDLV170MergeNavigationTest.SetupFixture;  // dl:ok cyclomatic-complexity@60f9 -- REVIEWED 2026-12-18 PROXYTWINS: a twin runs its runner script top to bottom in one SetupFixture so the check order and the shared session state stay 1:1 with the runner; splitting would scatter that order
var
  Fr: TDLProxyFrame;
  Frs, Frs2: TArray<TDLProxyFrame>;
  Log, Log3, LogP, Log4, Log5, Log6, Log7: string;
  LineNo: TFunc<string, Integer>;
  Req: TFunc<Integer, string, string, TBytes>;
  PosP: TFunc<Integer, Integer, string>;
  Seq: TFunc<TArray<string>, TArray<string>, TArray<TBytes>, TDLProxyRun>;  // dl:ok duplicate-code@26d2 -- REVIEWED 2026-12-18 PROXYTWINS:
  ResultOf: TFunc<Integer, TJSONValue>;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170pxnav', FRec);
  try
    C.Check(ID_STUB, C.Stub <> '', C.Stub);
    if C.Stub = '' then
      Exit;
    var Src: string:= C.P('src');
    TDirectory.CreateDirectory(Src);
    var UnitPath: string:= TPath.Combine(Src, 'Nx.pas');
    var Lines: TArray<string>:= ['unit Nx;', '', 'interface', '', 'type', '  TBase = class', '    procedure Draw;', '  end;', '',
      '  TMid = class(TBase)', '  end;', '', 'procedure Callee;', 'procedure Caller;', '', 'implementation', '', 'procedure TBase.Draw;', 'begin',
      'end;', '', 'procedure Callee;', 'begin', 'end;', '', 'procedure Caller;', 'var', '  Mid: TMid;', 'begin', '  Mid:= nil;', '  Mid.Draw;',
      '  Callee;', 'end;', '', 'end.', ''];
    var Text: string:= string.Join(#13#10, Lines);
    TFile.WriteAllText(UnitPath, Text, TEncoding.ASCII);
    LineNo:= function(pRx: string): Integer
      begin
        for var I: Integer:= 0 to High(Lines) do
          if TRegEx.IsMatch(Lines[I], pRx, [roIgnoreCase]) then
            Exit(I);
        raise EArgumentException.Create('no line ' + pRx);
      end;
    var Db: string:= C.P('nx.sqlite');
    C.Index(Src, Db);
    C.Check(ID_INDEX, TFile.Exists(Db));
    var Uri: string:= TDLProxyWire.Uri(UnitPath);
    var LMid: Integer:= LineNo('^  TMid = class');
    var LUseMid: Integer:= LineNo('^  Mid:= nil');
    var LCallee: Integer:= LineNo('^procedure Callee;');
    var DidOpen: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"' + Uri +
      '","languageId":"pascal","version":1,"text":' + TDLProxyWire.JStr(Text) + '}}}');
    var InitReq: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}');
    Req:= function(pId: Integer; pMethod, pParams: string): TBytes
      begin
        Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":' + IntToStr(pId) + ',"method":"' + pMethod + '","params":' + pParams + '}');
      end;
    PosP:= function(pLine, pCol: Integer): string
      begin
        Result:= '{"textDocument":{"uri":"' + Uri + '"},"position":{"line":' + IntToStr(pLine) + ',"character":' + IntToStr(pCol) + '}}';
      end;
    var DocParams: string:= '{"textDocument":{"uri":"' + Uri + '"}}';
    var Plain: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', C.Stub];
    var OnA: TArray<string>:= ['lsp', '--proxy', '--merge-navigation', '--db', Db, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    var DefA: TArray<string>:= ['lsp', '--proxy', '--merge-definition', '--db', Db, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    var NoDb: TArray<string>:= ['lsp', '--proxy', '--merge-navigation', '--db', C.P('gone.sqlite'), '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    Seq:= function(pArgs, pEnv: TArray<string>; pFrames: TArray<TBytes>): TDLProxyRun
      begin
        Result:= TDLProxyWire.InvokeSeq(C.Exe, pArgs, C.P(''), pEnv, pFrames);
      end;
    // (1) initialize gains the providers
    var R1: TDLProxyRun:= Seq(OnA, C.Script(['initialize'#9'0'#9 + INIT_NONE], Log), [InitReq]);
    var M1: TJSONObject:= C.Reply(R1.Out, 1, False, Fr);
    var Cap1: TJSONValue:= TPxJ.At(M1, ['result', 'capabilities']);
    for var Cap: string in NAV_CAPS do
      C.Check(Cap + SUF_ADDED, TPxJ.IsTrue(TPxJ.At(Cap1, [Cap])), 'body=' + (if M1 <> nil then Fr.Body else '<none>'));
    C.Check(ID_1OWN, TPxJ.IsTrue(TPxJ.At(Cap1, ['hoverProvider'])) and TPxJ.IsTrue(TPxJ.At(Cap1, ['definitionProvider'])));
    C.Check(ID_1REF, (Cap1 is TJSONObject) and (TJSONObject(Cap1).GetValue('referencesProvider') = nil));
    C.Check(ID_1LEN, (M1 <> nil) and (Fr.Declared = TEncoding.UTF8.GetByteCount(Fr.Body)));
    // (2) all five advertised -> byte-identical
    var E2: TArray<string>:= C.Script(['initialize'#9'0'#9 + INIT_ALL], Log);
    var R2: TDLProxyRun:= Seq(OnA, E2, [InitReq]);
    var P2: TDLProxyRun:= Seq(Plain, E2, [InitReq]);
    C.Check(ID_2, TDLProxyWire.Same(R2.Out, P2.Out), Format('on=%d plain=%d', [Length(R2.Out), Length(P2.Out)]));
    // (3) the nine requests: answered here, same result as plain lsp
    var ColMid: Integer:= Lines[LMid].IndexOf('TMid') + 1;
    var ColUse: Integer:= Lines[LUseMid].IndexOf('Mid') + 1;
    var ColCallee: Integer:= Lines[LCallee].IndexOf('Callee') + 1;
    var R3a: TDLProxyRun:= Seq(OnA, C.Script(['initialize'#9'0'#9 + INIT_NONE], Log),
      [InitReq, DidOpen, Req(ID_TH, NINE[0], PosP(LMid, ColMid)), Req(ID_CH, NINE[1], PosP(LCallee, ColCallee))]);
    var Th: TJSONObject:= C.Reply(R3a.Out, ID_TH, False, Fr);
    var ThBody: string:= if Th <> nil then Fr.Body else '<none>';
    var Ch: TJSONObject:= C.Reply(R3a.Out, ID_CH, False, Fr);
    var ThItem: TJSONValue:= PsFirst(TPxJ.At(Th, ['result']));
    var ChItem: TJSONValue:= PsFirst(TPxJ.At(Ch, ['result']));
    var ThOk: Boolean:= (TPxJ.Arr(TPxJ.At(Th, ['result'])) <> nil) and (TPxJ.Arr(TPxJ.At(Th, ['result'])).Count > 0);
    var ChOk: Boolean:= (TPxJ.Arr(TPxJ.At(Ch, ['result'])) <> nil) and (TPxJ.Arr(TPxJ.At(Ch, ['result'])).Count > 0);
    C.Check(ID_3TH, ThOk and SameText(TPxJ.Str(TPxJ.At(ThItem, ['name'])), 'TMid'), 'body=' + ThBody);
    C.Check(ID_3CH, ChOk and TRegEx.IsMatch(TPxJ.Str(TPxJ.At(ChItem, ['name'])), 'Callee', [roIgnoreCase]), 'body=' + (if Ch <> nil then Fr.Body else '<none>'));
    if not ThOk or not ChOk then
      Exit;  // the runner throws: the follow-ups cannot run
    var Params: TArray<string>:= [PosP(LMid, ColMid), PosP(LCallee, ColCallee), '{"item":' + ThItem.ToJSON + '}', '{"item":' + ThItem.ToJSON + '}',
      '{"item":' + ChItem.ToJSON + '}', '{"item":' + ChItem.ToJSON + '}', PosP(LUseMid, ColUse), PosP(LUseMid, ColUse), DocParams];
    var Frames3: TArray<TBytes>:= [InitReq, DidOpen];
    var PlainFrames: TArray<TBytes>:= [InitReq, DidOpen];
    for var I: Integer:= 0 to High(NINE) do
    begin
      Frames3:= Frames3 + [Req(FIRST_ID + I, NINE[I], Params[I])];
      PlainFrames:= PlainFrames + [Req(FIRST_ID + I, NINE[I], Params[I])];
    end;
    Frames3:= Frames3 + [Req(ID_HOVER3, 'textDocument/hover', PosP(LUseMid, ColUse))];
    PlainFrames:= PlainFrames + [TDLProxyWire.Frame('{"jsonrpc":"2.0","id":2,"method":"shutdown","params":{}}')];
    var R3: TDLProxyRun:= Seq(OnA, C.Script(['initialize'#9'0'#9 + INIT_NONE, 'textDocument/hover'#9 + HOVER_DELAY + #9'null'], Log3), Frames3);
    var LspR: TDLProxyRun:= Seq(['lsp', '--db', Db], [], PlainFrames);
    for var I: Integer:= 0 to High(NINE) do
    begin
      var Mine: TArray<TJSONObject>:= C.Replies(R3.Out, FIRST_ID + I, Frs);
      var Base: TArray<TJSONObject>:= C.Replies(LspR.Out, FIRST_ID + I, Frs2);
      C.Check(NINE[I] + SUF_ONE, Length(Mine) = 1, 'count=' + IntToStr(Length(Mine)));
      C.Check(NINE[I] + SUF_LOG, TDLProxyWire.LogCount(Log3, NINE[I]) = 0);
      C.Check(NINE[I] + SUF_SAME, (Length(Base) = 1) and (Length(Mine) = 1) and (ResultText(Mine[0]) = ResultText(Base[0])),
        'proxy=' + (if Length(Mine) > 0 then ResultText(Mine[0]) else '<none>') + ' plain=' + (if Length(Base) > 0 then ResultText(Base[0]) else '<none>'));
    end;
    ResultOf:= function(pId: Integer): TJSONValue
      var
        F: TDLProxyFrame;
      begin
        Result:= TPxJ.At(C.Reply(R3.Out, pId, False, F), ['result']);
      end;
    C.Check(ID_3SUP, (PsCount(ResultOf(ID_SUP)) = 1) and SameText(TPxJ.Str(TPxJ.At(PsFirst(ResultOf(ID_SUP)), ['name'])), 'TBase'), TPxJ.Show(ResultOf(ID_SUP)));
    C.Check(ID_3SUB, PsCount(ResultOf(ID_SUB)) = 0, TPxJ.Show(ResultOf(ID_SUB)));
    C.Check(ID_3INC, TRegEx.IsMatch(TPxJ.Show(ResultOf(ID_INC)), 'Caller', [roIgnoreCase]));
    C.Check(ID_3TD, TPxJ.Int(TPxJ.At(PsFirst(ResultOf(ID_TD)), ['range', 'start', 'line'])) = LMid);
    C.Check(ID_3HL, PsCount(ResultOf(ID_HL)) >= 2);
    C.Check(ID_3FR, PsCount(ResultOf(ID_FR)) >= 1);
    C.Check(ID_3ID0, Length(C.Replies(R3.Out, 0, Frs)) = 0);
    C.Check(ID_3HOV, TDLProxyWire.LogCount(Log3, 'textDocument/hover') > 0);
    Seq(Plain, C.Script(['initialize'#9'0'#9 + INIT_NONE, 'textDocument/hover'#9 + HOVER_DELAY + #9'null'], LogP), Frames3);
    C.Check(ID_3PL, (TDLProxyWire.LogCount(LogP, 'textDocument/foldingRange') > 0) and (TDLProxyWire.LogCount(LogP, 'typeHierarchy/subtypes') > 0));
    // (4) partly advertised
    var O4: TBytes:= Seq(OnA, C.Script(['initialize'#9'0'#9 + INIT_SOME, 'textDocument/foldingRange'#9'0'#9'[{"startLine":1,"endLine":2}]',
      'textDocument/prepareTypeHierarchy'#9'0'#9'null'], Log4), [InitReq, DidOpen, Req(ID_FOLD4, 'textDocument/foldingRange', DocParams),
      Req(ID_TD4, 'textDocument/typeDefinition', PosP(LUseMid, ColUse)), Req(ID_PREP4, 'textDocument/prepareTypeHierarchy', PosP(LMid, ColMid)),
      Req(ID_HL4, 'textDocument/documentHighlight', PosP(LUseMid, ColUse))]).Out;
    var M41: TJSONObject:= C.Reply(O4, 1, False, Fr);
    var Cap4: TJSONValue:= TPxJ.At(M41, ['result', 'capabilities']);
    C.Check(ID_4A, TPxJ.At(Cap4, ['foldingRangeProvider']) is TJSONObject, 'body=' + (if M41 <> nil then Fr.Body else '<none>'));
    C.Check(ID_4B, TPxJ.IsTrue(TPxJ.At(Cap4, ['typeDefinitionProvider'])));
    C.Check(ID_4C, TPxJ.IsTrue(TPxJ.At(Cap4, ['callHierarchyProvider'])));
    var R41: TJSONObject:= C.Reply(O4, ID_FOLD4, False, Fr);
    C.Check(ID_4D, (TDLProxyWire.LogCount(Log4, 'textDocument/foldingRange') > 0) and (R41 <> nil) and ResultText(R41).Contains('"startLine":1'));
    C.Check(ID_4E, TDLProxyWire.LogCount(Log4, 'textDocument/prepareTypeHierarchy') > 0);
    C.Check(ID_4F, (TDLProxyWire.LogCount(Log4, 'textDocument/typeDefinition') = 0) and (Length(C.Replies(O4, ID_TD4, Frs)) = 1));
    C.Check(ID_4G, (TDLProxyWire.LogCount(Log4, 'textDocument/documentHighlight') = 0) and (Length(C.Replies(O4, ID_HL4, Frs)) = 1));
    // (5) $/cancelRequest
    var R5: TDLProxyRun:= Seq(OnA, C.Script(['initialize'#9'0'#9 + INIT_NONE, 'textDocument/hover'#9 + HOVER_DELAY + #9'null'], Log5),
      [InitReq, DidOpen, Req(ID_FOLD5, 'textDocument/foldingRange', DocParams), TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"$/cancelRequest","params":{"id":51}}'),
      Req(ID_HOVER5, 'textDocument/hover', PosP(LUseMid, ColUse)), TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"$/cancelRequest","params":{"id":52}}')]);
    var N5: Integer:= TDLProxyWire.LogCount(Log5, '$/cancelRequest');
    C.Check(ID_5A, N5 = 1, 'cancels=' + IntToStr(N5));
    C.Check(ID_5B, Length(C.Replies(R5.Out, ID_FOLD5, Frs)) = 1);
    // (6) --merge-definition alone
    var R6: TDLProxyRun:= Seq(DefA, C.Script(['initialize'#9'0'#9 + INIT_NONE, 'textDocument/foldingRange'#9'0'#9'[]',
      'textDocument/hover'#9 + HOVER_DELAY + #9'null'], Log6), [InitReq, DidOpen, Req(ID_FOLD6, 'textDocument/foldingRange', DocParams),
      Req(ID_HOVER6, 'textDocument/hover', PosP(LUseMid, ColUse))]);
    var Cap6: TJSONValue:= TPxJ.At(C.Reply(R6.Out, 1, False, Fr), ['result', 'capabilities']);
    C.Check(ID_6A, (Cap6 is TJSONObject) and (TJSONObject(Cap6).GetValue('foldingRangeProvider') = nil));
    C.Check(ID_6B, TPxJ.IsTrue(TPxJ.At(Cap6, ['referencesProvider'])));
    C.Check(ID_6C, TDLProxyWire.LogCount(Log6, 'textDocument/foldingRange') > 0);
    // (7) no index: one reply, []
    var R7: TDLProxyRun:= Seq(NoDb, C.Script(['initialize'#9'0'#9 + INIT_NONE], Log7), [InitReq, DidOpen, Req(ID_TD7, 'textDocument/typeDefinition', PosP(LUseMid, ColUse))]);
    var M7: TArray<TJSONObject>:= C.Replies(R7.Out, ID_TD7, Frs);
    C.Check(ID_7A, (Length(M7) = 1) and TRegEx.IsMatch(Frs[0].Body, '"result":\[\]'), 'body=' + (if Length(Frs) > 0 then Frs[0].Body else '<none>'));
    C.Check(ID_7B, TDLProxyWire.LogCount(Log7, 'textDocument/typeDefinition') = 0);
  finally
    C.Free;
  end;
end;

procedure TDLV170MergeNavigationTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170MergeNavigationTest.T1MergeNavigationCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1MergeNavigationCheck', IdsOfThisTest);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170MergeNavigationTest);

end.
