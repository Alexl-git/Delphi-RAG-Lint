unit DLT.V315lspend.Held;

/// <summary>2.15 LSPEND315: the findings of a unit from a save until the full check has answered, in `lsp --full-rules` and in
/// `lsp --proxy --merge-diagnostics --full-rules`.</summary>
/// <remarks>Category v315lspend. A stub stands in for the lint child (its answer is a file the test writes) and for DelphiLSP (it echoes, so a
/// publish the test sends comes back as one of the server). Only two rules are looked at: mixed-case-hex, which the quick check of the server knows
/// too, and zz-full, which only the full check reports. A set is written as "rule@line rule@line", lines from 0.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4f.Common,
  DLT.V170proxytwins.Common;

type
  /// <summary>The line map and the held findings, as functions.</summary>
  [TestFixture]
  [Category('v315lspend')]
  TDLTV315lspendMapTest = class
  public
    /// <summary>Inserted, deleted and changed lines.</summary>
    [Test] procedure Lines_KeepTheirPlace;
    /// <summary>A line that occurs twice in a changed part has no place.</summary>
    [Test] procedure Lines_TwiceIsNoPlace;
    /// <summary>What the quick check judges goes at once, the rest stays, new findings come, left-out ones stay out.</summary>
    [Test] procedure Held_IsJudgedAnew;
    /// <summary>The same text gives the same set.</summary>
    [Test] procedure Held_SameTextSameSet;
  end;

  /// <summary>Sessions with both servers.</summary>
  [TestFixture]
  [Category('v315lspend')]
  TDLTV315lspendHeldTest = class
  strict private
    FRec  : TC4Rec;
    FCtx  : TPxCtx;
    FPipe : TT4fPipe;
    FProxy: Boolean;
    FChild: string;
    function UnitPath: string;
    procedure Start(AProxy: Boolean; ASleepMs: Integer);
    procedure Notify(const AMethod, ARest: string);
    procedure Edit(const AText: string);
    procedure Save(const AText: string; const AAnswer: string = '');
    procedure ServerPublish;
    function NextOfForm(var AUnit: TArray<string>): string;
    function Next: string;
    function ReadUntil(const AWanted: string): TArray<string>;
    function Rest: TArray<string>;
    procedure Open(AProxy: Boolean; ASleepMs: Integer);
  public
    /// <summary>Compiles the stub of the lint child once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Ends the session of the test.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Lines inserted above, then saved: the findings stay, at their new lines.</summary>
    [Test] [TestCase('server', 'False')] [TestCase('proxy', 'True')]
    procedure Save_KeepsTheFindings(AProxy: Boolean);
    /// <summary>A repaired finding of the quick check goes at once; the others stay.</summary>
    [Test] [TestCase('server', 'False')] [TestCase('proxy', 'True')]
    procedure Save_RepairedGoesAtOnce(AProxy: Boolean);
    /// <summary>A finding on a changed line goes at once, whatever the full check says later.</summary>
    [Test] [TestCase('server', 'False')] [TestCase('proxy', 'True')]
    procedure Save_ChangedLineGoesAtOnce(AProxy: Boolean);
    /// <summary>The text is changed while the check runs: its answer is shown at the lines of the newer text.</summary>
    [Test] [TestCase('server', 'False')] [TestCase('proxy', 'True')]
    procedure Edit_DuringTheCheck(AProxy: Boolean);
    /// <summary>Change and save while the check runs: the answer of the older text is never shown.</summary>
    [Test] [TestCase('server', 'False')] [TestCase('proxy', 'True')]
    procedure NewerSave_EndsTheCheck(AProxy: Boolean);
    /// <summary>Close while the check runs: everything goes and nothing comes back; opened again, nothing old is shown.</summary>
    [Test] [TestCase('server', 'False')] [TestCase('proxy', 'True')]
    procedure Close_TakesAllAway(AProxy: Boolean);
    /// <summary>The check fails: the quick check stays with a notice, the old findings go.</summary>
    [Test] [TestCase('server', 'False')] [TestCase('proxy', 'True')]
    procedure Failed_LeavesTheQuickCheck(AProxy: Boolean);
    /// <summary>2.16: what the check finds in the form file is shown at the form file, not at that line of the unit, and goes with the unit.</summary>
    /// <param name="AProxy">In the proxy.</param>
    [Test] [TestCase('server', 'False')] [TestCase('proxy', 'True')]
    procedure Form_HasItsOwnFindings(AProxy: Boolean);
    /// <summary>The server of the IDE publishes while the text is unsaved: ours are at the lines of that text.</summary>
    [Test] procedure Dirty_PublishOfTheOtherServer;
  end;

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DRagLint.LSP.HeldFindings,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  HEX  = '  A := $fF;';
  FULL = '  A := A;';
  TEXT_1 = 'unit uAct;'#13#10'interface'#13#10'procedure Go;'#13#10'implementation'#13#10'procedure Go;'#13#10'var'#13#10'  A: Integer;'#13#10'begin'#13#10 +
    HEX + #13#10 + FULL + #13#10'end;'#13#10'end.'#13#10;
  AT_TOP  = 'interface'#13#10;
  RULE_HEX  = 'mixed-case-hex';
  RULE_FULL = 'zz-full';
  RULE_MISSING = 'full-check-missing';
  SET_1 = 'mixed-case-hex@8 zz-full@9';
  SET_2 = 'mixed-case-hex@10 zz-full@11';
  PUBLISH = 'textDocument/publishDiagnostics';
  INIT    = '{"processId":null,"rootUri":null,"capabilities":{}}';
  WAIT_MS = 60000;
  LOOK_MS = 50;
  SOON_MS = 600;
  RUN_MS  = 4000;
  CHILD_VARS: array[0..4] of string = ('DRAGLINT_FULLRULES_CHILD_EXE', 'STUB_MODE', 'STUB_JSON_FILE', 'STUB_SLEEP_MS', 'STUB_MARKER');

