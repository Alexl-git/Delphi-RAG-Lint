unit DRagLint.V311.LayoutRules;

{ drag-lint 2.11, rules from public UI guidelines, windows and their structure: dfm-dialog-position, dfm-window-too-big,
  dfm-tabs-single.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/win-dialog-box, .../vis-layout, .../ctrl-tabs. What Position does was
  read in Vcl.Forms. A dialog with fsStayOnTop is no finding: the VCL takes it back while another program is active
  (TApplication.NormalizeTopMosts). }

interface

uses
  System.Generics.Collections,
  DRagLint.V311.DialogRules,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: a dialog opens where it stood in the designer.</summary>
  RULE_POSITION = 'dfm-dialog-position';
  /// <summary>Rule id: a fixed window larger than a small screen.</summary>
  RULE_TOO_BIG = 'dfm-window-too-big';
  /// <summary>Rule id: one tab.</summary>
  RULE_TABS_SINGLE = 'dfm-tabs-single';

type
  /// <summary>The checks of windows and tabs.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TLayoutRules = class
  strict private
    FCode: TFormCode; { not owned }
    FReport: TUiReport;
    { the classes and variables that a call of ShowModal opens, with the folders of the calls }
    FOpened: TDictionary<string, string>;
    { those that the routine also places or hands on }
    FPlaced: TDictionary<string, Boolean>;
    procedure LoadCalls;
    procedure LoadCall(const pFolder, pCode: string);
    function IsOpened(const pForm: TVisualForm): Boolean;
    procedure CheckPosition(const pForm: TVisualForm);
    procedure CheckSize(const pForm: TVisualForm);
    procedure CheckSingleTab(const pForm: TVisualForm; const pPages: TVisualObject);
    function IsPlacedInCode(const pForm: TVisualForm): Boolean;
  public
    /// <summary>Makes the checks.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    /// <param name="pReport">Takes the findings.</param>
    constructor Create(const pCode: TFormCode; const pReport: TUiReport);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Checks one form.</summary>
    /// <param name="pForm">The form or frame.</param>
    /// <param name="pWants">Which rules to run.</param>
    procedure CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V270.Support;

const
  STANDARD_PIXELS = 96;
  { the smallest screen of a notebook that is still sold, less the taskbar }
  SCREEN_WIDE = 1366;
  SCREEN_HIGH = 720;

constructor TLayoutRules.Create(const pCode: TFormCode; const pReport: TUiReport);
begin
  inherited Create;
  FCode:= pCode;
  FReport:= pReport;
  FOpened:= TDictionary<string, string>.Create;
  FPlaced:= TDictionary<string, Boolean>.Create;
  if FCode.Index.Ready then
    LoadCalls;
end;

destructor TLayoutRules.Destroy;
begin
  FPlaced.Free;
  FOpened.Free;
  inherited;
end;

function FolderOf(const pPath: string): string;
begin
  Result:= LowerCase(ExtractFileDir(pPath));
end;

{ Reads the routine of every call of ShowModal, for the class of the form that opens. A program file is left out: its one long body names all forms. }
procedure TLayoutRules.LoadCalls;
const
  { `if Dialog.ShowModal = mrOk` is no reference of the kind call: there it is member-access, and read without a receiver }
  SQL_MODAL = 'SELECT DISTINCT f.path, r.start_line FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind IN (''call'', ''member-access'', ''read'') AND r.name_text = ''ShowModal'' COLLATE NOCASE';
  LINES_BEFORE_CALL = 60;
begin
  var Query:= FCode.Index.Open(SQL_MODAL, []);
  try
    while not Query.Eof do
    begin
      var Path:= Query.Fields[0].AsString;
      var Line:= Query.Fields[1].AsInteger;
      if not Path.EndsWith('.dpr', True) then
        LoadCall(FolderOf(Path), FCode.Index.TextOf(Path).CodeOf(Max(1, Line - LINES_BEFORE_CALL), Line));
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The classes and variables that the last ShowModal of a routine can open:
    Dialog.ShowModal                    Dialog, and the class it is declared with or created from
    TPickForm.Create(Self).ShowModal    TPickForm
    with TPickForm.Create(Self) do .. ShowModal    TPickForm
    ShowModal                           the class of the method }
function OpenedBy(const pCode, pReceiver: string): TArray<string>;
begin
  var Pattern:= '\bwith\b([^;]*?)\bdo\b';
  if pReceiver <> '' then
    Pattern:= Format('\b%s\s*:\s*(\w+)|\b%s\s*:=\s*(\w+)\s*\.\s*Create|\bCreateForm\s*\(\s*(\w+)\s*,\s*%s\b', [pReceiver, pReceiver, pReceiver])
  else if TRegEx.IsMatch(pCode, '\)\s*\.\s*ShowModal\s*$', [roIgnoreCase]) then
    Pattern:= '(\w+)\s*\.\s*Create\w*\s*\([^()]*\)\s*\.\s*ShowModal\s*$';
  Result:= [];
  for var Found in TRegEx.Matches(pCode, Pattern, [roIgnoreCase]) do
    Result:= Result + WordsOf(Found.Value);
  if pReceiver <> '' then
    Result:= Result + [pReceiver]
  else if Result = nil then
  begin
    var Method:= TRegEx.Match(pCode, '^\w+\s+(\w+)\s*\.', [roIgnoreCase]);
    if Method.Success then
      Result:= [Method.Groups[1].Value];
  end;
