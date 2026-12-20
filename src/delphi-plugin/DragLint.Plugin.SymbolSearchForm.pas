unit DragLint.Plugin.SymbolSearchForm;

{ v0.33 Symbol Search form.
  Modal TForm with a debounced TEdit that queries drag-lint for symbols
  matching the typed text.  Enter on a selected row returns the location
  as "file:line"; ESC returns empty string.

  Call ShowSymbolSearch() from the main IDE thread only. }

interface

uses
  System.Classes
  , Vcl.Controls
  ;

/// <summary><!-- drag-lint:auto sum -->---- ShowSymbolSearch ----</summary>
/// <param name="AExePath"><!-- drag-lint:auto type -->const string</param>
/// <param name="ADbPath"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: ''; Handler.GetResult.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeSymbolSearch (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.SymbolSearchForm.TSymbolSearchHandler.Create, DragLint.Plugin.SymbolSearchForm.TSymbolSearchHandler.GetResult</para>
/// <para>UI thread only -- touches Form</para>
/// <seealso cref="DragLint.Plugin.SymbolSearchForm.TSymbolSearchHandler.Create"/>
/// <seealso cref="DragLint.Plugin.SymbolSearchForm.TSymbolSearchHandler.GetResult"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ShowSymbolSearch(const AExePath, ADbPath: string): string;

{ v0.42: build the symbol-search UI embedded in a dock-panel tab (non-modal).
  Double-click / Enter opens the symbol's source instead of returning a result.
  ADbArgs is a pre-built ' --db "x" --db "y"' string (multi-DB). }
/// <summary><!-- drag-lint:auto sum -->v0.42: build the symbol-search UI embedded in a
/// dock-panel tab (non-modal). Double-click / Enter opens the symbol's source instead of
/// returning a result. ADbArgs is a pre-built ' --db "x" --db "y"' string (multi-DB).</summary>
/// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
/// <param name="AParent"><!-- drag-lint:auto type -->TWinControl</param>
/// <param name="AExePath"><!-- drag-lint:auto type -->const string</param>
/// <param name="ADbArgs"><!-- drag-lint:auto type -->const string</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DragLint.Plugin.SymbolSearchForm.TSymbolSearchHandler.Create</para>
/// <para>UI thread only -- touches AParent</para>
/// <seealso cref="DragLint.Plugin.SymbolSearchForm.TSymbolSearchHandler.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CreateEmbeddedSymbolSearch(AOwner: TComponent; AParent: TWinControl; const AExePath, ADbArgs: string);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , DragLint.Plugin.SymbolRow
  , Vcl.Forms
  , Vcl.ComCtrls
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , Winapi.Windows
  , ToolsAPI
  , DragLint.Plugin.HoverForm
  , DragLint.Plugin.CliAsync
  , DragLint.Plugin.Settings
  ; { OpenSourceAt }

{ ---- TSymbolSearchForm ---- }

const
  SYMBOL_SEARCH_STALL_MS = 15000;
  MODE_BOX_W   = 130;
  MODE_BOX_GAP = 4;

type
  TSymbolItem = record
    QName   : string ;
    Kind    : string ;
    FilePath: string ;
    Line    : Integer;
    DbLabel : string ; { which index the hit is from }
  end;

  TSymbolSearchHandler = class(TComponent)
    private
      FForm     : TForm               ;
      FEdit     : TEdit               ;
      FList     : TListView           ;
      FLblStatus: TLabel              ;
      FTimer    : TTimer              ;
      FExePath  : string              ;
      FDbPath   : string              ;
      FQueryText: string              ;
      FGen      : Integer             ; { latest search; a run of an older one is ignored }
      FShown    : Integer             ; { rows listed so far for this search }
      FCut      : Boolean             ; { some database had more rows than were shown }
      FMode     : TComboBox           ; { 1.70: where the typed letters must sit in the name }
      FDbArgs   : string              ; { v0.42: full ' --db "..." --db "..."' (multi-DB) }
      FEmbedded : Boolean             ; { v0.42: tab mode -> open source instead of modal }
      FResult   : string              ;
      FItems    : array of TSymbolItem;
      FRun      : TCliRunSlot         ; { the search in flight; a newer one supersedes it }
      procedure TimerFired  (Sender: TObject);
      procedure EditChange  (Sender: TObject);
      procedure ModeChanged (Sender: TObject);
      procedure BuildModeBox;
      procedure RunDbAt(AGen: Integer; const ADbs: TArray<string>; AIndex: Integer; const ASql, AFallbackSql: string;
        AFallback: Boolean);
      procedure AddRows(const ADbLabel: string; const ARows: TArray<TSymbolRow>);
      procedure ListDblClick(Sender: TObject);
      procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure Accept;
      procedure RunSearch(const AText: string);

    public
      constructor Create(AOwner: TComponent; AForm: TForm; AEdit: TEdit; AList: TListView; ALblStatus: TLabel; const AExePath, ADbPath: string); reintroduce;
      destructor Destroy; override;
      function GetResult: string;
  end;

