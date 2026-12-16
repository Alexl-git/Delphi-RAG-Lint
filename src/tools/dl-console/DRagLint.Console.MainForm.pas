unit DRagLint.Console.MainForm;

/// <summary>The window of the DL Console: project bar, command list, generated fields, command line, answer.</summary>
/// <remarks>It knows no verb. The list and the fields come from DRagLint.Console.Model, every answer comes from a
/// spawned engine (DRagLint.Console.Runner). One command runs at a time; the small start-up questions (version, help,
/// resolve-dbs) run beside it.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Dialogs,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DRagLint.Console.Model,
  DRagLint.Console.Runner;

type
  /// <summary>A short engine question whose whole answer goes to one handler.</summary>
  /// <remarks>Owned by the form's job list; freeing it cancels the question.</remarks>
  TDLQuestion = class
  strict private
    FRun: TDLEngineRun;
    FText: string;
    FOnAnswer: TProc<Integer, string>;
  public
    /// <summary>Asks the engine.</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pArgs">The arguments, quoted.</param>
    /// <param name="pOnAnswer">Receives exit code and output, on the thread that calls Poll.</param>
    constructor Create(const pExe, pArgs: string; const pOnAnswer: TProc<Integer, string>);
    /// <summary>Cancels the question when it is still open.</summary>
    destructor Destroy; override;
    /// <summary>Collects output and delivers the answer once it is complete.</summary>
    /// <returns>True when the question is done and may be freed.</returns>
    function Poll: Boolean;
  end;

  /// <summary>The main window.</summary>
  TDLConsoleForm = class(TForm)
    pnlProject: TPanel;
    lblProject: TLabel;
    lblDb: TLabel;
    lblEngine: TStaticText;
    edtProject: TEdit;
    edtDb: TEdit;
    btnProject: TButton;
    btnDb: TButton;
    btnOpen: TButton;
    btnEngine: TButton;
    pnlCommands: TPanel;
    lblFilter: TLabel;
    edtFilter: TEdit;
    lstCommands: TListBox;
    splCommands: TSplitter;
    pnlWork: TPanel;
    memHelp: TMemo;
    sbxParams: TScrollBox;
    splParams: TSplitter;
    pnlRun: TPanel;
    lblCommand: TLabel;
    edtCommand: TEdit;
    btnRun: TButton;
    btnCancel: TButton;
    memOutput: TMemo;
    lblStatus: TStaticText;
    tmrPoll: TTimer;
    dlgOpen: TFileOpenDialog;
    /// <summary>Reads the command line switches and looks for the engine.</summary>
    /// <param name="Sender">The form.</param>
    procedure FormCreate(Sender: TObject);
    /// <summary>Ends every engine this window started.</summary>
    /// <param name="Sender">The form.</param>
    procedure FormDestroy(Sender: TObject);
    /// <summary>Picks a project file and opens it.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnProjectClick(Sender: TObject);
    /// <summary>Opens the project typed into the box: asks the engine for its database.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnOpenClick(Sender: TObject);
    /// <summary>Picks another index database.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnDbClick(Sender: TObject);
    /// <summary>Puts the new database into the fields that show the project bar's value.</summary>
    /// <param name="Sender">The database box.</param>
    procedure edtDbChange(Sender: TObject);
    /// <summary>Looks for the engine again and re-reads its command list.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnEngineClick(Sender: TObject);
    /// <summary>Narrows the command list.</summary>
    /// <param name="Sender">The filter box.</param>
    procedure edtFilterChange(Sender: TObject);
    /// <summary>Shows the fields of the selected command.</summary>
    /// <param name="Sender">The list.</param>
    procedure lstCommandsClick(Sender: TObject);
    /// <summary>Switches Run on and off with the text.</summary>
    /// <param name="Sender">The command box.</param>
    procedure edtCommandChange(Sender: TObject);
    /// <summary>The Enter key belongs to the box in use: Open for the project, Run for the command line.</summary>
    /// <param name="Sender">The box.</param>
    procedure EditEnter(Sender: TObject);
    /// <summary>Elsewhere the Enter key starts nothing.</summary>
    /// <param name="Sender">The box.</param>
    procedure EditExit(Sender: TObject);
    /// <summary>Runs the command line exactly as it is shown.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnRunClick(Sender: TObject);
    /// <summary>Cancels the running command.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnCancelClick(Sender: TObject);
    /// <summary>Moves engine output into the window.</summary>
    /// <param name="Sender">The timer.</param>
    procedure tmrPollTimer(Sender: TObject);
  strict private
    FEngineHint: string;
    FEngine: string;
    FTestNames: Boolean;
    FForms: TArray<TDLCommandForm>;
    FShown: TArray<Integer>;
    FCurrent: Integer;
    FFields: TArray<TWinControl>;
    FDefaults: TArray<string>;
    FQuestions: TObjectList<TDLQuestion>;
    FRun: TDLEngineRun;
    FShownChars: Integer;
    FBuilding: Boolean;
    procedure ReadSwitches;
    procedure LoadEngine;
    procedure Ask(const pArgs: string; const pOnAnswer: TProc<Integer, string>);
    procedure OpenProject;
    procedure FillList;
    procedure ClearFields;
    procedure BuildFields;
    procedure AddField(pIndex: Integer; var pTop: Integer);
    function NewEditor(const pParam: TDLParam): TWinControl;
    function FieldValue(pIndex: Integer): string;
    procedure RefreshDefaults;
    procedure FieldChange(Sender: TObject);
    procedure PickClick(Sender: TObject);
    procedure ShowCommand;
    procedure UpdateButtons;
    procedure AppendOutput(const pText: string);
    procedure PumpRun;
    function PickPath(const pCurrent: string; pFolder: Boolean; out pPath: string): Boolean;
    procedure MarkForTest(pControl: TWinControl; const pName: string);
  end;

