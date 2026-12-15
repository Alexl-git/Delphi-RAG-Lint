unit DLT.V169fpormb.HandlerDoc;

/// <summary>Lane FPORM-B (1.69, row FP151-2, owner ruling 2026-12-14): missing-doc skips form event handlers of a
/// published section (explicit `published`, or the unlabelled section of a component class); the optional
/// handler-notes block (`// Name: note` lines right above the first visibility section after the published part)
/// feeds MCP get_symbol_doc; FileExists is NOT a taint-command-injection sanitiser.</summary>
/// <remarks>Fixtures tests\dltester\areas\v169fpormb\fixtures copied to a scratch folder, indexed into a scratch DB;
/// `lint-all --db --json` with missing-doc enabled; MCP is a scripted `serve` session. Every engine call is a spawned
/// engine. Controls: a public undocumented method, a non-handler of the published section and a Sender-shaped
/// method of a NON-component class still fire; a handler with no note gets no invented doc; a real sanitiser
/// (StrToInt) silences the taint finding. Category v169fpormb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>missing-doc published-handler exemption, handler notes, CWE-78 FileExists ruling.</summary>
  [TestFixture]
  [Category('v169fpormb')]
  TDLTV169FpormbHandlerDocTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V169FpormbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  CForm = 'fpormb_form.pas';
  CPlain = 'fpormb_plain.pas';
  CCmd = 'fpormb_cmd.pas';
  CRuleDoc = 'missing-doc';
  CRuleCmd = 'taint-command-injection';

/// <summary>Whether a finding list holds one rule at one line of one file.</summary>
/// <param name="pAll">The findings.</param>
/// <param name="pRule">Rule id.</param>
/// <param name="pFile">File name (no folder).</param>
/// <param name="pLine">1-based line.</param>
/// <returns>True when present.</returns>
function HasAt(const pAll: TArray<TTwinFind>; const pRule, pFile: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and SameText(F.FileName, pFile) and (F.Line = pLine) then
      Exit(True);
end;

/// <summary>The text of the first content item of an MCP tools/call answer.</summary>
/// <param name="pWork">Child cwd.</param>
/// <param name="pDb">Index DB.</param>
/// <param name="pTool">Tool name.</param>
/// <param name="pArgsJson">Arguments JSON.</param>
/// <returns>The text; empty when the call had no content.</returns>
function McpText(const pWork, pDb, pTool, pArgsJson: string): string;
begin
  Result:= '';
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, pWork, pDb, ['{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},' +
    '"clientInfo":{"name":"t","version":"1"}}}', '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":' + TT4fRpc.JStr(pTool) + ',"arguments":' + pArgsJson + '}}'], []);
  try
    var C: TArray<TJSONValue>:= TT4s1.Arr(R.ResultOf(1), 'content');
    if Length(C) > 0 then
      Result:= TT4s1.Str(C[0], 'text');
  finally
    R.Free;
  end;
end;

