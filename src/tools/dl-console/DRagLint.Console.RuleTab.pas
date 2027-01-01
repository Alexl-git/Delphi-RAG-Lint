unit DRagLint.Console.RuleTab;

/// <summary>The "Own rules" tab of the DL Console: write a query on the index, try it, and save it as a lint rule.</summary>
/// <remarks>Main thread only. Every question goes to the engine through Ask of the window; the tab itself decides nothing about a
/// query. A try writes the draft into a folder of its own below the temp folder. Every child has a component name, so the GUI
/// tests find it (--test-names).</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  DRagLint.Console.RuleDraft;

type
  /// <summary>Asks the engine; the handler gets the exit code and the output on the main thread.</summary>
  TDLAskEngine = reference to procedure(const pArgs: string; const pOnAnswer: TProc<Integer, string>);

  /// <summary>The panel that fills the tab sheet.</summary>
  TDLRuleTab = class(TPanel)  // dl:ok god-class@2cf1 -- REVIEWED 2026-12-25 QRULE29-B: one tab; its fields are its controls, its calls build and fill them
  strict private
    FAsk: TDLAskEngine;
    FEngine: string;
    FDb: string;
    FDraftFolder: string;
    FSaved: string;       { the file this window has saved last: only that one is overwritten }
    FTry: Integer;        { counts the tries; an old answer is dropped }
    FOpenWrites: Integer; { questions that save or allow a rule and have no answer yet }
    FRows: TArray<TDLRuleRow>;
    FId: TEdit;
    FTitle: TEdit;
    FSeverity: TComboBox;
    FMessage: TEdit;
    FOn: TCheckBox;
    FTryButton: TButton;
    FSaveButton: TButton;
    FState: TStaticText;
    FAllowBar: TPanel;
    FAllowText: TStaticText;
    FSchema: TTreeView;
    FSql: TMemo;
    FList: TListView;
    procedure BuildFields;
    procedure BuildAllowBar;
    procedure BuildWork;
    function AddEdit(pParent: TWinControl; const pName, pLabel, pText: string; pLeft, pTop, pWidth: Integer): TEdit;
    procedure PlaceLabel(pParent: TWinControl; const pText: string; pLeft, pTop: Integer);
    function Draft: TDLRuleDraft;
    procedure Check(const pOnWorks: TProc<TDLRuleDraft>);
    procedure Save(pDraft: TDLRuleDraft);
    procedure ShowAnswer(const pAnswer: TDLRuleAnswer);
    procedure ShowSchema(const pTables: TArray<TDLSchemaTable>);
    procedure ShowRules(const pRules: TDLProjectRules);
    procedure AskRules(const pMore, pOnlyFile: string);
    procedure SetButtons(pBusy: Boolean);
    procedure TryClick(pSender: TObject);
    procedure SaveClick(pSender: TObject);
    procedure AllowClick(pSender: TObject);
    procedure SchemaDblClick(pSender: TObject);
    procedure RowDblClick(pSender: TObject);
  public
    /// <summary>Builds the tab.</summary>
    /// <param name="pParent">Where the tab sits (it also owns the tab); it must be in a window.</param>
    /// <param name="pAsk">Asks the engine.</param>
    constructor CreateIn(pParent: TWinControl; const pAsk: TDLAskEngine);
    /// <summary>Removes the drafts.</summary>
    destructor Destroy; override;
    /// <summary>Tells the tab which index the rules ask, and reads its tables.</summary>
    /// <param name="pEngine">Full path of drag-lint.exe; '' = none found.</param>
    /// <param name="pDb">The project bar's database; '' = none.</param>
    procedure Configure(const pEngine, pDb: string);
    /// <summary>A rule is being saved or allowed, and the engine has not answered yet.</summary>
    /// <returns>True until the last answer came; a window that closes waits for it.</returns>
    function IsWriting: Boolean;
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Console.Model,
  DRagLint.Console.OpenAt,
  DRagLint.Core.DirWalk,
  DRagLint.Core.JsonFile,
  DRagLint.UI.Theme;

