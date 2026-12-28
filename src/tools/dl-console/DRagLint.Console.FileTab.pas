unit DRagLint.Console.FileTab;

/// <summary>The Current file tab of the DL Console: one unit and a place in it, its structure, for the symbol there the callers view and
/// the usages, plus the units the file uses and its lint findings.</summary>
/// <remarks>The stand-alone counterpart of the plugin's structure, usages and diagnostics panes. The Calls page is
/// the callers view of the plugin (DragLint.Plugin.CallViewPanel); every list is the answer of one read-only engine command, which the
/// tab shows. Main thread only. Every child has a component name for the GUI tests.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  DRagLint.Console.CallView,
  DRagLint.Console.FormatPage,
  DRagLint.Console.Question,
  DRagLint.Console.Results,
  DRagLint.Console.RowView,
  DragLint.Plugin.CallViewPanel;

type
  /// <summary>The lists beside the structure.</summary>
  TDLFileList = (
    /// <summary>Every use of the symbol.</summary>
    flUsages,
    /// <summary>The units the file uses.</summary>
    flUses,
    /// <summary>The used units that are not needed, or could move to the implementation section.</summary>
    flUsesAudit,
    /// <summary>The lint findings of the file.</summary>
    flFindings);

  /// <summary>The panel that fills the Current file tab sheet.</summary>
  /// <remarks>Freeing it ends its open questions.</remarks>
  TDLFileTab = class(TPanel)  // dl:ok god-class@487e -- REVIEWED 2026-12-25 CONSOLE27: one tab: a field per control it builds in code, and one handler per button; CONSOLE27: one tab: a handler per button
  strict private
    FEngine: string;
    FDb: string;
    FFile: TEdit;
    FLine: TEdit;
    FColumn: TEdit;
    FSymbol: TEdit;
    FFilter: TEdit;
    FCommand: TEdit;
    FStructure: TDLRowView;
    FPages: TPageControl;
    FCallServer: TDLCallViewServer;
    FCalls: TCallViewPanel;
    FViews: array[TDLFileList] of TDLRowView;
    FFormat: TDLFormatPage;
    FMethod: string;     { the method chosen by its name; '' when a line was given }
    FQuestions: TDLQuestionList;
    FPoll: TTimer;
    FPick: TTimer;
    FFilling: Boolean;
    FPlacing: Boolean;
    FOutline: string;    { the outline answer of the file on screen }
    FNotice: string;     { stands in the bottom line in place of "ready" }
    FOnStatus: TGetStrProc;
    FOnChart: TGetStrProc;
    function AddEdit(const pName, pCaption: string; pBar: TWinControl; pWidth: Integer): TEdit;
    procedure AddButton(const pName, pCaption: string; pBar: TWinControl; pClick: TNotifyEvent; pWidth: Integer = 0);
    function AddBar(const pName: string): TPanel;
    function AddList(const pName: string; pParent: TWinControl): TDLRowView;
    procedure BuildControls;
    procedure EditKey(pSender: TObject; var pKey: Char);
    procedure ShowClick(pSender: TObject);
    procedure BrowseClick(pSender: TObject);
    procedure SymbolClick(pSender: TObject);
    procedure ChartClick(pSender: TObject);
    procedure FilterChanged(pSender: TObject);
    procedure PageChanged(pSender: TObject);
    procedure StructureSelected(pSender: TObject; pItem: TListItem; pSelected: Boolean);
    procedure PickSymbol(pSender: TObject);
    procedure Poll(pSender: TObject);
    procedure Status(const pText: string);
    procedure Ask(const pArgs: string; const pOnAnswer: TProc<Integer, string>);
    procedure FillList(pList: TDLFileList; const pArgs: string);
    procedure ShowCount(pList: TDLFileList);
    procedure ShowRows(pList: TDLFileList; const pSet: TDLResultSet; const pArgs: string);
    procedure ShowSymbol(const pSymbol: string);
    procedure ShowPosition(const pElse: string);
    procedure LineEdited(pSender: TObject);
    procedure SetPlace(pLine, pColumn: Integer);
    procedure PlaceOfSymbol(const pSymbol: string);
    procedure Say(const pText: string);
    procedure OpenRow(const pRow: TDLResultRow);
    procedure OpenPlace(const pFile: string; pLine: Integer);
    procedure FormatClick(pSender: TObject);
    function MethodPlace: TDLMethodPlace;
    function PageOf(pList: TDLFileList): TTabSheet;
    function IndexArgs: string;
    function CurrentFile: string;
  public
    /// <summary>Builds the tab.</summary>
    /// <param name="pParent">Where the tab sits (it also owns the tab); it must be in a window.</param>
    constructor CreateIn(pParent: TWinControl);
    /// <summary>Ends the open questions.</summary>
    destructor Destroy; override;
    /// <summary>Tells the tab which engine and database to ask.</summary>
    /// <param name="pEngine">Full path of drag-lint.exe; '' = none.</param>
    /// <param name="pDb">The database of the project bar.</param>
    procedure Configure(const pEngine, pDb: string);
    /// <summary>Shows a place in a unit. Line and Column show the place it works with, also when that came from the word.</summary>
    /// <param name="pFile">The unit.</param>
    /// <param name="pLine">1-based line; 0 = the unit as a whole.</param>
    /// <param name="pColumn">1-based column; 0 = unknown: the routine or type around the line is the symbol.</param>
    /// <param name="pWord">The word at the cursor; without a column it is looked for in the line. It is asked by name when no symbol is bound
    /// there; '' = none.</param>
    /// <param name="pNotice">What the bottom line says in place of "ready"; '' = nothing to say.</param>
    procedure ShowAt(const pFile: string; pLine, pColumn: Integer; const pWord, pNotice: string);
    /// <summary>Shows plain lines in place of the structure.</summary>
    /// <param name="pLines">One row each.</param>
    procedure ShowLines(const pLines: TArray<string>);
    /// <summary>Shows the method the tab stands at before and after formatting. Nothing is written; no index is needed.</summary>
    procedure FormatMethod;
    /// <summary>Takes back the last change drag-lint wrote to the current unit.</summary>
    procedure UndoFormat;
    /// <summary>Asks everything on screen again, after the index has changed.</summary>
    procedure Reload;
    /// <summary>Raised with the status text.</summary>
    property OnStatus: TGetStrProc read FOnStatus write FOnStatus;
    /// <summary>Raised with the arguments of a chart question about the symbol.</summary>
    property OnChart: TGetStrProc read FOnChart write FOnChart;
  end;

