unit DRagLint.Console.RunPanel;

/// <summary>The lower right part of the DL Console: the command line, Run and Cancel, and the streamed answer.</summary>
/// <remarks>A frame of its own so that "save output" (slice S2-E: history pick, Save output) and the confirmation of a writing command (slice
/// S2-B) change this unit only. One command runs at a time. Freeing the frame ends the engine and its children.
/// Main thread only.</remarks>

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DRagLint.Console.Results,
  DRagLint.Console.Runner;

type
  /// <summary>Command line, Run, Cancel and the answer.</summary>
  TDLRunPanel = class(TFrame)
    pnlRun: TPanel;
    lblCommand: TLabel;
    edtCommand: TEdit;
    btnRun: TButton;
    btnCancel: TButton;
    btnCopy: TButton;
    memOutput: TMemo;
    tmrPoll: TTimer;
    lblHistory: TLabel;
    cboHistory: TComboBox;
    btnSave: TButton;
    btnView: TButton;
    lvResults: TListView;
    /// <summary>Switches the answer between the list of rows and the plain text.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnViewClick(Sender: TObject);
    /// <summary>Gives the list view the cells of one row.</summary>
    /// <param name="Sender">The list view.</param>
    /// <param name="Item">The row asked for.</param>
    procedure lvResultsData(Sender: TObject; Item: TListItem);
    /// <summary>Opens the file of the selected row at its line.</summary>
    /// <param name="Sender">The list view.</param>
    procedure lvResultsDblClick(Sender: TObject);
    /// <summary>The Enter key does what a double click does.</summary>
    /// <param name="Sender">The list view.</param>
    /// <param name="Key">The key.</param>
    /// <param name="Shift">The shift state.</param>
    procedure lvResultsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Puts the command the user picked from the history into the command line.</summary>
    /// <param name="Sender">The history box.</param>
    procedure cboHistoryChange(Sender: TObject);
    /// <summary>Saves the output shown in the window as a text file.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnSaveClick(Sender: TObject);
    /// <summary>Switches Run on and off with the text.</summary>
    /// <param name="Sender">The command box.</param>
    procedure edtCommandChange(Sender: TObject);
    /// <summary>The Enter key runs the command while the command box has the focus.</summary>
    /// <param name="Sender">The box.</param>
    procedure EditEnter(Sender: TObject);
    /// <summary>Elsewhere the Enter key runs nothing.</summary>
    /// <param name="Sender">The box.</param>
    procedure EditExit(Sender: TObject);
    /// <summary>Runs the command line exactly as it is shown.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnRunClick(Sender: TObject);
    /// <summary>Puts the command line, exactly as shown, on the clipboard.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnCopyClick(Sender: TObject);
    /// <summary>Cancels the running command.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnCancelClick(Sender: TObject);
    /// <summary>Moves engine output into the window.</summary>
    /// <param name="Sender">The timer.</param>
    procedure tmrPollTimer(Sender: TObject);
  strict private
    FEngine: string;
    FRun: TDLEngineRun;
    FShownChars: Integer;
    FLimited: Boolean;
    FOnStatus: TGetStrProc;
    FKnownText: string;
    FKnownReason: string;
    FSaveTarget: string;
    FOnCommandRun: TGetStrProc;
    FOnPage: TGetStrProc;
    FAlwaysRunWrites: Boolean;
    FOnAlwaysRunChanged: TNotifyEvent;
    FRaw: string;
    FRunArgs: string;
    FResults: TDLResultSet;
    procedure SetEngine(const pValue: string);
    procedure SetHistory(const pValue: TArray<string>);
    function GetCommandText: string;
    procedure SetCommandText(const pValue: string);
    procedure UpdateButtons;
    procedure AppendOutput(const pText: string);
    procedure PumpRun;
    procedure ShowResults;
    procedure ShowList(pList: Boolean);
    procedure ClearResults;
    procedure Status(const pText: string);
  public
    /// <summary>Ends the engine run, if one is open.</summary>
    destructor Destroy; override;
    /// <summary>Puts a command into the command line and runs it, as a click on Run does.</summary>
    /// <param name="pText">The command line; a command that writes still asks first.</param>
    /// <returns>False when another command runs or no engine is set; the command line is unchanged then.</returns>
    function RunText(const pText: string): Boolean;
    /// <summary>The engine every command runs on; '' keeps Run off.</summary>
    property Engine: string read FEngine write SetEngine;
    /// <summary>The command line as shown: 'drag-lint' and the arguments.</summary>
    property CommandText: string read GetCommandText write SetCommandText;
    /// <summary>Raised with the status text: running seconds, the outcome, a hold notice.</summary>
    property OnStatus: TGetStrProc read FOnStatus write FOnStatus;
    /// <summary>The earlier commands of the open project, newest first; picking one fills the command line.</summary>
    property History: TArray<string> write SetHistory;  // dl:ok write-only-property@c87b -- REVIEWED 2026-12-18 CONSOLELINT: deliberate: the caller only pushes the history in; the panel owns what it shows
    /// <summary>Raised with the command line when a run starts (after the question of a writing command was answered yes).</summary>
    property OnCommandRun: TGetStrProc read FOnCommandRun write FOnCommandRun;
    /// <summary>Raised with the page a graph --interactive run wrote. Not set = the page opens in the browser.</summary>
    property OnPage: TGetStrProc read FOnPage write FOnPage;
    /// <summary>True = the user said "Always run without asking": a writing command runs without the question.
    /// False (the default) = it asks. The owner of the setting (the main window) stores it and can revoke it here.</summary>
    property AlwaysRunWrites: Boolean read FAlwaysRunWrites write FAlwaysRunWrites;
    /// <summary>Raised when the user ticked "Always run without asking" and pressed Run; AlwaysRunWrites is already True.</summary>
    property OnAlwaysRunChanged: TNotifyEvent read FOnAlwaysRunChanged write FOnAlwaysRunChanged;
    /// <summary>The file Save output writes; '' (the default) asks the user with a save dialog.</summary>
    property SaveTarget: string read FSaveTarget write FSaveTarget;
    /// <summary>Tells the panel why the command line the form built writes, by the registry's marks.</summary>
    /// <param name="pCommandText">The command line the form built.</param>
    /// <param name="pReason">The confirmation reason; '' when that command only reads.</param>
    /// <remarks>Run uses it only while the box still holds exactly pCommandText; a line the user edited is judged by the
    /// rule table, which is the stricter reading.</remarks>
    procedure RememberReason(const pCommandText, pReason: string);
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Clipbrd,
  Vcl.Dialogs,
  DRagLint.Console.Confirm,
  DRagLint.Console.Engine,
  DRagLint.Console.History,
  DRagLint.Console.OpenAt,
  DRagLint.Console.Writes;

