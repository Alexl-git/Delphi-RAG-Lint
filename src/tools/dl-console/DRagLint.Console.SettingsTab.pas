unit DRagLint.Console.SettingsTab;

/// <summary>The DL Console's Settings tab: the plugin's option pages, and the console's own switches.</summary>
/// <remarks>R19 (2.1, S3-B/C). The five option pages are the plugin's own frames (DragLint.Plugin.OptionsFrames,
/// DragLint.Plugin.RulesOptionsPage). They read and write through LoadSettings / SaveSettings, so a value saved here is
/// the value the IDE plugin reads, and the other way round: the tab reads the store again every time it is shown.
/// The "ask before a command that changes files" switch (owner ruling Q13: a permanent yes must be revocable here) is the
/// console's own; the window keeps it in its state file and the Options menu item mirrors it.</remarks>

interface

uses
  System.Classes,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  DragLint.Plugin.OptionsFrames,
  DragLint.Plugin.RulesOptionsPage,
  DRagLint.Console.Editors;

type
  TDLPageFrameClass = class of TDLPageFrame;

  /// <summary>The panel that fills the Settings tab sheet.</summary>
  /// <remarks>Main thread only. Every child has a component name, so the GUI tests find them (--test-names).</remarks>
  TDLSettingsTab = class(TPanel)
  strict private
    FOnAskChanged: TNotifyEvent;
    FPages: TPageControl;
    FGeneral: TDLGeneralOptionsFrame;
    FIndexer: TDLIndexerOptionsFrame;
    FLinter: TDLLinterOptionsFrame;
    FRules: TDLRulesOptionsPage;
    FEditorPage: TDLEditorOptionsFrame;
    FAsk: TCheckBox;
    FEditor: TComboBox;
    FEditors: TArray<TDLEditor>;
    FOnEditorChanged: TGetStrProc;
    function AddPage(const pName: string; pClass: TDLPageFrameClass): TDLPageFrame;
    function GetAskBeforeWrites: Boolean;
    procedure SetAskBeforeWrites(pValue: Boolean);
    procedure EditorPicked(pSender: TObject);
    procedure AskClick(pSender: TObject);
    procedure SaveClick(pSender: TObject);
    procedure RevertClick(pSender: TObject);
  public
    /// <summary>Builds the pages. They are empty until LoadFromStore.</summary>
    /// <remarks>Several tabs may live at once (each page has an owner of its own: a frame streams the name DLPageFrame in Create).
    /// </remarks>
    /// <param name="pParent">Where the tab sits (it also owns the tab); it must be in a window, because the pages need a window handle while they are built.</param>
    constructor CreateIn(pParent: TWinControl);
    /// <summary>Reads the option pages from the store the plugin uses.</summary>
    /// <remarks>The tab must have a parent window.</remarks>
    procedure LoadFromStore;
    /// <summary>Writes the option pages to the store the plugin uses.</summary>
    /// <remarks>Each page re-reads the store first and changes only its own fields.</remarks>
    procedure SaveToStore;
    /// <summary>Marks the four option pages for the GUI tests (--test-names).</summary>
    /// <remarks>Call once the tab sits in the window: the pages have no owner, so MarkTree of the window does not reach them.</remarks>
    procedure MarkPages;
    /// <summary>The Editor page, for tests that must reach one of its boxes.</summary>
    property EditorPage: TDLEditorOptionsFrame read FEditorPage;
    /// <summary>True when the console asks before a command that changes files.</summary>
    /// <remarks>Setting it does not raise OnAskChanged; a click of the user does.</remarks>
    property AskBeforeWrites: Boolean read GetAskBeforeWrites write SetAskBeforeWrites;
    /// <summary>Fills the list of editors a double click on a row can open.</summary>
    /// <param name="pEditors">The editors, at least one.</param>
    /// <param name="pCommand">The one in use; a command line that is none of them (--open-with, an editor that is gone) is listed as itself.</param>
    procedure ShowEditors(const pEditors: TArray<TDLEditor>; const pCommand: string);
    /// <summary>Raised with the command line when the user picks an editor.</summary>
    property OnEditorChanged: TGetStrProc read FOnEditorChanged write FOnEditorChanged;
    /// <summary>Raised when the user ticks or unticks the box; AskBeforeWrites is already the new value.</summary>
    property OnAskChanged: TNotifyEvent read FOnAskChanged write FOnAskChanged;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Console.Ui;