{ TEXT_1 with ACount lines more above the findings. }
function Longer(ACount: Integer): string;
begin
  Result:= TEXT_1.Replace(AT_TOP, AT_TOP + DupeString('// line'#13#10, ACount));
end;

{ What the full check answers for a text. }
function AnswerFor(const AText, AFile: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= AText.Split([#13#10]);
  for var I: Integer:= 0 to High(Lines) do
  begin
    var Rule: string:= if Lines[I] = HEX then RULE_HEX else if Lines[I].StartsWith(FULL) then RULE_FULL else '';
    if Rule <> '' then
      Result:= Result + (if Result = '' then '' else ',') + Format('{"rule":"%s","severity":"warning","file_path":%s,"start_line":%d,"start_col":8,"end_line":%2:d,"end_col":10,"message":"m"}',
        [Rule, TT4fRpc.JStr(AFile), I + 1]);
  end;
  Result:= '[' + Result + ']';
end;

{ "rule@line rule@line" of the rules under test, in the order of the lines. }
function SetOf(const ADiagnostics: TJSONArray): string;
begin
  var All: TStringList:= TStringList.Create;
  try
    for var Item: TJSONValue in ADiagnostics do
    begin
      var Rule: string:= Item.GetValue<string>('code', '');
      if MatchStr(Rule, [RULE_HEX, RULE_FULL]) then All.Add(Format('%.3d%s@%0:d', [Item.GetValue<Integer>('range.start.line', -1), Rule]));
      if Rule = RULE_MISSING then All.Add('999' + Rule);
    end;
    All.Sort;
    Result:= '';
    for var One: string in All do Result:= Trim(Result + ' ' + One.Substring(3));
  finally
    All.Free;
  end;
end;

{ ---- the map ---- }

function Places(const AOld, ANew: string): string;
begin
  var Old: TArray<string>:= AOld.Split([' ']);
  var Map: TLineMap:= TLineMap.Between(Old, ANew.Split([' ']));
  Result:= '';
  for var I: Integer:= 0 to High(Old) do Result:= Trim(Result + ' ' + IntToStr(Map.LineOf(I)));
end;

procedure TDLTV315lspendMapTest.Lines_KeepTheirPlace;
begin
  Assert.AreEqual('0 1 2', Places('a b c', 'a b c'), 'the same');
  Assert.AreEqual('0 2 3', Places('a b c', 'a x b c'), 'inserted');
  Assert.AreEqual('0 -1 1', Places('a b c', 'a c'), 'deleted');
  Assert.AreEqual('0 -1 2', Places('a b c', 'a x c'), 'changed');
  Assert.AreEqual('1 2 4 6', Places('a b c d', 'x a b y c z d'), 'three places at once');
  Assert.AreEqual('-1 -1', Places('a b', 'x y z'), 'nothing in common');
  Assert.AreEqual(-1, TLineMap.Between(['a'], ['b', 'a']).LineOf(1), 'behind the end');
  Assert.IsTrue(TLineMap.Between(['a'], ['a']).Same);
  Assert.IsFalse(TLineMap.Between(['a'], ['A']).Same, 'a letter in the other case is a change');
end;

procedure TDLTV315lspendMapTest.Lines_TwiceIsNoPlace;
begin
  Assert.AreEqual('0 -1 2 -1 4', Places('a e m e z', 'a x m y z'), 'e is gone, m is between');
  Assert.AreEqual('-1 -1 -1 -1 -1', Places('a e m e z', 'b e n e y'), 'which of the two');
end;

function OneOf(const ARule: string; ALine: Integer): string;
begin
  Result:= Format('{"range":{"start":{"line":%d,"character":2},"end":{"line":%0:d,"character":5}},"code":"%s","message":"m"}', [ALine, ARule]);
end;

function MeanwhileOf(const AShown, AOwnThen, AOwnNow, AOld, ANew: string): string;
begin
  var Held: THeldFindings:= Default(THeldFindings);
  Held.Shown:= AShown;
  Held.Own  := AOwnThen;
  Held.Text := AOld.Split([' ']);
  var Now_: TJSONValue:= TJSONObject.ParseJSONValue(AOwnNow);
  var Got: TJSONArray:= nil;
  try
    Got:= Held.Meanwhile(Now_ as TJSONArray, ANew.Split([' ']));
    Result:= Got.ToJSON;
  finally
    Got.Free;
    Now_.Free;
  end;
end;

procedure TDLTV315lspendMapTest.Held_IsJudgedAnew;
begin
  { a: quick finding, repaired; b: full finding, moved; c: quick finding that the full check left out; d: new }
  var Got: string:= MeanwhileOf('[' + OneOf('a', 0) + ',' + OneOf('b', 1) + ']', '[' + OneOf('a', 0) + ',' + OneOf('c', 2) + ']',
    '[' + OneOf('c', 3) + ',' + OneOf('d', 4) + ']', 'l0 l1 l2 l3', 'l0 new l1 l2 l3');
  Assert.DoesNotContain(Got, '"a"');
  Assert.Contains(Got, '"line":2,"character":2},"end":{"line":2,"character":5}');
  Assert.Contains(Got, '"b"');
  Assert.DoesNotContain(Got, '"c"');
  Assert.Contains(Got, '"d"');
end;

procedure TDLTV315lspendMapTest.Held_SameTextSameSet;
begin
  var Shown: string:= '[' + OneOf('a', 0) + ',' + OneOf('b', 1) + ']';
  Assert.AreEqual(Shown, MeanwhileOf(Shown, '[' + OneOf('a', 0) + ']', '[' + OneOf('a', 0) + ']', 'l0 l1', 'l0 l1'));
end;

{ ---- the sessions ---- }

procedure TDLTV315lspendHeldTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FCtx:= TPxCtx.Create('v315lspend', FRec);
  FChild:= FCtx.P('FullRulesChildStub.exe');
  TDLProcess.Run(TPath.Combine(GetEnvironmentVariable('WINDIR'), 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),
    ['/nologo', '/out:' + FChild, TDLPaths.Repo('tests\autotest\fixtures\lsp\FullRulesChildStub.cs')], ExtractFileDir(FChild));
  Assert.IsTrue(TFile.Exists(FChild), 'the stub of the lint child');
  Assert.IsTrue(FCtx.Stub <> '', 'the stub of DelphiLSP');
end;

procedure TDLTV315lspendHeldTest.TearDownFixture;
begin
  FCtx.Free;
  FRec.Free;
end;

procedure TDLTV315lspendHeldTest.TearDown;
begin
  FreeAndNil(FPipe);
end;

function TDLTV315lspendHeldTest.UnitPath: string;
begin
  Result:= FCtx.P('uAct.pas');
end;

procedure TDLTV315lspendHeldTest.Start(AProxy: Boolean; ASleepMs: Integer);
begin
  FProxy:= AProxy;
  var Args: TArray<string>:= ['lsp', '--full-rules'];
  if AProxy then Args:= Args + ['--proxy', '--merge-diagnostics', '--delphi-lsp', FCtx.Stub];
  var Values: TArray<string>:= [FChild, 'slowemit', FCtx.P('answer.json'), IntToStr(ASleepMs), FCtx.P('ran.txt')];
  for var I: Integer:= 0 to High(CHILD_VARS) do SetEnvironmentVariable(PChar(CHILD_VARS[I]), PChar(Values[I]));
  try
    FPipe:= TT4fPipe.Create(TT3.Exe, Args, ExtractFileDir(UnitPath));
  finally
    for var Name: string in CHILD_VARS do SetEnvironmentVariable(PChar(Name), nil);
  end;
  FPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT)));
end;

procedure TDLTV315lspendHeldTest.Notify(const AMethod, ARest: string);
begin
  FPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, AMethod, '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(UnitPath)) + ARest + '}')));
end;

procedure TDLTV315lspendHeldTest.Edit(const AText: string);
begin
  Notify('textDocument/didChange', ',"version":2},"contentChanges":[{"text":' + TT4fRpc.JStr(AText) + '}]');
end;

{ The answer of the check is given by the file on disk when it ends; AAnswer replaces it. }
procedure TDLTV315lspendHeldTest.Save(const AText, AAnswer: string);
begin
  TFile.WriteAllText(UnitPath, AText, TEncoding.ASCII);
  TFile.WriteAllText(FCtx.P('answer.json'), if AAnswer = '' then AnswerFor(AText, UnitPath) else AAnswer, TEncoding.ASCII);
  Notify('textDocument/didSave', '}');
end;

{ The stub of DelphiLSP echoes: this comes back as its publish. }
procedure TDLTV315lspendHeldTest.ServerPublish;
begin
  FPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, PUBLISH, '{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(UnitPath)) + ',"diagnostics":[]}')));
