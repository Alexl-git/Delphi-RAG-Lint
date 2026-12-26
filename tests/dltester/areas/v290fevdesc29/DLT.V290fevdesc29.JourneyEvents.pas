unit DLT.V290fevdesc29.JourneyEvents;

/// <summary>2.9 lane FEVDESC29: facts.json of `ask field-journey` lists the events of the field with side, source and callees, and
/// the opt-in description layer may use them.</summary>
/// <remarks>Spec: docs\wiki\ask-field-journey.md. The sample is an invented table DEMO_ORDER; SECRETMARK marks its strings and
/// comments. No test calls a model: the transport is a fake that counts its calls. The charts need Graphviz dot (DLT.DotExe);
/// without it these tests report SKIP. Category v290fevdesc29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.V220aidesc2.Describe,
  DRagLint.Charts.AskVerb;

type
  /// <summary>The question on a small project with a field repository.</summary>
  [TestFixture]
  [Category('v290fevdesc29')]
  TDLV290FevDesc29Test = class
  strict private
    FDir, FDot, FOldDot: string;
    FFake: TFakeTransport;
    FKeepFake: IInterface;
    FOutput: string;
    function PathOf(const pName: string): string;
    procedure Put(const pName, pText: string);
    procedure Change(const pName, pOld, pNew: string);
    procedure Engine(const pArgs: TArray<string>);
    procedure Index;
    procedure ReadForm;
    function Bundle: string;
    function Facts: string;
    class function EventLines(const pFacts: string): string;
    procedure UseAnswer(const pAnswer: string);
    function Ask(pEnabled, pDescribe, pDryRun: Boolean): Integer;
  public
    /// <summary>The form, its project, an index and a repository with the events of the form.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the environment and drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A1: the three events of the field and the dataset event that touches it, each with side, source, callees and the
    /// node of its handler; events of other fields are not there.</summary>
    [Test] procedure A1_EventsWithSides;
    /// <summary>A2: a side set by hand is the side of the facts, with source set.</summary>
    [Test] procedure A2_SideSetByHand;
    /// <summary>A3: a project without a repository has the events of its forms, with the sides of the rule.</summary>
    [Test] procedure A3_NoRepository;
    /// <summary>A4: an event the form no longer has rests on the node of the column; its callees are those of the stored code.</summary>
    [Test] procedure A4_StoredOnly;
    /// <summary>A5: an event the repository does not have yet is there with the side of the rule.</summary>
    [Test] procedure A5_FormOnly;
    /// <summary>A6: a damaged or missing repository does not stop the question; a note says that the sides are those of the rule.</summary>
    [Test]
    [TestCase('damaged', 'damaged')]
    [TestCase('missing', 'missing')]
    procedure A6_NoReadableRepository(const pCase: string);
    /// <summary>A7: no string, comment or absolute path of the project is in the facts, also when a call stands behind an expression.</summary>
    [Test] procedure A7_NoSourceText;
    /// <summary>A8: two runs write the same bytes.</summary>
    [Test] procedure A8_SameBytes;
    /// <summary>A9: a dataset over two tables has its own side, not that of the table.</summary>
    [Test] procedure A9_DatasetOverTwoTables;
    /// <summary>A10: a field without events has an empty list; another question has no list.</summary>
    [Test] procedure A10_NoEvents;
    /// <summary>A11: a node that the byte cap dropped is not named by an event.</summary>
    [Test] procedure A11_DroppedNodes;
    /// <summary>B1: without --describe, and with it while the layer is off, nothing is sent and no paragraph is written.</summary>
    [Test] procedure B1_OffSendsNothing;
    /// <summary>B2: on, one request with the events and one labelled paragraph.</summary>
    [Test] procedure B2_OnOneParagraph;
    /// <summary>B3: an answer that names an event the facts do not have, or an event without a citation, is rejected.</summary>
    [Test]
    [TestCase('unknown event', 'OnExit checks the value [n0].|OnExit', '|')]
    [TestCase('unknown dataset event', 'The value is checked in BeforeDelete [n0].|BeforeDelete', '|')]
    [TestCase('no citation', 'The dataset is Query1 [n0]. OnValidate runs on both sides.|uncited', '|')]
    procedure B3_Rejected(const pAnswer, pReason: string);
    /// <summary>B4: a dry run prints the events that would be sent and sends nothing.</summary>
    [Test] procedure B4_DryRun;
    /// <summary>B5: facts without an event list are validated as before.</summary>
    [Test] procedure B5_OtherFacts;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DRagLint.Ai.Credentials,
  DRagLint.Ai.Describe,
  DLT.DotExe,
  DLT.WorkDir;

