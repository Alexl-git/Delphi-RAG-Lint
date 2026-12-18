unit DLT.V170proxytwins.MergeDefinition;

/// <summary>Twin of run_lsp_proxy_merge_definition_guard.ps1: `lsp --proxy --merge-definition` (merge plan A5). DelphiLSP's empty / null
/// definition is replaced by drag-lint's Location[]; a non-empty one is forwarded byte-identical; initialize gains referencesProvider and
/// workspaceSymbolProvider when DelphiLSP lacks them (false / null = lacking, an options object = advertised); references and workspace/symbol
/// are answered by the proxy and not forwarded; a $/cancelRequest for an answered id is dropped; OFF is the plain relay.</summary>
/// <remarks>Both sides scripted: the stub answers from a script and logs what it received; drag-lint answers from a fixture index (--db).
/// 32 tests, 1:1 with the runner's Check lines (the one name the runner uses twice is prefixed 6b:). Category v170proxytwins.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_merge_definition_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins')]
  TDLV170MergeDefinitionTest = class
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
    procedure T1MergeDefinitionCheck(const pId: string);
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
  ID_1A = 'theirs []: reply carries drag-lint''s declaration of FIrst (Hx.pas line 7)';
  ID_1B = 'theirs []: Content-Length is exact';
  ID_1C = 'theirs null: reply carries drag-lint''s declaration of FIrst (Hx.pas line 7)';
  ID_1D = 'theirs null: Content-Length is exact';
  ID_2 = 'theirs non-empty: ON = plain relay, byte for byte';
  ID_3A = 'referencesProvider added (true)';
  ID_3B = 'workspaceSymbolProvider added (true)';
  ID_3C = 'DelphiLSP''s own capabilities kept';
  ID_4 = 'both present: ON = plain relay, byte for byte';
  ID_5A = 'references reply carries the use on line 13';
  ID_5B = 'references includeDeclaration: the declaration on line 7 too';
  ID_5C = 'exactly one reply for id 9';
  ID_5D = 'workspace/symbol reply names TFoo';
  ID_5E = 'references ABSENT from the stub log';
  ID_5F = 'workspace/symbol ABSENT from the stub log';
  ID_5G = 'positive control: the hover sent after them IS in the stub log';
  ID_5H = 'positive control: the plain relay DOES forward references';
  ID_5CA = 'exactly ONE $/cancelRequest reached DelphiLSP (the one for hover id 10)';
  ID_5CB = 'references id 9 still answered exactly once';
  ID_5CC = 'positive control: the plain relay forwards BOTH cancels';
  ID_6A = 'references IS in the stub log';
  ID_6B = 'the reply for id 9 is DelphiLSP''s (error: not scripted)';
  ID_6BA = 'referencesProvider false -> true';
  ID_6BB = 'workspaceSymbolProvider {} kept as an object';
  ID_6BC = 'references answered by the proxy (absent from the stub log)';
  ID_6BD = '6b: references reply carries the use on line 13';
  ID_6BE = 'workspace/symbol forwarded (in the stub log): DelphiLSP advertised it';
  ID_6BF = 'positive control: the hover after them IS in the stub log';
  ID_7A = 'OFF (--db, no --merge-definition) = plain relay, byte for byte';
  ID_7B = 'ON differs from the plain relay (positive control)';
  DECL_LINE = 7;
  USE_LINE = 13;
  USE_COL = 8;
  ID_INIT = 1;
  ID_DEF = 7;
  ID_REF = 9;
  ID_HOVER = 10;
  ID_SYM = 11;
  HOVER_DELAY = '300';
  BUDGET_MS = '20000';
  THEIRS_DEF = '[{"uri":"file:///C:/elsewhere/Other.pas","range":{"start":{"line":3,"character":2},"end":{"line":3,"character":7}}}]';
  INIT_NONE = '{"capabilities":{"hoverProvider":true,"definitionProvider":true}}';
  INIT_BOTH = '{"capabilities":{"hoverProvider":true,"referencesProvider":true,"workspaceSymbolProvider":true}}';
  INIT_MIXED = '{"capabilities":{"hoverProvider":true,"referencesProvider":false,"workspaceSymbolProvider":{}}}';