const
  GAP = 8;
  GROUP_H = 84;
  EDITOR_TOP = 48;
  EDITOR_W = 420;
  EDITOR_LABEL_W = 190;
  BAR_H = 40;
  BTN_W = 150;
  BTN_H = 26;
  ASK_TOP = 20;
  ASK_W = 420;
  ASK_H = 20;

constructor TDLSettingsTab.CreateIn(pParent: TWinControl);
var
  Bar: TPanel;
  LGroupConsole: TGroupBox;
  LSave: TButton;
  LRevert: TButton;
  LEditorTitle: TLabel;
begin
  inherited Create(pParent);
  Parent := pParent;
  Name := 'pnlSettings';
  BevelOuter := bvNone;
  Caption := '';
  LGroupConsole := TGroupBox.Create(Self);
  LGroupConsole.Name := 'grpConsoleSettings';
  LGroupConsole.Caption := 'Console';
  LGroupConsole.Parent := Self;
  LGroupConsole.Align := alTop;
  LGroupConsole.Height := ScaleValue(GROUP_H);
  FAsk := TCheckBox.Create(Self);
  FAsk.Name := 'chkAskBeforeWrites';
  FAsk.Caption := 'Ask before a command that changes files';
  FAsk.Parent := LGroupConsole;
  FAsk.SetBounds(ScaleValue(GAP), ScaleValue(ASK_TOP), ScaleValue(ASK_W), ScaleValue(ASK_H));
  FAsk.Checked := True;
  FAsk.OnClick := AskClick;
  LEditorTitle := TLabel.Create(Self);
  LEditorTitle.Caption := '&Double click on a row opens';
  LEditorTitle.Parent := LGroupConsole;
  LEditorTitle.SetBounds(ScaleValue(GAP), ScaleValue(EDITOR_TOP + GAP div 2), ScaleValue(EDITOR_LABEL_W), ScaleValue(ASK_H));
  FEditor := TComboBox.Create(Self);
  FEditor.Name := 'cboEditor';
  FEditor.Style := csDropDownList;
  FEditor.Parent := LGroupConsole;
  FEditor.SetBounds(ScaleValue(GAP + EDITOR_LABEL_W), ScaleValue(EDITOR_TOP), ScaleValue(EDITOR_W), FEditor.Height);
  FEditor.OnChange := EditorPicked;
  LEditorTitle.FocusControl := FEditor;
  Bar := TPanel.Create(Self);
  Bar.Name := 'pnlSettingsBar';
  Bar.Parent := Self;
  Bar.Align := alBottom;
  Bar.Height := ScaleValue(BAR_H);
  Bar.BevelOuter := bvNone;
  Bar.Caption := '';
  LSave := TButton.Create(Self);
  LSave.Name := 'btnSettingsSave';
  LSave.Caption := 'Save plugin settings';
  LSave.Parent := Bar;
  LSave.SetBounds(ScaleValue(GAP), ScaleValue(GAP), ScaleValue(BTN_W), ScaleValue(BTN_H));
  LSave.OnClick := SaveClick;
  LRevert := TButton.Create(Self);
  LRevert.Name := 'btnSettingsRevert';
  LRevert.Caption := 'Reload';
  LRevert.Parent := Bar;
  LRevert.SetBounds(ScaleValue(GAP * 2 + BTN_W), ScaleValue(GAP), ScaleValue(BTN_W), ScaleValue(BTN_H));
  LRevert.OnClick := RevertClick;
  FPages := TPageControl.Create(Self);
  FPages.Name := 'pcPluginSettings';
  FPages.Parent := Self;
  FPages.Align := alClient;
  FGeneral := TDLGeneralOptionsFrame(AddPage('General', TDLGeneralOptionsFrame));
  FIndexer := TDLIndexerOptionsFrame(AddPage('Indexer', TDLIndexerOptionsFrame));
  FLinter := TDLLinterOptionsFrame(AddPage('Linter', TDLLinterOptionsFrame));
  FRules := TDLRulesOptionsPage(AddPage('LintRules', TDLRulesOptionsPage));
  TTabSheet(FRules.Parent.Parent).Caption := 'Lint rules';
  FEditorPage := TDLEditorOptionsFrame(AddPage('Editor', TDLEditorOptionsFrame));