implementation

uses
  System.IOUtils,
  System.Math,
  Vcl.Dialogs,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Console.FileFacts,  // dl:ok uses-global-census@aae0 -- REVIEWED 2026-12-25 CONSOLE27: routines of FileFacts are used; the census counts globals only
  DRagLint.Console.Model,
  DRagLint.Console.OpenAt;

const
  POLL_MS = 100;
  PICK_MS = 300;      { the lists follow the structure once the selection rests }
  BAR_H = 34;
  BAR_STEP = 10000;
  GAP = 5;
  BTN_W = 84;
  FILE_W = 380;
  NUMBER_W = 56;
  SYMBOL_W = 320;
  FILTER_W = 200;
  FORMAT_W = 120;
  STRUCTURE_W = 380;
  TITLES: array[TDLFileList] of string = ('Usages', 'Uses', 'Uses audit', 'Findings');
  NAMES: array[TDLFileList] of string = ('Usages', 'Uses', 'UsesAudit', 'Findings');

constructor TDLFileTab.CreateIn(pParent: TWinControl);
begin
  inherited Create(pParent);
  Parent := pParent;
  Name := 'pnlFile';
  BevelOuter := bvNone;
  Caption := '';
  FQuestions := TDLQuestionList.Create(True);
  FCallServer := TDLCallViewServer.Create;
  BuildControls;
  FPoll := TTimer.Create(Self);
  FPoll.Interval := POLL_MS;
  FPoll.Enabled := False;
  FPoll.OnTimer := Poll;
  FPick := TTimer.Create(Self);
  FPick.Interval := PICK_MS;
  FPick.Enabled := False;
  FPick.OnTimer := PickSymbol;