end;

procedure TLayoutRules.LoadCall(const pFolder, pCode: string);
const
  { %s: the variable; a name without a receiver can stand in a with statement }
  PLACES = '(?:(?<![\w.])|\b%s\s*\.\s*)(?:Position|Left|Top|BoundsRect)\s*:=|\b(?:SetBounds|SetWindowPos|Center\w*)\b';
  { a routine that gets the form can place it }
  HANDS_ON = '\b(?!(?:FreeAndNil|Assigned|Supports|CreateForm|if|not|and|or)\b)\w+\s*\([^()]*(?<![\w.])%s\b(?!\s*\.)[^()]*\)';
begin
  var Call:= TRegEx.Match(pCode, '^.*\bShowModal\b', [roIgnoreCase, roSingleLine]);
  if not Call.Success then
    Exit;
  var Start:= 0;
  for var Head in TRegEx.Matches(Call.Value, '\b(?:procedure|function|constructor|destructor)\b', [roIgnoreCase]) do
    Start:= Head.Index - 1;
  var Code:= Call.Value.Substring(Start);
  var Match:= TRegEx.Match(Code, '(\w+)\s*\.\s*ShowModal$', [roIgnoreCase]);
  var Receiver:= if Match.Success then Match.Groups[1].Value else '';
  if SameText(Receiver, 'Self') then
    Receiver:= '';
  var IsPlaced:= TRegEx.IsMatch(Code, Format(PLACES, [if Receiver = '' then 'Self' else Receiver]), [roIgnoreCase]) or
    ((Receiver <> '') and TRegEx.IsMatch(Code, Format(HANDS_ON, [Receiver]), [roIgnoreCase]));
  for var Name in OpenedBy(Code, Receiver) do
  begin
    var Folders: string;
    if not FOpened.TryGetValue(LowerCase(Name), Folders) then
      Folders:= '|';
    if not Folders.Contains('|' + pFolder + '|') then
      FOpened.AddOrSetValue(LowerCase(Name), Folders + pFolder + '|');
    if IsPlaced then
      FPlaced.AddOrSetValue(LowerCase(Name), True);
  end;
end;

{ Is there a call of ShowModal for the form? A button with a modal result is not enough: a popup window can have one. }
function TLayoutRules.IsOpened(const pForm: TVisualForm): Boolean;
const
  SQL_CLASSES = 'SELECT COUNT(*) FROM symbols WHERE kind = ''class'' AND name = :p0 COLLATE NOCASE';
begin
  var Folders, Others: string;
  if not FOpened.TryGetValue(LowerCase(pForm.Root.ClsName), Folders) then
    Folders:= '';
  if FOpened.TryGetValue(LowerCase(pForm.Root.ObjName), Others) then
    Folders:= Folders + Others;
  if Folders = '' then
    Exit(False);
  { an index of several programs has many a TForm1: then only a call in the folder of the form counts }
  var Query:= FCode.Index.Open(SQL_CLASSES, [pForm.Root.ClsName]);
  try
    Result:= (Query.Fields[0].AsInteger <= 1) or Folders.Contains('|' + FolderOf(pForm.Path) + '|');
  finally
    Query.Free;
  end;
end;

{ Can the user see that there are tabs? }
function ShowsTabs(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Role = vrPages) and (pObj.Shown = vsShown) and ContainsText(pObj.ClsName, 'PageControl');
  if not Result or SameText(pObj.Text('HideTabs'), 'True') or SameText(pObj.Text('ShowTabs'), 'False') or SameText(pObj.Text('Properties.HideTabs'), 'True') then
    Exit(False);
  var Count:= 0;
  for var Page in pObj.Children do
    if (Page.Facts.Role = vrPage) and (Page.Shown <> vsPageNotVisible) then
      Inc(Count);
  Result:= Count > 0;
end;

procedure TLayoutRules.CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  if (pForm.RootKind = rkForm) and not pForm.Root.Incomplete then
  begin
    if pWants(RULE_POSITION) then
      CheckPosition(pForm);
    if pWants(RULE_TOO_BIG) then
      CheckSize(pForm);
  end;
  if pWants(RULE_TABS_SINGLE) then
    for var Obj in pForm.Objects do
      if SameText(Obj.Path, pForm.Path) and ShowsTabs(Obj) then
        CheckSingleTab(pForm, Obj);
end;