end;

{ The next set that is published; '?' = none within the time or the end. }
function TDLTV315lspendHeldTest.Next: string;
begin
  while True do
  begin
    var Frame: TJSONObject:= FPipe.ReadFrame(WAIT_MS);
    if Frame = nil then Exit('?');
    try
      if Frame.GetValue<string>('method', '') = PUBLISH then Exit(SetOf(Frame.FindValue('params.diagnostics') as TJSONArray));
    finally
      Frame.Free;
    end;
  end;
end;

{ All sets up to the wanted one. }
function TDLTV315lspendHeldTest.ReadUntil(const AWanted: string): TArray<string>;
begin
  Result:= nil;
  repeat
    Result:= Result + [Next];
  until MatchStr(Result[High(Result)], [AWanted, '?']);
  Assert.AreEqual(AWanted, Result[High(Result)], 'shown: ' + string.Join(' | ', Result) + #13#10 + FPipe.StdErr);
end;

{ All sets until the server has ended. }
function TDLTV315lspendHeldTest.Rest: TArray<string>;
begin
  Result:= nil;
  FPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}')));
  FPipe.CloseStdIn;
  var One: string:= Next;
  while One <> '?' do
  begin
    Result:= Result + [One];
    One:= Next;
  end;
end;

{ An open unit whose full findings are shown. }
procedure TDLTV315lspendHeldTest.Open(AProxy: Boolean; ASleepMs: Integer);
begin
  TFile.WriteAllText(UnitPath, TEXT_1, TEncoding.ASCII);
  TFile.WriteAllText(FCtx.P('answer.json'), AnswerFor(TEXT_1, UnitPath), TEncoding.ASCII);
  Start(AProxy, ASleepMs);
  Notify('textDocument/didOpen', ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TEXT_1) + '}');
  if AProxy then ServerPublish;
  ReadUntil(SET_1);