const
  DOT_ENV = 'DRAGLINT_DOT';
  FIELD = 'DEMO_ORDER.QTY';
  LABEL_START = 'AI-written description';
  SMALL_CAP = 1200;
  FORM_DFM = 'object OrderForm: TOrderForm'#13#10'  object Query1: TFDQuery'#13#10'    BeforePost = Query1BeforePost'#13#10 +
    '    OnNewRecord = Query1NewRecord'#13#10'    SQL.Strings = ('#13#10'      ''SELECT ID, QTY, CODE FROM DEMO_ORDER'')'#13#10 +
    '    object Query1ID: TIntegerField'#13#10'      FieldName = ''ID'''#13#10'    end'#13#10 +
    '    object Query1QTY: TIntegerField'#13#10'      FieldName = ''QTY'''#13#10'      OnChange = Query1QTYChange'#13#10 +
    '      OnGetText = Query1QTYGetText'#13#10'      OnValidate = Query1QTYValidate'#13#10'    end'#13#10 +
    '    object Query1CODE: TStringField'#13#10'      FieldName = ''CODE'''#13#10'      OnValidate = Query1CODEValidate'#13#10'    end'#13#10 +
    '  end'#13#10'end'#13#10;
  FORM_PAS = 'unit OrderForm;'#13#10#13#10'interface'#13#10#13#10 +
    'uses'#13#10'  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client, Vcl.Forms;'#13#10#13#10 +
    'type'#13#10'  TOrderForm = class(TForm)'#13#10'    Query1: TFDQuery;'#13#10'    Query1ID: TIntegerField;'#13#10 +
    '    Query1QTY: TIntegerField;'#13#10'    Query1CODE: TStringField;'#13#10 +
    '    procedure Query1BeforePost(DataSet: TDataSet);'#13#10'    procedure Query1NewRecord(DataSet: TDataSet);'#13#10 +
    '    procedure Query1QTYChange(Sender: TField);'#13#10 +
    '    procedure Query1QTYGetText(Sender: TField; var Text: string; DisplayText: Boolean);'#13#10 +
    '    procedure Query1QTYValidate(Sender: TField);'#13#10'    procedure Query1CODEValidate(Sender: TField);'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10 +
    'procedure CheckStock(pQty: Integer);'#13#10'begin'#13#10'  if pQty > 9 then'#13#10'    raise Exception.Create(''SECRETMARK stock'');'#13#10'end;'#13#10#13#10 +
    'procedure TOrderForm.Query1BeforePost(DataSet: TDataSet);'#13#10'begin'#13#10'  if Query1QTY.AsInteger > 100 then'#13#10 +
    '    CheckStock(Query1QTY.AsInteger);'#13#10'end;'#13#10#13#10 +
    'procedure TOrderForm.Query1NewRecord(DataSet: TDataSet);'#13#10'begin'#13#10'  Query1CODE.AsString := ''NEW'';'#13#10'end;'#13#10#13#10 +
    'procedure TOrderForm.Query1QTYChange(Sender: TField);'#13#10'begin'#13#10'  Query1CODE.Clear;'#13#10'end;'#13#10#13#10 +
    'procedure TOrderForm.Query1QTYGetText(Sender: TField; var Text: string; DisplayText: Boolean);'#13#10'begin'#13#10 +
    '  Text := Format(''%d SECRETMARK'', [Query1QTY.AsInteger]);'#13#10'end;'#13#10#13#10 +
    'procedure TOrderForm.Query1QTYValidate(Sender: TField);'#13#10'begin'#13#10'  // SECRETMARK comment'#13#10 +
    '  CheckStock(Query1QTY.AsInteger);'#13#10'  if Query1QTY.AsInteger < 0 then'#13#10 +
    '    raise Exception.Create(''SECRETMARK negative'');'#13#10'end;'#13#10#13#10 +
    'procedure TOrderForm.Query1CODEValidate(Sender: TField);'#13#10'begin'#13#10'  Abort;'#13#10'end;'#13#10#13#10'end.'#13#10;
  PROJECT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Demo.dpr</MainSource>' +
    '</PropertyGroup><ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>' +
    '<DCCReference Include="OrderForm.pas"/></ItemGroup></Project>';
  CONFIG = '_D-RAG\drag-lint-project.json';
  GET_TEXT = '{"event": "OnGetText", "of": "DEMO_ORDER.QTY", "scope": "Field", "side": "client", "source": "derived", "calls": ["Format"], "nodes": ["n3"]}';
  VALIDATE = '{"event": "OnValidate", "of": "DEMO_ORDER.QTY", "scope": "Field", "side": "both", "source": "derived", "calls": ["CheckStock", "Exception.Create"], "nodes": ["n4"]}';
  CHANGED = '{"event": "OnChange", "of": "DEMO_ORDER.QTY", "scope": "Field", "side": "both", "source": "derived", "calls": ["Clear"], "nodes": ["n2"]}';
  BEFORE_POST = '{"event": "BeforePost", "of": "DEMO_ORDER", "scope": "Dataset", "side": "both", "source": "derived", "calls": ["CheckStock"], "nodes": ["n5"]}';
  { without a repository: order of the form, the code of the form itself (it names the component), and the dataset by its own name }
  FORM_CHANGED = '{"event": "OnChange", "of": "DEMO_ORDER.QTY", "scope": "Field", "side": "both", "source": "derived", "calls": ["Query1CODE.Clear"], "nodes": ["n2"]}';
  FORM_BEFORE_POST = '{"event": "BeforePost", "of": "@OrderForm.Query1", "scope": "Dataset", "side": "both", "source": "derived", "calls": ["CheckStock"], "nodes": ["n5"]}';