{ Its own units set the place, or another unit sets it through a variable of the form. }
function TLayoutRules.IsPlacedInCode(const pForm: TVisualForm): Boolean;
const
  PLACES = '(?<![.\w])(?:Self\s*\.\s*)?(?:Position|Left|Top|BoundsRect|DesktopRect|Parent|Align|WindowState|MakeFullyVisible)\b\s*(?::=|;)|' +
    '\b(?:SetBounds|SetWindowPos|MoveWindow|SetWindowPlacement|CenterForm|CenterWindow|CreateParams|ParentWindow)\b';
begin
  Result:= FPlaced.ContainsKey(LowerCase(pForm.Root.ClsName)) or FPlaced.ContainsKey(LowerCase(pForm.Root.ObjName)) or
    FCode.Mentions(pForm, TRegEx.Create(PLACES, [roIgnoreCase])) or
    FCode.Sets(pForm, pForm.Root, ['position', 'left', 'top', 'setbounds', 'boundsrect', 'parent', 'align']);
end;

{ A component that puts the window where it was the last time. }
function HasPlaceKeeper(const pForm: TVisualForm): Boolean;
begin
  Result:= False;
  var Keeper:= TRegEx.Create('Form(?:Placement|Storage|State|Saver|Pos)|WindowState|PropertiesStore|PropertyStore', [roIgnoreCase]);
  for var Obj in pForm.Objects do
    if (Obj.Facts.Role = vrNonVisual) and Keeper.IsMatch(Obj.ClsName) then
      Exit(True);
end;

procedure TLayoutRules.CheckPosition(const pForm: TVisualForm);
begin
  var Root:= pForm.Root;
  var Position:= if Root.Has('Position') then Root.Text('Position') else 'poDesigned';
  if not MatchText(Position, ['poDesigned', 'poDefault', 'poDefaultPosOnly', 'poDefaultSizeOnly']) or SameText(Root.Text('WindowState'), 'wsMaximized') or
    StartsText('fsMDI', Root.Text('FormStyle')) or not SameText(Root.Path, pForm.Path) then
    Exit;
  if not IsOpened(pForm) or FCode.HasHeirs(pForm) or IsPlacedInCode(pForm) or HasPlaceKeeper(pForm) then
    Exit;
  var Where:= if StartsText('poDefault', Position) and not SameText(Position, 'poDefaultSizeOnly') then 'at a place Windows picks' else
    Format('at %d, %d of the screen, where it stood in the designer', [StrToIntDef(Root.Text('Left'), 0), StrToIntDef(Root.Text('Top'), 0)]);
  FReport(RULE_POSITION, pForm, Root.Line, Format('%s opens %s (Position = %s), not over the window that calls it: use poOwnerFormCenter.', [Root.ObjName, Where, Position]));
end;

procedure TLayoutRules.CheckSize(const pForm: TVisualForm);
begin
  var Root:= pForm.Root;
  if not Root.Bounds.Known or not pForm.PixelsPerInch.Known or not SameText(Root.Path, pForm.Path) then
    Exit;
  if not MatchText(Root.Text('BorderStyle'), ['bsDialog', 'bsSingle', 'bsToolWindow']) or SameText(Root.Text('WindowState'), 'wsMaximized') or
    SameText(Root.Text('AutoScroll'), 'True') then
    Exit;
  var Wide:= Root.Bounds.Rect.Width * STANDARD_PIXELS div pForm.PixelsPerInch.Value;
  var High:= Root.Bounds.Rect.Height * STANDARD_PIXELS div pForm.PixelsPerInch.Value;
  if (Wide <= SCREEN_WIDE) and (High <= SCREEN_HIGH) then
    Exit;
  if FCode.Mentions(pForm, TRegEx.Create('(?<![.\w])(?:Self\s*\.\s*)?(?:Width|Height|ClientWidth|ClientHeight|BorderStyle|WindowState|BoundsRect)\s*:=|\bSetBounds\b|\bScreen\s*\.', [roIgnoreCase])) then
    Exit;
  FReport(RULE_TOO_BIG, pForm, Root.Line, Format('%s is %d x %d pixels at 96 dpi and the user cannot make it smaller: on a screen of 1366 x 768 a part of it is outside.', [Root.ObjName, Wide, High]));
end;

procedure TLayoutRules.CheckSingleTab(const pForm: TVisualForm; const pPages: TVisualObject);
begin
  if (pForm.Root.Incomplete) or FCode.HasHeirs(pForm) or (pPages.Children.Count <> 1) then
    Exit;
  var Page:= pPages.Children[0];
  if SameText(Page.Text('TabVisible'), 'False') then
    Exit;
  { any use in code can add or hide pages }
  if FCode.Mentions(pForm, TRegEx.Create('\b' + pPages.ObjName + '\b(?!\s*:\s*T)', [roIgnoreCase])) then
    Exit;
  FReport(RULE_TABS_SINGLE, pForm, pPages.Line, Format('%s has the single tab %s ("%s"), and no code adds another one: a tab without a choice.', [pPages.Key, Page.Key, Page.Text('Caption')]));
end;

end.