const
  MAX_SHOWN_CHARS = 4_000_000;  // an edit control slows down far beyond this; the run itself goes on
  MAX_EDIT_CHARS = 100_000_000;
  MS_PER_SECOND = 1000;
  MAX_PARSED_CHARS = 100_000_000;  // a bigger --json answer stays text
  COLUMN_WIDTH = 150;

destructor TDLRunPanel.Destroy;
begin
  tmrPoll.Enabled := False;
  FreeAndNil(FRun);
  inherited;
end;

procedure TDLRunPanel.Status(const pText: string);
begin
  if Assigned(FOnStatus) then
    FOnStatus(pText);
end;

procedure TDLRunPanel.SetEngine(const pValue: string);
begin
  FEngine := pValue;
  UpdateButtons;
end;

function TDLRunPanel.GetCommandText: string;
begin
  Result := edtCommand.Text;
end;

procedure TDLRunPanel.SetCommandText(const pValue: string);
begin
  edtCommand.Text := pValue;
end;

procedure TDLRunPanel.edtCommandChange(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TDLRunPanel.EditEnter(Sender: TObject);
begin
  btnRun.Default := True;
end;

procedure TDLRunPanel.EditExit(Sender: TObject);
begin
  btnRun.Default := False;
end;

procedure TDLRunPanel.UpdateButtons;
begin
  btnRun.Enabled := (FRun = nil) and (FEngine <> '') and (ArgsFromCommandText(edtCommand.Text) <> '');
  btnCancel.Enabled := FRun <> nil;
  btnSave.Enabled := memOutput.GetTextLen > 0;
end;

procedure TDLRunPanel.btnRunClick(Sender: TObject);
var
  Notice, Reason: string;
  Always: Boolean;
begin
  if FRun <> nil then
    Exit;
  Notice := HoldNotice;
  if Notice <> '' then
  begin
    Status(Notice);
    Exit;
  end;
  Reason := if (FKnownText <> '') and (edtCommand.Text = FKnownText) then FKnownReason else WriteReason(ArgsFromCommandText(edtCommand.Text));
  if (Reason <> '') and not FAlwaysRunWrites then
  begin
    if not ConfirmWrite(Self, edtCommand.Text, Reason, Always) then
    begin
      Status('not run: you cancelled the command that writes');
      Exit;
    end;
    if Always then
    begin
      FAlwaysRunWrites := True;
      if Assigned(FOnAlwaysRunChanged) then
        FOnAlwaysRunChanged(Self);
    end;
  end;
  memOutput.Clear;
  ClearResults;
  FRunArgs := ArgsFromCommandText(edtCommand.Text);
  FShownChars := 0;
  if Assigned(FOnCommandRun) then
    FOnCommandRun(edtCommand.Text);
  FRun := TDLEngineRun.Create(FEngine, ArgsFromCommandText(edtCommand.Text));
  UpdateButtons;
end;

function TDLRunPanel.RunText(const pText: string): Boolean;
begin
  Result := (FRun = nil) and (FEngine <> '');
  if not Result then
    Exit;
  edtCommand.Text := pText;
  btnRunClick(btnRun);
end;

procedure TDLRunPanel.RememberReason(const pCommandText, pReason: string);
begin
  FKnownText := pCommandText;
  FKnownReason := pReason;
end;

procedure TDLRunPanel.SetHistory(const pValue: TArray<string>);
begin
  cboHistory.Items.BeginUpdate;
  try
    cboHistory.Items.Clear;
    cboHistory.Items.AddStrings(pValue);
  finally
    cboHistory.Items.EndUpdate;
  end;
  cboHistory.ItemIndex := -1;
end;

procedure TDLRunPanel.cboHistoryChange(Sender: TObject);
begin
  if cboHistory.ItemIndex >= 0 then
    edtCommand.Text := cboHistory.Items[cboHistory.ItemIndex];
end;

procedure TDLRunPanel.btnSaveClick(Sender: TObject);
var
  Target: string;
  Dialog: TSaveDialog;
begin
  Target := FSaveTarget;
  if Target = '' then
  begin
    Dialog := TSaveDialog.Create(nil);
    try
      Dialog.DefaultExt := 'txt';
      Dialog.Filter := 'Text files (*.txt)|*.txt|All files (*.*)|*.*';
      Dialog.Options := Dialog.Options + [ofOverwritePrompt];
      if not Dialog.Execute(Handle) then
        Exit;
      Target := Dialog.FileName;
    finally
      Dialog.Free;
    end;
  end;
  try
    SaveOutput(Target, memOutput.Text);
    Status('output saved to ' + Target);
  except
    on E: Exception do  { disk full, no right, bad path: the window says so and goes on }
      Status('output not saved: ' + E.Message);
  end;
end;

procedure TDLRunPanel.btnCopyClick(Sender: TObject);
begin
  Clipboard.AsText := edtCommand.Text;
  Status('command line copied');
end;

procedure TDLRunPanel.btnCancelClick(Sender: TObject);
begin
  if FRun = nil then
    Exit;
  FRun.Cancel;
  btnCancel.Enabled := False;
end;

procedure TDLRunPanel.AppendOutput(const pText: string);
var
  Part: string;
begin
  if (pText = '') or (FShownChars >= MAX_SHOWN_CHARS) then
    Exit;
  if not FLimited then
  begin
    SendMessage(memOutput.Handle, EM_LIMITTEXT, MAX_EDIT_CHARS, 0);
    FLimited := True;
  end;
  if Length(FRaw) < MAX_PARSED_CHARS then
    FRaw := FRaw + pText;
  Part := pText;
  if FShownChars + Length(Part) > MAX_SHOWN_CHARS then
    Part := Copy(Part, 1, MAX_SHOWN_CHARS - FShownChars) + sLineBreak
      + '[the window shows only this much; use --output <file> or a narrower command for the rest]' + sLineBreak;
  Inc(FShownChars, Length(pText));
  SendMessage(memOutput.Handle, EM_SETSEL, MAX_EDIT_CHARS, MAX_EDIT_CHARS);
  SendMessage(memOutput.Handle, EM_REPLACESEL, 0, LPARAM(PChar(Part)));
  UpdateButtons;
end;

procedure TDLRunPanel.PumpRun;
var
  Done: Boolean;
  Seconds, Outcome, Page: string;
begin
  Done := FRun.Finished;
  AppendOutput(FRun.Drain);
  Seconds := Format('%.1f s', [FRun.ElapsedMs / MS_PER_SECOND], TFormatSettings.Invariant);
  if not Done then
  begin
    Status('running, ' + Seconds);
    Exit;
  end;
  Outcome := if FRun.Cancelled then 'cancelled' else if FRun.ExitCode < 0 then 'not started' else 'exit ' + FRun.ExitCode.ToString;
  Page := if FRun.ExitCode = 0 then GraphPageOf(FRunArgs) else '';
  FreeAndNil(FRun);
  ShowResults;
  if (Page <> '') and FileExists(Page) then
  begin
    if Assigned(FOnPage) then FOnPage(Page) else OpenPage(Page);
    Outcome := Outcome + ', opened ' + Page;
  end;
  UpdateButtons;
  Status(Outcome + ', ' + Seconds);
end;

procedure TDLRunPanel.ClearResults;
begin
  FRaw := '';
  FResults := Default(TDLResultSet);
  lvResults.Items.Count := 0;
  lvResults.Columns.Clear;
  btnView.Enabled := False;
  ShowList(False);
end;

procedure TDLRunPanel.ShowList(pList: Boolean);
begin
  lvResults.Visible := pList;
  memOutput.Visible := not pList;
  btnView.Caption := if pList then 'Show &text' else 'Show &list';
end;

{ A curated verb with --json shows its rows as a list; the text stays in the memo (Save output saves it). }
procedure TDLRunPanel.ShowResults;
var
  Title: string;
  Column: TListColumn;
begin
  if (Length(FRaw) >= MAX_PARSED_CHARS) or not IsListVerb(FRunArgs) or not ParseResultRows(FRaw, FResults) then
    Exit;
  lvResults.Items.BeginUpdate;
  try
    lvResults.Columns.Clear;
    for Title in FResults.Columns do
    begin
      Column := lvResults.Columns.Add;
      Column.Caption := Title;
      Column.Width := COLUMN_WIDTH;
    end;
    lvResults.Columns[lvResults.Columns.Count - 1].Width := COLUMN_WIDTH div 2;  // Line
    lvResults.Items.Count := Length(FResults.Rows);
  finally
    lvResults.Items.EndUpdate;
  end;
  btnView.Enabled := True;
  ShowList(True);
end;

procedure TDLRunPanel.btnViewClick(Sender: TObject);
begin
  ShowList(not lvResults.Visible);
end;

procedure TDLRunPanel.lvResultsData(Sender: TObject; Item: TListItem);
var
  Row: TDLResultRow;
  I: Integer;
begin
  if Item.Index >= Length(FResults.Rows) then
    Exit;
  Row := FResults.Rows[Item.Index];
  Item.Caption := Row.Cells[0];
  for I := 1 to High(Row.Cells) do
    Item.SubItems.Add(Row.Cells[I]);
end;

procedure TDLRunPanel.lvResultsDblClick(Sender: TObject);
var
  Row: TDLResultRow;
begin
  if (lvResults.ItemIndex < 0) or (lvResults.ItemIndex >= Length(FResults.Rows)) then
    Exit;
  Row := FResults.Rows[lvResults.ItemIndex];
  if Row.FileName = '' then
    Status('this row names no file')
  else
  begin
    OpenAt(Row.FileName, Row.Line);
    Status('opened ' + Row.FileName + ':' + Row.Line.ToString);
  end;
end;

procedure TDLRunPanel.lvResultsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    lvResultsDblClick(Sender);
    Key := 0;
  end;
end;

procedure TDLRunPanel.tmrPollTimer(Sender: TObject);
begin
  if FRun <> nil then
    PumpRun;
end;

end.