end;

procedure TDLTV315lspendHeldTest.Save_KeepsTheFindings(AProxy: Boolean);
begin
  Open(AProxy, SOON_MS);
  Edit(Longer(2));
  Save(Longer(2));
  Assert.AreEqual(SET_2, Next, 'the first set after the save');
  for var One: string in Rest do Assert.AreEqual(SET_2, One, 'and later');
end;

procedure TDLTV315lspendHeldTest.Save_RepairedGoesAtOnce(AProxy: Boolean);
begin
  Open(AProxy, SOON_MS);
  var Repaired: string:= TEXT_1.Replace('$fF', '$FF');
  Edit(Repaired);
  Save(Repaired);
  Assert.AreEqual('zz-full@9', Next, 'the first set after the save');
  for var One: string in Rest do Assert.AreEqual('zz-full@9', One, 'and later');
end;

procedure TDLTV315lspendHeldTest.Save_ChangedLineGoesAtOnce(AProxy: Boolean);
begin
  Open(AProxy, SOON_MS);
  var Changed: string:= TEXT_1.Replace(FULL, FULL + ' //');
  Edit(Changed);
  Save(Changed);
  Assert.AreEqual('mixed-case-hex@8', Next, 'the first set after the save');
  ReadUntil(SET_1);
end;

procedure TDLTV315lspendHeldTest.Edit_DuringTheCheck(AProxy: Boolean);
begin
  Open(AProxy, RUN_MS);
  Save(TEXT_1.Replace(FULL, FULL + ' //'));
  Assert.AreEqual('mixed-case-hex@8', Next, 'the quick answer');
  Edit(Longer(2).Replace(FULL, FULL + ' //'));
  Assert.AreEqual(SET_2, Next, 'the answer of the check, at the lines of the newer text');
