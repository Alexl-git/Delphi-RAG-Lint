unit DLT.V311guiconv.ConvertRequest;

/// <summary>What the IDE hands over for a conversion: the tab, the unit, the books and the scope are set from the request file, and a request that cannot work is refused in words.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-convert-request.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>What the IDE hands over for a conversion: the tab, the unit, the books and the scope are set from the request file, and a request that cannot work is refused in words.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiConvertRequestTest = class(TGuiFixture)
  strict private
    FDb: string;
    procedure One(const pRequest, pForm: string);
    procedure Refusals(const pForm: string);
    function Request(const pName, pScope, pLabel, pUnit, pRules: string; const pDb: string): string;
    procedure Whole(const pRequest, pForm: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311ConvertRequestCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..27] of string = (
    'req.fixture.index', 'req.main', 'req.tab.convert.active', 'req.unit.listed', 'req.book.fix.checked', 'req.book.btn.unchecked', 'req.scope.text',
    'req.status.request', 'req.clear.enabled', 'req.convert', 'req.label1.converted', 'req.label2.untouched', 'req.btn.rules.not.run',
    'req.report.scope.line', 'req.report.note', 'req.delete.resets.scope', 'req.delete.says.scope.cleared', 'req.exit', 'req.form.run',
    'req.form.status', 'req.nofolder.refused', 'req.nofolder.usable', 'req.db.missing.refused', 'req.unindexed.tail',
    'req.form.error.success.own.status', 'req.form.error.kept.on.refusal', 'req.after.show', 'req.caps.probe');

  LINKS = '#link Caption <- Caption'#13#10'#link Left <- Left'#13#10'#link Top <- Top'#13#10;
  FIX_BOOK = '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls'#13#10 + LINKS;
  BTN_BOOK = '#convert Vcl.StdCtrls.TButton -> cxButtons.TcxButton, cxButtons'#13#10 + LINKS;
  FORM_PAS = 'unit FixUnit;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;'#13#10#13#10'type'#13#10'  TFixForm = class(TForm)'#13#10 +
    '    Label1: TLabel;'#13#10'    Label2: TLabel;'#13#10'    Btn1: TButton;'#13#10'  end;'#13#10#13#10'var'#13#10'  FixForm: TFixForm;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  FORM_DFM = 'object FixForm: TFixForm'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Fix'''#13#10'  object Label1: TLabel'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    Caption = ''one'''#13#10'  end'#13#10 +
    '  object Label2: TLabel'#13#10'    Left = 8'#13#10'    Top = 32'#13#10'    Caption = ''two'''#13#10'  end'#13#10'  object Btn1: TButton'#13#10'    Left = 8'#13#10'    Top = 56'#13#10'    Caption = ''go'''#13#10'  end'#13#10'end'#13#10;
  LOOSE_PAS = 'unit Loose;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.StdCtrls, System.Classes;'#13#10#13#10'type'#13#10'  TFixForm = class(TForm)'#13#10'    Label9: TLabel;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  LOOSE_DFM = 'object FixForm: TFixForm'#13#10'  Caption = ''Loose'''#13#10'  object Label9: TLabel'#13#10'    Caption = ''nine'''#13#10'  end'#13#10'end'#13#10;
  FROM_IDE = 'Request from the IDE: ';
  PROBE_SEC = 5;

