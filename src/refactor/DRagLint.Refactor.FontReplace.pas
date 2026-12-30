unit DRagLint.Refactor.FontReplace;

{ drag-lint 2.8 -- lane FONTREPL28: the plan of `font-replace`: one font of a project replaced by another.

  A place is changed where the name is WRITTEN: in the .dfm that sets it, in the string literal, or in the declaration of the
  constant. A form that only inherits the font is named, not edited. What the source does not tell (a computed name, a font copied
  from another one, the same text in another role) is listed as not decided and never touched.

  Making a plan writes nothing. ApplyFontPlan writes every file of the plan or none. }

interface

uses
  DRagLint.Visual.Simulate, // TVisualEdit
  DRagLint.FieldRepo.DfmWrite; // the output record and the all-or-nothing writer the repository verbs use

type
  /// <summary>One size to replace, in points.</summary>
  TFontSizeChange = record
    /// <summary>The size a place has now.</summary>
    OldSize: Integer;
    /// <summary>The size it gets.</summary>
    NewSize: Integer;
  end;

  /// <summary>What the user asks for.</summary>
  TFontRequest = record
    /// <summary>The project file or folder, for messages and ids.</summary>
    Source: string;
    /// <summary>The fonts to replace, as written in the sources; at least one.</summary>
    FromFonts: TArray<string>;
    /// <summary>The new font.</summary>
    ToFont: string;
    /// <summary>Also replace spellings of FromFonts that differ in case or spaces only.</summary>
    IncludeAlike: Boolean;
    /// <summary>Sizes to change with the name; empty = every place keeps its size.</summary>
    Sizes: TArray<TFontSizeChange>;
    /// <summary>True = change exactly the places in Ids; False = every place that is not held back.</summary>
    HasIds: Boolean;
    /// <summary>Ids of an earlier plan.</summary>
    Ids: TArray<string>;
    /// <summary>The fonts to replace for a message.</summary>
    /// <returns>`'Segoe UI', 'Tahoma'`.</returns>
    function FromText: string;
  end;

  /// <summary>Where the name is written.</summary>
  TFontChangeKind = (fcForm, fcLiteral, fcConstant);

  /// <summary>One value to change.</summary>
  TFontChange = record
    /// <summary>Stable name of the place: file, component and property. It does not hold the line.</summary>
    Id: string;
    /// <summary>Where the name is written.</summary>
    Kind: TFontChangeKind;
    /// <summary>The file.</summary>
    FilePath: string;
    /// <summary>1-based line; for a binary .dfm the line of its text form.</summary>
    Line: Integer;
    /// <summary>Component and property, or `const Name`.</summary>
    What: string;
    /// <summary>The font as written now.</summary>
    OldFont: string;
    /// <summary>The size the place sets, or ''.</summary>
    OldSize: string;
    /// <summary>The size it gets; '' = the size stays.</summary>
    NewSize: string;
    /// <summary>True when this plan changes the place.</summary>
    Chosen: Boolean;
    /// <summary>Why the place is only changed when its id is chosen; '' for an ordinary place.</summary>
    HeldBack: string;
    /// <summary>What takes the new font through this place: inherited forms, frames on a form, assignments that use the constant.</summary>
    Takes: TArray<string>;
    /// <summary>Descendants that set this font property themselves.</summary>
    Overrides: TArray<string>;
    /// <summary>ParentFont and styles: what else depends on the place.</summary>
    Notes: TArray<string>;
    /// <summary>What Windows on this machine proves against the new font at this place.</summary>
    Warnings: TArray<string>;
  end;

  /// <summary>A place where only the running program knows the font.</summary>
  TFontOpenPlace = record
    /// <summary>The file.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>The code or property.</summary>
    What: string;
    /// <summary>Why it is not decided.</summary>
    Why: string;
  end;

  /// <summary>A file and what is the matter with it.</summary>
  TFontFileProblem = record
    /// <summary>The file.</summary>
    FilePath: string;
    /// <summary>The reason.</summary>
    Why: string;
  end;

  /// <summary>One value of a form that a chosen place changes.</summary>
  TFontFormEdit = record
    /// <summary>Index of the place in TFontPlan.Changes.</summary>
    ChangeNo: Integer;
    /// <summary>File, line, property and new value.</summary>
    Edit: TVisualEdit;
  end;

  /// <summary>What Form Check says about the plan. Empty until DRagLint.Refactor.FontVisual fills it.</summary>
  TFontVisual = record
    /// <summary>Were the forms tried with the new font?</summary>
    Checked: Boolean;
    /// <summary>Not checked: the reason, without a full stop.</summary>
    Why: string;
    /// <summary>Number of forms that take a changed value.</summary>
    Forms: Integer;
    /// <summary>Findings that do not exist before the change; each is a warning at its place.</summary>
    NewFindings: Integer;
    /// <summary>Controls that could be checked with the old font and not with the new one.</summary>
    NotChecked: Integer;
  end;

  /// <summary>The whole plan.</summary>
  TFontPlan = record
    /// <summary>The request.</summary>
    Request: TFontRequest;
    /// <summary>True when this machine has the new font.</summary>
    ToInstalled: Boolean;
    /// <summary>Every place of the old font.</summary>
    Changes: TArray<TFontChange>;
    /// <summary>The places nothing can be said about.</summary>
    Undecided: TArray<TFontOpenPlace>;
    /// <summary>Remarks about the whole project.</summary>
    Notes: TArray<string>;
    /// <summary>Files another program holds, or that may not be written. One is enough to stop the apply.</summary>
    HeldFiles: TArray<TFontFileProblem>;
    /// <summary>Files with a chosen place that cannot be changed safely. One is enough to stop the apply.</summary>
    RefusedFiles: TArray<TFontFileProblem>;
    /// <summary>Damaged files that were not read. They do not stop the apply.</summary>
    Unread: TArray<string>;
    /// <summary>Chosen ids the plan does not have.</summary>
    UnknownIds: TArray<string>;
    /// <summary>Identifies the request and the content of the files; the choice of places does not change it.</summary>
    PlanId: string;
    /// <summary>The new content of every file that changes.</summary>
    Outputs: TArray<TDfmwOutput>;
    /// <summary>The values of forms the chosen places change, names and sizes.</summary>
    FormEdits: TArray<TFontFormEdit>;
    /// <summary>What Form Check says about them.</summary>
    Visual: TFontVisual;
    /// <summary>Number of chosen places.</summary>
    /// <returns>The count.</returns>
    function ChosenCount: Integer;
    /// <summary>Why the plan must not be applied.</summary>
    /// <returns>One sentence; '' when it can be applied.</returns>
    function Obstacle: string;
  end;