end;

procedure TDLTV315lspendHeldTest.NewerSave_EndsTheCheck(AProxy: Boolean);
begin
  Open(AProxy, RUN_MS);
  Edit(Longer(1));
  Save(Longer(1));
  Assert.AreEqual('mixed-case-hex@9 zz-full@10', Next, 'the first save');
  Edit(Longer(2));
  Save(Longer(2));
  var Sets: TArray<string>:= ReadUntil(SET_2);
  { the held findings answer at once; the running check is looked at every 200 ms, and an end of the session before that look says nothing }
  var Last: UInt64:= GetTickCount64 + WAIT_MS;
  while not FPipe.StdErr.Contains('superseded') and (GetTickCount64 < Last) do Sleep(LOOK_MS);
  for var One: string in Sets + Rest do Assert.AreEqual(SET_2, One, 'after the second save');
  Assert.Contains(FPipe.StdErr, 'superseded', 'the check of the first save was ended');
end;

procedure TDLTV315lspendHeldTest.Close_TakesAllAway(AProxy: Boolean);
begin
  Open(AProxy, RUN_MS);
  Save(TEXT_1 + #13#10);
  Sleep(SOON_MS);
  Notify('textDocument/didClose', '}');
  ReadUntil('');
  Notify('textDocument/didOpen', ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TEXT_1) + '}');
  if AProxy then ServerPublish;
  for var One: string in ReadUntil(SET_1) do Assert.IsTrue(MatchStr(One, ['', 'mixed-case-hex@8', SET_1]), One);
end;

procedure TDLTV315lspendHeldTest.Failed_LeavesTheQuickCheck(AProxy: Boolean);
begin
  Open(AProxy, SOON_MS);
  Edit(Longer(2));
  Save(Longer(2), 'this is not json');
  Assert.AreEqual(SET_2, Next, 'until it has failed');
  ReadUntil('mixed-case-hex@10 full-check-missing');
  Edit(Longer(1));
  Save(Longer(1));
  Assert.AreEqual('mixed-case-hex@9', Next, 'nothing old comes back');
  ReadUntil('mixed-case-hex@9 zz-full@10');
end;

{ `uri-extension: set` of the next publish for the form file; what comes for the unit meanwhile is added to AUnit. }
function TDLTV315lspendHeldTest.NextOfForm(var AUnit: TArray<string>): string;
begin
  while True do
  begin
    var Frame: TJSONObject:= FPipe.ReadFrame(WAIT_MS);
    if Frame = nil then Exit('?');
    try
      if Frame.GetValue<string>('method', '') <> PUBLISH then Continue;
      var One: string:= SetOf(Frame.FindValue('params.diagnostics') as TJSONArray);
      if EndsText('uAct.dfm', Frame.GetValue<string>('params.uri', '')) then Exit(One);
      AUnit:= AUnit + [One];
    finally
      Frame.Free;
    end;
  end;
end;

procedure TDLTV315lspendHeldTest.Form_HasItsOwnFindings(AProxy: Boolean);
begin
  var Form: string:= ChangeFileExt(UnitPath, '.dfm');
  TFile.WriteAllText(Form, 'object F: TF'#13#10'end'#13#10, TEncoding.ASCII);
  try
    Open(AProxy, 0);
    var OfUnit: TArray<string>:= nil;
    var OfForm: string:= AnswerFor(HEX, Form);
    Save(TEXT_1 + '// new'#13#10, AnswerFor(TEXT_1, UnitPath).Replace(']', ',') + OfForm.Substring(1));
    Assert.AreEqual(RULE_HEX + '@0', NextOfForm(OfUnit), 'the form file ' + string.Join('|', OfUnit) + FPipe.StdErr);
    Assert.DoesNotContain(string.Join('|', OfUnit), '@0', 'not in the unit');
    Notify('textDocument/didClose', '}');
    Assert.AreEqual('', NextOfForm(OfUnit), 'closed');
  finally
    TFile.Delete(Form);
  end;
end;

procedure TDLTV315lspendHeldTest.Dirty_PublishOfTheOtherServer;
begin
  Open({AProxy=}True, SOON_MS);
  Edit(Longer(2));
  ServerPublish;
  Assert.AreEqual(SET_2, Next);
  Edit(TEXT_1.Replace(FULL, '  A := 1;'));
  ServerPublish;
  Assert.AreEqual('mixed-case-hex@8', Next, 'the line of the other one was changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV315lspendMapTest);
  TDUnitX.RegisterTestFixture(TDLTV315lspendHeldTest);

end.