var
  /// <summary>The one instance, created by the program.</summary>
  DLConsoleForm: TDLConsoleForm;

implementation

{$R *.dfm}

uses
  System.IOUtils,
  System.Math,
  System.StrUtils,
  Winapi.Windows,
  Winapi.Messages,
  DRagLint.Console.Engine;

const
  SWITCH_ENGINE = '--engine';
  SWITCH_PROJECT = '--project';
  SWITCH_TEST_NAMES = '--test-names';
  PROP_PREFIX = 'dl:';
  PROP_MAIN = 'MainForm';
  FIELD_PREFIX = 'prm';
  MAX_SHOWN_CHARS = 4_000_000;  // an edit control slows down far beyond this; the run itself goes on
  MAX_EDIT_CHARS = 100_000_000;
  ROW_HEIGHT = 28;
  ROW_TOP = 6;
  LABEL_LEFT = 8;
  LABEL_WIDTH = 190;
  LABEL_DROP = 4;
  FIELD_LEFT = 204;
  FIELD_MARGIN = 44;
  PICK_WIDTH = 28;
  PICK_GAP = 4;
  MS_PER_SECOND = 1000;
  PICKED_KINDS = [pkFile, pkFolder, pkDb];

{ TDLQuestion }

constructor TDLQuestion.Create(const pExe, pArgs: string; const pOnAnswer: TProc<Integer, string>);
begin
  inherited Create;
  FOnAnswer := pOnAnswer;
  FRun := TDLEngineRun.Create(pExe, pArgs);
end;

destructor TDLQuestion.Destroy;
begin
  FRun.Free;
  inherited;
end;

function TDLQuestion.Poll: Boolean;
begin
  Result := FRun.Finished;
  FText := FText + FRun.Drain;
  if Result then
    FOnAnswer(FRun.ExitCode, FText);
end;

{ TDLConsoleForm }