const
  /// <summary>Windows keeps this many characters of a font name.</summary>
  MAX_FONT_NAME = 31;
  /// <summary>Start of the warning about a caption that is wider than its control. Form Check replaces it by its own, which knows the
  /// margins of the control.</summary>
  CLIPPED_LEAD = 'text may be cut: ';

const
  /// <summary>The folder below --backup-dir for files that do not lie below the source of the plan.</summary>
  OUTSIDE_FOLDER = 'outside';
  LONGEST_PLAIN_PATH = 240; { a longer path needs the prefix of long paths; Windows ends a folder at 247 characters, and a backup number may follow }
  LONG_PATH = '\\?\';

/// <summary>Works out what a replacement changes.</summary>
/// <param name="pRequest">What to replace.</param>
/// <param name="pFiles">Full paths of the .dfm and code files.</param>
/// <returns>The plan with the new content of each file.</returns>
/// <remarks>Reads files, asks Windows for its fonts, writes nothing.</remarks>
function PlanFontReplace(const pRequest: TFontRequest; const pFiles: TArray<string>): TFontPlan;

/// <summary>Writes every file of a plan, or none.</summary>
/// <param name="pPlan">A plan without an obstacle.</param>
/// <param name="pBackupDir">The folder of the backups, made when it is not there; '' = beside each file. A file below the source of the plan keeps its
/// folders there, any other one lies below OUTSIDE_FOLDER with its whole path.</param>
/// <returns>The backup of each file, in the order of Outputs. A backup never replaces an older one.</returns>
/// <exception cref="EDfmWriteError">A file changed since the plan was made, or cannot be written; the files already written
/// have their old content again.</exception>
function ApplyFontPlan(const pPlan: TFontPlan; const pBackupDir: string): TArray<string>;

implementation

uses
  System.SysUtils
, System.Classes
, System.Hash
, System.IOUtils
, System.Math
, System.StrUtils
, System.Generics.Collections
, Winapi.Windows
, DRagLint.Core.BackupFile
, DRagLint.Core.DirWalk
, DRagLint.Core.Encoding
, DRagLint.Refactor.DfmValueEdit
, DRagLint.Refactor.FontFacts
, DRagLint.Refactor.TextEdit // TTextFileFormat keeps the encoding of a code file
, DRagLint.Report.FontCode
, DRagLint.Report.Fonts
, DRagLint.Report.FontsInstalled
, DRagLint.Report.FormTree
  ;