procedure TDLTV169FpormbHandlerDocTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169fpormb');
  try
    for var N: string in [CForm, 'fpormb_form.dfm', CPlain, CCmd] do
      TFile.Copy(TDLPaths.Repo('tests\dltester\areas\v169fpormb\fixtures\' + N), Fx.P(N), True);
    var Cfg: string:= Fx.P('on.json');
    Fx.Put('on.json', '{ "enabled": ["missing-doc"] }');
    var Db: string:= Fx.P('fpormb.sqlite');
    TT46.IxMust(Fx, Fx.Work, Db);
    var All: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg]);
    var Frm: string:= Fx.Text(CForm);
    var Pln: string:= Fx.Text(CPlain);
    var Cmd: string:= Fx.Text(CCmd);
    var Detail: string:= 'missing-doc lines=' + TT3.Show(TT3.LinesOf(All, CRuleDoc)) + ' n=' + IntToStr(Length(All));
    // h: published handlers are exempt (owner ruling 2026-12-14)
    FRec.Add('h1 dfm-bound handler with code (implicit published, TForm): silent', not HasAt(All, CRuleDoc, CForm, TT3.LineOfText(Frm, 'procedure btnOKClick')), Detail);
    FRec.Add('h2 dfm-bound FormCreate with code: silent', not HasAt(All, CRuleDoc, CForm, TT3.LineOfText(Frm, 'procedure FormCreate')), Detail);
    FRec.Add('h3 unbound Sender handler in the published part: silent', not HasAt(All, CRuleDoc, CForm, TT3.LineOfText(Frm, 'procedure edtNameChange')), Detail);
    FRec.Add('h4 Sender handler in an explicit published section: silent', not HasAt(All, CRuleDoc, CForm, TT3.LineOfText(Frm, 'procedure Notify')), Detail);
    // c: controls -- documented-required declarations still fire
    FRec.Add('c1 positive control: public undocumented Run fires', HasAt(All, CRuleDoc, CForm, TT3.LineOfText(Frm, 'procedure Run;')), Detail);
    FRec.Add('c2 public Sender-shaped DoWork fires (public is API)', HasAt(All, CRuleDoc, CForm, TT3.LineOfText(Frm, 'procedure DoWork')), Detail);
    FRec.Add('c3 non-handler Helper in the published part fires', HasAt(All, CRuleDoc, CForm, TT3.LineOfText(Frm, 'procedure Helper;')), Detail);
    FRec.Add('c4 Sender-shaped method of a non-component class fires', HasAt(All, CRuleDoc, CPlain, TT3.LineOfText(Pln, 'procedure OnThing')), Detail);
    // n: handler notes reach get_symbol_doc
    var NOk: string:= McpText(Fx.Work, Db, 'get_symbol_doc', '{"qname":"fpormb_form.TfrmNotes.btnOKClick"}');
    FRec.Add('n1 get_symbol_doc btnOKClick returns its handler note', NOk.Contains('closes the dialog and saves the grid') and NOk.Contains('handler-notes'), NOk);
    var NCr: string:= McpText(Fx.Work, Db, 'get_symbol_doc', '{"qname":"fpormb_form.TfrmNotes.FormCreate"}');
    FRec.Add('n2 a two-line note keeps its continuation line', NCr.Contains('loads the saved layout') and NCr.Contains('falls back to the default layout'), NCr);
    var NEd: string:= McpText(Fx.Work, Db, 'get_symbol_doc', '{"qname":"fpormb_form.TfrmNotes.edtNameChange"}');
    FRec.Add('n3 control: a handler without a note gets no doc', NEd.Contains('no doc comment'), NEd);
    // n4/n5: owner ruling 2026-12-15 -- the block may also sit right above the class's `end;`
    var NTl: string:= McpText(Fx.Work, Db, 'get_symbol_doc', '{"qname":"fpormb_form.TfrmTail.btnTailClick"}');
    FRec.Add('n4 a notes block right above the class end; is read', NTl.Contains('tail note kept above the end of the class') and NTl.Contains('handler-notes'), NTl);
    var NMd: string:= McpText(Fx.Work, Db, 'get_symbol_doc', '{"qname":"fpormb_form.TfrmTail.btnMidClick"}');
    FRec.Add('n5 control: a note line above a declaration (misplaced) is not read', NMd.Contains('no doc comment'), NMd);
    // l: the note reaches the LSP hover too (0-based position inside the name `btnOKClick`)
    var FUri: string:= 'file:///' + Fx.P(CForm).Replace('\', '/');
    var LR: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, Db, [TT4fLspReq.Note('textDocument/didOpen',
      '{"textDocument":{"uri":' + TT4fRpc.JStr(FUri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(Frm) + '}}'),
      TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(FUri, TT3.LineOfText(Frm, 'procedure btnOKClick') - 1, Length('    procedure btn')))], []);
    try
      var LH: string:= '';
      var LV: TJSONValue:= LR.ResultOf(T4F_LSP_ID_FIRST);
      if LV is TJSONObject then
        LH:= TT4s1.Str(TJSONObject(LV).GetValue('contents'), 'value');
      FRec.Add('l1 LSP hover on btnOKClick shows its handler note', LH.Contains('closes the dialog and saves the grid'), LH);
    finally
      LR.Free;
    end;
    // t: CWE-78 -- FileExists is not a sanitiser
    FRec.Add('t1 ParamStr -> FileExists guard -> CreateProcess still fires taint-command-injection',
      HasAt(All, CRuleCmd, CCmd, TT3.LineOfText(Cmd, 'CreateProcess(nil, PChar(Exe)')), 'taint lines=' + TT3.Show(TT3.LinesOf(All, CRuleCmd)));
    FRec.Add('t2 control: StrToInt-sanitised argument is silent',
      not HasAt(All, CRuleCmd, CCmd, TT3.LineOfText(Cmd, 'IntToStr(StrToInt(ParamStr(1)))')), 'taint lines=' + TT3.Show(TT3.LinesOf(All, CRuleCmd)));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV169FpormbHandlerDocTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169FpormbHandlerDocTest.V169FpormbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V169FpormbCheck', ['h1 dfm-bound handler with code (implicit published, TForm): silent',
    'h2 dfm-bound FormCreate with code: silent',
    'h3 unbound Sender handler in the published part: silent',
    'h4 Sender handler in an explicit published section: silent',
    'c1 positive control: public undocumented Run fires',
    'c2 public Sender-shaped DoWork fires (public is API)',
    'c3 non-handler Helper in the published part fires',
    'c4 Sender-shaped method of a non-component class fires',
    'n1 get_symbol_doc btnOKClick returns its handler note',
    'n2 a two-line note keeps its continuation line',
    'n3 control: a handler without a note gets no doc',
    'n4 a notes block right above the class end; is read',
    'n5 control: a note line above a declaration (misplaced) is not read',
    'l1 LSP hover on btnOKClick shows its handler note',
    't1 ParamStr -> FileExists guard -> CreateProcess still fires taint-command-injection',
    't2 control: StrToInt-sanitised argument is silent']);
  TDUnitX.RegisterTestFixture(TDLTV169FpormbHandlerDocTest);

end.