// True when pRes is an array holding a Location (or an object with a location member) in Hx.pas starting on pLine (the runner's HasLoc).
function HasLoc(pRes: TJSONValue; pLine: Integer): Boolean;
begin
  var A: TJSONArray:= TPxJ.Arr(pRes);
  if A = nil then
    Exit(False);
  for var L: TJSONValue in A do
  begin
    var Loc: TJSONValue:= L;
    if TPxJ.At(L, ['location']) <> nil then
      Loc:= TPxJ.At(L, ['location']);
    if (Loc is TJSONObject) and TRegEx.IsMatch(TPxJ.Str(TPxJ.At(Loc, ['uri'])), '(?i)hx\.pas$') and
      (TPxJ.Int(TPxJ.At(Loc, ['range', 'start', 'line'])) = pLine) then
      Exit(True);
  end;
  Result:= False;
end;

function Line(const pId: Integer; const pMethod, pUri, pExtra: string): TBytes;
begin
  Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":' + IntToStr(pId) + ',"method":"' + pMethod + '","params":{"textDocument":{"uri":"' + pUri +
    '"},"position":{"line":' + IntToStr(USE_LINE) + ',"character":' + IntToStr(USE_COL) + '}' + pExtra + '}}');
end;

procedure TDLV170MergeDefinitionTest.SetupFixture;
var
  Fr: TDLProxyFrame;
  Frs: TArray<TDLProxyFrame>;
  Log: string;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170pxdef', FRec);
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
    var InitReq: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}');
    var DefReq: TBytes:= TDLProxyWire.Cat([DidOpen, Line(ID_DEF, 'textDocument/definition', Uri, '')]);
    var RefReq: TBytes:= Line(ID_REF, 'textDocument/references', Uri, ',"context":{"includeDeclaration":true}');
    var SymReq: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":11,"method":"workspace/symbol","params":{"query":"TFoo"}}');
    var HoverReq: TBytes:= Line(ID_HOVER, 'textDocument/hover', Uri, '');
    var Plain: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', C.Stub];
    var Off: TArray<string>:= ['lsp', '--proxy', '--db', Db, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    var OnA: TArray<string>:= ['lsp', '--proxy', '--merge-definition', '--db', Db, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    // (1) definition [] / null -> ours
    var Ids1: TArray<string>:= [ID_1A, ID_1B, ID_1C, ID_1D];
    var Theirs: TArray<string>:= ['[]', 'null'];
    for var I: Integer:= 0 to High(Theirs) do
    begin
      var R1: TDLProxyRun:= C.Run(OnA, C.Script(['textDocument/definition'#9'0'#9 + Theirs[I]], Log), DefReq);
      var M1: TJSONObject:= C.Reply(R1.Out, ID_DEF, False, Fr);
      C.Check(Ids1[2 * I], (M1 <> nil) and HasLoc(M1.GetValue('result'), DECL_LINE), 'body=' + (if M1 <> nil then Fr.Body else '<none>'));
      C.Check(Ids1[2 * I + 1], (M1 <> nil) and (Fr.Declared = TEncoding.UTF8.GetByteCount(Fr.Body)));
    end;
    // (2) definition non-empty -> theirs, byte-identical
    var Env2: TArray<string>:= C.Script(['textDocument/definition'#9'0'#9 + THEIRS_DEF], Log);
    var R2: TDLProxyRun:= C.Run(OnA, Env2, DefReq);
    var P2: TDLProxyRun:= C.Run(Plain, Env2, DefReq);
    C.Check(ID_2, TDLProxyWire.Same(R2.Out, P2.Out), Format('on=%d plain=%d', [Length(R2.Out), Length(P2.Out)]));
    // (3) initialize gains the providers
    var R3: TDLProxyRun:= C.Run(OnA, C.Script(['initialize'#9'0'#9 + INIT_NONE], Log), InitReq);
    var M3: TJSONObject:= C.Reply(R3.Out, ID_INIT, False, Fr);
    var Cap3: TJSONValue:= TPxJ.At(M3, ['result', 'capabilities']);
    C.Check(ID_3A, TPxJ.IsTrue(TPxJ.At(Cap3, ['referencesProvider'])), 'body=' + (if M3 <> nil then Fr.Body else '<none>'));
    C.Check(ID_3B, TPxJ.IsTrue(TPxJ.At(Cap3, ['workspaceSymbolProvider'])));
    C.Check(ID_3C, TPxJ.IsTrue(TPxJ.At(Cap3, ['hoverProvider'])) and TPxJ.IsTrue(TPxJ.At(Cap3, ['definitionProvider'])));
    // (4) initialize that already has both -> byte-identical
    var Env4: TArray<string>:= C.Script(['initialize'#9'0'#9 + INIT_BOTH], Log);
    var R4: TDLProxyRun:= C.Run(OnA, Env4, InitReq);
    var P4: TDLProxyRun:= C.Run(Plain, Env4, InitReq);
    C.Check(ID_4, TDLProxyWire.Same(R4.Out, P4.Out), Format('on=%d plain=%d', [Length(R4.Out), Length(P4.Out)]));
    // (5) references / workspace symbol answered by the proxy
    var C5: TBytes:= TDLProxyWire.Cat([InitReq, DidOpen, RefReq, SymReq, HoverReq]);
    var Log5: string;
    var R5: TDLProxyRun:= C.Run(OnA, C.Script(['initialize'#9'0'#9 + INIT_NONE, 'textDocument/hover'#9 + HOVER_DELAY + #9'null'], Log5), C5);
    var M9: TJSONObject:= C.Reply(R5.Out, ID_REF, False, Fr);
    var Body9: string:= if M9 <> nil then Fr.Body else '<none>';
    var M11: TJSONObject:= C.Reply(R5.Out, ID_SYM, False, Fr);
    C.Check(ID_5A, (M9 <> nil) and HasLoc(M9.GetValue('result'), USE_LINE), 'body=' + Body9);
    C.Check(ID_5B, (M9 <> nil) and HasLoc(M9.GetValue('result'), DECL_LINE));
    C.Check(ID_5C, Length(C.Replies(R5.Out, ID_REF, Frs)) = 1);
    var Named: Boolean:= False;
    var A11: TJSONArray:= TPxJ.Arr(TPxJ.At(M11, ['result']));
    if A11 <> nil then
      for var S: TJSONValue in A11 do
        if TPxJ.Str(TPxJ.At(S, ['name'])) = 'TFoo' then
          Named:= True;
    C.Check(ID_5D, Named, 'body=' + (if M11 <> nil then Fr.Body else '<none>'));
    C.Check(ID_5E, TDLProxyWire.LogCount(Log5, 'textDocument/references') = 0);
    C.Check(ID_5F, TDLProxyWire.LogCount(Log5, 'workspace/symbol') = 0);
    C.Check(ID_5G, TDLProxyWire.LogCount(Log5, 'textDocument/hover') > 0);
    C.Run(Plain, C.Script(['initialize'#9'0'#9 + INIT_NONE, 'textDocument/hover'#9 + HOVER_DELAY + #9'null'], Log), C5);
    C.Check(ID_5H, TDLProxyWire.LogCount(Log, 'textDocument/references') > 0);
    // (5c) $/cancelRequest for a proxy-answered id is dropped
    var Cancel9: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"$/cancelRequest","params":{"id":9}}');
    var Cancel10: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"$/cancelRequest","params":{"id":10}}');
    var C5c: TBytes:= TDLProxyWire.Cat([InitReq, DidOpen, RefReq, Cancel9, HoverReq, Cancel10]);
    var R5c: TDLProxyRun:= C.Run(OnA, C.Script(['initialize'#9'0'#9 + INIT_NONE, 'textDocument/hover'#9 + HOVER_DELAY + #9'null'], Log5), C5c);
    var Cancels: Integer:= if TFile.Exists(Log5) then TDLProxyWire.LogCount(Log5, '$/cancelRequest') else -1;
    C.Check(ID_5CA, Cancels = 1, 'cancels in stub log=' + IntToStr(Cancels));
    C.Check(ID_5CB, Length(C.Replies(R5c.Out, ID_REF, Frs)) = 1);
    C.Run(Plain, C.Script(['initialize'#9'0'#9 + INIT_NONE, 'textDocument/hover'#9 + HOVER_DELAY + #9'null'], Log), C5c);
    var PCancels: Integer:= TDLProxyWire.LogCount(Log, '$/cancelRequest');
    C.Check(ID_5CC, PCancels = 2, 'cancels=' + IntToStr(PCancels));
    // (6) references when DelphiLSP advertised it: forwarded, after the initialize reply
    var Log6: string;
    var R6: TDLProxyRun:= C.Run(OnA, C.Script(['initialize'#9'0'#9 + INIT_BOTH], Log6), TDLProxyWire.Cat([InitReq, DidOpen]), RefReq, 0, ID_INIT);
    C.Check(ID_6A, TDLProxyWire.LogCount(Log6, 'textDocument/references') > 0);
    var M6: TJSONObject:= C.Reply(R6.Out, ID_REF, False, Fr);
    C.Check(ID_6B, (M6 <> nil) and (M6.GetValue('result') = nil) and (M6.GetValue('error') <> nil), 'body=' + (if M6 <> nil then Fr.Body else '<none>'));
    // (6b) provider false / options object
    var Log6b: string;
    var R6b: TDLProxyRun:= C.Run(OnA, C.Script(['initialize'#9'0'#9 + INIT_MIXED, 'textDocument/hover'#9 + HOVER_DELAY + #9'null'], Log6b),
      TDLProxyWire.Cat([InitReq, DidOpen]), TDLProxyWire.Cat([RefReq, SymReq, HoverReq]), 0, ID_INIT);
    var M6b: TJSONObject:= C.Reply(R6b.Out, ID_INIT, False, Fr);
    var Cap6b: TJSONValue:= if (M6b <> nil) and (M6b.GetValue('result') <> nil) then TPxJ.At(M6b, ['result', 'capabilities']) else nil;
    C.Check(ID_6BA, TPxJ.IsTrue(TPxJ.At(Cap6b, ['referencesProvider'])), 'body=' + (if M6b <> nil then Fr.Body else '<none>'));
    C.Check(ID_6BB, TPxJ.At(Cap6b, ['workspaceSymbolProvider']) is TJSONObject);
    C.Check(ID_6BC, TDLProxyWire.LogCount(Log6b, 'textDocument/references') = 0);
    var M6b9: TJSONObject:= C.Reply(R6b.Out, ID_REF, False, Fr);
    C.Check(ID_6BD, (M6b9 <> nil) and HasLoc(M6b9.GetValue('result'), USE_LINE));
    C.Check(ID_6BE, TDLProxyWire.LogCount(Log6b, 'workspace/symbol') > 0);
    C.Check(ID_6BF, TDLProxyWire.LogCount(Log6b, 'textDocument/hover') > 0);
    // (7) OFF vs ON
    var Env7: TArray<string>:= C.Script(['textDocument/definition'#9'0'#9'[]'], Log);
    var R7on: TDLProxyRun:= C.Run(OnA, Env7, DefReq);
    var R7off: TDLProxyRun:= C.Run(Off, Env7, DefReq);
    var P7: TDLProxyRun:= C.Run(Plain, Env7, DefReq);
    C.Check(ID_7A, TDLProxyWire.Same(R7off.Out, P7.Out), Format('off=%d plain=%d', [Length(R7off.Out), Length(P7.Out)]));
    C.Check(ID_7B, (Length(R7on.Out) > 0) and not TDLProxyWire.Same(R7on.Out, P7.Out),
      Format('on=%d plain=%d err=%s', [Length(R7on.Out), Length(P7.Out), R7on.ErrText]));
  finally
    C.Free;
  end;
end;

procedure TDLV170MergeDefinitionTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170MergeDefinitionTest.T1MergeDefinitionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1MergeDefinitionCheck', [ID_STUB, ID_INDEX, ID_1A, ID_1B, ID_1C, ID_1D, ID_2, ID_3A, ID_3B, ID_3C, ID_4, ID_5A, ID_5B, ID_5C,
    ID_5D, ID_5E, ID_5F, ID_5G, ID_5H, ID_5CA, ID_5CB, ID_5CC, ID_6A, ID_6B, ID_6BA, ID_6BB, ID_6BC, ID_6BD, ID_6BE, ID_6BF, ID_7A, ID_7B]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170MergeDefinitionTest);

end.