{ ---- helpers ---- }

function TDLV290FevDesc29Test.PathOf(const pName: string): string;
begin
  Result := TPath.Combine(FDir, pName);
end;

procedure TDLV290FevDesc29Test.Put(const pName, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(PathOf(pName)));
  TFile.WriteAllBytes(PathOf(pName), TEncoding.ANSI.GetBytes(pText));
end;

{ Fails when pOld is not there: a fixture change that does nothing would prove nothing. }
procedure TDLV290FevDesc29Test.Change(const pName, pOld, pNew: string);
var
  VText: string;
begin
  VText := TFile.ReadAllText(PathOf(pName), TEncoding.ANSI);
  Assert.Contains(VText, pOld);
  Put(pName, VText.Replace(pOld, pNew));
end;

procedure TDLV290FevDesc29Test.Engine(const pArgs: TArray<string>);
var
  VRun: TDLRunResult;
begin
  VRun := TDLEngine.Run(pArgs, FDir);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  FOutput := VRun.StdOut;
end;

procedure TDLV290FevDesc29Test.Index;
begin
  Engine(['index', '--project', PathOf('Demo.dproj'), '--db', PathOf('_D-RAG\Demo.sqlite'), '--rebuild', '--library-db', 'none']);
end;

procedure TDLV290FevDesc29Test.ReadForm;
begin
  Engine(['repo', 'read-dfm', '--repo', PathOf('demo.dlrepo'), '--dfm', PathOf('OrderForm.dfm'), '--direction', 'dfm-to-repo', '--apply']);
end;