end;

destructor TDLFileTab.Destroy;
begin
  FreeAndNil(FQuestions);
  FreeAndNil(FCalls); { it still has questions for the server }
  FreeAndNil(FCallServer);
  inherited;
end;

function TDLFileTab.AddBar(const pName: string): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Name := pName;
  Result.Caption := '';
  Result.BevelOuter := bvNone;
  Result.Height := ScaleValue(BAR_H);
  Result.Top := MaxInt div 2; { below the bars that exist }
  Result.Parent := Self;
  Result.Align := alTop;
end;

procedure PlaceInBar(pControl: TControl; pBar: TWinControl; pWidth, pGap: Integer);
begin
  pControl.Left := (pBar.ControlCount + 1) * BAR_STEP; { behind the ones that stand there; nothing is aligned before the bar has a window }
  pControl.Width := pWidth;
  pControl.AlignWithMargins := True;
  pControl.Margins.SetBounds(pGap, pGap, 0, pGap);
  pControl.Parent := pBar;
  pControl.Align := alLeft;
end;

function TDLFileTab.AddEdit(const pName, pCaption: string; pBar: TWinControl; pWidth: Integer): TEdit;
var
  Title: TLabel;
begin
  Result := TEdit.Create(Self);
  Title := TLabel.Create(Self);
  Title.Caption := pCaption;
  Title.FocusControl := Result;
  Title.Layout := tlCenter;
  PlaceInBar(Title, pBar, Title.Width, ScaleValue(GAP));
  Result.Name := pName;
  Result.Text := '';
  Result.OnKeyPress := EditKey;
  PlaceInBar(Result, pBar, ScaleValue(pWidth), ScaleValue(GAP));
end;

procedure TDLFileTab.AddButton(const pName, pCaption: string; pBar: TWinControl; pClick: TNotifyEvent; pWidth: Integer);
var
  Button: TButton;
begin
  Button := TButton.Create(Self);
  Button.Name := pName;
  Button.Caption := pCaption;
  Button.OnClick := pClick;
  PlaceInBar(Button, pBar, ScaleValue(if pWidth > 0 then pWidth else BTN_W), ScaleValue(GAP));
end;

function TDLFileTab.AddList(const pName: string; pParent: TWinControl): TDLRowView;
begin
  Result := TDLRowView.Create(Self);
  Result.Name := pName;
  Result.Parent := pParent;
  Result.Align := alClient;
  Result.OnOpenRow := OpenRow;
end;

procedure TDLFileTab.BuildControls;
var
  Bar: TPanel;
  Split: TSplitter;
  Sheet: TTabSheet;
  List: TDLFileList;