function TV311GuiConvertRequestTest.Request(const pName, pScope, pLabel, pUnit, pRules: string; const pDb: string): string;
begin
  Result:= P(pName + '.json');
  if Planted('norequest') then Exit;
  var Rules: string:= if pRules = '' then '' else Format('"rules_folder":"%s",', [pRules]);
  var Text: string:= Format('{"schema":"convert-request/1","written":"2026-12-28T08:00:00","source":"gui-driver","ide_pid":%d,"scope":"%s","project_file":"%s",' +
    '"project_db":"%s","platform":"Win64",%s"units":[{"pas":"%s.pas","dfm":"%5:s.dfm","form_class":"TFixForm","components":[{"name":"%s","type":"TLabel"}]}]}',
    [GetCurrentProcessId, pScope, P('prj\Fix.dproj'), pDb, Rules, P('prj\' + pUnit), pLabel]);
  TFile.WriteAllText(Result, Text.Replace('\', '\\'), TEncoding.ASCII);
end;

{ Starts the editor with a request; without one when the plant says so. }
function Launch(const pBefore: TArray<string>; const pRequest: string; const pAfter: TArray<string>): TGuiEditor;
begin
  var Args: TArray<string>:= pBefore;
  if not TGuiWin.Planted('norequest') then Args:= Args + ['--convert-request', pRequest];
  Result:= TGuiEditor.Create(Args + pAfter);
  Result.Idle;
  { the request is handled after the first show }
  if not TGuiWin.Planted('norequest') then Result.WaitStatus('Request from the IDE: |refused: ', STEP_SEC);
  Result.Idle;
end;

procedure TV311GuiConvertRequestTest.One(const pRequest, pForm: string);
begin
  var Ed: TGuiEditor:= Launch([], pRequest, ['--form', pForm, '--project-db', FDb]);
  try
    if not Check('req.main', Ed.Main <> 0) then Exit;
    var Line: string:= Ed.Status;
    Check('req.tab.convert.active', Ed.TabUp('Convert'), Line);
    var Shown: Boolean:= Ed.TabUp('Convert');
    var Tab: TConvertTab:= TConvertTab.Open(Ed);
    var ClearScope: HWND:= Tab.Extra('Clear scope');
    Check('req.unit.listed', Tab.Listed = 'FixUnit.pas', Tab.Listed);
    Check('req.book.fix.checked', Tab.BookState('Fix.rules') = 1, Tab.BookState('Fix.rules').ToString);
    if Planted('allbooks') then Tab.CheckAll;
    Check('req.book.btn.unchecked', Tab.BookState('Btn.rules') = 0, Tab.BookState('Btn.rules').ToString);
    Check('req.scope.text', Line.Contains('convert 1 selected component(s) on FixUnit: Label1 (TLabel) with 1 matching book(s)'), Line);
    Check('req.status.request', Line.StartsWith(FROM_IDE), Line);
    Check('req.clear.enabled', (ClearScope <> 0) and IsWindowEnabled(ClearScope));

    if Planted('wholeunit') then
    begin
      TGuiWin.Click(ClearScope);
      Ed.Idle;
    end;
    Line:= if Shown or Planted('wholeunit') then Tab.Run else 'not started: the tab was not up';
    Ed.Idle;
    Check('req.convert', Line.StartsWith('Converted 1 of 1 unit x book pair(s)'), Line + ' ' + Ed.Forms);
    var Dfm: string:= Load(P('prj\FixUnit.dfm'));
    Check('req.label1.converted', Dfm.Contains('object Label1: TStaticText'), Flat(Dfm));
    Check('req.label2.untouched', Dfm.Contains('object Label2: TLabel'), Flat(Dfm));
    var Reports: TArray<string>:= TDirectory.GetFiles(P('rules'), 'convert-run-*.txt');
    var Report: string:= if Reports = nil then '' else Load(Reports[High(Reports)]);
    Check('req.btn.rules.not.run', (Report <> '') and not Report.Contains('Btn.rules'), Flat(Report));
    Check('req.report.scope.line', Matches(Report, '^Scope\t1 selected component\(s\)') = 1, Flat(Report));
    Check('req.report.note', Match(Report, 'converted 1 of 1 --only name\(s\)'), Flat(Report));

    { another list of units ends the scope: it could name a unit that is not there any more }
    var Before: Boolean:= IsWindowEnabled(ClearScope);
    if not Planted('nodelete') then Tab.DeleteFirst;
    Check('req.delete.resets.scope', Before and (Tab.Listed = '') and not IsWindowEnabled(ClearScope), Format('before=%s list=%s', [BoolToStr(Before, True), Tab.Listed]));
    Check('req.delete.says.scope.cleared', Ed.Status.Contains('Scope cleared -- the whole unit will be converted.'), Ed.Status);
    if Planted('dirty') then
    begin
      Ed.Menu('File|New');
      TGuiWin.ChooseCombo(TGuiWin.First(TGuiWin.Find(Ed.Main, 'TComboBox')), 1);
    end;
    if not Planted('stay') then Ed.Menu('File|Exit');
    Check('req.exit', Ed.Ended(ABSENT_SEC * 10), Ed.Forms);
  finally
    Ed.Free;
  end;
end;

{ Starts the editor and answers with its status line. }
function StatusOf(const pBefore: TArray<string>; const pRequest: string; const pAfter: TArray<string>): string;
begin
  var Ed: TGuiEditor:= Launch(pBefore, pRequest, pAfter);
  try
    Result:= Ed.Status + (if Ed.TabUp('Convert') then ' (tab Convert)' else ' (another tab)');
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiConvertRequestTest.Whole(const pRequest, pForm: string);
begin
  var Ed: TGuiEditor:= Launch([], pRequest, ['--form', pForm, '--project-db', FDb]);
  try
    var Line: string:= Ed.Status;
    if Ed.TabUp('Convert') then
    begin
      var Tab: TConvertTab:= TConvertTab.Open(Ed);
      Tab.Run;
    end;
    Ed.Idle;
    Check('req.form.run', Load(P('prj\FixUnit.dfm')).Contains('object Label2: TStaticText'), Ed.Status);
    Check('req.form.status', Line.StartsWith(FROM_IDE + 'convert all TLabel instances on FixUnit (1 found) with 1 matching book(s)'), Line);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiConvertRequestTest.Refusals(const pForm: string);
begin
  var NoFolder: string:= Request('nofolder', 'selected', 'Label1', 'FixUnit', '', FDb);
  var Ed: TGuiEditor:= Launch([], NoFolder, ['--form', pForm, '--project-db', FDb]);
  try
    Check('req.nofolder.refused', Match(Ed.Status, '^\[!\] Convert request.*refused: No book in <no rules folder.*converts TLabel') and not Ed.TabUp('Convert'), Ed.Status);
    var Invoked: Boolean:= Ed.Menu('Conversion|Convert...');
    Ed.Idle;
    Check('req.nofolder.usable', Invoked and Ed.TabUp('Convert'), Ed.Status);
  finally
    Ed.Free;
  end;

  var NoDb: string:= P('prj\_D-RAG\Nope.sqlite');
  var Line: string:= StatusOf([], Request('nodb', 'selected', 'Label1', 'FixUnit', P('rules'), NoDb), ['--form', pForm]);
  Check('req.db.missing.refused', Line.StartsWith('[!] Convert request') and Line.Contains(Format('refused: the project index %s does not exist -- index the project first', [NoDb])), Line);

  Line:= StatusOf([], Request('loose', 'selected', 'Label9', 'Loose', P('rules'), FDb), ['--form', pForm, '--project-db', FDb]);
  Check('req.unindexed.tail', Line.StartsWith('[!] ' + FROM_IDE + 'convert 1 selected component(s) on Loose: Label9 (TLabel)') and
    Line.Contains(Format('Also: %s is not in the project index -- Convert will refuse.', [P('prj\Loose.pas')])), Line);

  { a form that does not exist beside a request: a request that works has its own line, a refused one keeps both facts }
  var Again: string:= Request('again', 'selected', 'Label1', 'FixUnit', P('rules'), FDb);
  var Bogus: string:= P('prj\Bogus.pas');
  Line:= StatusOf([], Again, ['--form', Bogus, '--project-db', FDb]);
  Check('req.form.error.success.own.status', Line.StartsWith(FROM_IDE) and not Line.Contains('--form'), Line);
  Line:= StatusOf([], NoFolder, ['--form', Bogus, '--project-db', FDb]);
  Check('req.form.error.kept.on.refusal', Match(Line, '^\[!\] --form ".*Bogus\.pas" does not exist\. Convert request.*refused:'), Line);

  { a book first: the request is handled after the book was loaded }
  Line:= StatusOf([P('rules\Fix.rules')], Again, ['--project-db', FDb]);
  Check('req.after.show', Line.Contains(FROM_IDE) and Line.EndsWith('(tab Convert)'), Line);
end;

procedure TV311GuiConvertRequestTest.Drive;
begin
  var Dir: string:= P('prj');
  Put('prj\Loose.pas', LOOSE_PAS);
  Put('prj\Loose.dfm', LOOSE_DFM);
  FDb:= TGuiStage.Project(Dir, FORM_PAS, FORM_DFM);
  Check('req.fixture.index', TFile.Exists(FDb));
  Put('rules\Fix.rules', FIX_BOOK);
  Put('rules\Btn.rules', BTN_BOOK);
  var Form: string:= P('prj\FixUnit.pas');
  One(Request('selected', 'selected', 'Label1', 'FixUnit', P('rules'), FDb), Form);
  { the first label is converted now; the original goes back so that the later requests find a label }
  if Planted('wholeunit') then Exit;
  Whole(Request('form', 'form', 'Label2', 'FixUnit', P('rules'), FDb), Form);
  Put('prj\FixUnit.pas', FORM_PAS);
  Put('prj\FixUnit.dfm', FORM_DFM);
  TGuiStage.Reindex(Dir);
  Refusals(Form);

  { what the plugin asks first: written at once, without any window }
  var Caps: string:= P('caps.json');
  var Probe: TGuiEditor:= TGuiEditor.Create([if Planted('window') then '--no-such-option' else '--write-capabilities', Caps]);
  try
    Check('req.caps.probe', (Probe.Main = 0) and Probe.Ended(PROBE_SEC) and TFile.Exists(Caps) and Load(Caps).Contains('"convert_request":1'), Probe.Forms);
  finally
    Probe.Free;
  end;
end;

procedure TV311GuiConvertRequestTest.V311ConvertRequestCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311ConvertRequestCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiConvertRequestTest);

end.