const
  GAP = 8;
  ROW_H = 24;
  LABEL_H = 16;
  FIELDS_H = 152;
  FIRST_ROW = GAP + LABEL_H;
  SECOND_LABEL = FIRST_ROW + ROW_H + GAP;
  SECOND_ROW = SECOND_LABEL + LABEL_H;
  THIRD_ROW = SECOND_ROW + ROW_H + GAP;
  ID_W = 220;
  TITLE_X = GAP + ID_W + GAP;
  TITLE_W = 420;
  SEVERITY_X = TITLE_X + TITLE_W + GAP;
  SEVERITY_W = 110;
  MESSAGE_W = ID_W + GAP + TITLE_W;
  BTN_W = 120;
  STATE_X = GAP + 2 * (BTN_W + GAP);
  STATE_H = 40;
  ALLOW_H = 44;
  ALLOW_W = 150;
  SCHEMA_W = 240;
  LIST_H = 170;
  FILE_W = 380;
  LINE_W = 60;
  MESSAGE_COL_W = 420;
  SEVERITIES: array[0..3] of string = ('hint', 'info', 'warning', 'error');
  DEFAULT_SEVERITY = 2;
  FIRST_SQL = 'SELECT f.path AS file, s.start_line AS line, s.name AS symbol'#13#10'FROM symbols s JOIN files f ON f.id = s.file_id'#13#10
    + 'WHERE s.kind = ''class'' AND s.name LIKE ''TBad%''';

constructor TDLRuleTab.CreateIn(pParent: TWinControl; const pAsk: TDLAskEngine);
begin
  inherited Create(pParent);
  FAsk := pAsk;
  Parent := pParent;
  Name := 'pnlRules';
  BevelOuter := bvNone;
  Caption := '';
  BuildFields;
  BuildAllowBar;
  BuildWork;
  SetButtons(False);
end;

function TDLRuleTab.IsWriting: Boolean;
begin
  Result := FOpenWrites > 0;
end;

destructor TDLRuleTab.Destroy;
begin
  { a draft an engine still reads stays in the temp folder: both calls answer False then, and closing the window goes on }
  if FDraftFolder <> '' then
  begin
    for var DraftFile: string in TDirectory.GetFiles(FDraftFolder) do
      System.SysUtils.DeleteFile(DraftFile);
    RemoveDir(FDraftFolder);  // dl:ok ignored-must-use-result@cb21 -- REVIEWED 2026-12-25 QRULE29-B: a draft still being read stays in the temp folder; nobody is left to tell
  end;
  inherited;
end;

procedure TDLRuleTab.PlaceLabel(pParent: TWinControl; const pText: string; pLeft, pTop: Integer);
begin
  var Text: TLabel := TLabel.Create(Self);
  Text.Parent := pParent;
  Text.Caption := pText;
  Text.Left := ScaleValue(pLeft);
  Text.Top := ScaleValue(pTop);
end;

function TDLRuleTab.AddEdit(pParent: TWinControl; const pName, pLabel, pText: string; pLeft, pTop, pWidth: Integer): TEdit;
begin
  PlaceLabel(pParent, pLabel, pLeft, pTop - LABEL_H);
  Result := TEdit.Create(Self);
  Result.Name := pName;
  Result.Parent := pParent;
  Result.Text := pText;
  Result.SetBounds(ScaleValue(pLeft), ScaleValue(pTop), ScaleValue(pWidth), ScaleValue(ROW_H));
end;