begin
  Bar := AddBar('pnlFilePlace');
  FFile := AddEdit('edtFile', '&File', Bar, FILE_W);
  AddButton('btnFileBrowse', 'Bro&wse...', Bar, BrowseClick);
  FLine := AddEdit('edtFileLine', '&Line', Bar, NUMBER_W);
  FLine.OnChange := LineEdited;
  FColumn := AddEdit('edtFileColumn', 'Colu&mn', Bar, NUMBER_W);
  AddButton('btnFileShow', '&Show', Bar, ShowClick);

  Bar := AddBar('pnlFileSymbol');
  FSymbol := AddEdit('edtFileSymbol', 'S&ymbol', Bar, SYMBOL_W);
  AddButton('btnFileSymbol', '&Ask', Bar, SymbolClick);
  AddButton('btnFileChart', '&Chart', Bar, ChartClick);
  AddButton('btnFileFormat', 'Format metho&d', Bar, FormatClick, FORMAT_W);
  FFilter := AddEdit('edtFileFilter', 'Fil&ter', Bar, FILTER_W);
  FFilter.OnChange := FilterChanged;

  Bar := AddBar('pnlFileCommand');
  FCommand := TEdit.Create(Self);
  FCommand.Name := 'edtFileCommand';
  FCommand.Text := '';
  FCommand.ReadOnly := True;
  FCommand.AlignWithMargins := True;
  FCommand.Margins.SetBounds(ScaleValue(GAP), ScaleValue(GAP), ScaleValue(GAP), ScaleValue(GAP));
  FCommand.Parent := Bar;
  FCommand.Align := alClient;

  FStructure := AddList('lvFileStructure', Self);
  FStructure.MultiSelect := False;
  FStructure.Align := alLeft;
  FStructure.Width := ScaleValue(STRUCTURE_W);
  FStructure.OnSelectItem := StructureSelected;
  Split := TSplitter.Create(Self);
  Split.Name := 'splFile';
  Split.Parent := Self;
  Split.Left := FStructure.Width + 1;
  Split.Align := alLeft;

  FPages := TPageControl.Create(Self);
  FPages.Name := 'pcFile';
  FPages.Parent := Self;
  FPages.Align := alClient;
  Sheet := TTabSheet.Create(Self);
  Sheet.Name := 'tsFileCalls';
  Sheet.Caption := 'Calls';
  Sheet.PageControl := FPages;
  FCalls := TCallViewPanel.CreateIn(Sheet, FCallServer.NewEngine);
  FCalls.OnOpen := OpenPlace;
  for List := Low(TDLFileList) to High(TDLFileList) do
  begin
    Sheet := TTabSheet.Create(Self);
    Sheet.Name := 'tsFile' + NAMES[List];
    Sheet.Caption := TITLES[List];
    Sheet.PageControl := FPages;
    FViews[List] := AddList('lvFile' + NAMES[List], Sheet);
  end;
  Sheet := TTabSheet.Create(Self);
  Sheet.Name := 'tsFileFormat';
  Sheet.Caption := 'Format method';
  Sheet.PageControl := FPages;
  FFormat := TDLFormatPage.CreateIn(Sheet);
  FFormat.OnPlace := MethodPlace;
  FPages.ActivePageIndex := 0;
  FPages.OnChange := PageChanged;
end;

procedure TDLFileTab.Configure(const pEngine, pDb: string);
begin
  FEngine := pEngine;
  FDb := Trim(pDb);
  FCallServer.Configure(FEngine, FDb);
  FFormat.Configure(FEngine);
end;

procedure TDLFileTab.Status(const pText: string);
begin
  if Assigned(FOnStatus) then
    FOnStatus(pText);
end;

function TDLFileTab.IndexArgs: string;
begin
  Result := if FDb = '' then '' else ' --db ' + QuoteArg(FDb);
end;

function TDLFileTab.CurrentFile: string;
begin
  Result := Trim(FFile.Text);
end;

procedure TDLFileTab.Ask(const pArgs: string; const pOnAnswer: TProc<Integer, string>);
begin
  FQuestions.Add(TDLQuestion.Create(FEngine, pArgs, pOnAnswer));
  FPoll.Enabled := True;
end;

procedure TDLFileTab.Poll(pSender: TObject);
begin
  FQuestions.PollAll;
  if FQuestions.Count > 0 then
    Exit;
  FPoll.Enabled := False;
  Status(if FNotice <> '' then FNotice else TPath.GetFileName(CurrentFile) + ': ready');
end;

{ A reason why nothing is shown, and behind it what the IDE left out. }
procedure TDLFileTab.Say(const pText: string);
begin
  Status(if FNotice = '' then pText else pText + '. ' + FNotice);
end;

{ One filter for all lists, so it stays while the user moves from Findings to Usages. }
procedure TDLFileTab.FilterChanged(pSender: TObject);
var
  List: TDLFileList;
begin
  for List := Low(TDLFileList) to High(TDLFileList) do
  begin
    FViews[List].Filter := Trim(FFilter.Text);
    ShowCount(List);
  end;
end;

{ The Calls page stands in front of the lists. }
function TDLFileTab.PageOf(pList: TDLFileList): TTabSheet;
begin
  Result := FPages.Pages[Ord(pList) + 1];
end;

procedure TDLFileTab.ShowCount(pList: TDLFileList);
var
  View: TDLRowView;
begin
  View := FViews[pList];
  PageOf(pList).Caption := if View.ShownCount = View.TotalCount then Format('%s (%d)', [TITLES[pList], View.TotalCount])
    else Format('%s (%d of %d)', [TITLES[pList], View.ShownCount, View.TotalCount]);
