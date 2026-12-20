unit DLT.V171hoverlink.Merge;

/// <summary>`lsp --proxy --merge-hover` appends the index facts of the symbol DelphiLSP's declaration link names (file and line), never
/// those of a namesake; no match or an ambiguous one appends nothing; text DelphiLSP already shows is not repeated; an isolated engine
/// with an explicit --db opens no library of the user's context defaults.</summary>
/// <remarks>A stub DelphiLSP answers each hover with a scripted reply, so the link is the only thing that tells the namesakes apart.
/// "Nothing appended" is byte equality with the plain relay. Category v171hoverlink.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V170proxytwins.Common;

type
  /// <summary>The symbol choice, the repeated text and the isolated library set of the merged hover.</summary>
  [TestFixture]
  [Category('v171hoverlink')]
  TDLV171HoverLinkTest = class
  strict private
    FRec: TC4Rec;
    FCtx: TPxCtx;
    FUnit: string;
    FDb: string;
    FText: string;
    function LineOf(const pPart: string; pNth: Integer = 1): Integer;
    function Link(pLine: Integer; const pFile: string = ''): string;
    function Request(const pPart, pName: string; pCompanion: Boolean = False): TBytes;
    function Value(const pOut: TBytes; pId: Integer): string;
    function Merged(const pTheirs, pPart, pName: string): string;
    procedure CheckUntouched(const pTheirs, pPart, pName: string);
  public
    /// <summary>Writes and indexes the fixture unit.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The link names TBeta.Grow at a call the index resolves to TAlpha.Grow: TBeta's facts.</summary>
    [Test] procedure LinkBeatsTheIndexGuess;
    /// <summary>Control: the link agrees with the index; its facts are appended.</summary>
    [Test] procedure RightSymbolStays;
    /// <summary>A link to the implementation line finds the same symbol.</summary>
    [Test] procedure ImplementationLineMatches;
    /// <summary>Only the linked overload is described.</summary>
    [Test] procedure OneOverloadOnly;
    /// <summary>A method that shares its name with a compiler intrinsic is described, not the intrinsic.</summary>
    [Test] procedure MethodNamedLikeAnIntrinsic;
    /// <summary>The line holds no symbol of that name: nothing appended.</summary>
    [Test] procedure NoSymbolAtTheLine;
    /// <summary>The linked file is in no index: nothing appended.</summary>
    [Test] procedure UnknownFile;
    /// <summary>The reply has no link: nothing appended.</summary>
    [Test] procedure NoLink;
    /// <summary>Two symbols of that name on the linked line: nothing appended.</summary>
    [Test] procedure AmbiguousLine;
    /// <summary>Control: DelphiLSP has no hover; drag-lint's own stands alone.</summary>
    [Test] procedure NullReplyKeepsOurs;
    /// <summary>The deferred hover's whole step describes the linked symbol too.</summary>
    [Test] procedure CompanionStepUsesTheLink;
    /// <summary>Summary, parameter, return and caller lines DelphiLSP shows are dropped; the rest stays.</summary>
    [Test] procedure ShownTextIsNotRepeated;
    /// <summary>Control: without them in DelphiLSP's reply the same lines are appended.</summary>
    [Test] procedure UnshownTextIsAppended;
    /// <summary>"isolated": true and --db: the context defaults' library stays closed; control: without the key it is opened.</summary>
    [Test] procedure IsolatedEngineOpensNoForeignLibrary;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  DLT.LspProxy,
  DLT.T4fs4.Common;