const
  QUOTE = '''';
  FONT_PROP = 'Font';
  PLAN_ID_LENGTH = 12;
  POINTS_PER_INCH = 72;
  FORM_EXTENSION = '.dfm';
  UTF16_NAME = 'utf16-bom'; { as TextFileEncodingName says it }
  UTF16_MARK = #$FEFF; { the shared reader leaves the byte order mark of a UTF-16 file in the text }
  LAST_ASCII = #126;
  { controls without AutoSize that never grow with their caption }
  FIXED_CLASSES: array[0..5] of string = ('TButton', 'TBitBtn', 'TSpeedButton', 'TCheckBox', 'TRadioButton', 'TcxButton');
  STYLE_UNITS: array[0..3] of string = ('Vcl.Themes', 'Vcl.Styles', 'Themes', 'Styles');

type
  TPlanner = class  // dl:ok god-class@8062, high-response@8062 -- 2026-12-25 FONTREPL28: one plan; its methods are short and private; REVIEWED 2026-12-25 FONTREPL28: one plan; its methods are short and private
  private
    FRequest: TFontRequest;
    FFiles: TArray<string>;
    FPlan: TFontPlan;
    FReport: TFontReport;
    FTree: TFormTree;
    FFacts: TFontFacts;
    FOldFacts: TObjectDictionary<string, TFontFacts>;
    FLookup: TFontLookup;
    FUnits: TObjectList<TFontCodeUnit>;
    FConstants: TFontConstants;
    FTexts: TDictionary<string, string>;       { code file -> its text }
    FPlaceAt: TDictionary<string, Integer>;    { a font property of a form object -> place }
    FConstUsers: TDictionary<string, Integer>; { position of a constant in a font assignment -> place }
    FPlaceOf: TList<Integer>;                  { change -> its first place }
    FSpanOf: TList<TFontSpan>;                 { change -> its text in code }
    FIds: TDictionary<string, Integer>;
    FStyleUsers: TDictionary<string, string>;  { name of a style object -> where it is used }
    { the font to replace that pFont is another spelling of; '' = of none }
    function AlikeTo(const pFont: string): string;
    function IsWanted(const pFont: string): Boolean;
    function ShortPath(const pPath: string): string;
    function PlaceText(const pPlace: TFontPlace): string;
    function PlaceKey(const pPlace: TFontPlace): string;
    procedure ReadAll;
    procedure ReadCode;
    procedure ReadStyleUsers;
    procedure Add(var pChange: TFontChange; pPlace: Integer; const pSpan: TFontSpan);
    procedure AddOpen(const pPath: string; pLine: Integer; const pWhat, pWhy: string);
    procedure AddFormPlace(pPlace: Integer);
    procedure AddCodePlace(pPlace: Integer);
    procedure AddConstant(const pSpan: TFontSpan; pPlace: Integer);
    procedure AddUndecided;
    procedure AddTextElsewhere;
    procedure AddNotes;
    procedure SetSize(var pChange: TFontChange; const pPlace: TFontPlace);
    procedure AddHeirs(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
    function Followers(const pForm: TFormFile; const pPlace: TFontPlace): TArray<Integer>;
    procedure AddParentFont(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
    procedure AddStyleNotes(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
    procedure AddProofs(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
    procedure AddClipping(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
    procedure Choose;
    procedure AddFormEdit(pChange: Integer; const pPath: string; const pEdit: TDfmValueEdit);
    function ChangedForm(const pPath: string; const pBytes: TBytes): TBytes;
    function ChangedCode(const pPath: string; const pBytes: TBytes): TBytes;
    procedure BuildOutputs;
    procedure RefuseUtf16Forms;
    procedure FindHeldFiles;
  public
    constructor Create(const pRequest: TFontRequest; const pFiles: TArray<string>);
    destructor Destroy; override;
    function Run: TFontPlan;
  end;

function TFontPlan.ChosenCount: Integer;
begin
  Result:= 0;
  for var Change in Changes do
    if Change.Chosen then
      Inc(Result);
end;

function TFontPlan.Obstacle: string;
begin
  Result:= '';
  if Length(HeldFiles) > 0 then
    Result:= Format('%d file(s) cannot be opened for writing', [Length(HeldFiles)])
  else if Length(RefusedFiles) > 0 then
    Result:= Format('%d file(s) cannot be changed safely', [Length(RefusedFiles)])
  else if Length(UnknownIds) > 0 then
    Result:= Format('%d chosen id(s) are not in the plan', [Length(UnknownIds)]);
end;

{ A Pascal string literal in 7-bit characters, so it fits every source encoding. }
function PascalLiteral(const pValue: string): string;
begin
  Result:= '';
  var Quoted:= False;
  for var C in pValue do
  begin
    var Plain:= (C >= ' ') and (C <= LAST_ASCII);
    if Plain <> Quoted then
      Result:= Result + QUOTE;  // dl:ok concat-in-loop@173c -- REVIEWED 2026-12-25 FONTREPL28: one font name
    Result:= Result + (if not Plain then '#' + IntToStr(Ord(C)) else if C = QUOTE then QUOTE + QUOTE else C);  // dl:ok concat-in-loop@e291 -- REVIEWED 2026-12-25 FONTREPL28: one font name
    Quoted:= Plain;
  end;
  if Quoted then
    Result:= Result + QUOTE;
end;

function OneLine(const pText: string): string;
begin
  Result:= pText.Replace(#13, ' ').Replace(#10, ' ');
end;

constructor TPlanner.Create(const pRequest: TFontRequest; const pFiles: TArray<string>);
begin
  inherited Create;
  FRequest:= pRequest;
  FFiles:= pFiles;
  FPlan.Request:= pRequest;
  FUnits:= TObjectList<TFontCodeUnit>.Create;
  FConstants:= TFontConstants.Create(FUnits);
  FOldFacts:= TObjectDictionary<string, TFontFacts>.Create([doOwnsValues]);
  FTexts:= TDictionary<string, string>.Create;
  FPlaceAt:= TDictionary<string, Integer>.Create;
  FConstUsers:= TDictionary<string, Integer>.Create;
  FPlaceOf:= TList<Integer>.Create;
  FSpanOf:= TList<TFontSpan>.Create;
  FIds:= TDictionary<string, Integer>.Create;
  FStyleUsers:= TDictionary<string, string>.Create;
  FLookup:= InstalledFontLookup();
end;

destructor TPlanner.Destroy;
begin
  FStyleUsers.Free;
  FIds.Free;
  FSpanOf.Free;
  FPlaceOf.Free;
  FConstUsers.Free;
  FPlaceAt.Free;
  FTexts.Free;
  FOldFacts.Free;
  FFacts.Free;
  FTree.Free;
  FConstants.Free;
  FUnits.Free;
  inherited;
end;

function TFontRequest.FromText: string;
begin
  Result:= '''' + string.Join(''', ''', FromFonts) + '''';
end;

function TPlanner.AlikeTo(const pFont: string): string;
begin
  for var Font in FRequest.FromFonts do
    if FontKey(Font) = FontKey(pFont) then
      Exit(Font);
  Result:= '';
end;

function TPlanner.IsWanted(const pFont: string): Boolean;
begin
  Result:= MatchStr(pFont, FRequest.FromFonts) or FRequest.IncludeAlike and (AlikeTo(pFont) <> '') and (pFont <> FRequest.ToFont);
end;

function TPlanner.ShortPath(const pPath: string): string;
begin
  var Folder:= if TDirectory.Exists(FRequest.Source) then FRequest.Source else ExtractFilePath(FRequest.Source);
  Result:= ExtractRelativePath(IncludeTrailingPathDelimiter(Folder), pPath);
end;

function TPlanner.PlaceText(const pPlace: TFontPlace): string;
begin
  Result:= Format('%s:%d %s.%s', [ShortPath(pPlace.FilePath), pPlace.Line, pPlace.Component, pPlace.Prop]);
end;

function FormKey(const pPath, pObject, pItem, pProp: string): string;
begin
  Result:= LowerCase(string.Join('|', [pPath, pObject, pItem, pProp]));
end;

{ '' for a place whose object the parser did not give. }
function TPlanner.PlaceKey(const pPlace: TFontPlace): string;
begin
  var Form:= FTree.FormOf(pPlace.FilePath);
  Result:= if (Form = nil) or not InRange(pPlace.ObjectNo, 0, High(Form.Objects)) then ''
    else FormKey(pPlace.FilePath, Form.Keys[pPlace.ObjectNo], pPlace.ItemPath, pPlace.Prop);
end;

procedure TPlanner.ReadCode;
begin
  for var Path in FFiles do
    if not SameText(ExtractFileExt(Path), FORM_EXTENSION) and not FTexts.ContainsKey(LowerCase(Path)) then
      try
        var Text:= ReadSourceFileText(Path);
        FTexts.Add(LowerCase(Path), Text);
        FUnits.Add(TFontCodeUnit.Create(Path, Text));
      except  // the report over the same files names it in Problems
        on EInOutError do
          Continue;
      end;
end;