end;

{ A frame streams its own name (DLPageFrame) in Create, so two frames under one owner collide: each page gets a holder panel
  as its owner, and the holder is already in the window, which the frame's controls need while they are built. }
function TDLSettingsTab.AddPage(const pName: string; pClass: TDLPageFrameClass): TDLPageFrame;
var
  Sheet: TTabSheet;
  Holder: TPanel;
begin
  Sheet := TTabSheet.Create(Self);
  Sheet.Name := 'ts' + pName + 'Settings';
  Sheet.Caption := pName;
  Sheet.PageControl := FPages;
  Holder := TPanel.Create(Self);
  Holder.Name := 'pnl' + pName + 'Holder';
  Holder.Caption := '';
  Holder.BevelOuter := bvNone;
  Holder.Parent := Sheet;
  Holder.Align := alClient;
  Holder.HandleNeeded; { a frame takes its window from its owner while it builds its controls }
  Result := pClass.Create(Holder);
  Result.Name := 'frm' + pName + 'Settings';
  Result.Parent := Holder;
  Result.Align := alClient;
end;
procedure TDLSettingsTab.MarkPages;
begin
  MarkForTest(FGeneral, FGeneral.Name);
  MarkForTest(FIndexer, FIndexer.Name);
  MarkForTest(FLinter, FLinter.Name);
  MarkForTest(FRules, FRules.Name);
  MarkForTest(FEditorPage, FEditorPage.Name);
end;

procedure TDLSettingsTab.LoadFromStore;
begin
  FGeneral.Load;
  FIndexer.Load;
  FLinter.Load;
  FRules.Load;
  FEditorPage.Load;
end;

procedure TDLSettingsTab.SaveToStore;
begin
  FGeneral.Save;
  FIndexer.Save;
  FLinter.Save;
  FRules.Save;
  FEditorPage.Save;
end;

function TDLSettingsTab.GetAskBeforeWrites: Boolean;
begin
  Result := FAsk.Checked;
end;

procedure TDLSettingsTab.SetAskBeforeWrites(pValue: Boolean);
var
  Was: TNotifyEvent;
begin
  Was := FAsk.OnClick;
  FAsk.OnClick := nil;
  try
    FAsk.Checked := pValue;
  finally
    FAsk.OnClick := Was;
  end;
end;

procedure TDLSettingsTab.ShowEditors(const pEditors: TArray<TDLEditor>; const pCommand: string);
var
  Editor, Other: TDLEditor;
begin
  FEditors := pEditors;
  FEditor.Items.BeginUpdate;
  try
    FEditor.Items.Clear;
    for Editor in FEditors do
      FEditor.Items.Add(Editor.Name);
    FEditor.ItemIndex := -1;
    for Editor in FEditors do
      if SameText(Editor.Command, pCommand) then
        FEditor.ItemIndex := FEditor.Items.IndexOf(Editor.Name);
    if FEditor.ItemIndex < 0 then
    begin
      Other.Name := pCommand;
      Other.Command := pCommand;
      FEditors := FEditors + [Other];
      FEditor.ItemIndex := FEditor.Items.Add(pCommand);
    end;
  finally
    FEditor.Items.EndUpdate;
  end;
end;

procedure TDLSettingsTab.EditorPicked(pSender: TObject);
begin
  if Assigned(FOnEditorChanged) and (FEditor.ItemIndex >= 0) then
    FOnEditorChanged(FEditors[FEditor.ItemIndex].Command);
end;

procedure TDLSettingsTab.AskClick(pSender: TObject);
begin
  if Assigned(FOnAskChanged) then
    FOnAskChanged(Self);
end;

procedure TDLSettingsTab.SaveClick(pSender: TObject);
begin
  SaveToStore;
end;

procedure TDLSettingsTab.RevertClick(pSender: TObject);
begin
  LoadFromStore;
end;

end.