procedure TDLRuleTab.BuildFields;
begin
  var Bar: TPanel := TPanel.Create(Self);
  Bar.Name := 'pnlRuleFields';
  Bar.Parent := Self;
  Bar.Caption := '';
  Bar.BevelOuter := bvNone;
  Bar.Align := alTop;
  Bar.Height := ScaleValue(FIELDS_H);
  FId := AddEdit(Bar, 'edtRuleId', 'Id (a-z, 0-9, -)', 'own-new-rule', GAP, FIRST_ROW, ID_W);
  FTitle := AddEdit(Bar, 'edtRuleTitle', 'Title: what the rule reports', '', TITLE_X, FIRST_ROW, TITLE_W);
  PlaceLabel(Bar, 'Severity', SEVERITY_X, GAP);
  FSeverity := TComboBox.Create(Self);
  FSeverity.Name := 'cbxRuleSeverity';
  FSeverity.Parent := Bar;
  FSeverity.Style := csDropDownList;
  for var Severity: string in SEVERITIES do
    FSeverity.Items.Add(Severity);
  FSeverity.ItemIndex := DEFAULT_SEVERITY;
  FSeverity.SetBounds(ScaleValue(SEVERITY_X), ScaleValue(FIRST_ROW), ScaleValue(SEVERITY_W), ScaleValue(ROW_H));
  FMessage := AddEdit(Bar, 'edtRuleMessage', 'Message; {symbol} or another column in braces stands for its value (empty = the title)', '',
    GAP, SECOND_ROW, MESSAGE_W);
  FOn := TCheckBox.Create(Self);
  FOn.Name := 'chkRuleOn';
  FOn.Parent := Bar;
  FOn.Caption := 'The rule is on';
  FOn.Checked := True;
  FOn.SetBounds(ScaleValue(SEVERITY_X), ScaleValue(SECOND_ROW), ScaleValue(BTN_W), ScaleValue(ROW_H));
  FTryButton := TButton.Create(Self);
  FTryButton.Name := 'btnRuleTry';
  FTryButton.Parent := Bar;
  FTryButton.Caption := 'Try';
  FTryButton.OnClick := TryClick;
  FTryButton.SetBounds(ScaleValue(GAP), ScaleValue(THIRD_ROW), ScaleValue(BTN_W), ScaleValue(ROW_H));
  FSaveButton := TButton.Create(Self);
  FSaveButton.Name := 'btnRuleSave';
  FSaveButton.Parent := Bar;
  FSaveButton.Caption := 'Save as rule';
  FSaveButton.OnClick := SaveClick;
  FSaveButton.SetBounds(ScaleValue(GAP + BTN_W + GAP), ScaleValue(THIRD_ROW), ScaleValue(BTN_W), ScaleValue(ROW_H));
  FState := TStaticText.Create(Self);
  FState.Name := 'lblRuleState';
  FState.Parent := Bar;
  FState.AutoSize := False;
  FState.ShowAccelChar := False;
  FState.Caption := '';
  FState.SetBounds(ScaleValue(STATE_X), ScaleValue(THIRD_ROW), Bar.ClientWidth - ScaleValue(STATE_X + GAP), ScaleValue(STATE_H));
  FState.Anchors := [akLeft, akTop, akRight];
end;

procedure TDLRuleTab.BuildAllowBar;
begin
  FAllowBar := TPanel.Create(Self);
  FAllowBar.Name := 'pnlRuleAllow';
  FAllowBar.Parent := Self;
  FAllowBar.Caption := '';
  FAllowBar.BevelOuter := bvNone;
  FAllowBar.Top := ScaleValue(FIELDS_H);
  FAllowBar.Align := alTop;
  FAllowBar.Height := ScaleValue(ALLOW_H);
  var Allow: TButton := TButton.Create(Self);
  Allow.Name := 'btnRuleAllow';
  Allow.Parent := FAllowBar;
  Allow.Caption := 'Allow these rules';
  Allow.OnClick := AllowClick;
  Allow.SetBounds(ScaleValue(GAP), 0, ScaleValue(ALLOW_W), ScaleValue(ROW_H));
  FAllowText := TStaticText.Create(Self);
  FAllowText.Name := 'lblRuleAllow';
  FAllowText.Parent := FAllowBar;
  FAllowText.AutoSize := False;
  FAllowText.ShowAccelChar := False;
  FAllowText.Caption := '';
  FAllowText.SetBounds(ScaleValue(GAP + ALLOW_W + GAP), 0, FAllowBar.ClientWidth - ScaleValue(GAP + ALLOW_W + GAP + GAP), ScaleValue(STATE_H));
  FAllowText.Anchors := [akLeft, akTop, akRight];
  FAllowBar.Visible := False;
end;