end;

procedure TDLFileTab.ShowRows(pList: TDLFileList; const pSet: TDLResultSet; const pArgs: string);
begin
  FViews[pList].ShowSet(pSet, if pArgs = '' then '' else 'drag-lint ' + pArgs);
  ShowCount(pList);
  PageChanged(FPages);
end;

{ A list whose command failed or gave no list shows its reason as its only row: an empty list would say "none". }
{ The rows of uses-audit name a line but not the file: it is the one that was asked about. }
procedure InFile(var pSet: TDLResultSet; const pFile: string);
var
  I: Integer;
begin
  for I := 0 to High(pSet.Rows) do
    pSet.Rows[I].FileName := pFile;
end;

procedure TDLFileTab.FillList(pList: TDLFileList; const pArgs: string);
begin
  PageOf(pList).Caption := TITLES[pList] + ' ...';
  Ask(pArgs,
    procedure(pExit: Integer; pText: string)
    var
      Rows: TDLResultSet;
      Known: Boolean;
    begin
      Known := if pList = flUses then SqlRows(pText, CurrentFile, Rows) else ParseResultRows(pText, Rows);
      if Known and (pList = flUsesAudit) then
        InFile(Rows, CurrentFile);
      if Known then
        ShowRows(pList, Rows, pArgs)
      else
      begin
        Rows := Default(TDLResultSet);
        Rows.Columns := ['message'];
        SetLength(Rows.Rows, 1);
        Rows.Rows[0].Cells := [Format('exit %d: %s', [pExit, pText.Trim])];
        FViews[pList].ShowSet(Rows, 'drag-lint ' + pArgs);
        PageOf(pList).Caption := TITLES[pList] + ' (?)';
        PageChanged(FPages);
      end;
    end);
end;

procedure TDLFileTab.ShowSymbol(const pSymbol: string);
begin
  FSymbol.Text := pSymbol;
  if pSymbol = '' then
  begin
    ShowRows(flUsages, Default(TDLResultSet), '')
  end
  else
    FillList(flUsages, 'usages --name ' + QuoteArg(pSymbol) + IndexArgs + ' --json');
end;

{ An old IDE hands over the line and the word, not the column. }
function ColumnInFile(const pFile: string; pLine: Integer; const pWord: string): Integer;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    TSourceFile.LoadLines(Lines, pFile);
    Result := if (pLine > 0) and (pLine <= Lines.Count) then ColumnOfWord(Lines[pLine - 1], pWord) else 0;
  finally
    Lines.Free;
  end;
end;

{ The column belongs to the line: a line typed by hand starts without one. }
procedure TDLFileTab.LineEdited(pSender: TObject);
begin
  if FPlacing then
    Exit;
  FColumn.Text := '';
  FMethod := '';
end;

procedure TDLFileTab.SetPlace(pLine, pColumn: Integer);
begin
  FPlacing := True;
  try
    FLine.Text := if pLine > 0 then pLine.ToString else '';
    FColumn.Text := if pColumn > 0 then pColumn.ToString else '';
  finally
    FPlacing := False;
  end;
end;

{ A symbol known by its name only: its place, when this unit has exactly one. }
procedure TDLFileTab.PlaceOfSymbol(const pSymbol: string);
var
  Line, Count: Integer;
begin
  FMethod := pSymbol;
  Line := LineOfName(FOutline, pSymbol, Count);
  SetPlace(Line, ColumnInFile(CurrentFile, Line, pSymbol.Substring(pSymbol.LastIndexOf('.') + 1)));
  if (FNotice = '') and (Count <> 1) then
    FNotice := if Count = 0 then Format('%s was looked up by its name; %s does not declare it', [pSymbol, TPath.GetFileName(CurrentFile)])
      else Format('%s stands for %d symbols of this unit; give the line to choose one', [pSymbol, Count]);
end;