const
  REQ_ID = 7;
  WHOLE_ID = 8;
  BUDGET_MS = '20000';
  RULE = #10'---'#10;
  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';
  ALPHA_DOC = 'Alpha grows upwards steadily.';
  BETA_DOC = 'Beta grows sideways instead.';
  STEP_DOC = 'How far it goes.';
  CALL_ALPHA = 'A.Grow(1)';
  CALL_PUT = 'A.Put(2)';
  CALL_LENGTH = 'A.Length;';
  CALL_TWIN = 'L.Twin;';
  DECL_GROW = 'function Grow(pStep';
  NAME_GROW = 'Grow';
  SRC = '''
    unit Hv;

    interface

    type
      TAlpha = class
      public
        /// <summary>Alpha grows upwards steadily.</summary>
        /// <param name="pStep">How far it goes.</param>
        /// <returns>The new height of it.</returns>
        /// <remarks>Never call it at night.</remarks>
        function Grow(pStep: Integer): Integer;
        procedure Put(pA: Integer); overload;
        procedure Put(const pB: string); overload;
        procedure Length;
      end;

      TBeta = class
      public
        /// <summary>Beta grows sideways instead.</summary>
        function Grow(pStep: Integer): Integer;
      end;

      TLeft = class procedure Twin; end; TRight = class procedure Twin; end;

    procedure Use;

    implementation

    function TAlpha.Grow(pStep: Integer): Integer;
    begin
      Result:= pStep;
    end;

    procedure TAlpha.Put(pA: Integer);
    begin
    end;

    procedure TAlpha.Put(const pB: string);
    begin
    end;

    procedure TAlpha.Length;
    begin
    end;

    function TBeta.Grow(pStep: Integer): Integer;
    begin
      Result:= -pStep;
    end;

    procedure TLeft.Twin;
    begin
    end;

    procedure TRight.Twin;
    begin
    end;

    procedure Use;
    var
      A: TAlpha;
      L: TLeft;
    begin
      A.Grow(1);
      A.Put(2);
      A.Length;
      L.Twin;
    end;

    end.

    ''';