{ ---- TSymbolSearchHandler ---- }

constructor TSymbolSearchHandler.Create(AOwner: TComponent; AForm: TForm; AEdit: TEdit; AList: TListView; ALblStatus: TLabel; const AExePath, ADbPath: string);
begin
  inherited Create(AOwner);
  FForm     := AForm;
  FEdit     := AEdit;
  FList     := AList;
  FLblStatus:= ALblStatus;
  FExePath  := AExePath;
  FDbPath   := ADbPath;
  if ADbPath <> '' then FDbArgs:= Format(' --db "%s"', [ADbPath])
  else FDbArgs:= '';
  FEmbedded:= False;
  FResult  := '';
  FRun     := TCliRunSlot.Create;

  FTimer:= TTimer.Create(Self);
  FTimer.Interval:= 300;
  FTimer.Enabled := False;
  FTimer.OnTimer := TimerFired;

  FEdit.OnChange  := EditChange;
  BuildModeBox;
  FList.OnDblClick:= ListDblClick;
  if FForm <> nil then FForm.OnKeyDown:= FormKeyDown;

  { v0.49: opt these controls out of VCL Styles so their WndProc/paint never calls
    TStyleManager.GetStyle -- that AV'd inside the IDE's theme engine during the
    search timer's repaint (under some IDE themes / RDP). Best-effort + guarded. }
  try
    if FForm      <> nil then FForm.StyleElements      := [];
    if FEdit      <> nil then FEdit.StyleElements      := [];
    if FList      <> nil then FList.StyleElements      := [];
    if FLblStatus <> nil then FLblStatus.StyleElements := [];
  except
  end;
end; // constructor

destructor TSymbolSearchHandler.Destroy;
begin
  FRun.Free;  { abandons the run in flight: its answer never reaches a dead handler }
  inherited Destroy;
end;

function TSymbolSearchHandler.GetResult: string;
begin
  Result:= FResult;
end;

procedure TSymbolSearchHandler.BuildModeBox;
begin
  FMode:= TComboBox.Create(Self);
  FMode.Parent:= FEdit.Parent;
  FMode.Style := csDropDownList;
  FMode.Items.Add('Anywhere in order');
  FMode.Items.Add('Contains');
  FMode.Items.Add('Starts with');
  FMode.Hint:= 'Where the typed letters must sit in the symbol name';
  FMode.ShowHint:= True;
  FMode.ItemIndex:= EnsureRange(LoadSettings.SymbolSearchMode, 0, FMode.Items.Count - 1);
  if FEdit.Align = alTop then
  begin
    FMode.Align:= alTop;
    FMode.Top  := FEdit.Top + FEdit.Height;
  end
  else
  begin
    FEdit.Width:= FEdit.Width - MODE_BOX_W - MODE_BOX_GAP;
    FMode.SetBounds(FEdit.Left + FEdit.Width + MODE_BOX_GAP, FEdit.Top, MODE_BOX_W, FEdit.Height);  // dl:ok control-fixed-bounds@6447 -- REVIEWED 2026-12-17 NITS: one-off placement of the selector beside the edit; both controls are anchored
    FMode.Anchors:= [akTop, akRight];
  end;
  FMode.OnChange:= ModeChanged;
end;

procedure TSymbolSearchHandler.ModeChanged(Sender: TObject);
var
  LSet: TDragLintSettings;
begin
  LSet:= LoadSettings;
  LSet.SymbolSearchMode:= FMode.ItemIndex;
  SaveSettings(LSet);
  FTimer.Enabled:= False;
  RunSearch(FEdit.Text);
end;
procedure TSymbolSearchHandler.EditChange(Sender: TObject);
begin
  FTimer.Enabled:= False;
  FTimer.Enabled:= True;
end;

procedure TSymbolSearchHandler.TimerFired(Sender: TObject);
begin
  FTimer.Enabled:= False;
  RunSearch(FEdit.Text);
end;

procedure TSymbolSearchHandler.RunSearch(const AText: string);
var
  LDbs: TArray<string>;
begin
  { v0.49: defensive -- the timer can fire after the form/controls are gone, and
    the IDE's VCL Styles (TStyleManager.GetStyle) can AV during a styled repaint
    of these controls under some themes / RDP. Guard nils and NEVER force a
    synchronous repaint here (FForm.Update was the AV trigger), and wrap every
    caption set so a theming fault can't crash the IDE. }
  if (FList = nil) or (FLblStatus = nil) then Exit;
  if (FExePath = '') or (Trim(AText) = '') then
  begin
    FRun.Cancel;
    FList.Items.Clear;
    SetLength(FItems, 0);
    try FLblStatus.Caption:= 'Type to search...'; except end;
    Exit;
  end;

  try FLblStatus.Caption:= 'Searching...'; except end;

  { IDE-MAINTHREAD-CLI: this ran on the main thread off a 300 ms timer, so every
    pause in typing froze the IDE for the length of a query. }
  FQueryText:= Trim(AText);
  LDbs:= SplitSearchDbs(FDbArgs);
  if Length(LDbs) = 0 then
  begin
    try FLblStatus.Caption:= 'No project index found - run Lint Buffer or set the DB in settings.'; except end;  // dl:ok empty-except@e961,try-except-swallowed@e961 -- REVIEWED 2026-12-17 NITS: a theming fault while setting a caption must never reach the IDE (v0.49 rule of this unit)
    Exit;
  end;
  { 1.70: every database the old `query --name` call searched, one `sql` run each, project first and the slow
    library last; each answer is listed as soon as it arrives. FRun.Start cancels the run in flight, and FGen makes a
    superseded chain drop its late answers, so the latest search wins over all of them. }
  Inc(FGen);
  FShown:= 0;
  FCut:= False;
  FList.Items.Clear;
  SetLength(FItems, 0);
  RunDbAt(FGen, LDbs, 0, BuildSymbolSql(AText, TSymbolMatchMode(FMode.ItemIndex)),
    BuildSymbolSql(AText, TSymbolMatchMode(FMode.ItemIndex), False), False);
end; // procedure

{ 1.71 NAMESTABLE: ASql reads symbol_names; an index built before 1.71 answers "no such table", and the same
  database runs again with AFallbackSql (AFallback True). The next database starts with ASql again. }
procedure TSymbolSearchHandler.RunDbAt(AGen: Integer; const ADbs: TArray<string>; AIndex: Integer;
  const ASql, AFallbackSql: string; AFallback: Boolean);
var
  LDbs     : TArray<string>;
  LSql     : string;
  LFallback: string;
  LDb      : string;
begin
  LDbs     := ADbs;
  LSql     := ASql;
  LFallback:= AFallbackSql;
  LDb      := ADbs[AIndex];
  FRun.Start(Format('"%s" sql --query "%s" --db "%s" --json', [FExePath, if AFallback then AFallbackSql else ASql, LDb]),
    SYMBOL_SEARCH_STALL_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    var
      LRows: TArray<TSymbolRow>;
    begin
      if (AGen <> FGen) or (FList = nil) then Exit;
      if AExitCode < 0 then
      begin
        try FLblStatus.Caption:= 'Failed to spawn drag-lint.exe'; except end;  // dl:ok empty-except@aede,try-except-swallowed@aede -- REVIEWED 2026-12-17 NITS: a theming fault while setting a caption must never reach the IDE (v0.49 rule of this unit)
        Exit;
      end;
      if (not AFallback) and SymbolSqlNeedsFallback(AOutput) then
      begin
        RunDbAt(AGen, LDbs, AIndex, LSql, LFallback, True);
        Exit;
      end;
      if ParseSymbolSqlRows(AOutput, LRows) then AddRows(SearchDbLabel(LDb), LRows);
      if AIndex < High(LDbs) then
      begin
        try FLblStatus.Caption:= Format('%d result(s) - still searching %s...', [FShown, SearchDbLabel(LDbs[AIndex + 1])]); except end;  // dl:ok empty-except@d73a,try-except-swallowed@d73a -- REVIEWED 2026-12-17 NITS: a theming fault while setting a caption must never reach the IDE (v0.49 rule of this unit)
        RunDbAt(AGen, LDbs, AIndex + 1, LSql, LFallback, False);
      end
      else if FCut then
        try FLblStatus.Caption:= Format('first %d results - list cut, type more letters', [FShown]); except end  // dl:ok empty-except@2263,try-except-swallowed@2263 -- REVIEWED 2026-12-17 NITS: a theming fault while setting a caption must never reach the IDE (v0.49 rule of this unit)
      else
        try FLblStatus.Caption:= Format('%d result(s)', [FShown]); except end;  // dl:ok empty-except@8993,try-except-swallowed@8993 -- REVIEWED 2026-12-17 NITS: a theming fault while setting a caption must never reach the IDE (v0.49 rule of this unit)
    end);
end;

{ Lists the rows of one database after those already shown, up to SYMBOL_RESULT_CAP in all. }
procedure TSymbolSearchHandler.AddRows(const ADbLabel: string; const ARows: TArray<TSymbolRow>);
var
  I   : Integer;
  Item: TListItem;
begin
  FList.Items.BeginUpdate;
  try
    for I:= 0 to High(ARows) do  // dl:ok index-loop-to-for-in@90c0 -- REVIEWED 2026-12-17 NITS: the index is used for FItems[] as well
    begin
      if FShown >= SYMBOL_RESULT_CAP then
      begin
        FCut:= True;
        Break;
      end;
      SetLength(FItems, FShown + 1);
      FItems[FShown].QName   := ARows[I].QName;
      FItems[FShown].Kind    := ARows[I].Kind;
      FItems[FShown].FilePath:= ARows[I].FilePath;
      FItems[FShown].Line    := ARows[I].Line;
      FItems[FShown].DbLabel := ADbLabel;
      Item:= FList.Items.Add;
      Item.Caption:= ARows[I].QName;
      Item.SubItems.Add(ARows[I].Kind);
      Item.SubItems.Add(Format('%s:%d', [ExtractFileName(ARows[I].FilePath), ARows[I].Line]));
      Item.SubItems.Add(ADbLabel);
      Inc(FShown);
    end;
  finally
    FList.Items.EndUpdate;
  end;
end; // procedure

procedure TSymbolSearchHandler.Accept;
var
  Idx: Integer;
begin
  if FList.Selected = nil then Exit;
  Idx:= FList.Selected.Index;
  if (Idx < 0) or (Idx >= Length(FItems)) then Exit;
  if FEmbedded then
  begin
    { tab mode: jump the editor straight to the symbol's definition }
    if FItems[Idx].FilePath <> '' then OpenSourceAt(FItems[Idx].FilePath, FItems[Idx].Line);
    Exit;
  end;
  FResult:= Format('%s:%d', [FItems[Idx].FilePath, FItems[Idx].Line]);
  if FForm <> nil then FForm.ModalResult:= mrOk;
end;

procedure TSymbolSearchHandler.ListDblClick(Sender: TObject);
begin
  Accept;
end;

procedure TSymbolSearchHandler.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = 13 then
  begin
    Key:= 0;
    Accept;
  end
  else if Key = 27 then
  begin
    Key    := 0;
    FResult:= '';
    FForm.ModalResult:= mrCancel;
  end;
end;

{ ---- ShowSymbolSearch ---- }

function ShowSymbolSearch(const AExePath, ADbPath: string): string;
var
  Form     : TForm               ;
  Edit     : TEdit               ;
  List     : TListView           ;
  LblStatus: TLabel              ;
  Handler  : TSymbolSearchHandler;
  Col      : TListColumn         ;
const
  FORM_W = 620;
  FORM_H = 480;
  MARGIN = 8;
  EDIT_H = 24;
  STAT_H = 20;
begin
  Result:= '';
  Form:= TForm.Create(nil);
  try
    Form.Caption    := 'drag-lint Symbol Search';
    Form.BorderStyle:= bsDialog;
    Form.Position   := poScreenCenter;
    Form.Width      := FORM_W;
    Form.Height     := FORM_H;
    Form.KeyPreview := True;

    Edit:= TEdit.Create(Form);
    Edit.Parent:= Form;
    Edit.Left  := MARGIN;
    Edit.Top   := MARGIN;
    Edit.Width:= FORM_W - MARGIN * 2 - 16;
    Edit.Height:= EDIT_H;
    Edit.Anchors:= [akLeft, akTop, akRight];
    Edit.TextHint:= 'Type symbol name...';

    List:= TListView.Create(Form);
    List.Parent:= Form;
    List.Left  := MARGIN;
    List.Top:= MARGIN + EDIT_H + 6;
    List.Width:= FORM_W - MARGIN * 2 - 16;
    List.Height:= FORM_H - MARGIN * 3 - EDIT_H - STAT_H - 32;
    List.Anchors:= [akLeft, akTop, akRight, akBottom];
    List.ViewStyle    := vsReport;
    List.ReadOnly     := True;
    List.FullDrag     := False;
    List.HideSelection:= False;
    List.RowSelect    := True;

    Col:= List.Columns.Add;
    Col.Caption:= 'Qualified Name';
    Col.Width  := 240;

    Col:= List.Columns.Add;
    Col.Caption:= 'Kind';
    Col.Width  := 80;

    Col:= List.Columns.Add;
    Col.Caption:= 'Location';
    Col.Width  := 200;

    Col:= List.Columns.Add;
    Col.Caption:= 'Index';
    Col.Width  := 110;

    LblStatus:= TLabel.Create(Form);
    LblStatus.Parent:= Form;
    LblStatus.Left  := MARGIN;
    LblStatus.Top:= FORM_H - STAT_H - MARGIN - 16;
    LblStatus.Width:= FORM_W - MARGIN * 2 - 16;
    LblStatus.Anchors:= [akLeft, akBottom, akRight];
    LblStatus.Caption := 'Type to search...';
    LblStatus.AutoSize:= False;

    Handler:= TSymbolSearchHandler.Create(Form, Form, Edit, List, LblStatus, AExePath, ADbPath);

    if Form.ShowModal = mrOk then Result:= Handler.GetResult;
  finally
    Form.Free;
  end; // try
end; // function

{ ---- CreateEmbeddedSymbolSearch (dock tab) ---- }

procedure CreateEmbeddedSymbolSearch(AOwner: TComponent; AParent: TWinControl; const AExePath, ADbArgs: string);
var
  Edit     : TEdit               ;
  List     : TListView           ;
  LblStatus: TLabel              ;
  Handler  : TSymbolSearchHandler;
  Col      : TListColumn         ;
begin
  Edit:= TEdit.Create(AOwner);
  Edit.Parent  := AParent;
  Edit.Align   := alTop;
  Edit.TextHint:= 'Type symbol name...';

  LblStatus:= TLabel.Create(AOwner);
  LblStatus.Parent  := AParent;
  LblStatus.Align   := alBottom;
  LblStatus.Layout  := tlCenter;
  LblStatus.Caption := 'Type to search...';
  LblStatus.AutoSize:= False;
  LblStatus.Height  := 18;

  List:= TListView.Create(AOwner);
  List.Parent       := AParent;
  List.Align        := alClient;
  List.ViewStyle    := vsReport;
  List.ReadOnly     := True;
  List.HideSelection:= False;
  List.RowSelect    := True;

  Col:= List.Columns.Add;
  Col.Caption:= 'Qualified Name';
  Col.Width  := 240;
  Col:= List.Columns.Add;
  Col.Caption:= 'Kind';
  Col.Width  := 80;
  Col:= List.Columns.Add;
  Col.Caption:= 'Location';
  Col.Width  := 200;
  Col:= List.Columns.Add;
  Col.Caption:= 'Index';
  Col.Width  := 110;

  { Owner = AOwner so the handler lives as long as the dock frame. FForm = nil
    (no modal host); double-click opens the source via OpenSourceAt. }
  Handler:= TSymbolSearchHandler.Create(AOwner, nil, Edit, List, LblStatus, AExePath, '');
  Handler.FDbArgs  := ADbArgs;
  Handler.FEmbedded:= True;
end; // procedure

end.