procedure TDLConsoleForm.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  FQuestions := TObjectList<TDLQuestion>.Create(True);
  FCurrent := -1;
  SendMessage(memOutput.Handle, EM_LIMITTEXT, MAX_EDIT_CHARS, 0);
  ReadSwitches;
  if FTestNames then
  begin
    for I := 0 to ComponentCount - 1 do
      if Components[I] is TWinControl then
        MarkForTest(TWinControl(Components[I]), Components[I].Name);
  end;
  LoadEngine;
  if edtProject.Text <> '' then
    OpenProject;
  { last: a driver that finds the main form finds every control marked }
  MarkForTest(Self, PROP_MAIN);
end;

procedure TDLConsoleForm.FormDestroy(Sender: TObject);
begin
  tmrPoll.Enabled := False;
  FreeAndNil(FRun);
  FreeAndNil(FQuestions);
end;

procedure TDLConsoleForm.MarkForTest(pControl: TWinControl; const pName: string);
begin
  if FTestNames then
    SetProp(pControl.Handle, PChar(PROP_PREFIX + pName), 1);
end;

procedure TDLConsoleForm.ReadSwitches;
var
  I: Integer;
begin
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), SWITCH_TEST_NAMES) then
      FTestNames := True
    else if SameText(ParamStr(I - 1), SWITCH_ENGINE) then
      FEngineHint := ParamStr(I)
    else if SameText(ParamStr(I - 1), SWITCH_PROJECT) then
      edtProject.Text := ParamStr(I);
end;

procedure TDLConsoleForm.LoadEngine;
var
  Tried: TArray<string>;
  Notice: string;
begin
  FEngine := LocateEngine(FEngineHint, TPath.GetDirectoryName(ParamStr(0)), Tried);
  if FEngine = '' then
    lblEngine.Caption := 'engine not found; tried: ' + string.Join('; ', Tried)
  else
  begin
    Notice := HoldNotice;
    lblEngine.Caption := if Notice <> '' then Notice else 'asking ' + FEngine;
    if Notice = '' then
    begin
      Ask('--version',
        procedure(pExit: Integer; pText: string)
        begin
          lblEngine.Caption := pText.Trim + '   ' + FEngine;
        end);
      Ask('--help',
        procedure(pExit: Integer; pText: string)
        begin
          FForms := ParseEngineHelp(pText);
          FillList;
          if FForms = nil then
            lblStatus.Caption := Format('the engine printed no command list (exit %d)', [pExit]);
        end);
    end;
  end;
  UpdateButtons;
end;

procedure TDLConsoleForm.Ask(const pArgs: string; const pOnAnswer: TProc<Integer, string>);
begin
  FQuestions.Add(TDLQuestion.Create(FEngine, pArgs, pOnAnswer));
end;

procedure TDLConsoleForm.OpenProject;
var
  Project: string;
