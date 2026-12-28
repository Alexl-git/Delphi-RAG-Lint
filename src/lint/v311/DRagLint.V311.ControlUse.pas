unit DRagLint.V311.ControlUse;

{ drag-lint 2.11, faults of forms: is a control named anywhere in code? TFormCode knows which properties code sets; the rules here ask the
  simpler question, because a control nobody names keeps what the form file says. }

interface

uses
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

type
  /// <summary>Takes a finding.</summary>
  /// <param name="pRule">The rule id.</param>
  /// <param name="pPath">The file.</param>
  /// <param name="pLine">The line.</param>
  /// <param name="pCol">The column.</param>
  /// <param name="pMessage">The text for the user.</param>
  TFaultReport = procedure(const pRule, pPath: string; pLine, pCol: Integer; const pMessage: string) of object;

  /// <summary>Where the names of controls stand in code.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TControlUse = class
  strict private
    FCode: TFormCode; { not owned }
    function NamedIn(const pUnit, pName: string): Boolean;
    function NamedElsewhere(const pForm: TVisualForm; const pName: string): Boolean;
  public
    /// <summary>Makes the reader.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    constructor Create(const pCode: TFormCode);
    /// <summary>Does code name the control, beside the declaration of its field?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <returns>True for a name in a unit of the form, also inside a string, and for Form.Name in any other unit of the project.</returns>
    function IsNamed(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    /// <summary>Can code reach the controls of the form without their names?</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>True for Controls[], Components[], FindComponent, and a form that hands itself to a routine.</returns>
    function WalksControls(const pForm: TVisualForm): Boolean;
    /// <summary>Is it known what every ancestor of the form does?</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>True for a class that starts from TForm itself, also without an index of the platform library.</returns>
    function KnowsAncestors(const pForm: TVisualForm): Boolean;
  end;

/// <summary>What a control is, also without an index of the platform library.</summary>
/// <param name="pObj">An object of a form.</param>
/// <returns>The role of the class facts, else the one of the standard VCL class of that name, else vrUnknown.</returns>
function RoleOf(const pObj: TVisualObject): TVisualRole;

/// <summary>Is it a form, also without an index of the platform library?</summary>
/// <param name="pForm">A form, frame or data module.</param>
/// <returns>True for a form.</returns>
function IsForm(const pForm: TVisualForm): Boolean;

/// <summary>Does the control keep its size when its window grows?</summary>
/// <param name="pObj">An object of a form.</param>
/// <returns>vaNotKnown for a class nobody knows.</returns>
function KeepsSize(const pObj: TVisualObject): TVisualAnswer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V151.DFMA.Support;

type
  TNamedRole = record
    ClsName: string;
    Role: TVisualRole;
  end;

const
  { the classes of Delphi 5 }
  STANDARD: array[0..23] of TNamedRole = ((ClsName: 'TButton'; Role: vrButton), (ClsName: 'TBitBtn'; Role: vrButton), (ClsName: 'TSpeedButton'; Role: vrButton),
    (ClsName: 'TLabel'; Role: vrLabel), (ClsName: 'TStaticText'; Role: vrStaticText), (ClsName: 'TEdit'; Role: vrEdit), (ClsName: 'TMaskEdit'; Role: vrEdit),
    (ClsName: 'TMemo'; Role: vrEdit), (ClsName: 'TRichEdit'; Role: vrEdit), (ClsName: 'TComboBox'; Role: vrEdit), (ClsName: 'TCheckBox'; Role: vrCheck),
    (ClsName: 'TRadioButton'; Role: vrCheck), (ClsName: 'TGroupBox'; Role: vrGroup), (ClsName: 'TRadioGroup'; Role: vrGroup), (ClsName: 'TPanel'; Role: vrPanel),
    (ClsName: 'TPageControl'; Role: vrPages), (ClsName: 'TTabSheet'; Role: vrPage), (ClsName: 'TListBox'; Role: vrWindowed), (ClsName: 'TStringGrid'; Role: vrWindowed),
    (ClsName: 'TDrawGrid'; Role: vrWindowed), (ClsName: 'TDBGrid'; Role: vrWindowed), (ClsName: 'TListView'; Role: vrWindowed), (ClsName: 'TTreeView'; Role: vrWindowed),
    (ClsName: 'TScrollBox'; Role: vrScroll));
  WALKS = '\b(?:Controls|Components)\s*\[|\bFindComponent\b|\b(?:ControlCount|ComponentCount)\b|(?<!\bCreate)\s*\(\s*(?:[^()]*,\s*)?Self\s*[,)]';
  SQL_ELSEWHERE = 'SELECT DISTINCT f.path FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = :p0 COLLATE NOCASE ' +
    'AND COALESCE(r.receiver_text, '''') <> '''' AND LOWER(f.path) LIKE ''%.pas''';

function RoleOf(const pObj: TVisualObject): TVisualRole;
begin
  Result:= pObj.Facts.Role;
  if Result = vrUnknown then
    for var Row in STANDARD do
      if SameText(Row.ClsName, pObj.ClsName) then
        Exit(Row.Role);
end;

function IsForm(const pForm: TVisualForm): Boolean;
begin
  Result:= (pForm.RootKind = rkForm) or ((pForm.RootKind = rkNotKnown) and (pForm.Root.Has('ClientHeight') or pForm.Root.Has('BorderStyle') or pForm.Root.Has('PixelsPerInch')));
end;

function KeepsSize(const pObj: TVisualObject): TVisualAnswer;
const
  NOT_: array[TVisualAnswer] of TVisualAnswer = (vaNotKnown, vaYes, vaNo);
begin
  if (pObj.GrowsWide = vaYes) or (pObj.GrowsHigh = vaYes) then
    Exit(vaNo);
  if (pObj.Facts.Role = vrUnknown) and (RoleOf(pObj) <> vrUnknown) and not pObj.Incomplete and not pObj.Has('Align') and not pObj.Has('Anchors') then
    Exit(vaYes);
  Result:= if pObj.GrowsWide = vaNo then NOT_[pObj.GrowsHigh] else vaNotKnown;
end;

constructor TControlUse.Create(const pCode: TFormCode);
begin
  inherited Create;
  FCode:= pCode;
end;

function TControlUse.NamedIn(const pUnit, pName: string): Boolean;
begin
  Result:= False;
  var Source:= FCode.Index.TextOf(pUnit);
  var Declares:= TRegEx.Create('^[\s\w,]*:\s*[\w.]+\s*;\s*$');
  for var Place in Source.Places(pName) do
    if Place.InText or not Declares.IsMatch(Source.CodeOf(Place.Line, Place.Line)) then
      Exit(True);
end;

function TControlUse.NamedElsewhere(const pForm: TVisualForm; const pName: string): Boolean;
begin
  Result:= False;
  var Query:= FCode.Index.Open(SQL_ELSEWHERE, [pName]);
  try
    while not Query.Eof do
    begin
      var Path:= Query.Fields[0].AsString;
      { another form can have a control of the same name: its unit has to know this form }
      if (pForm.Root.ObjName <> '') and ((Length(FCode.Index.TextOf(Path).Places(pForm.Root.ObjName)) > 0) or
        (Length(FCode.Index.TextOf(Path).Places(pForm.Root.ClsName)) > 0)) then
        Exit(True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function TControlUse.IsNamed(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  if pObj.ObjName = '' then
    Exit(True);
  for var Path in FCode.UnitsOf(pForm) do
    if NamedIn(Path, pObj.ObjName) then
      Exit(True);
  Result:= NamedElsewhere(pForm, pObj.ObjName);
end;

function TControlUse.KnowsAncestors(const pForm: TVisualForm): Boolean;
begin
  if FCode.ChainKnown(pForm) then
    Exit(True);
  var Source:= LoadPas(ChangeFileExt(pForm.Path, '.pas'));
  if not Source.Ok then
    Exit(False);
  var At:= Source.ClassIndex(pForm.Root.ClsName);
  Result:= (At >= 0) and MatchText(Source.Classes[At].ParentName, ['TForm', 'TFrame', 'TCustomForm']);
end;

function TControlUse.WalksControls(const pForm: TVisualForm): Boolean;
begin
  Result:= False;
  var Walk:= TRegEx.Create(WALKS, [roIgnoreCase]);
  for var Path in FCode.UnitsOf(pForm) do
    if Walk.IsMatch(FCode.Index.TextOf(Path).CodeOf(1, MaxInt)) then
      Exit(True);
end;

end.