{ The symbol under the cursor: what the position binds, else pElse. }
procedure TDLFileTab.ShowPosition(const pElse: string);
begin
  Ask('usages --in ' + QuoteArg(CurrentFile) + ' --line ' + Trim(FLine.Text) + ' --col ' + Trim(FColumn.Text) + IndexArgs + ' --json',
    procedure(pExit: Integer; pText: string)
    var
      Symbol: string;
    begin
      Symbol := BoundSymbol(pText);
      ShowSymbol(if Symbol <> '' then Symbol else pElse);
    end);
end;

procedure TDLFileTab.ShowAt(const pFile: string; pLine, pColumn: Integer; const pWord, pNotice: string);
var
  Args: string;
  Column: Integer;
begin
  FPick.Enabled := False;
  FNotice := pNotice;
  FMethod := if pLine > 0 then '' else pWord;
  FOutline := '';
  FFile.Text := pFile;
  Column := if (pColumn > 0) or not TFile.Exists(pFile) then pColumn else ColumnInFile(pFile, pLine, pWord);
  { a line without a column is asked about from its start }
  SetPlace(pLine, if (pLine > 0) and (Column = 0) then 1 else Column);
  FSymbol.Text := pWord;
  if (FEngine = '') or not TFile.Exists(pFile) then
  begin
    Say(if FEngine = '' then 'no engine found' else 'file not found: ' + pFile);
    Exit;
  end;
  if FDb = '' then
  begin
    Say('no index: open the project of ' + pFile + ' first');
    Exit;
  end;
  FQuestions.Clear;
  Status('reading ' + pFile);
  if pLine > 0 then
    FCalls.Session.MoveTo(pFile, pLine, if Column > 0 then Column else 1)
  else
    FCalls.Session.ShowName(pFile, pWord);
  Args := 'outline --in ' + QuoteArg(pFile) + IndexArgs + ' --json';
  Ask(Args,
    procedure(pExit: Integer; pText: string)
    var
      Rows: TDLResultSet;
    begin
      if not OutlineRows(pText, pFile, Rows) then
      begin
        Rows.Columns := ['message'];
        SetLength(Rows.Rows, 1);
        Rows.Rows[0].Cells := [Format('exit %d: %s', [pExit, pText.Trim])];
      end;
      FFilling := True;
      try
        FStructure.ShowSet(Rows, 'drag-lint ' + Args);
      finally
        FFilling := False;
      end;
      FOutline := pText;
      if (pLine = 0) and (pWord <> '') then
        PlaceOfSymbol(pWord);
      var ByLine: string := if pWord <> '' then pWord else SymbolAtLine(pText, pLine);
      if (pLine > 0) and (Column > 0) then
        ShowPosition(ByLine)
      else
        ShowSymbol(ByLine);
    end);
  FillList(flUses, 'sql --query ' + QuoteArg(UsesQuery(pFile)) + IndexArgs + ' --json');
  FillList(flUsesAudit, 'uses-audit ' + QuoteArg(pFile) + IndexArgs + ' --format json');
  FillList(flFindings, 'lint ' + QuoteArg(pFile) + IndexArgs + ' --json');
end;

procedure TDLFileTab.ShowLines(const pLines: TArray<string>);
var
  Rows: TDLResultSet;
begin
  Rows := Default(TDLResultSet);
  Rows.Columns := ['message'];
  SetLength(Rows.Rows, Length(pLines));
  for var I: Integer := 0 to High(pLines) do
    Rows.Rows[I].Cells := [pLines[I]];
  FFilling := True;
  try
    FStructure.ShowSet(Rows, '');
  finally
    FFilling := False;
  end;
end;

procedure TDLFileTab.Reload;
begin
  FCallServer.Restart;
  FCalls.Session.Refresh;
  if CurrentFile <> '' then
    ShowClick(nil);
end;

procedure TDLFileTab.ShowClick(pSender: TObject);
begin
  ShowAt(CurrentFile, StrToIntDef(Trim(FLine.Text), 0), StrToIntDef(Trim(FColumn.Text), 0), '', '');
end;