begin
  Project := Trim(edtProject.Text);
  if not TFile.Exists(Project) then
  begin
    lblStatus.Caption := 'project not found: ' + Project;
    Exit;
  end;
  if FEngine = '' then
    Exit;
  Project := TPath.GetFullPath(Project);
  edtProject.Text := Project;
  edtDb.Text := '';
  { relative paths in a command, and the engine's .drag-lint.json lookup, start at the project }
  Win32Check(SetCurrentDir(TPath.GetDirectoryName(Project)));
  lblStatus.Caption := 'looking for the database of ' + Project;
  Ask('resolve-dbs --project ' + QuoteArg(Project) + ' --json',
    procedure(pExit: Integer; pText: string)
    var
      Db: string;
    begin
      if not SameText(edtProject.Text, Project) then
        Exit;  // another project was opened meanwhile
      Db := DbFromResolveJson(pText);
      if Db = '' then
        Db := ConventionDb(Project);  // a project the manifest does not name
      edtDb.Text := Db;
      lblStatus.Caption := if TFile.Exists(Db) then 'project opened'
        else 'project opened; its index does not exist yet: run index --project';
    end);
end;

procedure TDLConsoleForm.btnOpenClick(Sender: TObject);
begin
  OpenProject;
end;

procedure TDLConsoleForm.btnEngineClick(Sender: TObject);
begin
  FQuestions.Clear;
  LoadEngine;
end;

function TDLConsoleForm.PickPath(const pCurrent: string; pFolder: Boolean; out pPath: string): Boolean;
begin
  dlgOpen.Options := if pFolder then [fdoPickFolders, fdoPathMustExist] else [fdoNoChangeDir];
  dlgOpen.FileName := if pCurrent.Contains(PathSep) then '' else pCurrent;
  Result := dlgOpen.Execute(Handle);
  pPath := if Result then dlgOpen.FileName else '';
end;

procedure TDLConsoleForm.btnProjectClick(Sender: TObject);
var
  Path: string;
begin
  if not PickPath(edtProject.Text, False, Path) then
    Exit;
  edtProject.Text := Path;
  OpenProject;
end;

procedure TDLConsoleForm.btnDbClick(Sender: TObject);
var
  Path: string;
begin
  if PickPath(edtDb.Text, False, Path) then
    edtDb.Text := Path;
end;

procedure TDLConsoleForm.edtDbChange(Sender: TObject);
begin
  RefreshDefaults;
end;

procedure TDLConsoleForm.FillList;
var
  I: Integer;
  Filter: string;
begin
  Filter := Trim(edtFilter.Text);
  FShown := nil;
  lstCommands.Items.BeginUpdate;
  try
    lstCommands.Clear;
    for I := 0 to High(FForms) do
      if (Filter = '') or ContainsText(FForms[I].Title, Filter) or ContainsText(FForms[I].Help, Filter) then
      begin
        FShown := FShown + [I];
        lstCommands.Items.Add(FForms[I].Title);
      end;
  finally
    lstCommands.Items.EndUpdate;
  end;
end;

procedure TDLConsoleForm.edtFilterChange(Sender: TObject);
begin
  FillList;
end;

procedure TDLConsoleForm.lstCommandsClick(Sender: TObject);
begin
  if lstCommands.ItemIndex < 0 then
    Exit;
  FCurrent := FShown[lstCommands.ItemIndex];
  memHelp.Text := FForms[FCurrent].Title + sLineBreak + FForms[FCurrent].Help;
  BuildFields;
  ShowCommand;
end;

procedure TDLConsoleForm.ClearFields;
begin
  FFields := nil;
  FDefaults := nil;
  while sbxParams.ControlCount > 0 do
    sbxParams.Controls[0].Free;
end;

procedure TDLConsoleForm.BuildFields;
var
  I, Top: Integer;
begin
  FBuilding := True;
  sbxParams.DisableAlign;
  try
    ClearFields;
    sbxParams.VertScrollBar.Position := 0;
    Top := ScaleValue(ROW_TOP);
    SetLength(FFields, Length(FForms[FCurrent].Params));
    SetLength(FDefaults, Length(FFields));
    for I := 0 to High(FFields) do
      AddField(I, Top);
  finally
    sbxParams.EnableAlign;
    FBuilding := False;
  end;
end;

function TDLConsoleForm.NewEditor(const pParam: TDLParam): TWinControl;
begin
  case pParam.Kind of
    pkSwitch:
      begin
        Result := TCheckBox.Create(sbxParams);
        TCheckBox(Result).OnClick := FieldChange;
      end;
    pkEnum:
      begin
        Result := TComboBox.Create(sbxParams);
        Result.Parent := sbxParams;  // a combo box keeps its items only once it has a window
        TComboBox(Result).Style := csDropDownList;
        TComboBox(Result).Items.Add('');
        TComboBox(Result).Items.AddStrings(pParam.Choices);
        TComboBox(Result).OnChange := FieldChange;
      end;
  else
    Result := TEdit.Create(sbxParams);
    TEdit(Result).OnChange := FieldChange;
  end;
  Result.Parent := sbxParams;
end;

procedure TDLConsoleForm.AddField(pIndex: Integer; var pTop: Integer);
var
  P: TDLParam;
  Field: TWinControl;
  Caption: TLabel;
  Pick: TButton;
  Right: Integer;
begin
  P := FForms[FCurrent].Params[pIndex];
  Caption := TLabel.Create(sbxParams);
  Caption.Parent := sbxParams;
  Caption.AutoSize := False;
  Caption.EllipsisPosition := epEndEllipsis;
  Caption.ShowAccelChar := False;
  Caption.SetBounds(ScaleValue(LABEL_LEFT), pTop + ScaleValue(LABEL_DROP), ScaleValue(LABEL_WIDTH), Caption.Height);
  Caption.Caption := P.Caption;
  Field := NewEditor(P);
  Right := sbxParams.ClientWidth - ScaleValue(FIELD_MARGIN);
  Field.SetBounds(ScaleValue(FIELD_LEFT), pTop, Right - ScaleValue(FIELD_LEFT), Field.Height);
  Field.Anchors := [akLeft, akTop, akRight];
  Field.Hint := P.Arg + (if P.Repeatable then '  (several: separate with ;)' else '');
  Field.ShowHint := True;
  FFields[pIndex] := Field;
  MarkForTest(Field, FIELD_PREFIX + (if P.Flag <> '' then P.Flag else pIndex.ToString));
  if Field is TEdit then
  begin
    TEdit(Field).TextHint := P.Arg;
    FDefaults[pIndex] := DefaultValue(FForms[FCurrent], pIndex, edtProject.Text, edtDb.Text);
    TEdit(Field).Text := FDefaults[pIndex];
  end;
  if P.Kind in PICKED_KINDS then
  begin
    Pick := TButton.Create(sbxParams);  // dl:ok object-leak@f92e -- REVIEWED 2026-12-16 CONSOLE-S1: owned by sbxParams (component owner and parent); ClearFields frees it
    Pick.Parent := sbxParams;
    Pick.Caption := '...';
    Pick.Tag := pIndex;
    Pick.SetBounds(Right + ScaleValue(PICK_GAP), pTop, ScaleValue(PICK_WIDTH), Field.Height);
    Pick.Anchors := [akTop, akRight];
    Pick.OnClick := PickClick;
  end;
  Inc(pTop, ScaleValue(ROW_HEIGHT));
end;

procedure TDLConsoleForm.PickClick(Sender: TObject);
var
  Index: Integer;
  Path: string;
begin
  Index := TButton(Sender).Tag;  // dl:ok index-possibly-out-of-range@c407 -- REVIEWED 2026-12-16 CONSOLE-S1: the Tag AddField gave the button: an index of the fields on screen; both are rebuilt together
  if PickPath(FieldValue(Index), FForms[FCurrent].Params[Index].Kind = pkFolder, Path) then
    TEdit(FFields[Index]).Text := Path;
end;

function TDLConsoleForm.FieldValue(pIndex: Integer): string;
var
  Field: TWinControl;
begin
  Field := FFields[pIndex];  // dl:ok index-possibly-out-of-range@1419 -- REVIEWED 2026-12-16 CONSOLE-S1: private helper; every caller loops over FFields or passes a button Tag set by AddField
  if Field is TCheckBox then
    Result := if TCheckBox(Field).Checked then '1' else ''
  else if Field is TComboBox then
    Result := TComboBox(Field).Text
  else
    Result := TEdit(Field).Text;
end;

{ A field that still shows the project bar's old value follows it; a value the user typed stays. }
procedure TDLConsoleForm.RefreshDefaults;
var
  I: Integer;
  Value: string;
begin
  for I := 0 to High(FFields) do
  begin
    if (FFields[I] is not TEdit) or (TEdit(FFields[I]).Text <> FDefaults[I]) then
      Continue;
    Value := DefaultValue(FForms[FCurrent], I, edtProject.Text, edtDb.Text);
    if Value = FDefaults[I] then
      Continue;
    FDefaults[I] := Value;
    TEdit(FFields[I]).Text := Value;
  end;
end;

procedure TDLConsoleForm.FieldChange(Sender: TObject);
begin
  if not FBuilding then
    ShowCommand;
end;

procedure TDLConsoleForm.ShowCommand;
var
  I: Integer;
  Values: TArray<string>;
begin
  SetLength(Values, Length(FFields));
  for I := 0 to High(Values) do
    Values[I] := FieldValue(I);
  edtCommand.Text := 'drag-lint ' + BuildArgs(FForms[FCurrent], Values);
end;

procedure TDLConsoleForm.edtCommandChange(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TDLConsoleForm.EditEnter(Sender: TObject);
begin
  btnRun.Default := Sender = edtCommand;
  btnOpen.Default := Sender = edtProject;
end;

procedure TDLConsoleForm.EditExit(Sender: TObject);
begin
  btnRun.Default := False;
  btnOpen.Default := False;
end;

procedure TDLConsoleForm.UpdateButtons;
begin
  btnRun.Enabled := (FRun = nil) and (FEngine <> '') and (ArgsFromCommandText(edtCommand.Text) <> '');
  btnCancel.Enabled := FRun <> nil;
end;

procedure TDLConsoleForm.btnRunClick(Sender: TObject);
var
  Notice: string;
begin
  if FRun <> nil then
    Exit;
  Notice := HoldNotice;
  if Notice <> '' then
  begin
    lblStatus.Caption := Notice;
    Exit;
  end;
  memOutput.Clear;
  FShownChars := 0;
  FRun := TDLEngineRun.Create(FEngine, ArgsFromCommandText(edtCommand.Text));
  UpdateButtons;
end;

procedure TDLConsoleForm.btnCancelClick(Sender: TObject);
begin
  if FRun = nil then
    Exit;
  FRun.Cancel;
  btnCancel.Enabled := False;
end;

procedure TDLConsoleForm.AppendOutput(const pText: string);
var
  Part: string;
begin
  if (pText = '') or (FShownChars >= MAX_SHOWN_CHARS) then
    Exit;
  Part := pText;
  if FShownChars + Length(Part) > MAX_SHOWN_CHARS then
    Part := Copy(Part, 1, MAX_SHOWN_CHARS - FShownChars) + sLineBreak
      + '[the window shows only this much; use --output <file> or a narrower command for the rest]' + sLineBreak;
  Inc(FShownChars, Length(pText));
  SendMessage(memOutput.Handle, EM_SETSEL, MAX_EDIT_CHARS, MAX_EDIT_CHARS);
  SendMessage(memOutput.Handle, EM_REPLACESEL, 0, LPARAM(PChar(Part)));
end;

procedure TDLConsoleForm.PumpRun;
var
  Done: Boolean;
  Seconds, Outcome: string;
begin
  Done := FRun.Finished;
  AppendOutput(FRun.Drain);
  Seconds := Format('%.1f s', [FRun.ElapsedMs / MS_PER_SECOND], TFormatSettings.Invariant);
  if not Done then
  begin
    lblStatus.Caption := 'running, ' + Seconds;
    Exit;
  end;
  Outcome := if FRun.Cancelled then 'cancelled' else if FRun.ExitCode < 0 then 'not started' else 'exit ' + FRun.ExitCode.ToString;
  FreeAndNil(FRun);
  UpdateButtons;
  lblStatus.Caption := Outcome + ', ' + Seconds;
end;

procedure TDLConsoleForm.tmrPollTimer(Sender: TObject);
var
  I: Integer;
  Question: TDLQuestion;
begin
  if FRun <> nil then
    PumpRun;
  I := 0;
  while I < FQuestions.Count do
  begin
    Question := FQuestions[I];
    if Question.Poll then
      FQuestions.Remove(Question)
    else
      Inc(I);
  end;
end;

end.