procedure TDLV290FevDesc29Test.Setup;
begin
  FDir := TDLWorkDir.New('fevdesc29');
  FDot := DotExe;
  FOldDot := GetEnvironmentVariable(DOT_ENV);
  if FDot = '' then
    Assert.Pass(DotSkipReason);
  SetEnvironmentVariable(PChar(DOT_ENV), PChar(FDot));
  Put('OrderForm.dfm', FORM_DFM);
  Put('OrderForm.pas', FORM_PAS);
  Put('Demo.dpr', 'program Demo;'#13#10'uses OrderForm in ''OrderForm.pas'';'#13#10'begin'#13#10'end.'#13#10);
  Put('Demo.dproj', PROJECT);
  Put(CONFIG, '{"fieldRepository": "demo.dlrepo"}');
  Engine(['repo', 'init', '--repo', PathOf('demo.dlrepo')]);
  ReadForm;
  Index;
end;

procedure TDLV290FevDesc29Test.TearDown;
begin
  FKeepFake := nil;
  SetEnvironmentVariable(PChar(DOT_ENV), if FOldDot = '' then nil else PChar(FOldDot));
  TDLWorkDir.Drop(FDir);
end;

function TDLV290FevDesc29Test.Bundle: string;
begin
  Result := PathOf('out\field-journey-DEMO_ORDER_QTY');
end;

{ The packet of the engine, on DEMO_ORDER.QTY. }
function TDLV290FevDesc29Test.Facts: string;
begin
  Engine(['ask', 'field-journey', '--target', FIELD, '--db', PathOf('_D-RAG\Demo.sqlite'), '--plain', '--out-root', PathOf('out')]);
  Result := TFile.ReadAllText(TPath.Combine(Bundle, 'facts.json'), TEncoding.ASCII);
end;

{ The rows of "events", one per line, without the comma; '(none)' when the packet has no such list. }
class function TDLV290FevDesc29Test.EventLines(const pFacts: string): string;
const
  LIST_START = '  "events": ['#10;
var
  VAt: Integer;
  VLine: string;
  VRows: TArray<string>;
begin
  VAt := pFacts.IndexOf(LIST_START);
  if VAt < 0 then
    Exit('(none)');
  VRows := nil;
  for VLine in pFacts.Substring(VAt + Length(LIST_START)).Split([#10]) do
  begin
    if VLine = '  ],' then
      Break;
    VRows := VRows + [VLine.Trim.TrimRight([','])];
  end;
  Result := string.Join(#10, VRows);
end;

procedure TDLV290FevDesc29Test.UseAnswer(const pAnswer: string);
var
  VTransport: IAiTransport;
begin
  FFake := TFakeTransport.Create(pAnswer);
  VTransport := FFake;
  FKeepFake := VTransport;
end;

{ `ask` in this process, with the fake transport, an empty credential store and a settings file of its own. }
function TDLV290FevDesc29Test.Ask(pEnabled, pDescribe, pDryRun: Boolean): Integer;
var
  VArgs: TAskVerbArgs;
  VLines: TArray<string>;
  VWriter: TAskWriter;
begin
  Put('settings.json', '{"aiDescribe": {"enabled": ' + (if pEnabled then 'true' else 'false') + ', "model": "fake-model"}}');
  AiSettingsCacheReset;
  VArgs := Default(TAskVerbArgs);
  VArgs.Question := 'field-journey';
  VArgs.Target := FIELD;
  VArgs.DbPath := PathOf('_D-RAG\Demo.sqlite');
  VArgs.OutRoot := PathOf('out');
  VArgs.SettingsPath := PathOf('settings.json');
  VArgs.AllowStale := True;
  VArgs.Plain := True;
  VArgs.Describe := pDescribe;
  VArgs.DescribeDryRun := pDryRun;
  VArgs.DescribeTransport := FKeepFake as IAiTransport;
  VArgs.DescribeStore := TAiMemoryCredentialStore.Create;
  VLines := nil;
  VWriter :=
    procedure(const pLine: string)
    begin
      VLines := VLines + [pLine];
    end;
  Result := RunAsk(VArgs, nil, VWriter, VWriter);
  FOutput := string.Join(#10, VLines);
  AiSettingsCacheReset;
end;

{ ---- A: the facts ---- }

procedure TDLV290FevDesc29Test.A1_EventsWithSides;
var
  VFacts: string;
  VRoot: TJSONValue;
begin
  VFacts := Facts;
  Assert.AreEqual(string.Join(#10, [GET_TEXT, VALIDATE, CHANGED, BEFORE_POST]), EventLines(VFacts), VFacts);
  Assert.Contains(VFacts, '{"id": "n4", "qname": "Query1QTYValidate"');
  Assert.Contains(VFacts, '{"id": "n5", "qname": "Query1BeforePost"');
  VRoot := TJSONObject.ParseJSONValue(VFacts);
  try
    Assert.IsNotNull(VRoot, 'facts.json is JSON');
    Assert.AreEqual<Integer>(0, VRoot.GetValue<TJSONArray>('notes').Count);
  finally
    VRoot.Free;
  end;
end;

procedure TDLV290FevDesc29Test.A2_SideSetByHand;
begin
  Engine(['repo', 'event-side', '--repo', PathOf('demo.dlrepo'), '--set', FIELD + '.OnGetText=server']);
  Engine(['repo', 'event-side', '--repo', PathOf('demo.dlrepo'), '--set', 'DEMO_ORDER.BeforePost=client']);
  Assert.AreEqual(string.Join(#10, [GET_TEXT.Replace('"client", "source": "derived"', '"server", "source": "set"'), VALIDATE, CHANGED,
    BEFORE_POST.Replace('"both", "source": "derived"', '"client", "source": "set"')]), EventLines(Facts));
end;

procedure TDLV290FevDesc29Test.A3_NoRepository;
var
  VFacts: string;
begin
  TFile.Delete(PathOf(CONFIG));
  VFacts := Facts;
  Assert.AreEqual(string.Join(#10, [FORM_BEFORE_POST, FORM_CHANGED, GET_TEXT, VALIDATE]), EventLines(VFacts), VFacts);
  Assert.Contains(VFacts, '"notes": []');
end;

procedure TDLV290FevDesc29Test.A4_StoredOnly;
var
  VFacts: string;
begin
  Change('OrderForm.dfm', '      OnValidate = Query1QTYValidate'#13#10, '');
  Index;
  VFacts := Facts;
  Assert.Contains(VFacts, '{"id": "n6", "qname": "col"');
  Assert.Contains(EventLines(VFacts), VALIDATE.Replace('n4', 'n6'));
end;

procedure TDLV290FevDesc29Test.A5_FormOnly;
begin
  Change('OrderForm.dfm', '      OnGetText = Query1QTYGetText'#13#10, '      OnGetText = Query1QTYGetText'#13#10'      OnSetText = Query1QTYSetText'#13#10);
  Change('OrderForm.pas', '    procedure Query1QTYValidate(Sender: TField);'#13#10,
    '    procedure Query1QTYSetText(Sender: TField; const Text: string);'#13#10'    procedure Query1QTYValidate(Sender: TField);'#13#10);
  Change('OrderForm.pas', 'procedure TOrderForm.Query1CODEValidate(Sender: TField);'#13#10,
    'procedure TOrderForm.Query1QTYSetText(Sender: TField; const Text: string);'#13#10'begin'#13#10'  Query1QTY.AsInteger := StrToInt(Text);'#13#10'end;'#13#10#13#10 +
    'procedure TOrderForm.Query1CODEValidate(Sender: TField);'#13#10);
  Index;
  Assert.Contains(EventLines(Facts), '{"event": "OnSetText", "of": "DEMO_ORDER.QTY", "scope": "Field", "side": "client", "source": "derived", "calls": ["StrToInt"], "nodes": ["n5"]}');
end;

procedure TDLV290FevDesc29Test.A6_NoReadableRepository(const pCase: string);
var
  VFacts: string;
begin
  TFile.Delete(PathOf('demo.dlrepo'));
  if pCase = 'damaged' then
    Put('demo.dlrepo', 'this is no repository');
  VFacts := Facts;
  Assert.AreEqual(string.Join(#10, [FORM_BEFORE_POST, FORM_CHANGED, GET_TEXT, VALIDATE]), EventLines(VFacts), VFacts);
  Assert.Contains(VFacts, '"notes": ["the field repository could not be read: the events are those of the forms, with the sides of the rule"]');
end;

procedure TDLV290FevDesc29Test.A7_NoSourceText;
var
  VFacts, VSource: string;
begin
  Change('OrderForm.pas', '  // SECRETMARK comment'#13#10, '  // SECRETMARK comment'#13#10'  FindComponent(''SECRETMARK'').Free;'#13#10);
  ReadForm;
  Index;
  for VSource in ['repository', 'form'] do
  begin
    if VSource = 'form' then
      TFile.Delete(PathOf(CONFIG));
    VFacts := Facts;
    Assert.Contains(EventLines(VFacts), '"Free"'); // the call is named, the expression in front of it is not
    Assert.IsFalse(VFacts.Contains('SECRETMARK'), VFacts);
    Assert.IsFalse(VFacts.Contains('AsInteger'), VFacts);
    Assert.IsFalse(VFacts.Contains(':\') or VFacts.Contains('\\'), VFacts);
  end;
  Assert.IsTrue(TFile.ReadAllText(PathOf('OrderForm.pas'), TEncoding.ANSI).Contains('SECRETMARK'), 'control: the source has the mark');
end;

procedure TDLV290FevDesc29Test.A8_SameBytes;
var
  VFirst: string;
begin
  VFirst := Facts;
  Assert.Contains(VFirst, '"events"');
  Assert.AreEqual(VFirst, Facts);
end;

procedure TDLV290FevDesc29Test.A9_DatasetOverTwoTables;
begin
  Change('OrderForm.dfm', 'SELECT ID, QTY, CODE FROM DEMO_ORDER', 'SELECT O.ID, O.QTY, S.CODE FROM DEMO_ORDER O, DEMO_STOCK S WHERE S.ID = O.ID');
  ReadForm; // adds the event of the dataset itself; the one of DEMO_ORDER from Setup stays
  Engine(['repo', 'event-side', '--repo', PathOf('demo.dlrepo'), '--set', '@OrderForm.Query1.BeforePost=client']);
  Index;
  Assert.Contains(EventLines(Facts), FORM_BEFORE_POST.Replace('"both", "source": "derived"', '"client", "source": "set"'));
end;

procedure TDLV290FevDesc29Test.A10_NoEvents;
var
  VPath: string;
begin
  Change('OrderForm.dfm', '    BeforePost = Query1BeforePost'#13#10, '');
  Index;
  Engine(['ask', 'field-journey', '--target', 'DEMO_ORDER.ID', '--db', PathOf('_D-RAG\Demo.sqlite'), '--plain', '--out-root', PathOf('out')]);
  VPath := PathOf('out\field-journey-DEMO_ORDER_ID\facts.json');
  Assert.Contains(TFile.ReadAllText(VPath, TEncoding.ASCII), '  "events": ['#10'  ],'#10);
  Engine(['ask', 'who-calls', '--target', 'OrderForm.CheckStock', '--db', PathOf('_D-RAG\Demo.sqlite'), '--plain', '--out-root', PathOf('out2')]);
  for VPath in TDirectory.GetFiles(PathOf('out2'), 'facts.json', TSearchOption.soAllDirectories) do
    Assert.AreEqual('(none)', EventLines(TFile.ReadAllText(VPath, TEncoding.ASCII)));
end;

procedure TDLV290FevDesc29Test.A11_DroppedNodes;
var
  VFacts: string;
  VRoot, VEvent, VNode: TJSONValue;
  VArgs: TAskVerbArgs;
  VQuiet: TAskWriter;
begin
  VFacts := '';
  VArgs := Default(TAskVerbArgs);
  VArgs.Question := 'field-journey';
  VArgs.Target := FIELD;
  VArgs.DbPath := PathOf('_D-RAG\Demo.sqlite');
  VArgs.OutRoot := PathOf('small');
  VArgs.FactsMaxBytes := SMALL_CAP;
  VArgs.AllowStale := True;
  VQuiet :=
    procedure(const pLine: string)
    begin
      VFacts := VFacts + pLine;
    end;
  Assert.AreEqual<Integer>(0, RunAsk(VArgs, nil, VQuiet, VQuiet), VFacts);
  VFacts := TFile.ReadAllText(PathOf('small\field-journey-DEMO_ORDER_QTY\facts.json'), TEncoding.ASCII);
  Assert.Contains(VFacts, 'more node(s) not listed');
  VRoot := TJSONObject.ParseJSONValue(VFacts);
  try
    Assert.AreEqual<Integer>(4, VRoot.GetValue<TJSONArray>('events').Count, VFacts);
    for VEvent in VRoot.GetValue<TJSONArray>('events') do
      for VNode in VEvent.GetValue<TJSONArray>('nodes') do
        Assert.Contains(VFacts, '{"id": "' + VNode.Value + '", "qname"');
  finally
    VRoot.Free;
  end;
end;

{ ---- B: the description layer ---- }

procedure TDLV290FevDesc29Test.B1_OffSendsNothing;
begin
  UseAnswer('OnValidate checks the value [n4].');
  Assert.AreEqual<Integer>(0, Ask(False, False, False), FOutput);
  Assert.IsFalse(FOutput.Contains('AI-written'), FOutput);
  Assert.AreEqual<Integer>(0, Ask(True, False, False), FOutput); // on in the settings, but not asked for
  Assert.IsFalse(FOutput.Contains('AI-written'), FOutput);
  Assert.AreEqual<Integer>(AI_EXIT_SETUP, Ask(False, True, False), FOutput);
  Assert.AreEqual<Integer>(0, FFake.Calls, 'nothing is sent while the layer is off');
  Assert.IsFalse(TFile.Exists(TPath.Combine(Bundle, AI_DESCRIPTION_MD)));
  Assert.IsFalse(TFile.ReadAllText(TPath.Combine(Bundle, 'index.html'), TEncoding.UTF8).Contains('AI-written'));
  Assert.Contains(EventLines(TFile.ReadAllText(TPath.Combine(Bundle, 'facts.json'), TEncoding.ASCII)), VALIDATE);
end;

procedure TDLV290FevDesc29Test.B2_OnOneParagraph;
const
  ANSWER = 'OnValidate runs on both sides and calls CheckStock [n4]. OnGetText runs in the client [n3].';
var
  VText: string;
begin
  UseAnswer(ANSWER);
  Assert.AreEqual<Integer>(0, Ask(True, True, False), FOutput);
  Assert.AreEqual<Integer>(1, FFake.Calls);
  Assert.Contains(FFake.Last.Body, '\"event\": \"OnValidate\"');
  Assert.IsFalse(FFake.Last.Body.Contains('SECRETMARK'), 'no source text is sent');
  VText := TFile.ReadAllText(TPath.Combine(Bundle, AI_DESCRIPTION_MD), TEncoding.ASCII);
  Assert.StartsWith(LABEL_START, VText);
  Assert.Contains(VText, ANSWER);
  Assert.AreEqual<Integer>(1, Length(FOutput.Split([LABEL_START])) - 1, FOutput);
end;

procedure TDLV290FevDesc29Test.B3_Rejected(const pAnswer, pReason: string);
begin
  UseAnswer(pAnswer);
  Assert.AreEqual<Integer>(AI_EXIT_FAILED, Ask(True, True, False), FOutput);
  Assert.AreEqual<Integer>(1, FFake.Calls);
  Assert.Contains(FOutput, 'the answer was rejected, nothing was written');
  Assert.Contains(FOutput, pReason);
  Assert.IsFalse(TFile.Exists(TPath.Combine(Bundle, AI_DESCRIPTION_MD)));
end;

procedure TDLV290FevDesc29Test.B4_DryRun;
begin
  UseAnswer('');
  Assert.AreEqual<Integer>(0, Ask(False, False, True), FOutput);
  Assert.AreEqual<Integer>(0, FFake.Calls);
  Assert.Contains(FOutput, 'the events of a field with their sides and callees');
  Assert.Contains(FOutput, VALIDATE.Replace('"', '\"'));
  Assert.IsFalse(TFile.Exists(TPath.Combine(Bundle, AI_DESCRIPTION_MD)));
end;

procedure TDLV290FevDesc29Test.B5_OtherFacts;
const
  PACKET = '{"schema": "dl-chart-facts/2", %s"nodes": [{"id": "n0", "qname": "A.Leaf"}]}';
  EVENTS = '"events": [{"event": "OnValidate"}], ';
var
  VCheck: TAiValidation;
begin
  VCheck := ValidateDescription('A.Leaf serves OnExit [n0].', Format(PACKET, ['']));
  Assert.IsTrue(VCheck.Ok, VCheck.Reason);
  Assert.IsFalse(ValidateDescription('A.Leaf serves OnExit [n0].', Format(PACKET, [EVENTS])).Ok, 'control: with an event list');
  VCheck := ValidateDescription('A.Leaf serves OnValidate [n0]. On the whole, afterwards nothing else is shown.', Format(PACKET, [EVENTS]));
  Assert.IsTrue(VCheck.Ok, VCheck.Reason);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290FevDesc29Test);

end.