procedure TDLV171HoverLinkTest.Setup;
begin
  FRec:= TC4Rec.Create;
  FCtx:= TPxCtx.Create('v171hvl', FRec);
  Assert.IsTrue(FCtx.Stub <> '', 'stub server');
  var Dir: string:= FCtx.P('src');
  TDirectory.CreateDirectory(Dir);
  FUnit:= TPath.Combine(Dir, 'Hv.pas');
  FText:= string(SRC).Replace(#13#10, #10).Replace(#10, #13#10);
  TFile.WriteAllText(FUnit, FText, TEncoding.ASCII);
  FDb:= FCtx.P('hv.sqlite');
  FCtx.Index(Dir, FDb);
  Assert.IsTrue(TFile.Exists(FDb), 'fixture index');
end;

procedure TDLV171HoverLinkTest.TearDown;
begin
  FreeAndNil(FCtx);
  FreeAndNil(FRec);
end;

// The 1-based line of the pNth line that contains pPart.
function TDLV171HoverLinkTest.LineOf(const pPart: string; pNth: Integer): Integer;
begin
  var Lines: TArray<string>:= FText.Split([#13#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pPart) then
    begin
      Dec(pNth);
      if pNth = 0 then
        Exit(I + 1);
    end;
  Assert.Fail('not in the fixture: ' + pPart);
  Result:= 0;
end;

// The first line of a DelphiLSP hover: [unit:line](file URI#line), drive colon escaped.
function TDLV171HoverLinkTest.Link(pLine: Integer; const pFile: string): string;
begin
  var F: string:= if pFile = '' then FUnit else pFile;
  Result:= Format('[%s:%d](file:///%s#%d)', [TPath.GetFileName(F), pLine, F.Replace(':', '%3A').Replace('\', '/'), pLine]) +
    #13#10#13#10'```'#13#10'THEIRS'#13#10'```'#13#10;
end;

// didOpen + the hover on pName in the line of pPart; pCompanion adds draglint/deferHover and the second request.
function TDLV171HoverLinkTest.Request(const pPart, pName: string; pCompanion: Boolean): TBytes;
begin
  var Doc: string:= '"textDocument":{"uri":"' + TDLProxyWire.Uri(FUnit) + '"}';
  var Line: Integer:= LineOf(pPart);
  var Col: Integer:= FText.Split([#13#10])[Line - 1].IndexOf(pName, FText.Split([#13#10])[Line - 1].IndexOf(pPart)) + 1;
  var Params: string:= Format('{%s,"position":{"line":%d,"character":%d}}', [Doc, Line - 1, Col]);
  Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"' + TDLProxyWire.Uri(FUnit) +
    '","languageId":"pascal","version":1,"text":' + TDLProxyWire.JStr(FText) + '}}}');
  if pCompanion then
    Result:= Result + TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"draglint/deferHover","params":' + Params + '}');
  Result:= Result + TDLProxyWire.Frame(Format('{"jsonrpc":"2.0","id":%d,"method":"textDocument/hover","params":%s}', [REQ_ID, Params]));
  if pCompanion then
    Result:= Result + TDLProxyWire.Frame(Format('{"jsonrpc":"2.0","id":%d,"method":"textDocument/hover","params":%s}', [WHOLE_ID, Params]));
end;

function TDLV171HoverLinkTest.Value(const pOut: TBytes; pId: Integer): string;
var
  F: TDLProxyFrame;
begin
  Result:= TPxJ.Str(TPxJ.At(FCtx.Reply(pOut, pId, True, F), ['result', 'contents', 'value']));
end;

function HoverReply(const pTheirs: string): string;
begin
  Result:= 'textDocument/hover'#9'0'#9 + (if pTheirs = '' then 'null' else
    '{"contents":{"kind":"markdown","value":' + TDLProxyWire.JStr(pTheirs) + '}}');
end;

// The merged hover text at pName in pPart when DelphiLSP answers pTheirs ('' = null).
function TDLV171HoverLinkTest.Merged(const pTheirs, pPart, pName: string): string;
var
  Log: string;
begin
  var R: TDLProxyRun:= FCtx.Run(['lsp', '--proxy', '--merge-hover', '--db', FDb, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', FCtx.Stub],
    FCtx.Script([HoverReply(pTheirs)], Log), Request(pPart, pName));
  Result:= Value(R.Out, REQ_ID);
  Assert.IsTrue(Result.StartsWith(pTheirs), 'DelphiLSP''s part comes first: ' + Result + R.ErrText);
end;

procedure TDLV171HoverLinkTest.CheckUntouched(const pTheirs, pPart, pName: string);
var
  Log: string;
begin
  var Env: TArray<string>:= FCtx.Script([HoverReply(pTheirs)], Log);
  var Plain: TDLProxyRun:= FCtx.Run(['lsp', '--proxy', '--delphi-lsp', FCtx.Stub], Env, Request(pPart, pName));
  var Merge: TDLProxyRun:= FCtx.Run(['lsp', '--proxy', '--merge-hover', '--db', FDb, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', FCtx.Stub],
    Env, Request(pPart, pName));
  Assert.AreEqual(pTheirs, Value(Plain.Out, REQ_ID), 'the plain relay');
  Assert.IsTrue(TDLProxyWire.Same(Plain.Out, Merge.Out), 'appended: ' + Value(Merge.Out, REQ_ID));
end;

procedure TDLV171HoverLinkTest.LinkBeatsTheIndexGuess;
begin
  var V: string:= Merged(Link(LineOf(DECL_GROW, 2)), CALL_ALPHA, NAME_GROW);
  Assert.IsTrue(V.Contains(BETA_DOC), V);
  Assert.IsFalse(V.Contains(ALPHA_DOC), V);
end;

procedure TDLV171HoverLinkTest.RightSymbolStays;
begin
  var V: string:= Merged(Link(LineOf(DECL_GROW)), CALL_ALPHA, NAME_GROW);
  Assert.IsTrue(V.Contains(RULE) and V.Contains(ALPHA_DOC), V);
  Assert.IsFalse(V.Contains(BETA_DOC), V);
end;

procedure TDLV171HoverLinkTest.ImplementationLineMatches;
begin
  var V: string:= Merged(Link(LineOf('function TBeta.Grow')), CALL_ALPHA, NAME_GROW);
  Assert.IsTrue(V.Contains(BETA_DOC), V);
end;

procedure TDLV171HoverLinkTest.OneOverloadOnly;
begin
  var V: string:= Merged(Link(LineOf('procedure Put(const pB')), CALL_PUT, 'Put');
  Assert.IsTrue(V.Contains('pB'), V);
  Assert.IsFalse(V.Contains('pA'), V);
end;

procedure TDLV171HoverLinkTest.MethodNamedLikeAnIntrinsic;
begin
  var V: string:= Merged(Link(LineOf('procedure Length;')), CALL_LENGTH, 'Length');
  Assert.IsTrue(V.Contains('TAlpha.Length'), V);
  Assert.IsFalse(V.Contains('intrinsic'), V);
end;

procedure TDLV171HoverLinkTest.NoSymbolAtTheLine;
begin
  CheckUntouched(Link(LineOf('procedure Use;')), CALL_ALPHA, NAME_GROW);
end;

procedure TDLV171HoverLinkTest.UnknownFile;
begin
  CheckUntouched(Link(LineOf(DECL_GROW), FCtx.P('other\Hv.pas')), CALL_ALPHA, NAME_GROW);
end;

procedure TDLV171HoverLinkTest.NoLink;
begin
  CheckUntouched('THEIRS', CALL_ALPHA, NAME_GROW);
end;

procedure TDLV171HoverLinkTest.AmbiguousLine;
begin
  CheckUntouched(Link(LineOf('TLeft = class')), CALL_TWIN, 'Twin');
end;

procedure TDLV171HoverLinkTest.NullReplyKeepsOurs;
begin
  var V: string:= Merged('', CALL_ALPHA, NAME_GROW);
  Assert.IsTrue(V.Contains(ALPHA_DOC), V);
end;

procedure TDLV171HoverLinkTest.CompanionStepUsesTheLink;
var
  Log: string;
begin
  var R: TDLProxyRun:= FCtx.Run(['lsp', '--proxy', '--merge-hover', '--db', FDb, '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', FCtx.Stub],
    FCtx.Script([HoverReply(Link(LineOf(DECL_GROW, 2)))], Log), Request(CALL_ALPHA, NAME_GROW, True));
  var V: string:= Value(R.Out, WHOLE_ID);
  Assert.IsTrue(V.Contains(BETA_DOC), V + R.ErrText);
  Assert.IsFalse(V.Contains(ALPHA_DOC), V);
end;

procedure TDLV171HoverLinkTest.ShownTextIsNotRepeated;
begin
  var Theirs: string:= Link(LineOf(DECL_GROW)) + #13#10 + ALPHA_DOC + #13#10#13#10'**Parameters**'#13#10#13#10'**`pStep`**: ' + STEP_DOC +
    #13#10#13#10'**Returns**'#13#10#13#10'The new height of it.'#13#10#13#10'**Remarks**'#13#10#13#10'Called from: Hv.Use (Hv.pas)'#13#10;
  var V: string:= Merged(Theirs, CALL_ALPHA, NAME_GROW);
  var Ours: string:= V.Substring(Theirs.Length);
  Assert.IsTrue(Ours.Contains('TAlpha.Grow') and Ours.Contains('Never call it at night.'), 'what is not shown stays: ' + V);
  Assert.IsFalse(Ours.Contains(ALPHA_DOC), Ours);
  Assert.IsFalse(Ours.Contains(STEP_DOC), Ours);
  Assert.IsFalse(Ours.Contains('Parameters'), 'an empty heading: ' + Ours);
  Assert.IsFalse(Ours.Contains('The new height of it.'), Ours);
  Assert.IsFalse(Ours.Contains('Called from'), Ours);
end;

procedure TDLV171HoverLinkTest.UnshownTextIsAppended;
begin
  var V: string:= Merged(Link(LineOf(DECL_GROW)), CALL_ALPHA, NAME_GROW);
  Assert.IsTrue(V.Contains(ALPHA_DOC) and V.Contains(STEP_DOC) and V.Contains('The new height of it.') and V.Contains('Called from'), V);
end;

procedure TDLV171HoverLinkTest.IsolatedEngineOpensNoForeignLibrary;

  function StdErrOf(const pDir, pManifest: string): string;
  var
    Log: string;
  begin
    var Env: TArray<string>:= FCtx.Script([HoverReply(Link(LineOf(DECL_GROW)))], Log) + [ENV_DEFAULTS + '=' + FCtx.P('defaults.json')];
    var R: TDLProxyRun:= TDLProxyWire.Invoke(TS4.Engine(FCtx.P(pDir), pManifest), ['lsp', '--proxy', '--merge-hover', '--db', FDb,
      '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', FCtx.Stub], FCtx.P('src'), Env, Request(CALL_ALPHA, NAME_GROW));
    Assert.IsTrue(Value(R.Out, REQ_ID).Contains(ALPHA_DOC), 'the --db still answers: ' + R.ErrText);
    Result:= R.ErrText;
  end;

begin
  var LibDir: string:= FCtx.P('userlib');
  TDirectory.CreateDirectory(LibDir);
  TFile.WriteAllText(TPath.Combine(LibDir, 'FarLib.pas'), 'unit FarLib;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  var LibDb: string:= FCtx.P('userlib-win64.sqlite');
  FCtx.Index(LibDir, LibDb);
  TFile.WriteAllText(FCtx.P('defaults.json'), '{"libraries":{"Win64":{"libraryDb":' + TDLProxyWire.JStr(LibDb) + '}}}', TEncoding.ASCII);
  var Opened: string:= 'opened read-only ' + LibDb;
  var Open: string:= StdErrOf('eng-open', '{"settings":{"defaultPlatform":"Win64"},"databases":[]}');
  Assert.IsTrue(Open.Contains(Opened), 'control: ' + Open);
  var Isolated: string:= StdErrOf('eng-iso', '{"isolated":true,"settings":{"defaultPlatform":"Win64"},"databases":[]}');
  Assert.IsFalse(Isolated.Contains(Opened), Isolated);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171HoverLinkTest);

end.