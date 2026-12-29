unit DragLint.Plugin.SearchForm;

{ Unified Search dock tab: Kind (Symbol/Text/Usages) + query + one flat grid.
  Spawns drag-lint --json, parses via SearchParse, fills a TListView, jumps to
  source on activate. Never shows raw JSON / debug. }

interface

uses
  System.Classes, Vcl.Controls;

/// <summary>Build the Search UI into AParent (a dock tab). Controls are owned
/// by AOwner so they live/die with the dock frame.</summary>
/// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
/// <param name="AParent"><!-- drag-lint:auto type -->TWinControl</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.TDragLintDockFrame.HandleInitTimer (DragLint.Plugin.DockForm.pas)</para>
/// <para>Calls: DragLint.Plugin.SearchForm.FitCombo, DragLint.Plugin.SearchForm.TSearchHandler.Create, DragLint.Plugin.SearchForm.TSearchHandler.RebuildColumns, DragLint.Plugin.SearchForm.TSearchHandler.Reconfigure, DragLint.Plugin.WindowFit.FitHeight, DragLint.Plugin.WindowFit.FitWidth</para>
/// <para>UI thread only -- touches AParent</para>
/// <seealso cref="DragLint.Plugin.SearchForm.FitCombo"/>
/// <seealso cref="DragLint.Plugin.SearchForm.TSearchHandler.Create"/>
/// <seealso cref="DragLint.Plugin.SearchForm.TSearchHandler.RebuildColumns"/>
/// <seealso cref="DragLint.Plugin.SearchForm.TSearchHandler.Reconfigure"/>
/// <seealso cref="DragLint.Plugin.WindowFit.FitHeight"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CreateEmbeddedSearch(AOwner: TComponent; AParent: TWinControl);

implementation

uses
  DragLint.Plugin.HintText,
  System.SysUtils, System.Generics.Collections,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Winapi.Windows,
  DragLint.Plugin.CliAsync, DragLint.Plugin.ProcRun,
  DragLint.Plugin.SearchParse, // dl:unit DragLint.Plugin.SearchParse accepted -- SEARCH_SCOPE_DEFAULT is the scope an out-of-range index falls back to; it travels with the parser that maps a scope index to its word
  DragLint.Plugin.HoverForm, DragLint.Plugin.DbResolver, DragLint.Plugin.Settings,
  DragLint.Plugin.ExeResolver, // dl:unit DragLint.Plugin.ExeResolver accepted -- ENGINE_NOT_FOUND_MSG is the text the resolver refusal is reported with; it travels with the resolver
  DragLint.Plugin.UsagesForm, DragLint.Plugin.WindowFit; // dl:unit DragLint.Plugin.WindowFit accepted -- the measures of every window built in code
const
  USAGES_STALL_MS = 30000;
  SEARCH_STALL_MS = 15000;
  { pixels at 96 dpi: the columns, the combos and buttons (at least), the rows }
  FIRST_COL_W    = 90;
  NAME_COL_W     = 280;
  LOCATION_COL_W = 480; { a full path }
  KIND_W         = 90;
  FILTER_W       = 110;
  OPTION_W       = 100;
  SOURCE_W       = 90;
  CHECK_W        = 90;
  BUTTON_W       = 70;
  ROW_H          = 28;
  ROW_EXTRA      = 10;
  STATUS_H       = 18;
  STATUS_EXTRA   = 4;

