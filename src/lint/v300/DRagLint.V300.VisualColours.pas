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
  TVisualChange = (chShown, chLetter, chColour);
  /// <summary>Set of TVisualChange.</summary>
  TVisualChangeSet = set of TVisualChange;

  /// <summary>Colours as the form file writes them; nil = not known.</summary>
  TColourNames = TArray<string>;

  /// <summary>The writes of a project that change a control before the user sees it.</summary>
  /// <remarks>Reads the index in Create. Not thread-safe.</remarks>
  TVisualChanges = class
  strict private
    FIndex: TIndexReader;
    FChanges: TDictionary<string, TVisualChangeSet>;
    FCode: TDictionary<string, string>;
    procedure LoadChanges;
    procedure AddChange(const pPath, pReceiver: string; pChange: TVisualChange);
    function CodeOf(const pUnit: string): string;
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
  end;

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
/// <summary>Does a picture, a shape or a control nobody knows lie where the control is?</summary>
/// <param name="pObj">The control.</param>
/// <returns>False for an edit: it covers what lies there.</returns>
function LiesOnPicture(const pObj: TVisualObject): Boolean;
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
  System.RegularExpressions;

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
  FIndex:= TIndexReader.Create(pCtx.Store);
  LoadChanges;
end;

destructor TVisualChanges.Destroy;
begin
  FIndex.Free;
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
        if MatchStr(Name, ['visible', 'parent', 'show', 'hide', 'bringtofront', 'sendtoback']) then chShown
        else if MatchStr(Name, ['caption', 'action', 'focuscontrol']) then chLetter else chColour);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ Kept as `unit|control`, and for a control behind the name of a form or variable (`Form2.Label1`) also as `|control`: any unit. }
procedure TVisualChanges.AddChange(const pPath, pReceiver: string; pChange: TVisualChange);
begin
  var Before:= '';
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
      FChanges.AddOrSetValue(Place + '|' + Name, Changes + [pChange]);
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

{ Also True when the unit of the form, of an ancestor or of a frame names the control in a with statement or hands it to a routine. }
function TVisualChanges.ChangedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pChange: TVisualChange): Boolean;
begin
  if (pObj.ObjName = '') or (pObj.Parent = nil) then
    Exit(False);
  var Changes: TVisualChangeSet;
  if FChanges.TryGetValue('|' + LowerCase(pObj.ObjName), Changes) and (pChange in Changes) then
    Exit(True);
  var Units: TArray<string>:= [LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION))];
  for var Prop in pObj.Props do
  begin
    var Beside:= LowerCase(ChangeFileExt(Prop.Path, UNIT_EXTENSION));
    if not MatchStr(Beside, Units) then
      Units:= Units + [Beside];
  end;
  var Handed:= TRegEx.Create(Format('\bwith\b[^;]*\b%0:s\b(?!\.)[^;]*\bdo\b|[(,\[]\s*%0:s\s*[),\]](?!\s*:)', [TRegEx.Escape(pObj.ObjName)]), [roIgnoreCase]);
  for var CodeUnit in Units do
    if (FChanges.TryGetValue(CodeUnit + '|' + LowerCase(pObj.ObjName), Changes) and (pChange in Changes)) or
      Handed.IsMatch(CodeOf(CodeUnit)) then
      Exit(True);
  Result:= False;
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
{ Does the control take its colours from a style of DevExpress? }
function IsCx(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Publishes(CX_CONTROLLER) = vaYes) or pObj.Has('Style.Color') or pObj.Has('Style.TextColor') or pObj.Has('Style.Font.Color');
end;

{ The colour of a text as written; '' when a style controller, a skin or a missing form decides it. }
function TextColourOf(const pObj: TVisualObject): string;
begin
  if IsCx(pObj) then
    Exit(pObj.Text(if pObj.Has('Style.TextColor') then 'Style.TextColor' else 'Style.Font.Color'));
  Result:= 'clWindowText';
  var Up:= pObj;
  while Up <> nil do
  begin
    if Up.Incomplete then
      Exit('');
    if Up.Has('Font.Color') then
      Exit(Up.Text('Font.Color'));
    Up:= Up.Parent;
  end;
end;

{ Both sets; nil when one of them is not known. }
function Either(const pFirst, pSecond: TColourNames): TColourNames;
begin
  Result:= if (pFirst = nil) or (pSecond = nil) then nil else pFirst + pSecond;
end;

{ The colours the area inside a container can have; nil when that is not known. With a theme a panel shows the background of its parent
  unless ParentBackground is False, without one its own colour. }
function SurfaceOf(const pObj: TVisualObject): TColourNames;
begin
  if (pObj = nil) or pObj.Incomplete or pObj.Has('OnPaint') then
    Exit(nil);
  if pObj.Parent = nil then
  begin
    Result:= nil;
    if pObj.Has('Color') then
      Result:= [pObj.Text('Color')]
    else if pObj.Facts.Role = vrForm then
      Result:= ['clBtnFace'];
    Exit;
  end;
  if (pObj.Facts.Role <> vrForm) and not MatchText(pObj.ClsName, PLAIN_CONTAINERS) then
    Exit(nil);
  if pObj.Has('Color') and SameText(pObj.Text('ParentBackground'), 'False') then
    Exit(TColourNames.Create(pObj.Text('Color')));
  Result:= SurfaceOf(pObj.Parent);
  if pObj.Has('Color') then
    Result:= Either(Result, TColourNames.Create(pObj.Text('Color')))
  else if SameText(pObj.ClsName, 'TTabSheet') then
    Result:= Either(TColourNames.Create('clBtnFace'), TColourNames.Create('clWindow'))
  else if SameText(pObj.ClsName, 'TPanel') and not SameText(pObj.Text('ParentColor'), 'True') then
    Result:= Either(Result, TColourNames.Create('clBtnFace'));
end;

{ The colours that can lie behind the text of a control; nil when that is not known. }
function BehindText(const pObj: TVisualObject): TColourNames;
begin
  var Name:= if IsCx(pObj) then 'Style.Color' else 'Color';
  if pObj.Facts.Role = vrPanel then
    Exit(SurfaceOf(pObj));
  if pObj.Facts.Role = vrEdit then
  begin
    if pObj.Has(Name) then
      Result:= [pObj.Text(Name)]
    else if SameText(pObj.Text('ParentColor'), 'True') then
      Result:= SurfaceOf(pObj.Parent)
    else
      Result:= ['clWindow'];
    Exit;
  end;
  if not pObj.Has(Name) or SameText(pObj.Text('Transparent'), 'True') then
    Exit(SurfaceOf(pObj.Parent));
  Result:= TColourNames.Create(pObj.Text(Name));
  if not SameText(pObj.Text('Transparent'), 'False') then
    Result:= Either(Result, SurfaceOf(pObj.Parent));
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