procedure TDLRuleTab.BuildWork;
begin
  FSchema := TTreeView.Create(Self);
  FSchema.Name := 'trvRuleSchema';
  FSchema.Parent := Self;
  FSchema.Align := alLeft;
  FSchema.Width := ScaleValue(SCHEMA_W);
  FSchema.ReadOnly := True;
  FSchema.HideSelection := False;
  FSchema.ShowHint := True;
  FSchema.Hint := 'The tables of the index. A double click puts the name into the query.';
  FSchema.OnDblClick := SchemaDblClick;
  var Beside: TSplitter := TSplitter.Create(Self);
  Beside.Name := 'splRuleSchema';
  Beside.Parent := Self;
  Beside.Left := FSchema.Width;
  Beside.Align := alLeft;
  FList := TListView.Create(Self);
  FList.Name := 'lvwRuleRows';
  FList.Parent := Self;
  FList.Align := alBottom;
  FList.Height := ScaleValue(LIST_H);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.OnDblClick := RowDblClick;
  var Titles: TArray<string> := ['File', 'Line', 'Message'];
  var Widths: TArray<Integer> := [FILE_W, LINE_W, MESSAGE_COL_W];
  for var I: Integer := 0 to High(Titles) do
  begin
    var Column: TListColumn := FList.Columns.Add;
    Column.Caption := Titles[I];
    Column.Width := ScaleValue(Widths[I]);
  end;
  var Above: TSplitter := TSplitter.Create(Self);
  Above.Name := 'splRuleRows';
  Above.Parent := Self;
  Above.Top := FList.Top - 1;
  Above.Align := alBottom;
  FSql := TMemo.Create(Self);
  FSql.Name := 'memRuleSql';
  FSql.Parent := Self;
  FSql.Align := alClient;
  FSql.ScrollBars := ssBoth;
  FSql.WordWrap := False;
  FSql.WantTabs := False;
  FSql.Text := FIRST_SQL;
  TDLTheme.ApplyCodeFont(FSql.Font, FSql.CurrentPPI);
end;

procedure TDLRuleTab.SetButtons(pBusy: Boolean);
begin
  var CanAsk: Boolean := not pBusy and (FEngine <> '') and TFile.Exists(FDb);
  FTryButton.Enabled := CanAsk;
  FSaveButton.Enabled := CanAsk and (RulesFolderOf(FDb) <> '');
end;

procedure TDLRuleTab.Configure(const pEngine, pDb: string);
begin
  var Db: string := pDb.Trim;
  if (FEngine = pEngine) and SameText(FDb, Db) then
    Exit;
  FEngine := pEngine;
  FDb := Db;
  Inc(FTry);
  FSaved := '';
  FSchema.Items.Clear;
  ShowAnswer(Default(TDLRuleAnswer));
  ShowRules(Default(TDLProjectRules));
  SetButtons(False);
  if not FTryButton.Enabled then
  begin
    FState.Caption := 'Open a project with an index first.';
    Exit;
  end;
  if not FSaveButton.Enabled then
    FState.Caption := 'A rule can be tried here, not saved: this index lies in no _D-RAG folder.';
  FAsk('schema --db ' + QuoteArg(Db) + ' --json',
    procedure(pExit: Integer; pText: string)
    begin
      if SameText(FDb, Db) then
        ShowSchema(SchemaTablesOf(pText));
    end);
  AskRules(' --dry-run', '');
end;

procedure TDLRuleTab.ShowSchema(const pTables: TArray<TDLSchemaTable>);
begin
  FSchema.Items.BeginUpdate;
  try
    FSchema.Items.Clear;
    for var Table: TDLSchemaTable in pTables do
    begin
      var Node: TTreeNode := FSchema.Items.Add(nil, Table.Name);
      for var Column: string in Table.Columns do
        FSchema.Items.AddChild(Node, Column);
    end;
  finally
    FSchema.Items.EndUpdate;
  end;
end;

{ Asks for the rules of the project; without --dry-run that also allows them, or with pOnlyFile the rule in that file. }
procedure TDLRuleTab.AskRules(const pMore, pOnlyFile: string);
begin
  var Folder: string := RulesFolderOf(FDb);
  if (Folder = '') or not TDirectory.Exists(Folder) then
    Exit;
  var Allows: Integer := Ord(pMore = '');
  FAsk('rule-allow ' + QuoteArg(if pOnlyFile <> '' then pOnlyFile else Folder) + pMore + ' --json',
    procedure(pExit: Integer; pText: string)
    begin
      Dec(FOpenWrites, Allows);
      if SameText(Folder, RulesFolderOf(FDb)) then
        ShowRules(ProjectRulesOf(pText));
    end);
  Inc(FOpenWrites, Allows);
end;

procedure TDLRuleTab.ShowRules(const pRules: TDLProjectRules);
begin
  FAllowText.Caption := Format('%d rule(s) of this project are new or changed and do not run on this machine until you allow them: %s',
    [Length(pRules.Names), string.Join(', ', pRules.Names)]);
  FAllowText.Hint := pRules.Folder;
  FAllowText.ShowHint := True;
  FAllowBar.Visible := not pRules.IsAllowed and (pRules.Names <> nil);
end;