procedure TDLFileTab.SymbolClick(pSender: TObject);
begin
  FPick.Enabled := False;
  if FEngine = '' then
    Exit;
  FNotice := '';
  if Trim(FSymbol.Text) <> '' then
    PlaceOfSymbol(Trim(FSymbol.Text));
  FCalls.Session.ShowName(CurrentFile, FSymbol.Text);
  ShowSymbol(Trim(FSymbol.Text));
end;

{ A method chosen in the list is known by its name; its line there is the one of the declaration. }
function TDLFileTab.MethodPlace: TDLMethodPlace;
begin
  Result.FileName := CurrentFile;
  Result.Line := BodyLineOf(FOutline, StrToIntDef(Trim(FLine.Text), 0));
  Result.QName := MethodNameIn(FMethod, CurrentFile);
end;

procedure TDLFileTab.FormatMethod;
begin
  FPages.ActivePageIndex := FPages.PageCount - 1;
  PageChanged(FPages);
  FFormat.PreviewCurrent;
end;

procedure TDLFileTab.UndoFormat;
begin
  FPages.ActivePageIndex := FPages.PageCount - 1;
  PageChanged(FPages);
  FFormat.Undo;
end;

procedure TDLFileTab.FormatClick(pSender: TObject);
begin
  FormatMethod;
end;

procedure TDLFileTab.ChartClick(pSender: TObject);
begin
  if Trim(FSymbol.Text) = '' then
    Status('name a symbol first')
  else if Assigned(FOnChart) then
    FOnChart('ask butterfly --target ' + QuoteArg(Trim(FSymbol.Text)));
end;

procedure TDLFileTab.BrowseClick(pSender: TObject);
var
  Dialog: TOpenDialog;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := 'Delphi source|*.pas;*.dpr;*.dpk;*.inc|All files|*.*';
    Dialog.FileName := CurrentFile;
    if Dialog.Execute then
      ShowAt(Dialog.FileName, 0, 0, '', '');
  finally
    Dialog.Free;
  end;
end;

procedure TDLFileTab.EditKey(pSender: TObject; var pKey: Char);
begin
  if pKey <> #13 then
    Exit;
  pKey := #0;
  if pSender = FFilter then
    Exit;
  if pSender = FSymbol then
    SymbolClick(pSender)
  else
    ShowClick(pSender);
end;

{ The command behind the list in front. }
procedure TDLFileTab.PageChanged(pSender: TObject);
begin
  FCommand.Text := if not InRange(FPages.ActivePageIndex - 1, Ord(Low(TDLFileList)), Ord(High(TDLFileList))) then '' else FViews[TDLFileList(FPages.ActivePageIndex - 1)].Command;
end;

procedure TDLFileTab.StructureSelected(pSender: TObject; pItem: TListItem; pSelected: Boolean);  // dl:ok boolean-flag-parameter@8eac -- REVIEWED 2026-12-25 CONSOLE27: the signature of TLVSelectItemEvent
begin
  if FFilling or not pSelected then
    Exit;
  FPick.Enabled := False; { starts the wait again }
  FPick.Enabled := True;
end;

procedure TDLFileTab.PickSymbol(pSender: TObject);
var
  Row: TDLResultRow;
begin
  FPick.Enabled := False;
  if FStructure.SelectedRow(Row) and (Length(Row.Cells) > OUTLINE_QNAME_CELL) then
  begin
    if not FCalls.Session.Pinned then
      FCalls.Session.ShowName(CurrentFile, Row.Cells[OUTLINE_QNAME_CELL]);
    FNotice := '';
    FMethod := Row.Cells[OUTLINE_QNAME_CELL];
    SetPlace(Row.Line, ColumnInFile(CurrentFile, Row.Line, Row.Cells[OUTLINE_NAME_CELL]));
    ShowSymbol(Row.Cells[OUTLINE_QNAME_CELL]);
  end;
end;

procedure TDLFileTab.OpenPlace(const pFile: string; pLine: Integer);
begin
  OpenAt(pFile, pLine);
  Status('opened ' + pFile + ':' + pLine.ToString);
end;

procedure TDLFileTab.OpenRow(const pRow: TDLResultRow);
begin
  if pRow.FileName <> '' then
  begin
    OpenPlace(pRow.FileName, pRow.Line);
  end;
end;

end.