{ Where a named object is the value of a property: a cxStyle, a style controller. }
procedure TPlanner.ReadStyleUsers;
begin
  for var Form in FTree.Forms do
    for var Item in Form.Objects do
      if ContainsText(Item.ClassName, 'Style') and (Item.Name <> '') then
        FStyleUsers.AddOrSetValue(LowerCase(Item.Name), '');
  if FStyleUsers.Count = 0 then
    Exit;
  for var Form in FTree.Forms do
    for var Row in Form.Rows do
    begin
      if Row.ValueKind <> 'ident' then
        Continue;
      var Name:= LowerCase(Row.ValueText.Substring(Row.ValueText.LastIndexOf('.') + 1));
      var Users: string;
      if FStyleUsers.TryGetValue(Name, Users) and InRange(Row.ObjectOrdinal, 0, High(Form.Objects)) then
        FStyleUsers[Name]:= Users + (if Users = '' then '' else ', ') + Form.Objects[0].Name + '.' + Form.Objects[Row.ObjectOrdinal].Name + '.' + Row.Name;
    end;
end;

procedure TPlanner.ReadAll;
begin
  FReport:= ReadFontReport(FRequest.Source, FFiles, FLookup);
  FTree:= TFormTree.Create(FFiles);
  ReadCode;
  ReadStyleUsers;
  var Substitute: string;
  FPlan.ToInstalled:= FLookup(FRequest.ToFont, Substitute);
  FFacts:= TFontFacts.Create(FRequest.ToFont, FPlan.ToInstalled);
  if not FPlan.ToInstalled then
    FPlan.Notes:= FPlan.Notes + [Format('''%s'' is not installed on this machine%s: its charsets, missing characters and text widths were not checked',
      [FRequest.ToFont, if Substitute = '' then '' else ', Windows shows ' + Substitute + ' instead'])];
  for var I:= 0 to High(FReport.Places) do
  begin
    var Place:= FReport.Places[I];
    if Place.ConstPos > 0 then
      FConstUsers.AddOrSetValue(LowerCase(Place.FilePath) + '|' + IntToStr(Place.ConstPos), I);
    if (Place.Source <> fsoCode) and (Place.Kind = fpkNamed) and (PlaceKey(Place) <> '') then
      FPlaceAt.AddOrSetValue(PlaceKey(Place), I);
  end;
end;

procedure TPlanner.AddOpen(const pPath: string; pLine: Integer; const pWhat, pWhy: string);
begin
  var Item: TFontOpenPlace;
  Item.FilePath:= pPath;
  Item.Line:= pLine;
  Item.What:= pWhat;
  Item.Why:= pWhy;
  FPlan.Undecided:= FPlan.Undecided + [Item];
end;

{ Two places of one name (the same assignment twice in a unit) get #2, #3. }
procedure TPlanner.Add(var pChange: TFontChange; pPlace: Integer; const pSpan: TFontSpan);
begin
  var Id:= ShortPath(pChange.FilePath) + '|' + pChange.What;
  var Count:= 0;
  FIds.TryGetValue(LowerCase(Id), Count);
  Inc(Count);
  FIds.AddOrSetValue(LowerCase(Id), Count);
  pChange.Id:= if Count = 1 then Id else Id + '#' + IntToStr(Count);
  FPlan.Changes:= FPlan.Changes + [pChange];
  FPlaceOf.Add(pPlace);
  FSpanOf.Add(pSpan);
end;

{ ---------- forms ---------- }

procedure TPlanner.SetSize(var pChange: TFontChange; const pPlace: TFontPlace);
begin
  for var Size in FRequest.Sizes do
    if pPlace.Size = IntToStr(Size.OldSize) then
      if pPlace.Pixels > 0 then
        pChange.NewSize:= IntToStr(Size.NewSize)
      else
        pChange.Notes:= pChange.Notes + ['the size stays: this inherited form does not say its PixelsPerInch, so its height has no sure size in points'];
end;

procedure TPlanner.AddHeirs(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
begin
  var Heirs:= FTree.HeirsOf(pForm, pForm.Keys[pPlace.ObjectNo]);
  { below a descendant with a value of its own that value counts }
  var Shadowed:= TDictionary<string, Boolean>.Create;
  try
    for var Heir in Heirs do
      if FPlaceAt.ContainsKey(FormKey(Heir.Form.Path, Heir.Key, pPlace.ItemPath, pPlace.Prop)) then
        for var Below in FTree.HeirsOf(Heir.Form, Heir.Key) do
          Shadowed.AddOrSetValue(FormKey(Below.Form.Path, Below.Key, '', ''), True);
    for var Heir in Heirs do
    begin
      if Shadowed.ContainsKey(FormKey(Heir.Form.Path, Heir.Key, '', '')) then
        Continue;
      var Name:= ShortPath(Heir.Form.Path) + ' ' + (if Heir.Key = '' then Heir.Form.Objects[0].Name else Heir.Key) + pPlace.ItemPath;
      var Own: Integer;
      if FPlaceAt.TryGetValue(FormKey(Heir.Form.Path, Heir.Key, pPlace.ItemPath, pPlace.Prop), Own) then
        pChange.Overrides:= pChange.Overrides + [Format('%s sets ''%s'' itself (line %d)%s%s', [Name, FReport.Places[Own].Font, FReport.Places[Own].Line,
          if IsWanted(FReport.Places[Own].Font) then ', a place of its own in this list' else ' and keeps it',
          if (pChange.NewSize <> '') and (FReport.Places[Own].SizeLine = 0) then ', but takes the new size: it sets none itself' else ''])]
      else
      begin
        var At:= TArray.IndexOf<string>(Heir.Form.Keys, Heir.Key);
        if (At >= 0) and (Heir.Form.ParentFonts[At] = pfTrue) then
          pChange.Overrides:= pChange.Overrides + [Name + ' has ParentFont = True and takes the font of its parent']
        else
          pChange.Takes:= pChange.Takes + [Name];
      end;
    end;
  finally
    Shadowed.Free;
  end;
end;

{ The controls inside an object that set no font themselves and for which the .dfm does not say ParentFont = False. }
function TPlanner.Followers(const pForm: TFormFile; const pPlace: TFontPlace): TArray<Integer>;
begin
  Result:= nil;
  if (pPlace.ItemPath <> '') or not SameText(pPlace.Prop, FONT_PROP) then
    Exit;
  var Follows: TArray<Boolean>;
  SetLength(Follows, Length(pForm.Objects));
  Follows[pPlace.ObjectNo]:= True;
  for var I:= pPlace.ObjectNo + 1 to High(pForm.Objects) do
  begin
    if not pForm.IsInside(I, pPlace.ObjectNo) then
      Break; { the objects of one parent stand together }
    Follows[I]:= Follows[pForm.Parents[I]] and pForm.Visual[I] and (pForm.ParentFonts[I] <> pfFalse) and
      not FPlaceAt.ContainsKey(FormKey(pForm.Path, pForm.Keys[I], '', FONT_PROP));
    if Follows[I] then
      Result:= Result + [I];
  end;
end;

procedure TPlanner.AddParentFont(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
begin
  if SameText(pPlace.Prop, FONT_PROP) and (pPlace.ItemPath = '') and (pForm.ParentFonts[pPlace.ObjectNo] = pfTrue) then
    pChange.Notes:= pChange.Notes + ['ParentFont = True here: Delphi takes the font of the parent, the name on this line has no effect'];
  var Count:= Length(Followers(pForm, pPlace));
  if Count > 0 then
    pChange.Notes:= pChange.Notes + [Format('%d control(s) inside it set no font of their own. Each takes this font while its ParentFont is True; ' +
      'the .dfm does not write ParentFont where it has the default of the class', [Count])];
end;

procedure TPlanner.AddStyleNotes(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
begin
  var Item:= pForm.Objects[pPlace.ObjectNo];
  var Users: string;
  if ContainsText(Item.ClassName, 'Style') and FStyleUsers.TryGetValue(LowerCase(Item.Name), Users) then
    pChange.Notes:= pChange.Notes + [Format('%s is a style (%s): every control that uses it changes; in the forms: %s', [Item.Name, Item.ClassName,
      if Users = '' then 'none found, look in the code' else Users])];
  for var Name in ['StyleController', 'Style.StyleController', 'Properties.StyleController'] do
  begin
    var Controller:= pForm.Value(pPlace.ObjectNo, Name);
    if Controller <> '' then
      pChange.Notes:= pChange.Notes + [Format('%s = %s: the control mixes this font with the one of the controller; which one shows is not decided here', [Name, Controller])];
  end;
end;

{ Does a fixed-width control still hold its caption? Said only when it did before and does not after. }
procedure TPlanner.AddClipping(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
begin
  var Height, Width: Integer;
  if (pPlace.ItemPath <> '') or not SameText(pPlace.Prop, FONT_PROP) or not EndsText('Height', pPlace.SizeProp) or
    not TryStrToInt(pPlace.SizeValue, Height) then
    Exit;
  var Caption:= pForm.Value(pPlace.ObjectNo, 'Caption').Replace('&', '');
  if (Caption = '') or not TryStrToInt(pForm.Value(pPlace.ObjectNo, 'Width'), Width) or SameText(pForm.Value(pPlace.ObjectNo, 'WordWrap'), 'True') or
    not (SameText(pForm.Value(pPlace.ObjectNo, 'AutoSize'), 'False') or MatchText(pForm.Objects[pPlace.ObjectNo].ClassName, FIXED_CLASSES)) then
    Exit;
  var Old: TFontFacts;
  if not FOldFacts.TryGetValue(pPlace.Font, Old) then
  begin
    var Substitute: string;
    Old:= TFontFacts.Create(pPlace.Font, FLookup(pPlace.Font, Substitute));
    FOldFacts.Add(pPlace.Font, Old);
  end;
  if not Old.Installed then
    Exit;
  var NewHeight:= if pChange.NewSize = '' then Height else -MulDiv(StrToInt(pChange.NewSize), pPlace.Pixels, POINTS_PER_INCH);
  var Before:= Old.TextWidth(Height, pPlace.Style, Caption);
  var After:= FFacts.TextWidth(NewHeight, pPlace.Style, Caption);
  if (Before <= Width) and (After > Width) then
    pChange.Warnings:= pChange.Warnings + [CLIPPED_LEAD + Format('the caption is %d px wide, was %d, the control has %d', [After, Before, Width])];
end;

procedure TPlanner.AddProofs(var pChange: TFontChange; const pPlace: TFontPlace; const pForm: TFormFile);
begin
  if FFacts.LacksCharset(pPlace.Charset) then
    pChange.Warnings:= pChange.Warnings + [Format('''%s'' does not have %s', [FRequest.ToFont, pPlace.Charset])];
  if pForm = nil then
    Exit;
  var Missing:= FFacts.MissingGlyphs(pForm.Texts[pPlace.ObjectNo]);
  if Missing <> '' then
    pChange.Warnings:= pChange.Warnings + [Format('''%s'' has no glyph for: %s (text of this component); Windows takes them from another font', [FRequest.ToFont, Missing])];
  var Texts:= TStringBuilder.Create;
  try
    for var Follower in Followers(pForm, pPlace) do
      Texts.Append(pForm.Texts[Follower]);
    Missing:= FFacts.MissingGlyphs(Texts.ToString);
  finally
    Texts.Free;
  end;
  if Missing <> '' then
    pChange.Warnings:= pChange.Warnings + [Format('''%s'' has no glyph for: %s (texts of controls inside it that set no font of their own)', [FRequest.ToFont, Missing])];
  AddClipping(pChange, pPlace, pForm);
end;

procedure TPlanner.AddFormPlace(pPlace: Integer);
begin
  var Place:= FReport.Places[pPlace];
  var Change:= Default(TFontChange);
  Change.Kind:= fcForm;
  Change.FilePath:= Place.FilePath;
  Change.Line:= Place.Line;
  Change.What:= Place.Component + '.' + Place.Prop;
  Change.OldFont:= Place.Font;
  Change.OldSize:= Place.Size;
  SetSize(Change, Place);
  var Form:= if PlaceKey(Place) = '' then nil else FTree.FormOf(Place.FilePath);
  if Form <> nil then
  begin
    AddHeirs(Change, Place, Form);
    AddParentFont(Change, Place, Form);
    AddStyleNotes(Change, Place, Form);
  end;
  AddProofs(Change, Place, Form);
  Add(Change, pPlace, Default(TFontSpan));
end;

{ ---------- code ---------- }

procedure TPlanner.AddConstant(const pSpan: TFontSpan; pPlace: Integer);
begin
  for var Known in FSpanOf do
    if SameText(Known.Path, pSpan.Path) and (Known.Start = pSpan.Start) then
      Exit;
  var Change:= Default(TFontChange);
  Change.Kind:= fcConstant;
  Change.FilePath:= pSpan.Path;
  Change.Line:= pSpan.Line;
  Change.What:= 'const ' + pSpan.ConstName;
  Change.OldFont:= FReport.Places[pPlace].Font;
  var Others: TArray<string>:= nil;
  for var Usage in FConstants.UsesOf(pSpan) do
  begin
    var User: Integer;
    if FConstUsers.TryGetValue(LowerCase(Usage.Path) + '|' + IntToStr(Usage.Start), User) then
      Change.Takes:= Change.Takes + [PlaceText(FReport.Places[User])]
    else
      Others:= Others + [Format('%s:%d', [ShortPath(Usage.Path), Usage.Line])];
  end;
  if Others <> nil then
    Change.HeldBack:= 'the constant is also used where no font is set: ' + string.Join(', ', Others);
  Add(Change, pPlace, pSpan);
end;

procedure TPlanner.AddCodePlace(pPlace: Integer);
begin
  var Place:= FReport.Places[pPlace];
  if Place.Spans = nil then
  begin
    AddOpen(Place.FilePath, Place.Line, Place.Component + '.' + Place.Prop, 'the name is joined from a constant and something else; change it by hand');
    Exit;
  end;
  if Place.ConstPos > 0 then
  begin
    for var Span in Place.Spans do
      AddConstant(Span, pPlace);
    Exit;
  end;
  var Span:= Place.Spans[0];
  var Text, Value: string;
  if not FTexts.TryGetValue(LowerCase(Span.Path), Text) or not DecodeStringLiteral(OneLine(Copy(Text, Span.Start, Span.Count)), Value) or (Value <> Place.Font) then
  begin
    AddOpen(Place.FilePath, Place.Line, Place.Component + '.' + Place.Prop, 'something else stands inside the value, such as a comment; change it by hand');
    Exit;
  end;
  var Change:= Default(TFontChange);
  Change.Kind:= fcLiteral;
  Change.FilePath:= Place.FilePath;
  Change.Line:= Place.Line;
  Change.What:= Place.Component + '.' + Place.Prop;
  Change.OldFont:= Place.Font;
  Add(Change, pPlace, Span);
end;

{ ---------- what is not decided ---------- }

{ The old name as text that no font property gets: an argument, a comparison, an array, an item of a list. }
procedure TPlanner.AddTextElsewhere;
const
  WHY_TEXT = 'the font name stands here as text; whether it names a font is not known';
begin
  for var CodeUnit in FUnits do
    for var Font in FRequest.FromFonts do
      for var Found in CodeUnit.LiteralsOf(Font) do
      begin
        var Known:= False;
        for var Span in FSpanOf do
          if SameText(Span.Path, Found.Path) and InRange(Found.Start, Span.Start, Span.Start + Span.Count - 1) then { no 'Known or .. and ..': the optimiser of dcc32 breaks it }
            Known:= True;
        if not Known then
          AddOpen(Found.Path, Found.Line, PascalLiteral(Font), WHY_TEXT);
      end;
  for var Form in FTree.Forms do
    for var Row in Form.Rows do
      if (Row.ValueKind = 'string') and MatchStr(Row.ValueText, FRequest.FromFonts) and not EndsText('FontName', Row.Name) and not EndsText('Font.Name', Row.Name) then
        AddOpen(Form.Path, Row.StartLine, Row.Name, WHY_TEXT);
end;

procedure TPlanner.AddUndecided;
begin
  for var Place in FReport.Places do
    case Place.Kind of
      fpkComputed:
        AddOpen(Place.FilePath, Place.Line, Format('%s.%s := %s', [Place.Component, Place.Prop, Place.Text]), 'the name is made while the program runs');
      fpkCopied:
        AddOpen(Place.FilePath, Place.Line, Format('%s.%s := %s', [Place.Component, Place.Prop, Place.Text]), 'the font is taken from another font while the program runs');
    end;
  AddTextElsewhere;
end;

{ The folder all files of the plan are looked for in, with a backslash. }
function FolderOf(const pSource: string): string;
begin
  Result:= IncludeTrailingPathDelimiter(if TDirectory.Exists(pSource) then pSource else ExtractFilePath(pSource));
end;

procedure TPlanner.AddNotes;
begin
  for var Font in FReport.Fonts do
    if not IsWanted(Font.Name) and (Font.Name <> FRequest.ToFont) and (AlikeTo(Font.Name) <> '') then
      FPlan.Notes:= FPlan.Notes + [Format('''%s'' (%d place(s)) differs from ''%s'' in case or spaces only and stays: --include-alike changes it too',
        [Font.Name, Length(Font.PlaceNos), AlikeTo(Font.Name)])];
  if FReport.CountOf(fpkNoName) > 0 then
    FPlan.Notes:= FPlan.Notes + [Format('%d place(s) in forms change only size, style or colour; their font name comes from the ancestor form or the default of the class (font-report --places lists them)',
      [FReport.CountOf(fpkNoName)])];
  for var CodeUnit in FUnits do
  begin
    var Styled:= False;
    for var Name in STYLE_UNITS do
      Styled:= Styled or CodeUnit.UsesUnit(Name);
    if Styled then
    begin
      FPlan.Notes:= FPlan.Notes + [Format('%s uses VCL styles: what an active style draws, and in which font, was not checked', [ShortPath(CodeUnit.Path)])];
      Break;
    end;
  end;
  var Outside:= '';
  var Folder:= FolderOf(FRequest.Source);
  var Named:= TDictionary<string, Boolean>.Create;
  try
    for var Change in FPlan.Changes do
      if not StartsText(Folder, Change.FilePath) and Named.TryAdd(LowerCase(Change.FilePath), True) then
        Outside:= Outside + (if Outside = '' then '' else ', ') + Change.FilePath;  // dl:ok concat-in-loop@d344 -- REVIEWED 2026-12-25 FONTREPL28: the few shared files of a project
  finally
    Named.Free;
  end;
  if Outside <> '' then
    FPlan.Notes:= FPlan.Notes + ['outside the folder of the project, so perhaps shared with other projects: ' + Outside];
  if (Length(FRequest.Sizes) > 0) and (FPlan.Changes <> nil) then
    FPlan.Notes:= FPlan.Notes + ['sizes are changed in forms only; a size that code sets stays'];
end;

{ ---------- the new files ---------- }

procedure TPlanner.Choose;
begin
  for var I:= 0 to High(FPlan.Changes) do
    FPlan.Changes[I].Chosen:= if FRequest.HasIds then MatchText(FPlan.Changes[I].Id, FRequest.Ids) else FPlan.Changes[I].HeldBack = '';
  for var Id in FRequest.Ids do
  begin
    var Known:= False;
    for var Change in FPlan.Changes do
      Known:= Known or SameText(Change.Id, Id);
    if not Known then
      FPlan.UnknownIds:= FPlan.UnknownIds + [Id];
  end;
end;

procedure TPlanner.AddFormEdit(pChange: Integer; const pPath: string; const pEdit: TDfmValueEdit);
begin
  var Item: TFontFormEdit;
  Item.ChangeNo:= pChange;
  Item.Edit:= TVisualEdit.Make(pPath, pEdit.Line, pEdit.Prop, pEdit.NewValue);
  FPlan.FormEdits:= FPlan.FormEdits + [Item];
end;

function TPlanner.ChangedForm(const pPath: string; const pBytes: TBytes): TBytes;
begin
  var Edits: TArray<TDfmValueEdit>:= nil;
  for var I:= 0 to High(FPlan.Changes) do
  begin
    var Change:= FPlan.Changes[I];
    if not Change.Chosen or not SameText(Change.FilePath, pPath) then
      Continue;
    var Place:= FReport.Places[FPlaceOf[I]];
    var Edit:= Default(TDfmValueEdit);
    Edit.Line:= Place.Line;
    Edit.Prop:= Place.NameProp;
    Edit.OldValue:= Place.Font;
    Edit.NewValue:= FRequest.ToFont;
    Edits:= Edits + [Edit];
    AddFormEdit(I, pPath, Edit);
    if Change.NewSize = '' then
      Continue;
    Edit.Line:= Place.SizeLine;
    Edit.Prop:= Place.SizeProp;
    Edit.OldValue:= Place.SizeValue;
    Edit.NewValue:= if EndsText('Height', Place.SizeProp) then IntToStr(-MulDiv(StrToInt(Change.NewSize), Place.Pixels, POINTS_PER_INCH)) else Change.NewSize;
    Edit.IsNumber:= True;
    Edits:= Edits + [Edit];
    AddFormEdit(I, pPath, Edit);
  end;
  Result:= EditDfmValues(pBytes, Edits, pPath);
end;

function TPlanner.ChangedCode(const pPath: string; const pBytes: TBytes): TBytes;
begin
  var Text: string;
  var FileFormat:= TTextFileFormat.Decode(pBytes, Text, pPath);
  if FileFormat.Foreign <> '' then raise EDfmValueEdit.Create(FileFormat.Foreign);
  if FileFormat.Loses then
    raise EDfmValueEdit.Create('it holds a character that is not valid in its encoding and would be lost');
  { the places count the mark, and Encode writes it by itself }
  var Marked: Boolean:= FTexts[LowerCase(pPath)] = UTF16_MARK + Text;
  if not Marked and (Text <> FTexts[LowerCase(pPath)]) then
    raise EDfmValueEdit.Create('its encoding is not clear: two readers give two texts');
  var Again:= FileFormat.Encode(Text, pPath);
  if (Length(Again) <> Length(pBytes)) or not CompareMem(@Again[0], @pBytes[0], Length(pBytes)) then
    raise EDfmValueEdit.Create('its encoding is not clear: written back, it would not have the same bytes');
  if Marked then Text:= UTF16_MARK + Text;
  { from the end, so that the positions before stay true }
  var Order:= TList<Integer>.Create;
  try
    for var I:= 0 to High(FPlan.Changes) do
      if FPlan.Changes[I].Chosen and SameText(FPlan.Changes[I].FilePath, pPath) then
      begin
        var At:= 0;
        while (At < Order.Count) and (FSpanOf[Order[At]].Start > FSpanOf[I].Start) do
          Inc(At);
        Order.Insert(At, I);
      end;
    for var I in Order do
    begin
      var Value: string;
      if not DecodeStringLiteral(OneLine(Copy(Text, FSpanOf[I].Start, FSpanOf[I].Count)), Value) or (Value <> FPlan.Changes[I].OldFont) then
        raise EDfmValueEdit.CreateFmt('line %d: the value is not ''%s''', [FPlan.Changes[I].Line, FPlan.Changes[I].OldFont]);
      Text:= Copy(Text, 1, FSpanOf[I].Start - 1) + PascalLiteral(FRequest.ToFont) + Copy(Text, FSpanOf[I].Start + FSpanOf[I].Count);
    end;
  finally
    Order.Free;
  end;
  Result:= FileFormat.Encode(if Marked then Text.Substring(1) else Text, pPath);
end;

{ The id covers every file with a place, chosen or not, so a choice made from a plan can be checked against a later one. }
procedure TPlanner.BuildOutputs;
begin
  var Hash:= THashSHA2.Create;
  var Fonts:= Copy(FRequest.FromFonts);
  TArray.Sort<string>(Fonts); { the order on the command line makes no other plan }
  Hash.Update(string.Join('|', Fonts + [FRequest.ToFont, BoolToStr(FRequest.IncludeAlike, True)]));
  for var Size in FRequest.Sizes do
    Hash.Update(Format('|%d=%d', [Size.OldSize, Size.NewSize]));
  var Done:= TDictionary<string, Boolean>.Create; { file -> has a chosen place }
  var Paths: TArray<string>:= nil;
  try
    for var Change in FPlan.Changes do
    begin
      var Chosen: Boolean;
      if not Done.TryGetValue(LowerCase(Change.FilePath), Chosen) then
      begin
        Chosen:= False;
        Paths:= Paths + [Change.FilePath];
      end;
      Done.AddOrSetValue(LowerCase(Change.FilePath), Chosen or Change.Chosen);
    end;
    for var Path in Paths do
      try
        var Output: TDfmwOutput;
        Output.FileName:= Path;
        Output.OldBytes:= TSourceFile.ReadAllBytes(Path);
        Hash.Update(LowerCase(ShortPath(Path)));
        Hash.Update(Output.OldBytes);
        if not Done[LowerCase(Path)] then
          Continue;
        Output.NewBytes:= if SameText(ExtractFileExt(Path), FORM_EXTENSION) then ChangedForm(Path, Output.OldBytes) else ChangedCode(Path, Output.OldBytes);
        FPlan.Outputs:= FPlan.Outputs + [Output];
      except
        on E: EDfmValueEdit do
        begin
          var Problem: TFontFileProblem;
          Problem.FilePath:= Path;
          Problem.Why:= E.Message;
          FPlan.RefusedFiles:= FPlan.RefusedFiles + [Problem];
        end;
        on EInOutError do { FindHeldFiles names it: it was reported unreadable }
          Continue;
      end;
  finally
    Done.Free;
  end;
  FPlan.PlanId:= Hash.HashAsString.Substring(0, PLAN_ID_LENGTH);
end;

{ '' when a file can be opened alone, so that Windows will let it be replaced. }
function WriteProblem(const pPath: string): string;
const
  TRIES = 5;
  WAIT_MS = 50; { a virus scanner holds a file that long }
begin
  Result:= '';
  for var Attempt:= 1 to TRIES do
    try
      TFileStream.Create(pPath, fmOpenReadWrite or fmShareExclusive).Free;
      Exit('');
    except
      on E: EStreamError do
      begin
        Result:= SystemReason(E.Message);
        TThread.Sleep(WAIT_MS);
      end;
    end;
end;

{ Delphi cannot load a UTF-16 form, so none is written. Changing the code beside it alone would be half a change; with --select the user
  chose the places. }
procedure TPlanner.RefuseUtf16Forms;
begin
  if FRequest.HasIds then
    Exit;
  for var Path in FFiles do
    if SameText(ExtractFileExt(Path), FORM_EXTENSION) and FileExists(Path) and not TSourceFile.WasUnreadable(Path) then
    begin
      var Text: string;
      var Name: string:= TextFileEncodingName(TTextFileFormat.ReadFile(Path, Text));
      var Names:= False;
      for var Font in FRequest.FromFonts do
        Names:= Names or ContainsText(Text, Font);
      if (Name <> UTF16_NAME) or not Names then
        Continue;
      var Problem: TFontFileProblem;
      Problem.FilePath:= Path;
      Problem.Why:= 'the form is UTF-16 and names the font; Delphi loads a form in ANSI or UTF-8 only: save it as one of these first';
      var Known:= False;
      for var Refused in FPlan.RefusedFiles do { the editor of the values may have said so already }
        Known:= Known or SameText(Refused.FilePath, Path);
      if not Known then
        FPlan.RefusedFiles:= FPlan.RefusedFiles + [Problem];
    end;
end;

procedure TPlanner.FindHeldFiles;

  procedure Add(const pPath, pWhy: string);
  begin
    for var Known in FPlan.HeldFiles do
      if SameText(Known.FilePath, pPath) then
        Exit;
    var Problem: TFontFileProblem;
    Problem.FilePath:= pPath;
    Problem.Why:= pWhy;
    FPlan.HeldFiles:= FPlan.HeldFiles + [Problem];
  end;

begin
  for var Path in FFiles do
    if TSourceFile.WasUnreadable(Path) and not MatchText(Path, FReport.Damaged) then
      Add(Path, 'another program holds it, so it was not even read');
  for var Output in FPlan.Outputs do
  begin
    var Why:= WriteProblem(Output.FileName);
    if Why <> '' then
      Add(Output.FileName, Why);
  end;
  for var Problem in FReport.Problems do
  begin
    var Held:= False;
    for var Item in FPlan.HeldFiles do
      Held:= Held or StartsText(Item.FilePath + ':', Problem);
    if not Held then
      FPlan.Unread:= FPlan.Unread + [Problem];
  end;
end;

function TPlanner.Run: TFontPlan;
begin
  ReadAll;
  for var I:= 0 to High(FReport.Places) do
    if (FReport.Places[I].Kind = fpkNamed) and IsWanted(FReport.Places[I].Font) then
      if FReport.Places[I].Source = fsoCode then
        AddCodePlace(I)
      else
        AddFormPlace(I);
  AddUndecided;
  AddNotes;
  Choose;
  BuildOutputs;
  RefuseUtf16Forms;
  FindHeldFiles;
  Result:= FPlan;
end;

function PlanFontReplace(const pRequest: TFontRequest; const pFiles: TArray<string>): TFontPlan;
begin
  var Planner:= TPlanner.Create(pRequest, pFiles);
  try
    Result:= Planner.Run;
  finally
    Planner.Free;
  end;
end;

{ Where the old bytes of pPath go: Forms\Main.dfm below pBackupDir; C:\Shared\Base.pas becomes outside\C\Shared\Base.pas. }
function BackupPlace(const pBackupDir, pFolder, pPath: string): string;
begin
  var Inner:= if StartsText(pFolder, pPath) then pPath.Substring(pFolder.Length)
    else TPath.Combine(OUTSIDE_FOLDER, pPath.Replace(':', '').TrimLeft(['\']));
  Result:= TPath.Combine(pBackupDir, Inner);
  if (Result.Length > LONGEST_PLAIN_PATH) and not Result.StartsWith('\\') then
    Result:= LONG_PATH + ExpandFileName(Result);
end;

function ApplyFontPlan(const pPlan: TFontPlan; const pBackupDir: string): TArray<string>;
begin
  if pPlan.Obstacle <> '' then
    raise EDfmWriteError.Create(pPlan.Obstacle);
  if pBackupDir = '' then
    Exit(WriteOutputs(pPlan.Outputs));
  Result:= nil;
  for var Output in pPlan.Outputs do
  begin
    var Place:= BackupPlace(pBackupDir, FolderOf(pPlan.Request.Source), Output.FileName);
    CreateFolderIfMissing(ExtractFilePath(Place));
    Result:= Result + [KeepBackup(Place, Output.OldBytes)];
  end;
  ReplaceOutputs(pPlan.Outputs, Result);
end;

end.