type
  TSearchHandler = class(TComponent)
  private
    FRun       : TCliRunSlot; { the search in flight; a newer one supersedes it }
  public
    FKind      : TComboBox ;
    FQuery     : TEdit     ;
    FBtn       : TButton   ;
    FAdvChk    : TCheckBox ;
    FAdvPanel  : TPanel    ;
    FKindFilter: TComboBox ;
    FTextMode  : TComboBox ;
    FTextSource: TComboBox ;
    FWidth     : TComboBox ;
    FScope     : TComboBox ; { 1.52 BK-SCOPEUI: the Usages kind's scope, as in the Find Usages panel }
    FList      : TListView ;
    FStatus    : TLabel    ;
    FDebounce  : TTimer    ;
    FRows      : TSearchRows;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function ResolveExe: string;
    function DbArgs: string;
    function CurrentKind: string;
    procedure Reconfigure;
    procedure RebuildColumns;
    procedure RunSearch;
    procedure ShowResult(AExitCode: Integer; const AOutput, AKind, AQuery, ADbArgs: string);
    procedure Fill(const ARows: TSearchRows);
    procedure SetEmpty(const AMsg: string);
    procedure KindChange(Sender: TObject);
    procedure AdvChange(Sender: TObject);
    procedure AdvControlChange(Sender: TObject);
    procedure QueryKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure QueryChange(Sender: TObject);
    procedure DebounceFired(Sender: TObject);
    procedure BtnClick(Sender: TObject);
    procedure ListActivate(Sender: TObject);
  end;

constructor TSearchHandler.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FRun:= TCliRunSlot.Create;
end;

destructor TSearchHandler.Destroy;
begin
  FRun.Free;  { abandons the run in flight: its answer never reaches a dead handler }
  inherited Destroy;
end;

function TSearchHandler.ResolveExe: string;
begin
  Result:= EngineExeOrEmpty;
end;

function TSearchHandler.DbArgs: string;
var Dbs: TArray<string>; P: string;
begin
  Result:= '';
  try Dbs:= ResolveActiveIndexDbs(LoadSettings); except SetLength(Dbs, 0); end;
  for P in Dbs do if P <> '' then Result:= Result + Format(' --db "%s"', [P]);
end;

function TSearchHandler.CurrentKind: string;
begin
  case FKind.ItemIndex of
    1: Result:= 'Text';
    2: Result:= 'Usages';
    else Result:= 'Symbol';
  end;
end;

procedure TSearchHandler.Reconfigure;
var K: string;
begin
  K:= CurrentKind;
  FKindFilter.Visible:= (K = 'Symbol');
  FTextMode  .Visible:= (K = 'Text');
  FTextSource.Visible:= (K = 'Text');
  FWidth     .Visible:= (K = 'Usages');
  FScope     .Visible:= (K = 'Usages');
end;

procedure TSearchHandler.RebuildColumns;
  procedure Cols(const A, B: string);
  var col: TListColumn;
  begin
    FList.Columns.Clear;
    col:= FList.Columns.Add;
    col.Caption:= A;
    col.Width:= FList.ScaleValue(FIRST_COL_W);
    col:= FList.Columns.Add;
    col.Caption:= B;
    col.Width:= FList.ScaleValue(NAME_COL_W);
    col:= FList.Columns.Add;
    col.Caption:= 'Location';
    col.Width:= FList.ScaleValue(LOCATION_COL_W);
  end;
begin
  if CurrentKind = 'Symbol' then Cols('Kind', 'Name')
  else if CurrentKind = 'Text' then Cols('Source', 'Text')
  else Cols('Category', 'Detail');
end;

procedure TSearchHandler.SetEmpty(const AMsg: string);
begin
  FStatus.Caption:= AMsg;
end;

procedure TSearchHandler.Fill(const ARows: TSearchRows);
var i: Integer; it: TListItem;
begin
  FRows:= ARows;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for i:= 0 to High(ARows) do
    begin
      it:= FList.Items.Add;
      if CurrentKind = 'Symbol' then
      begin
        it.Caption:= ARows[i].ColB;
        it.SubItems.Add(ARows[i].ColA);
      end
      else if CurrentKind = 'Text' then
      begin
        it.Caption:= ARows[i].ColB;
        it.SubItems.Add(ARows[i].ColA);
      end
      else
      begin
        it.Caption:= ARows[i].Category;
        it.SubItems.Add(ARows[i].ColA);
      end;
      it.SubItems.Add(SearchLocationText(ARows[i].FilePath, ARows[i].Line)); { the FULL path, not the bare file name }
      it.Data:= Pointer(i);
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

procedure TSearchHandler.RunSearch;
var
  Exe, Cmd, K, Q, Args: string;
begin
  Q:= Trim(FQuery.Text);
  if Q = '' then
  begin
    FRun.Cancel;
    FList.Items.Clear;
    SetEmpty('Type to search.');
    Exit;
  end;
  Exe:= ResolveExe;
  if Exe = '' then
  begin
    SetEmpty(ENGINE_NOT_FOUND_MSG);
    Exit;
  end;
  K:= CurrentKind;
  RebuildColumns;
  SetEmpty('Searching.');
  Args:= DbArgs;

  Cmd:= BuildSearchCmd(Exe, K, Q, FTextMode.ItemIndex, if FTextSource.ItemIndex > 0 then LowerCase(FTextSource.Text) else '',
    ' --width ' + LowerCase(StringReplace(FWidth.Text, ' ', '-', [rfReplaceAll])) + SearchUsagesScopeArgs(FScope.ItemIndex, ActiveGroupFile), Args);

  { IDE-MAINTHREAD-CLI: this ran on the main thread off a 300 ms debounce, so every
    pause in typing froze the IDE for the length of a query. }
  FRun.Start(Cmd, if K = 'Usages' then USAGES_STALL_MS else SEARCH_STALL_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    begin
      ShowResult(AExitCode, AOutput, K, Q, Args);
    end);
end;

procedure TSearchHandler.ShowResult(AExitCode: Integer; const AOutput, AKind, AQuery, ADbArgs: string);
var
  Outp, K, Q: string; Rows: TSearchRows;
begin
  K:= AKind;
  Q:= AQuery;
  { stdout+stderr arrive merged: skip the stderr notes (place notes, banners) that precede the document }
  Outp:= Trim(if JsonDocStart(AOutput) > 0 then Copy(AOutput, JsonDocStart(AOutput), MaxInt) else AOutput);

  if AExitCode < 0 then
  begin
    FList.Items.Clear;
    SetEmpty('drag-lint not found or failed to start');
    Exit;
  end;
  if (Outp = '') or (not (CharInSet(Outp[1], ['[', '{']))) then
  begin
    FList.Items.Clear;
    if Copy(Outp, 1, 5) = 'ERROR' then SetEmpty('drag-lint error: ' + Copy(Outp, 1, 200))
    else SetEmpty(Format('drag-lint error (exit %d)', [AExitCode]));
    Exit;
  end;

  if K = 'Symbol' then
  begin
    Rows:= ParseNameJson(Outp);
    if FKindFilter.ItemIndex > 0 then
    begin
      var Keep: TList<TSearchRow>:= TList<TSearchRow>.Create;
      try
        for var R in Rows do if KindMatchesFilter(R.ColB, FKindFilter.Text) then Keep.Add(R);
        Rows:= Keep.ToArray;
      finally Keep.Free; end;
    end;
  end
  else if K = 'Text' then Rows:= ParseTextJson(Outp)
  else Rows:= ParseUsagesJson(Outp);

  Fill(Rows);
  if Length(Rows) = 0 then
  begin
    if Trim(ADbArgs) = '' then SetEmpty('No project index found - run Tools > drag-lint > Lint Buffer, or set the exe/DB in settings.')
    else if (K = 'Symbol') and (FKindFilter.ItemIndex > 0) then SetEmpty(Format('No %s matches for "%s"', [FKindFilter.Text, Q]))
    else if (K = 'Symbol') then SetEmpty(Format('No matches for "%s"  -  drag-lint indexes types/methods/fields/consts, not locals or parameters.', [Q]))
    else if (K = 'Text') and (FTextMode.ItemIndex = 1) and (Length(Q) < 3) then SetEmpty('--substring needs >= 3 characters; try Any-word.')
    else SetEmpty(Format('No matches for "%s"', [Q]));
  end
  else if (K = 'Usages') and (ParseUsagesScopeNote(Outp) <> '') then SetEmpty(Format('%d result(s)  -  %s', [Length(Rows), ParseUsagesScopeNote(Outp)]))
  else SetEmpty(Format('%d result(s)', [Length(Rows)]));
end;

procedure TSearchHandler.KindChange(Sender: TObject);
begin
  { A run of the old kind must not land under the new kind's columns, and neither
    must the old kind's rows stay on show. }
  FRun.Cancel;
  FRows:= nil;
  FList.Items.Clear;
  Reconfigure;
  RebuildColumns;
  if Trim(FQuery.Text) <> '' then RunSearch else SetEmpty('Type to search.');
end;

procedure TSearchHandler.AdvChange(Sender: TObject);
begin FAdvPanel.Visible:= FAdvChk.Checked; end;

procedure TSearchHandler.AdvControlChange(Sender: TObject);
begin if Trim(FQuery.Text) <> '' then RunSearch; end;

procedure TSearchHandler.QueryKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key:= 0;
    RunSearch;
  end;
end;

procedure TSearchHandler.QueryChange(Sender: TObject);
begin
  if CurrentKind = 'Symbol' then
  begin
    FDebounce.Enabled:= False;
    FDebounce.Enabled:= True;
  end;
end;

procedure TSearchHandler.DebounceFired(Sender: TObject);
begin
  FDebounce.Enabled:= False;
  if CurrentKind = 'Symbol' then RunSearch;
end;

procedure TSearchHandler.BtnClick(Sender: TObject);
begin RunSearch; end;

procedure TSearchHandler.ListActivate(Sender: TObject);
var idx: Integer;
begin
  if FList.Selected = nil then Exit;
  idx:= Integer(FList.Selected.Data);
  if (idx < 0) or (idx > High(FRows)) then Exit;
  if (FRows[idx].FilePath <> '') and (FRows[idx].Line > 0) then OpenSourceAt(FRows[idx].FilePath, FRows[idx].Line);
end;

{ A drop-down list as wide as its longest entry. }
procedure FitCombo(pCombo: TComboBox; pMin: Integer);
begin
  pCombo.Width:= FitWidth(pCombo, pCombo.Items.ToStringArray, pMin, COMBO_EXTRA);
end;

procedure CreateEmbeddedSearch(AOwner: TComponent; AParent: TWinControl);
var H: TSearchHandler; Pnl: TPanel;
begin
  H:= TSearchHandler.Create(AOwner);

  // toolbar row
  Pnl:= TPanel.Create(AOwner);
  Pnl.Parent:= AParent;
  Pnl.Align:= alTop;
  Pnl.BevelOuter:= bvNone;
  H.FKind:= TComboBox.Create(AOwner);
  H.FKind.Parent:= Pnl;
  H.FKind.Align:= alLeft;
  H.FKind.Style:= csDropDownList;
  H.FKind.Items.Add('Symbol');
  H.FKind.Items.Add('Text');
  H.FKind.Items.Add('Usages');
  H.FKind.ItemIndex:= 0;
  FitCombo(H.FKind, KIND_W);
  Pnl.Height:= FitHeight(H.FKind, ROW_H, ROW_EXTRA);
  H.FKind.OnChange:= H.KindChange;
  H.FAdvChk:= TCheckBox.Create(AOwner);
  H.FAdvChk.Parent:= Pnl;
  H.FAdvChk.Align:= alRight;
  H.FAdvChk.Caption:= 'Advanced';
  H.FAdvChk.Width:= FitWidth(H.FAdvChk, [H.FAdvChk.Caption], CHECK_W, CHECK_EXTRA);
  H.FAdvChk.OnClick:= H.AdvChange;
  H.FBtn:= TButton.Create(AOwner);
  H.FBtn.Parent:= Pnl;
  H.FBtn.Align:= alRight;
  H.FBtn.Caption:= 'Search';
  H.FBtn.Width:= FitWidth(H.FBtn, [H.FBtn.Caption], BUTTON_W, BUTTON_EXTRA);
  H.FBtn.OnClick:= H.BtnClick;
  H.FQuery:= TEdit.Create(AOwner);
  H.FQuery.Parent:= Pnl;
  H.FQuery.Align:= alClient;
  SetReadableHint(H.FQuery, 'type, then Enter');
  H.FQuery.OnKeyDown:= H.QueryKeyDown;
  H.FQuery.OnChange:= H.QueryChange;

  // advanced row (hidden by default)
  H.FAdvPanel:= TPanel.Create(AOwner);
  H.FAdvPanel.Parent:= AParent;
  H.FAdvPanel.Align:= alTop;
  H.FAdvPanel.Height:= Pnl.Height;
  H.FAdvPanel.BevelOuter:= bvNone;
  H.FAdvPanel.Visible:= False;
  H.FKindFilter:= TComboBox.Create(AOwner);
  H.FKindFilter.Parent:= H.FAdvPanel;
  H.FKindFilter.Align:= alLeft;
  H.FKindFilter.Style:= csDropDownList;
  for var s in ['Any','Method','Type/Class','Field/Var','Const','Property','Unit'] do H.FKindFilter.Items.Add(s);
  H.FKindFilter.ItemIndex:= 0;
  H.FKindFilter.OnChange:= H.AdvControlChange;
  H.FTextMode:= TComboBox.Create(AOwner);
  H.FTextMode.Parent:= H.FAdvPanel;
  H.FTextMode.Align:= alLeft;
  H.FTextMode.Style:= csDropDownList;
  for var s in ['Phrase','Substring','Any-word'] do H.FTextMode.Items.Add(s);
  H.FTextMode.ItemIndex:= 0;
  H.FTextMode.OnChange:= H.AdvControlChange;
  H.FTextSource:= TComboBox.Create(AOwner);
  H.FTextSource.Parent:= H.FAdvPanel;
  H.FTextSource.Align:= alLeft;
  H.FTextSource.Style:= csDropDownList;
  for var s in ['All','pas','dfm','sql'] do H.FTextSource.Items.Add(s);
  H.FTextSource.ItemIndex:= 0;
  H.FTextSource.OnChange:= H.AdvControlChange;
  H.FScope:= TComboBox.Create(AOwner);
  H.FScope.Parent:= H.FAdvPanel;
  H.FScope.Align:= alLeft;
  H.FScope.Style:= csDropDownList;
  for var s in ['This symbol','Project','Group','Everywhere'] do H.FScope.Items.Add(s);
  H.FScope.ItemIndex:= SEARCH_SCOPE_DEFAULT;
  H.FScope.OnChange:= H.AdvControlChange;
  H.FWidth:= TComboBox.Create(AOwner);
  H.FWidth.Parent:= H.FAdvPanel;
  H.FWidth.Align:= alLeft;
  H.FWidth.Style:= csDropDownList;
  for var s in ['Narrow','Wide','Very wide'] do H.FWidth.Items.Add(s);
  H.FWidth.ItemIndex:= 0;
  H.FWidth.OnChange:= H.AdvControlChange;
  FitCombo(H.FKindFilter, FILTER_W);
  FitCombo(H.FTextMode, OPTION_W);
  FitCombo(H.FTextSource, SOURCE_W);
  FitCombo(H.FScope, OPTION_W);
  FitCombo(H.FWidth, OPTION_W);

  // status + grid
  H.FStatus:= TLabel.Create(AOwner);
  H.FStatus.Parent:= AParent;
  H.FStatus.Align:= alBottom;
  H.FStatus.Layout:= tlCenter;
  H.FStatus.AutoSize:= False;
  H.FStatus.EllipsisPosition:= epEndEllipsis;
  H.FStatus.Height:= FitHeight(H.FStatus, STATUS_H, STATUS_EXTRA);
  H.FStatus.Caption:= 'Type to search.';
  H.FList:= TListView.Create(AOwner);
  H.FList.Parent:= AParent;
  H.FList.Align:= alClient;
  H.FList.ViewStyle:= vsReport;
  H.FList.ReadOnly:= True;
  H.FList.RowSelect:= True;
  H.FList.HideSelection:= False;
  H.FList.OnDblClick:= H.ListActivate;

  H.FDebounce:= TTimer.Create(H);
  H.FDebounce.Interval:= 300;
  H.FDebounce.Enabled:= False;
  H.FDebounce.OnTimer:= H.DebounceFired;

  H.Reconfigure;
  H.RebuildColumns;
end;

end.
