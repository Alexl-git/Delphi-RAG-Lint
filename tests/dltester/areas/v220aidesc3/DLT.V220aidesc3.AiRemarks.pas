unit DLT.V220aidesc3.AiRemarks;

/// <summary>Spec test 5a (owner Q6) and the remarks part of test 7: AI lines written into a DocInsight block by
/// `document --qname X --describe-in-remarks &lt;bundle&gt;` survive every later autodoc run (`document --apply`), and
/// `document --strip` and the doc-drift check leave them alone.</summary>
/// <remarks>The description comes from a real `describe --bundle` run against a loopback stub endpoint (TStubEndpoint, no
/// model, no internet); the engine child reads settings.json from a scratch APPDATA. Positive controls: AI lines in the
/// engine-owned form (inside the managed fence, or a marked &lt;summary&gt;) ARE rewritten by autodoc, and the drift probe
/// does report a stale facts block. Category v220aidesc3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>AI lines in DocInsight: the writer, and their survival across autodoc, strip and drift.</summary>
  [TestFixture]
  [Category('v220aidesc3')]
  TDLV220AiRemarksTest = class
  strict private
    FFx: TT4e7Fx;
    FOldAppData: string;
    procedure WriteSettings(const pUrl: string; pEnabled: Boolean);
    procedure MakeBundle(const pName, pTarget, pOther: string);
    function Describe(const pName, pAnswer: string): string;
    function Doc: string;
    function Index: string;
    function WriteRemarks(const pQName, pBundle: string; pApply: Boolean): TC4Res;
    function UnitText: string;
  public
    /// <summary>Scratch APPDATA (settings off until a test writes them).</summary>
    [Setup] procedure Setup;
    /// <summary>Restores APPDATA and drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>5a: written AI lines are byte-identical after two `document --apply` runs (the file does not change at
    /// all), after a run that follows an unrelated hand-comment change plus a code change (the facts block DOES
    /// regenerate), after `document --strip`, and doc-drift reports nothing on the declaration.</summary>
    [Test] procedure AiLinesSurviveAutodoc;
    /// <summary>Positive control of 5a: the same AI line in the engine-owned forms (inside the managed fence; a
    /// &lt;summary&gt; wearing the marker) does NOT survive one `document --apply`, so the survival check can fail.</summary>
    [Test] procedure EngineOwnedAiLinesAreRewritten;
    /// <summary>Positive control of the drift probe: a hand-edited facts block is reported as doc-drift.</summary>
    [Test] procedure DriftProbeSeesAStaleFactsBlock;
    /// <summary>Test 7 (remarks): every AI line carries the label with the model, date and facts hash of the bundle's own
    /// label; the managed facts block is byte-identical with and without the AI lines.</summary>
    [Test] procedure LabelOnEveryLineAndFactsBlockUnchanged;
    /// <summary>A second write replaces the AI block in place: one block, the new text, every other line unchanged.</summary>
    [Test] procedure RewriteReplacesOnlyTheAiBlock;
    /// <summary>Refusals: layer off (exit 2 naming aiDescribe), bundle without a description (2), bundle about another
    /// symbol (2), combined with --unit (2), a declaration with no DocInsight block (1); a run without --apply writes
    /// nothing.</summary>
    [Test] procedure WriterRefusalsAndDryRun;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DLT.V220aidesc2.Endpoint;

const
  APPDATA_ENV = 'APPDATA';
  UNIT_FILE = 'uAiKeep.pas';
  BAR = 'uAiKeep.TFoo.Bar';
  BAZ = 'uAiKeep.TFoo.Baz';
  BAR_DECL = 'function Bar(';
  ANSWER_1 = 'uAiKeep.TFoo.Bar calls uAiKeep.TFoo.Baz [n1]. It adds nothing else.';
  ANSWER_2 = 'uAiKeep.TFoo.Bar depends on uAiKeep.TFoo.Baz [n1].';
  TAG_OPEN = '<ai-description>';
  TAG_CLOSE = '</ai-description>';
  FENCE_BEGIN = '<!-- drag-lint:auto BEGIN -->';
  FENCE_END = '<!-- drag-lint:auto END -->';
  AI_LINE = 'AI-written (stub-model, 2026-12-21, facts 0123456789ab): Bar returns Baz of A [n1].';
  EXIT_SETUP = 2;
  EXIT_FAILED = 1;
  HTTP_OK = 200;
  DOC_PREFIX = '///';
  SHA12 = 12;
  MIN_BLOCK_LINES = 4; // open tag, two sentences, close tag

  FIXTURE =
    'unit uAiKeep;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TFoo = class'#13#10'  public'#13#10 +
    '    /// <summary>Hand summary of Bar.</summary>'#13#10 +
    '    function Bar(A: Integer): Integer;'#13#10 +
    '    function Baz(A: Integer): Integer;'#13#10 +
    '  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'function TFoo.Bar(A: Integer): Integer;'#13#10'begin'#13#10'  Result := Baz(A);'#13#10'end;'#13#10#13#10 +
    'function TFoo.Baz(A: Integer): Integer;'#13#10'begin'#13#10'  Result := A + 1;'#13#10'end;'#13#10#13#10'end.'#13#10;