procedure TDLRuleTab.AllowClick(pSender: TObject);
begin
  AskRules('', '');
end;

function TDLRuleTab.Draft: TDLRuleDraft;
begin
  Result.Id := Trim(FId.Text);
  Result.Title := Trim(FTitle.Text);
  Result.Severity := FSeverity.Text;
  Result.MessageText := Trim(FMessage.Text);
  Result.Sql := FSql.Text;
  Result.IsOn := FOn.Checked;
end;

{ Gives the draft to rule-check and shows the answer; pOnWorks runs when the engine takes the rule. }
procedure TDLRuleTab.Check(const pOnWorks: TProc<TDLRuleDraft>);
begin
  var Tried: TDLRuleDraft := Draft;
  if not Tried.HasPlainId then
  begin
    ShowAnswer(Default(TDLRuleAnswer));
    FState.Caption := 'The id holds only a-z, 0-9 and "-".';
    Exit;
  end;
  if FDraftFolder = '' then
  begin
    FDraftFolder := TPath.Combine(TPath.GetTempPath, 'drag-lint-rule-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
    CreateFolderIfMissing(FDraftFolder);
  end;
  var DraftFile: string := TPath.Combine(FDraftFolder, Tried.Id + RULE_FILE_EXT);
  WriteFileAtomic(DraftFile, TEncoding.UTF8.GetBytes(Tried.ToJson));
  Inc(FTry);
  var ThisTry: Integer := FTry;
  SetButtons(True);
  FState.Caption := 'asking the engine';
  var Saves: Integer := Ord(Assigned(pOnWorks));
  FAsk('rule-check ' + QuoteArg(DraftFile) + ' --db ' + QuoteArg(FDb) + ' --json',
    procedure(pExit: Integer; pText: string)
    begin
      Dec(FOpenWrites, Saves);
      if ThisTry <> FTry then
        Exit;  // another project was opened meanwhile
      SetButtons(False);
      var Answer: TDLRuleAnswer := RuleAnswerOf(pExit, pText);
      ShowAnswer(Answer);
      if Answer.Works and Assigned(pOnWorks) then
        pOnWorks(Tried);
    end);
  Inc(FOpenWrites, Saves);
end;

procedure TDLRuleTab.ShowAnswer(const pAnswer: TDLRuleAnswer);
begin
  FRows := pAnswer.Rows;
  FState.Caption := pAnswer.Summary;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for var Row: TDLRuleRow in FRows do
    begin
      var Item: TListItem := FList.Items.Add;
      Item.Caption := Row.FileName;
      Item.SubItems.Add(Row.Line.ToString);
      Item.SubItems.Add(Row.MessageText);
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

procedure TDLRuleTab.TryClick(pSender: TObject);
begin
  Check(nil);
end;

procedure TDLRuleTab.SaveClick(pSender: TObject);
begin
  Check(Save);
end;

{ The saved rule is the user's own, so it is allowed at once, and it alone: rules that came with the project still wait. }
procedure TDLRuleTab.Save(pDraft: TDLRuleDraft);
begin
  var Folder: string := RulesFolderOf(FDb);
  var FileName: string := TPath.Combine(Folder, pDraft.Id + RULE_FILE_EXT);
  if TFile.Exists(FileName) and not SameText(FileName, FSaved) then
  begin
    FState.Caption := 'Not saved: the project has a rule with this id already. Choose another id.';
    Exit;
  end;
  try
    CreateFolderIfMissing(Folder);  // the folder beside the index the user has opened
    WriteFileAtomic(FileName, TEncoding.UTF8.GetBytes(pDraft.ToJson));
  except
    on E: Exception do
    begin
      FState.Caption := 'Not saved: ' + E.Message;
      Exit;
    end;
  end;
  FSaved := FileName;
  FState.Caption := FState.Caption + '; saved: ' + FileName;
  AskRules('', FileName);
end;

procedure TDLRuleTab.SchemaDblClick(pSender: TObject);
begin
  if FSchema.Selected <> nil then
    FSql.SelText := FSchema.Selected.Text;
end;

procedure TDLRuleTab.RowDblClick(pSender: TObject);
begin
  if (FList.ItemIndex >= 0) and (FList.ItemIndex < Length(FRows)) then
    OpenAt(FRows[FList.ItemIndex].FileName, FRows[FList.ItemIndex].Line);
end;

end.
