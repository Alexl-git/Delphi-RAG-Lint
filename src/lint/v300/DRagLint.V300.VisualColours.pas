unit DRagLint.V300.VisualColours;

{ drag-lint 2.10: which colours meet on a form, and what code changes about a control. Used by the rules of DRagLint.V300.VisualIdeas and
  DRagLint.V300.StyleForm, so both answer the same for the same control. }

interface

uses
  System.Generics.Collections,
  DRagLint.Lint.Config,
  DRagLint.Lint.RuleCatalog,
  DRagLint.V151.Api,
  DRagLint.V270.Support,
  DRagLint.Visual.Model;

type
  /// <summary>What code can change about a control.</summary>
  /// <remarks>chColourWay: a colour, but not by a plain Color:= - the font as a whole, ParentColor, a style.</remarks>
  TVisualChange = (chShown, chLetter, chColour, chColourWay);
  /// <summary>Set of TVisualChange.</summary>
  TVisualChangeSet = set of TVisualChange;

  /// <summary>One of the two colours a control stores: Color or Font.Color.</summary>
  TShownColour = (scBack, scText);
  /// <summary>Set of TShownColour.</summary>
  TShownColours = set of TShownColour;

  /// <summary>Colours as the form file writes them; nil = not known.</summary>
  TColourNames = TArray<string>;

  /// <summary>A colour and the place where the form stores it.</summary>
  TColourOrigin = record
    /// <summary>As written.</summary>
    Name: string;
    /// <summary>The control that stores it; nil for a default of the VCL.</summary>
    Obj: TVisualObject;
    /// <summary>The property; '' for a default.</summary>
    Prop: string;
    /// <summary>A default of the VCL.</summary>
    /// <param name="pName">The colour.</param>
    /// <returns>Without a control.</returns>
    class function Default(const pName: string): TColourOrigin; static;
    /// <summary>A stored colour.</summary>
    /// <param name="pObj">The control.</param>
    /// <param name="pProp">The property, which must be there.</param>
    /// <returns>Its value and place.</returns>
    class function Stored(const pObj: TVisualObject; const pProp: string): TColourOrigin; static;
  end;

  /// <summary>The colours a place can have; nil = not known.</summary>
  TColourOrigins = TArray<TColourOrigin>;

  /// <summary>The writes of a project that change a control before the user sees it.</summary>
  /// <remarks>Reads the index in Create. Not thread-safe.</remarks>
  TVisualChanges = class
  strict private
    FIndex: TIndexReader;
    FChanges: TDictionary<string, TVisualChangeSet>;
    FCode: TDictionary<string, string>;
    FColoured: TDictionary<string, Boolean>; { `unit|name`: the object a colour is set of, not one the way goes through }
    procedure LoadChanges;
    procedure AddChange(const pPath, pReceiver: string; pChanges: TVisualChangeSet);
    function IsHandedOn(const pUnits: TArray<string>; const pName: string): Boolean;
  public
    /// <summary>Reads the writes.</summary>
    /// <param name="pCtx">The project; without an SQLite index nothing counts as changed.</param>
    constructor Create(const pCtx: TV151ProjectCtx);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Can code change this about the control?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <param name="pChange">What.</param>
    /// <returns>Also True when the unit of the form, of an ancestor or of a frame names the control in a with statement or hands it to a routine.</returns>
    function ChangedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pChange: TVisualChange): Boolean;
    /// <summary>The same for the control and every one around it.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <param name="pOuter">Where to stop, itself not asked; nil = up to the form.</param>
    /// <param name="pChange">What.</param>
    /// <returns>True when one of them can be changed.</returns>
    function ChangedUpTo(const pForm: TVisualForm; const pObj, pOuter: TVisualObject; pChange: TVisualChange): Boolean;
    /// <summary>Can code change a colour of the control in a way that is no `Edit1.Color:= ..` in a unit of the form?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it, also the form itself.</param>
    /// <returns>True for `Form2.Edit1.Color`, a with statement, a control handed to a routine, a font as a whole, ParentColor.</returns>
    function ChangedAnotherWay(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    /// <summary>The code of a unit without comments and the content of strings.</summary>
    /// <param name="pUnit">The file.</param>
    /// <returns>'' for a file that cannot be read.</returns>
    function CodeOf(const pUnit: string): string;
  end;

/// <summary>Which of its own colours, Color and Font.Color, a VCL control shows.</summary>
/// <param name="pObj">A control of the VCL.</param>
/// <param name="pStyled">True when the program has a VCL style.</param>
/// <returns>Both for a class that was not measured, in a program without a style.</returns>
/// <remarks>Measured in 2.11 by counting pixels: 49 kinds of controls with every StyleElements, on Windows 11 with the standard theme and with two dark
/// styles. The Color of a grid column is another case: it shows without a style, never with one.</remarks>
function OwnColoursShown(const pObj: TVisualObject; pStyled: Boolean): TShownColours;
/// <summary>Does the control take its colours from a style of DevExpress?</summary>
/// <param name="pObj">The control.</param>
/// <returns>True when the class publishes Style.StyleController, or when the form stores a colour in Style.</returns>
function IsCx(const pObj: TVisualObject): Boolean;
/// <summary>The colour of the text of a control.</summary>
/// <param name="pObj">The control.</param>
/// <returns>As written, also by a control around it; '' when a style controller, a skin or a missing form decides it.</returns>
function TextColourOf(const pObj: TVisualObject): string;
/// <summary>The colours that can lie behind the text of a control.</summary>
/// <param name="pObj">The control.</param>
/// <returns>nil when that is not known.</returns>
function BehindText(const pObj: TVisualObject): TColourNames;
/// <summary>The same as TextColourOf, with the place it comes from.</summary>
/// <param name="pObj">The control.</param>
/// <returns>Name is '' when a style controller, a skin or a missing form decides it.</returns>
function TextSourceOf(const pObj: TVisualObject): TColourOrigin;
/// <summary>The same as BehindText, with the places the colours come from.</summary>
/// <param name="pObj">The control.</param>
/// <returns>nil when that is not known.</returns>
function BehindSources(const pObj: TVisualObject): TColourOrigins;
/// <summary>Does a picture, a shape or a control nobody knows lie where the control is?</summary>
/// <param name="pObj">The control.</param>
/// <returns>False for an edit: it covers what lies there.</returns>
function LiesOnPicture(const pObj: TVisualObject): Boolean;
/// <summary>Is the control a line, a picture, a chart or a report?</summary>
/// <param name="pObj">The control.</param>
/// <returns>True when its background is no background of a text.</returns>
function IsLineOrPicture(const pObj: TVisualObject): Boolean;
/// <summary>The units beside a form and beside the forms and frames an object takes its values from.</summary>
/// <param name="pForm">The form.</param>
/// <param name="pObj">An object of it.</param>
/// <returns>Paths in lower case, the unit of the form first.</returns>
function UnitsBeside(const pForm: TVisualForm; const pObj: TVisualObject): TArray<string>;
/// <summary>Words in a name that say a colour is meant: error, warning ...</summary>
/// <param name="pCfg">The configuration of the run.</param>
/// <param name="pRule">The rule that asks; its option meaning_names adds words.</param>
/// <returns>The built-in words and those of the option.</returns>
function MeaningNames(const pCfg: TLintConfig; const pRule: string): TArray<string>;
/// <summary>The option meaning_names, for the catalogue.</summary>
/// <returns>One text option, empty by default.</returns>
function MeaningParams: TArray<TRuleParam>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx;

const
  UNIT_EXTENSION = '.pas';
  CX_CONTROLLER = 'Style.StyleController';
  OPTION_MEANING = 'meaning_names';
  { containers whose background was looked up in the VCL source; others can draw a picture or a gradient }
  PLAIN_CONTAINERS: array[0..4] of string = ('TPanel', 'TGroupBox', 'TRadioGroup', 'TScrollBox', 'TTabSheet');
  SQL_CHANGES = 'SELECT f.path, r.receiver_text, LOWER(r.name_text) FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE COALESCE(r.receiver_text, '''') <> '''' AND ' +
    '(((r.kind = ''write'' OR r.access_mode = ''write'') AND LOWER(r.name_text) IN (''visible'', ''parent'', ''caption'', ''action'', ''focuscontrol'', ' +
    '''color'', ''textcolor'', ''parentcolor'', ''parentfont'', ''font'', ''style'', ''transparent'', ''parentbackground'')) ' +
    'OR LOWER(r.name_text) IN (''show'', ''hide'', ''bringtofront'', ''sendtoback'', ''assign''))';

constructor TVisualChanges.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FChanges:= TDictionary<string, TVisualChangeSet>.Create;
  FCode:= TDictionary<string, string>.Create;
  FColoured:= TDictionary<string, Boolean>.Create;
  FIndex:= TIndexReader.Create(pCtx.Store);
  LoadChanges;
end;

destructor TVisualChanges.Destroy;
begin
  FIndex.Free;
  FColoured.Free;
  FCode.Free;
  FChanges.Free;
  inherited;
end;

procedure TVisualChanges.LoadChanges;
begin
  if not FIndex.Ready then
    Exit;
  var Query:= FIndex.Open(SQL_CHANGES, []);
  try
    while not Query.Eof do
    begin
      var Name:= Query.Fields[2].AsString;
      AddChange(LowerCase(Query.Fields[0].AsString), LowerCase(Query.Fields[1].AsString),
        if MatchStr(Name, ['visible', 'parent', 'show', 'hide', 'bringtofront', 'sendtoback']) then [chShown]
        else if MatchStr(Name, ['caption', 'action', 'focuscontrol']) then [chLetter]
        else if Name = 'color' then [chColour] else [chColour, chColourWay]);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ Kept as `unit|control`, and for a control behind the name of a form or variable (`Form2.Label1`) also as `|control`: any unit. }
procedure TVisualChanges.AddChange(const pPath, pReceiver: string; pChanges: TVisualChangeSet);
begin
  var Before:= '';
  var Last:= TRegEx.Match(pReceiver, '(\w+)(\.font)?\s*$');
  if (chColour in pChanges) and Last.Success then
    FColoured.AddOrSetValue(pPath + '|' + Last.Groups[1].Value, True);
  for var Part in pReceiver.Split(['.']) do
  begin
    var Name:= Part.Trim;
    if Name = 'self' then
      Continue;
    var Places: TArray<string>:= [pPath];
    if Before <> '' then
      Places:= Places + [''];
    for var Place in Places do
    begin
      var Changes: TVisualChangeSet;
      if not FChanges.TryGetValue(Place + '|' + Name, Changes) then
        Changes:= [];
      FChanges.AddOrSetValue(Place + '|' + Name, Changes + pChanges);
    end;
    Before:= Name;
  end;
end;

function TVisualChanges.CodeOf(const pUnit: string): string;
begin
  if FCode.TryGetValue(LowerCase(pUnit), Result) then
    Exit;
  Result:= FIndex.TextOf(pUnit).CodeOf(1, MaxInt);
  FCode.Add(LowerCase(pUnit), Result);
end;

function UnitsBeside(const pForm: TVisualForm; const pObj: TVisualObject): TArray<string>;
begin
  Result:= [LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION))];
  for var Prop in pObj.Props do
  begin
    var Beside:= LowerCase(ChangeFileExt(Prop.Path, UNIT_EXTENSION));
    if not MatchStr(Beside, Result) then
      Result:= Result + [Beside];
  end;
end;

{ In a with statement, or as an argument. }
function TVisualChanges.IsHandedOn(const pUnits: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  var Handed:= TRegEx.Create(Format('\bwith\b[^;]*\b%0:s\b(?!\.)[^;]*\bdo\b|[(,\[]\s*%0:s\s*[),\]](?!\s*:)', [TRegEx.Escape(pName)]), [roIgnoreCase]);
  for var CodeUnit in pUnits do
    if Handed.IsMatch(CodeOf(CodeUnit)) then
      Exit(True);
end;

{ Also True when the unit of the form, of an ancestor or of a frame names the control in a with statement or hands it to a routine. }
function TVisualChanges.ChangedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pChange: TVisualChange): Boolean;
begin
  if (pObj.ObjName = '') or (pObj.Parent = nil) then
    Exit(False);
  var Changes: TVisualChangeSet;
  if FChanges.TryGetValue('|' + LowerCase(pObj.ObjName), Changes) and (pChange in Changes) then
    Exit(True);
  var Units:= UnitsBeside(pForm, pObj);
  for var CodeUnit in Units do
    if FChanges.TryGetValue(CodeUnit + '|' + LowerCase(pObj.ObjName), Changes) and (pChange in Changes) then
      Exit(True);
  Result:= IsHandedOn(Units, pObj.ObjName);
end;

function TVisualChanges.ChangedAnotherWay(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  if pObj.ObjName = '' then
    Exit(False);
  var Name:= LowerCase(pObj.ObjName);
  var Changes: TVisualChangeSet;
  if FChanges.TryGetValue('|' + Name, Changes) and (chColour in Changes) then
    Exit(True);
  var Units:= UnitsBeside(pForm, pObj);
  if pObj.Parent = nil then
  begin
    { the variable of the form, in any other unit }
    for var Key in FColoured.Keys do
      if Key.EndsWith('|' + Name) and not MatchStr(Key.Split(['|'])[0], Units) then
        Exit(True);
    Exit(TRegEx.IsMatch(CodeOf(Units[0]), '^\s*(Self\.)?(Font|ParentFont|ParentColor|TransparentColor\w*)\s*:=|\bFont\.Assign\b', [roIgnoreCase, roMultiLine]));
  end;
  for var CodeUnit in Units do
    if FChanges.TryGetValue(CodeUnit + '|' + Name, Changes) and (chColourWay in Changes) then
      Exit(True);
  Result:= IsHandedOn(Units, pObj.ObjName);
end;
{ The control and every one around it, without pOuter. }
function TVisualChanges.ChangedUpTo(const pForm: TVisualForm; const pObj, pOuter: TVisualObject; pChange: TVisualChange): Boolean;
begin
  Result:= False;
  var Up:= pObj;
  while (Up <> nil) and (Up <> pOuter) do
  begin
    if ChangedInCode(pForm, Up, pChange) then
      Exit(True);
    Up:= Up.Parent;
  end;
end;

function OwnColoursShown(const pObj: TVisualObject; pStyled: Boolean): TShownColours;
const
  ELEMENTS = 'StyleElements';
  LABELS: array[0..1] of string = ('TLabel', 'TDBText');
  { the theme or the style draws them }
  CHECKS: array[0..3] of string = ('TCheckBox', 'TRadioButton', 'TDBCheckBox', 'TButton');
  COMBOS: array[0..1] of string = ('TComboBox', 'TDBComboBox');
  CELL_GRIDS: array[0..1] of string = ('TStringGrid', 'TDrawGrid');
  { without seClient they show Color, and the text is still the one of the style }
  BACK_ONLY: array[0..7] of string = ('TPanel', 'TTreeView', 'TListView', 'TComboBox', 'TDBComboBox', 'TStringGrid', 'TDrawGrid', 'TDBGrid');
begin
  var ClientOn: Boolean:= not pObj.Has(ELEMENTS) or ContainsText(pObj.Text(ELEMENTS), 'seClient');
  var FontOn: Boolean:= not pObj.Has(ELEMENTS) or ContainsText(pObj.Text(ELEMENTS), 'seFont');
  var FlatGrid: Boolean:= MatchText(pObj.Text('DrawingStyle'), ['gdsClassic', 'gdsGradient']);
  Result:= [scBack, scText];
  if not pStyled then
  begin
    { the theme of Windows draws them }
    if MatchText(pObj.ClsName, CHECKS) or (MatchText(pObj.ClsName, COMBOS) and SameText(pObj.Text('Style'), 'csDropDownList')) then
      Exit([]);
    { gdsThemed is the default since Delphi 2010; a grid without the property shows its Color }
    if (MatchText(pObj.ClsName, CELL_GRIDS) or SameText(pObj.ClsName, 'TDBGrid')) and ClientOn and not FlatGrid and (pObj.Facts.Publishes('DrawingStyle') <> vaNo) then
      Exclude(Result, scBack);
    if MatchText(pObj.ClsName, LABELS) and SameText(pObj.Text('Transparent'), 'True') then
      Exclude(Result, scBack);
    Exit;
  end;
  if MatchText(pObj.ClsName, CHECKS) then
    Exit(if ClientOn and not FontOn then [scText] else []);
  var IsLabel:= MatchText(pObj.ClsName, LABELS);
  if not (if IsLabel then SameText(pObj.Text('Transparent'), 'False') else not ClientOn) or
    (MatchText(pObj.ClsName, CELL_GRIDS) and FlatGrid) then
    Exclude(Result, scBack);
  if FontOn and (ClientOn or IsLabel or MatchText(pObj.ClsName, BACK_ONLY)) then
    Exclude(Result, scText);
end;

{ Does the control take its colours from a style of DevExpress? }
function IsCx(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Publishes(CX_CONTROLLER) = vaYes) or pObj.Has('Style.Color') or pObj.Has('Style.TextColor') or pObj.Has('Style.Font.Color');
end;

class function TColourOrigin.Default(const pName: string): TColourOrigin;
begin
  Result.Name:= pName;
  Result.Obj:= nil;
  Result.Prop:= '';
end;

class function TColourOrigin.Stored(const pObj: TVisualObject; const pProp: string): TColourOrigin;
begin
  Result.Name:= pObj.Text(pProp);
  Result.Obj:= pObj;
  Result.Prop:= pProp;
end;

{ The colour of a text as written; '' when a style controller, a skin or a missing form decides it. }
function TextSourceOf(const pObj: TVisualObject): TColourOrigin;
begin
  if IsCx(pObj) then
    Exit(TColourOrigin.Stored(pObj, if pObj.Has('Style.TextColor') then 'Style.TextColor' else 'Style.Font.Color'));
  Result:= TColourOrigin.Default('clWindowText');
  var Up:= pObj;
  while Up <> nil do
  begin
    if Up.Incomplete then
      Exit(TColourOrigin.Default(''));
    if Up.Has('Font.Color') then
      Exit(TColourOrigin.Stored(Up, 'Font.Color'));
    Up:= Up.Parent;
  end;
end;

function TextColourOf(const pObj: TVisualObject): string;
begin
  Result:= TextSourceOf(pObj).Name;
end;

{ Both sets; nil when one of them is not known. }
function Either(const pFirst, pSecond: TColourOrigins): TColourOrigins;
begin
  Result:= if (pFirst = nil) or (pSecond = nil) then nil else pFirst + pSecond;
end;

{ The colours the area inside a container can have; nil when that is not known. With a theme a panel shows the background of its parent
  unless ParentBackground is False, without one its own colour. }
function SurfaceOf(const pObj: TVisualObject): TColourOrigins;
begin
  if (pObj = nil) or pObj.Incomplete or pObj.Has('OnPaint') then
    Exit(nil);
  if pObj.Parent = nil then
  begin
    Result:= nil;
    if pObj.Has('Color') then
      Result:= [TColourOrigin.Stored(pObj, 'Color')]
    else if pObj.Facts.Role = vrForm then
      Result:= [TColourOrigin.Default('clBtnFace')];
    Exit;
  end;
  if (pObj.Facts.Role <> vrForm) and not MatchText(pObj.ClsName, PLAIN_CONTAINERS) then
    Exit(nil);
  if pObj.Has('Color') and SameText(pObj.Text('ParentBackground'), 'False') then
    Exit(TColourOrigins.Create(TColourOrigin.Stored(pObj, 'Color')));
  Result:= SurfaceOf(pObj.Parent);
  if pObj.Has('Color') then
    Result:= Either(Result, TColourOrigins.Create(TColourOrigin.Stored(pObj, 'Color')))
  else if SameText(pObj.ClsName, 'TTabSheet') then
    Result:= TColourOrigins.Create(TColourOrigin.Default('clBtnFace'), TColourOrigin.Default('clWindow'))
  else if SameText(pObj.ClsName, 'TPanel') and not SameText(pObj.Text('ParentColor'), 'True') then
    Result:= Either(Result, TColourOrigins.Create(TColourOrigin.Default('clBtnFace')));
end;

{ The colours that can lie behind the text of a control; nil when that is not known. }
function BehindSources(const pObj: TVisualObject): TColourOrigins;
begin
  var Name:= if IsCx(pObj) then 'Style.Color' else 'Color';
  if pObj.Facts.Role = vrPanel then
    Exit(SurfaceOf(pObj));
  if pObj.Facts.Role = vrEdit then
  begin
    if pObj.Has(Name) then
      Result:= [TColourOrigin.Stored(pObj, Name)]
    else if SameText(pObj.Text('ParentColor'), 'True') then
      Result:= SurfaceOf(pObj.Parent)
    else
      Result:= [TColourOrigin.Default('clWindow')];
    Exit;
  end;
  if not pObj.Has(Name) or SameText(pObj.Text('Transparent'), 'True') then
    Exit(SurfaceOf(pObj.Parent));
  Result:= TColourOrigins.Create(TColourOrigin.Stored(pObj, Name));
  if not SameText(pObj.Text('Transparent'), 'False') then
    Result:= Either(Result, SurfaceOf(pObj.Parent));
end;

function BehindText(const pObj: TVisualObject): TColourNames;
begin
  Result:= nil;
  for var Source in BehindSources(pObj) do
    Result:= Result + [Source.Name];
end;

{ Does a picture, a shape or a control nobody knows lie where the control is? }
function LiesOnPicture(const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  if (pObj.Parent = nil) or (pObj.Facts.Role = vrEdit) then
    Exit;
  for var Other in pObj.Parent.Children do
    if (Other <> pObj) and (Other.Facts.Role in [vrDecoration, vrGraphic, vrUnknown]) and Other.Bounds.Known and pObj.Bounds.Known and
      Other.Bounds.Rect.IntersectsWith(pObj.Bounds.Rect) then
      Exit(True);
end;

{ A panel of one or two pixels is a line and has to differ from the form; a control for pictures shows them on a colour of its own; a report is paper. }
function IsLineOrPicture(const pObj: TVisualObject): Boolean;
const
  LINE = 4;
begin
  Result:= (StrToIntDef(pObj.Text('Height'), LINE) < LINE) or (StrToIntDef(pObj.Text('Width'), LINE) < LINE);
  for var Word in ['Image', 'ImgView', 'PaintBox', 'Picture', 'Chart', 'Tfrx', 'TQR'] do
    Result:= Result or ContainsText(pObj.ClsName, Word);
end;

{ Words that name a state. 'ok' and 'due' alone would stand in too many other words. }
function MeaningNames(const pCfg: TLintConfig; const pRule: string): TArray<string>;
begin
  Result:= ['error', 'warn', 'alert', 'alarm', 'status', 'overdue', 'invalid', 'missing', 'required', 'mandatory', 'fail', 'success', 'critical', 'danger'];
  for var Word in pCfg.RuleParam(pRule, OPTION_MEANING, '').Split([',', ';']) do
    if Word.Trim <> '' then
      Result:= Result + [Word.Trim];
end;

function MeaningParams: TArray<TRuleParam>;
begin
  var Option:= Default(TRuleParam);
  Option.Name:= OPTION_MEANING;
  Option.ParamType:= 'string';
  Result:= [Option];
end;

end.