/// <summary>The contiguous /// lines directly above the first line that starts (after blanks) with pDecl.</summary>
function BlockAbove(const pText, pDecl: string): TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= pText.Split([#13#10]);
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].TrimLeft.StartsWith(pDecl) then
    begin
      var J: Integer:= I - 1;
      while (J >= 0) and LLines[J].TrimLeft.StartsWith('///') do
      begin
        Result:= [LLines[J]] + Result;
        Dec(J);
      end;
      Exit;
    end;
end;

/// <summary>The lines of the block above pDecl from the first line whose body is pOpen through the next line whose body is
/// pClose, CRLF-joined; '' when there is none.</summary>
function Span(const pText, pDecl, pOpen, pClose: string): string;
begin
  Result:= '';
  var LIn:= False;
  for var L in BlockAbove(pText, pDecl) do
  begin
    var LBody:= L.TrimLeft.Substring(Length(DOC_PREFIX)).Trim;
    if LBody = pOpen then LIn:= True;
    if LIn then Result:= Result + (if Result = '' then '' else #13#10) + L;  // dl:ok concat-in-loop@8b3a -- REVIEWED 2026-12-21 LZ22-7: test helper joins a handful of fixture strings, quadratic cost is irrelevant
    if LIn and (LBody = pClose) then Exit;
  end;
  if LIn then Result:= '';
end;

function AiBlock(const pText: string): string;
begin
  Result:= Span(pText, BAR_DECL, TAG_OPEN, TAG_CLOSE);
end;

function FactsFence(const pText: string): string;
begin
  Result:= Span(pText, BAR_DECL, FENCE_BEGIN, FENCE_END);
end;

/// <summary>Whether lint output holds a finding of the doc-drift family (doc-drift, doc-engine-refresh).</summary>
function HasDrift(const pOut: string): Boolean;
begin
  Result:= pOut.Contains('] doc-drift:') or pOut.Contains('] doc-engine-refresh:');
end;

{ TDLV220AiRemarksTest }

procedure TDLV220AiRemarksTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v220aidesc3');
  FOldAppData:= GetEnvironmentVariable(APPDATA_ENV);
  SetEnvironmentVariable(PChar(APPDATA_ENV), PChar(FFx.P('appdata')));
  Assert.IsTrue(ForceDirectories(FFx.P('appdata\drag-lint')), 'scratch APPDATA');
  FFx.Put(UNIT_FILE, FIXTURE);
end;

procedure TDLV220AiRemarksTest.TearDown;
begin
  SetEnvironmentVariable(PChar(APPDATA_ENV), if FOldAppData = '' then nil else PChar(FOldAppData));
  FFx.Free;
end;

procedure TDLV220AiRemarksTest.WriteSettings(const pUrl: string; pEnabled: Boolean);
begin
  FFx.Put('appdata\drag-lint\settings.json', '{"aiDescribe": {"enabled": ' + LowerCase(BoolToStr(pEnabled, True)) +
    ', "model": "stub-model", "endpoint": "' + pUrl + '", "timeoutSec": 20}}');
end;

procedure TDLV220AiRemarksTest.MakeBundle(const pName, pTarget, pOther: string);
begin
  Assert.IsTrue(ForceDirectories(FFx.P(pName)), 'bundle folder');
  FFx.Put(pName + '\facts.json', '{'#10'  "schema": "dl-chart-facts/1",'#10'  "question": "what-calls",'#10 +
    '  "target": {"id": "n0", "qname": "' + pTarget + '"},'#10 +
    '  "counts": {"nodes": 2, "edges": 1, "shown": 2, "hidden": 0},'#10'  "nodes": ['#10 +
    '    {"id": "n0", "qname": "' + pTarget + '", "kind": "method", "unit": "uAiKeep", "file": "uAiKeep.pas", "line": 9, "hop": 0},'#10 +
    '    {"id": "n1", "qname": "' + pOther + '", "kind": "method", "unit": "uAiKeep", "file": "uAiKeep.pas", "line": 10, "hop": 1}'#10 +
    '  ],'#10'  "edges": ['#10'    {"from": "n0", "to": "n1", "kind": "calls", "grade": "resolved"}'#10'  ],'#10 +
    '  "notes": [],'#10'  "refusal": null'#10'}'#10);
  FFx.Put(pName + '\index.html', '<html><body>chart</body></html>');
  FFx.Put(pName + '\meta.json', '{'#13#10'  "question": "what-calls"'#13#10'}'#13#10);
end;

/// <summary>A bundle about Bar described through the stub; returns the bundle folder.</summary>
function TDLV220AiRemarksTest.Describe(const pName, pAnswer: string): string;
begin
  Result:= FFx.P(pName);
  MakeBundle(pName, BAR, BAZ);
  var Stub:= TStubEndpoint.Create(pAnswer, HTTP_OK);
  try
    WriteSettings(Stub.Url, True);
    var R: TC4Res:= FFx.Run(['describe', '--bundle', Result]);
    Assert.AreEqual(0, R.Code, 'describe: ' + R.Out);
    Assert.AreEqual(1, Stub.Hits, 'the stub was asked once');
  finally
    Stub.Free;
  end;
end;

function TDLV220AiRemarksTest.Index: string;
begin
  var R: TC4Res:= FFx.Run(['index', FFx.Work, '--db', FFx.Db]);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
  Result:= R.Out;
end;

/// <summary>index + `document --unit --apply --no-backup`; returns the document output.</summary>
function TDLV220AiRemarksTest.Doc: string;
begin
  Index;
  var R: TC4Res:= FFx.Run(['document', '--unit', FFx.P(UNIT_FILE), '--db', FFx.Db, '--apply', '--no-backup']);
  Assert.AreEqual(0, R.Code, 'document --apply: ' + R.Out);
  Result:= R.Out;
end;

function TDLV220AiRemarksTest.WriteRemarks(const pQName, pBundle: string; pApply: Boolean): TC4Res;
begin
  Index;
  if pApply then
    Result:= FFx.Run(['document', '--qname', pQName, '--db', FFx.Db, '--describe-in-remarks', pBundle, '--apply', '--no-backup'])
  else
    Result:= FFx.Run(['document', '--qname', pQName, '--db', FFx.Db, '--describe-in-remarks', pBundle]);
end;

function TDLV220AiRemarksTest.UnitText: string;
begin
  Result:= FFx.Text(UNIT_FILE);
end;

procedure TDLV220AiRemarksTest.AiLinesSurviveAutodoc;
begin
  Doc;
  var LBundle:= Describe('b1', ANSWER_1);
  var R:= WriteRemarks(BAR, LBundle, True);
  Assert.AreEqual(0, R.Code, '--describe-in-remarks: ' + R.Out);
  var LAi:= AiBlock(UnitText);
  Assert.IsTrue(LAi.Contains('AI-written (stub-model, ') and LAi.Contains('It adds nothing else.'),
    'the AI block was written: ' + UnitText);
  Assert.AreNotEqual('', FactsFence(UnitText), 'fixture: Bar has a facts block');

  for var N: Integer:= 1 to 2 do
  begin
    var LBefore:= UnitText;
    Doc;
    Assert.AreEqual(LBefore, UnitText, Format('document --apply run %d changes nothing in a file with AI lines', [N]));
    Assert.AreEqual(LAi, AiBlock(UnitText), Format('AI lines byte-identical after run %d', [N]));
  end;

  FFx.Put(UNIT_FILE, UnitText.Replace('Hand summary of Bar.', 'Hand summary of Bar, edited by hand.')
    .Replace('  Result := Baz(A);', '  Result := Baz(A) + Length(IntToStr(A));')
    .Replace('implementation'#13#10, 'implementation'#13#10#13#10'uses System.SysUtils;'#13#10));
  Doc;
  Assert.AreEqual(LAi, AiBlock(UnitText), 'AI lines byte-identical after a comment + code change');
  Assert.IsTrue(FactsFence(UnitText).Contains('IntToStr'), 'the facts block DID regenerate: ' + FactsFence(UnitText));

  var S: TC4Res:= FFx.Run(['document', '--unit', FFx.P(UNIT_FILE), '--strip', '--apply', '--no-backup']);
  Assert.AreEqual(0, S.Code, 'strip: ' + S.Out);
  Assert.AreEqual('', FactsFence(UnitText), 'strip removed the facts block');
  Assert.AreEqual(LAi, AiBlock(UnitText), 'document --strip leaves the AI lines');

  Doc;
  Assert.AreEqual(LAi, AiBlock(UnitText), 'AI lines byte-identical after re-documenting a stripped unit');
  Index;
  var LLint: TC4Res:= FFx.Run(['lint', FFx.P(UNIT_FILE), '--db', FFx.Db, '--project-rules']);
  Assert.IsFalse(HasDrift(LLint.Out), 'the drift check reports nothing on the AI lines: ' + LLint.Out);
end;

procedure TDLV220AiRemarksTest.EngineOwnedAiLinesAreRewritten;
begin
  Doc;
  var LText:= UnitText;
  var LFenced:= LText.Replace('    /// ' + FENCE_BEGIN + #13#10, '    /// ' + FENCE_BEGIN + #13#10 + '    /// <para>' + AI_LINE + '</para>'#13#10);
  Assert.AreNotEqual(LText, LFenced, 'fixture: the AI line went inside the fence');
  FFx.Put(UNIT_FILE, LFenced);
  Doc;
  Assert.IsFalse(UnitText.Contains(AI_LINE), 'an AI line inside the managed fence is wiped by autodoc: ' + UnitText);

  var LMarked:= UnitText.Replace('/// <summary>Hand summary of Bar.</summary>', '/// <summary><!-- drag-lint:auto -->' + AI_LINE + '</summary>');
  Assert.AreNotEqual(UnitText, LMarked, 'fixture: the AI line went into a marked summary');
  FFx.Put(UNIT_FILE, LMarked);
  var LLine:= '    /// <summary><!-- drag-lint:auto -->' + AI_LINE + '</summary>';
  Doc;
  Assert.IsFalse(UnitText.Contains(LLine), 'a marked AI summary line is rewritten by autodoc: ' + UnitText);
end;

procedure TDLV220AiRemarksTest.DriftProbeSeesAStaleFactsBlock;
begin
  Doc;
  var LStale:= UnitText.Replace('<para>Calls: uAiKeep.TFoo.Baz</para>', '<para>Calls: uAiKeep.TFoo.Gone</para>');
  Assert.AreNotEqual(UnitText, LStale, 'fixture: the facts block was edited');
  FFx.Put(UNIT_FILE, LStale);
  Index;
  var LLint: TC4Res:= FFx.Run(['lint', FFx.P(UNIT_FILE), '--db', FFx.Db, '--project-rules']);
  Assert.IsTrue(HasDrift(LLint.Out), 'the drift probe reports a stale facts block: ' + LLint.Out);
end;

procedure TDLV220AiRemarksTest.LabelOnEveryLineAndFactsBlockUnchanged;
begin
  Doc;
  var LFactsOff:= FactsFence(UnitText);
  var LBundle:= Describe('b1', ANSWER_1);
  var LLabel:= TFile.ReadAllLines(TPath.Combine(LBundle, 'description.ai.md'))[0];
  var LSha:= LLabel.Substring(LLabel.IndexOf(', facts ') + Length(', facts '), SHA12);
  var LDate:= FormatDateTime('yyyy-mm-dd', Now);
  Assert.IsTrue(LLabel.Contains(LDate + ', facts ' + LSha), 'fixture: the bundle label holds date and hash: ' + LLabel);
  var R:= WriteRemarks(BAR, LBundle, True);
  Assert.AreEqual(0, R.Code, R.Out);
  var LLines:= AiBlock(UnitText).Split([#13#10]);
  Assert.IsTrue(Length(LLines) >= MIN_BLOCK_LINES, 'open tag, two sentences, close tag: ' + AiBlock(UnitText));
  for var I: Integer:= 1 to High(LLines) - 1 do
    Assert.IsTrue(LLines[I].StartsWith('    /// AI-written (stub-model, ' + LDate + ', facts ' + LSha + '): '),
      'labelled: ' + LLines[I]);
  Doc;
  Assert.AreEqual(LFactsOff, FactsFence(UnitText), 'the facts block is byte-identical with the feature on and off');
end;

procedure TDLV220AiRemarksTest.RewriteReplacesOnlyTheAiBlock;
begin
  Doc;
  var R:= WriteRemarks(BAR, Describe('b1', ANSWER_1), True);
  Assert.AreEqual(0, R.Code, R.Out);
  var LFirst:= UnitText;
  var LOld:= AiBlock(LFirst);
  R:= WriteRemarks(BAR, Describe('b2', ANSWER_2), True);
  Assert.AreEqual(0, R.Code, R.Out);
  var LNew:= AiBlock(UnitText);
  Assert.IsTrue(LNew.Contains('depends on') and not LNew.Contains('adds nothing'), 'the new text replaced the old: ' + LNew);
  Assert.AreEqual(LFirst.Replace(LOld, LNew), UnitText, 'only the AI block changed');
  Assert.AreEqual<Integer>(1, Length(UnitText.Split([TAG_OPEN])) - 1, 'one AI block');
end;

procedure TDLV220AiRemarksTest.WriterRefusalsAndDryRun;
begin
  // a declaration with no DocInsight block yet (Baz, before any document run)
  MakeBundle('bz', BAZ, BAR);
  var Stub:= TStubEndpoint.Create('uAiKeep.TFoo.Baz is used by uAiKeep.TFoo.Bar [n1].', HTTP_OK);
  try
    WriteSettings(Stub.Url, True);
    Assert.AreEqual(0, FFx.Run(['describe', '--bundle', FFx.P('bz')]).Code, 'describe bz');
  finally
    Stub.Free;
  end;
  var LBefore:= UnitText;
  var R:= WriteRemarks(BAZ, FFx.P('bz'), True);
  Assert.AreEqual(EXIT_FAILED, R.Code, 'no doc block: ' + R.Out);
  Assert.IsTrue(R.Out.Contains('document --qname'), 'says how to document it first: ' + R.Out);
  Assert.AreEqual(LBefore, UnitText, 'nothing written');

  Doc;
  var LBundle:= Describe('b1', ANSWER_1);
  LBefore:= UnitText;
  R:= WriteRemarks(BAR, LBundle, False);
  Assert.AreEqual(0, R.Code, 'dry run: ' + R.Out);
  Assert.IsTrue(R.Out.Contains('--apply') and R.Out.Contains('AI-written ('), 'dry run shows the lines: ' + R.Out);
  Assert.AreEqual(LBefore, UnitText, 'a dry run writes nothing');

  R:= WriteRemarks(BAZ, LBundle, True);
  Assert.AreEqual(EXIT_SETUP, R.Code, 'bundle about another symbol: ' + R.Out);
  Assert.IsTrue(R.Out.Contains(BAR), 'names the bundle target: ' + R.Out);

  MakeBundle('empty', BAR, BAZ);
  R:= WriteRemarks(BAR, FFx.P('empty'), True);
  Assert.AreEqual(EXIT_SETUP, R.Code, 'no description in the bundle: ' + R.Out);
  Assert.IsTrue(R.Out.Contains('description.ai.md'), 'names the missing file: ' + R.Out);

  R:= FFx.Run(['document', '--unit', FFx.P(UNIT_FILE), '--db', FFx.Db, '--describe-in-remarks', LBundle]);
  Assert.AreEqual(EXIT_SETUP, R.Code, 'with --unit: ' + R.Out);

  WriteSettings('http://127.0.0.1:1/v1', False);
  R:= WriteRemarks(BAR, LBundle, True);
  Assert.AreEqual(EXIT_SETUP, R.Code, 'layer off: ' + R.Out);
  Assert.IsTrue(R.Out.Contains('aiDescribe'), 'names the setting: ' + R.Out);
  Assert.AreEqual(LBefore, UnitText, 'no refusal wrote anything');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220AiRemarksTest);

end.
