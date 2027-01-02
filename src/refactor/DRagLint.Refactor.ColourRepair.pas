unit DRagLint.Refactor.ColourRepair;

{ drag-lint 2.11, lane STYLE311: the plan of `form-colours`. A fixed colour that is today exactly the colour of Windows for its role
  becomes the name of that colour: white behind a text clWindow, black text clWindowText, $F0F0F0 clBtnFace. Nothing looks different with the
  standard theme; with a high-contrast theme the colour follows.

  Every colour a form or its code stores is one node, known by the file and the line it is written in: a form that inherits, and a frame on a
  form, meet the same node. Every text with every background it can have is a pair. A change is dropped when a pair that is readable today
  is not after it: black on a yellow note stays black on yellow. What is not changed is named with its reason. Reads only. }

interface

uses
  System.SysUtils,
  DRagLint.Report.FormSource,
  DRagLint.V151.Api;

type
  /// <summary>Why a colour stays as it is.</summary>
  /// <remarks>coNone: it is changed.</remarks>
  TColourObstacle = (coNone, coMeaning, coRealColour, coLooksDifferent, coDevExpress, coVclStyle, coPicture, coClassNotKnown, coDrawsItself, coColumns,
    coTransparentColour, coCode, coCodeReads, coIndexOld, coNoText, coBackground, coPair, coFormFile);

  /// <summary>One fixed colour.</summary>
  TColourItem = record
    /// <summary>The form file or unit.</summary>
    Path: string;
    /// <summary>The line of the value, 1-based.</summary>
    Line: Integer;
    /// <summary>The control, `Panel1.Edit1`; the name of the form for the form itself.</summary>
    Control: string;
    /// <summary>Color, Font.Color, Style.Color ...</summary>
    Prop: string;
    /// <summary>The value as written.</summary>
    OldValue: string;
    /// <summary>The system colour; '' when none is equal.</summary>
    NewValue: string;
    /// <summary>Why it stays.</summary>
    Obstacle: TColourObstacle;
    /// <summary>The same as a sentence; '' when it is changed.</summary>
    Sentence: string;
    /// <summary>Which occurrence of OldValue in the unit it is, from 1; 0 for a form file.</summary>
    Ordinal: Integer;
    /// <summary>Is it changed?</summary>
    /// <returns>True without an obstacle.</returns>
    function Changes: Boolean;
  end;

  /// <summary>What to look at.</summary>
  TColourScope = record
    /// <summary>A form file or its name without path, more than one with a semicolon between them; '' for all forms.</summary>
    Only: string;
    /// <summary>Change the statements in units too.</summary>
    Code: Boolean;
    /// <summary>Does a file belong to the project and not to a library it uses? nil = every file does.</summary>
    IsOurs: TPredicate<string>;
  end;

const
  /// <summary>The obstacles as scripts read them.</summary>
  COLOUR_OBSTACLES: array[TColourObstacle] of string = ('', 'meaning', 'real-colour', 'looks-different', 'devexpress', 'vcl-style', 'picture', 'class-not-known', 'draws-itself',
    'columns', 'transparent-colour', 'code-sets-colour', 'code-reads-colour', 'index-old', 'no-text', 'background-not-known', 'pair', 'form-file');

/// <summary>Plans the repair of the fixed colours of a project.</summary>
/// <param name="pCtx">The project; Store must be a SQLite index.</param>
/// <param name="pScope">What to look at. The other forms still count: one that inherits must stay readable too.</param>
/// <param name="pGaps">Receives those of the forms asked for that were not read or only partly. They are named by NameFormGaps too.</param>
/// <param name="pUnknown">The control classes on forms with a fixed colour of which nothing is known, sorted. Without a library index the
/// controls that come with Delphi are known all the same.</param>
/// <returns>Every fixed colour a user can see, sorted by file and line. Nothing is written.</returns>
/// <exception cref="EVisualClassTable">rules\visual-classes.json is missing or damaged.</exception>
function PlanColourRepair(const pCtx: TV151ProjectCtx; const pScope: TColourScope; out pGaps: TArray<TFormGap>; out pUnknown: TArray<string>): TArray<TColourItem>;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  System.StrUtils,
  Vcl.Graphics,
  DRagLint.Core.DelphiName,
  DRagLint.Index.Freshness,
  DRagLint.V300.ColourPairs,
  DRagLint.V300.StyleCode,
  DRagLint.V300.VisualColours,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Colours,
  DRagLint.Visual.Model;

const
  COLOUR = 'Color';
  FONT_COLOUR = 'Font.Color';
  FIXED_COLOUR = 'FixedColor';
  PROPS: array[TShownColour] of string = (COLOUR, FONT_COLOUR);
  CX_BACKS: array[0..1] of string = ('Style.Color', 'StyleDisabled.Color');
  CX_TEXTS: array[0..2] of string = ('Style.TextColor', 'Style.Font.Color', 'StyleDisabled.TextColor');
  SYSTEM_TEXT = 'clWindowText';
  SYSTEM_WINDOW = 'clWindow';
  SYSTEM_FACE = 'clBtnFace';
  FACE_VALUE = $F0F0F0;
  SELF_PREFIX = 'self.';
  MEANS_SOMETHING = 'the name %s says that the colour means something';
  OPTION_RULE = 'dfm-colour-fixed';
  { a grid, tree or list paints its text on its own Color, whatever its role is called }
  OWN_WINDOW: array[0..8] of string = ('TStringGrid', 'TDrawGrid', 'TDBGrid', 'TTreeView', 'TListView', 'TCheckListBox', 'TListBox', 'TDBListBox', 'TDBLookupListBox');
  GRIDS: array[0..2] of string = ('TStringGrid', 'TDrawGrid', 'TDBGrid');
  { a variable of one of these types can hold any control }
  ANY_CONTROL: array[0..5] of string = ('TControl', 'TWinControl', 'TGraphicControl', 'TComponent', 'TObject', 'TPersistent');
  { the object of a colour that is no control }
  NOT_A_CONTROL = '(^|\.)(\w*(canvas|pen|brush|bitmap|bmp|chart|series|font|attributes|params|astyle|range|cell|interior|acanvas|afont|column|title|columns\[.*\]|items\[.*\]))$';
  { the object, and what stands on the other side of a comparison; what is done with the colour cannot be done with a colour of Windows, or gives another answer }
  COMPARED: array[0..3] of string = (
    '([\w\.\(\)\[\]]*?)\.?\b(?:Font\.)?Color\s*(?:=|<>|\band\s*\$|\bshr\b|\bxor\b)\s*(\w*)',
    '(\w*)\s*(?:(?<!:)=|<>)\s*([\w\.\(\)\[\]]*?)\.?\b(?:Font\.)?Color\b(?!\s*[\(\w])',
    '\bcase\s+([\w\.\(\)\[\]]*?)\.?\b(?:Font\.)?Color\s+of\b',
    '\bGet[RGB]Value\(\s*([\w\.\(\)\[\]]*?)\.?\b(?:Font\.)?Color\b');

type
  { a stored colour }
  TNode = class
    Item: TColourItem;
    { fixed, and somebody asked for it }
    Listed: Boolean;
    { changed together or not at all; the lower-case name of what they belong to }
    Group: string;
    function NameAfter: string;
    procedure Refuse(pObstacle: TColourObstacle; const pSentence: string);
  end;

  { one half of a pair; Node nil: a default of the VCL. Name '' = not known }
  TSide = record
    Name: string;
    Node: TNode;
    class function Make(const pName: string; const pNode: TNode = nil): TSide; static;
    function After: string;
    function Moves: Boolean;
  end;

  TPairOnForm = record
    Text, Back: TSide;
    Where: string;
  end;

  { what a unit does with colours; read once }
  TUnitColours = class
    Statements: TArray<TColourStatement>;
    { objects whose colour is compared }
    Compared: TArray<string>;
  end;

  TPlanner = class  // dl:ok high-response@8062 -- one planner per run: the steps share its nodes and pairs, a split would only pass them around
  strict private
    FCtx: TV151ProjectCtx;
    FScope: TColourScope;
    FRun: TVisualRun;
    FChanges: TVisualChanges;
    FPrograms: TColourPairs;
    FMeanings: TArray<string>;
    FNodes: TObjectDictionary<string, TNode>;
    FPairs: TList<TPairOnForm>;
    FUnits: TObjectDictionary<string, TUnitColours>;
    FNewer: TDictionary<string, Boolean>; { units that are newer than the index }
    FIds: TDictionary<string, Int64>;
    FSides: TDictionary<string, TArray<TSide>>; { CodeSides of the form at hand }
    FUnknown: TStringList;
    function IsAsked(const pPath: string): Boolean;
    function ColoursOf(const pUnit: string): TUnitColours;
    function HasMeaning(const pName: string): Boolean;
    function NodeOf(const pObj: TVisualObject; const pProp: TVisualProp): TNode;
    function CodeNode(const pObj: TVisualObject; const pUnit: string; const pStatement: TColourStatement): TNode;
    function SideOf(const pSource: TColourOrigin): TSide;
    function CodeSides(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour): TArray<TSide>;
    function ReadCodeSides(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour): TArray<TSide>;
    function HasFixedColour(const pForm: TVisualForm): Boolean;
    class function GroupOf(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour): string; static;
    function TextSides(const pForm: TVisualForm; const pObj: TVisualObject): TArray<TSide>;
    function BackSides(const pForm: TVisualForm; const pObj: TVisualObject): TArray<TSide>;
    procedure Judge(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour; const pNode: TNode);
    procedure JudgeCode(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour; const pNode: TNode);
    function MeaningOf(const pObj: TVisualObject): string;
    procedure AddPairs(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure VisitForm(const pForm: TVisualForm);
    procedure DropWithoutText;
    procedure DropUnreadable;
    function DropGroups: Boolean;
  public
    constructor Create(const pCtx: TV151ProjectCtx; const pScope: TColourScope);
    destructor Destroy; override;
    function Plan: TArray<TColourItem>;
    function Gaps: TArray<TFormGap>;
    function Unknown: TArray<string>;
  end;

{ ---------- values ---------- }

function TColourItem.Changes: Boolean;
begin
  Result:= (Obstacle = coNone) and (NewValue <> '');
end;

function TNode.NameAfter: string;
begin
  Result:= if Listed and Item.Changes then Item.NewValue else Item.OldValue;
end;

{ The first reason stays. }
procedure TNode.Refuse(pObstacle: TColourObstacle; const pSentence: string);
begin
  if Item.Obstacle <> coNone then
    Exit;
  Item.Obstacle:= pObstacle;
  Item.Sentence:= pSentence;
end;

class function TSide.Make(const pName: string; const pNode: TNode): TSide;
begin
  Result.Name:= pName;
  Result.Node:= pNode;
end;

function TSide.After: string;
begin
  Result:= if Node = nil then Name else Node.NameAfter;
end;

function TSide.Moves: Boolean;
begin
  Result:= (Node <> nil) and Node.Listed and Node.Item.Changes;
end;

function OneSide(const pSide: TSide): TArray<TSide>;
begin
  SetLength(Result, 1);
  Result[0]:= pSide;
end;

{ The system colour that has exactly this value in the standard light theme. }
function EqualSystemColour(pValue: TColor; pHalf: TShownColour): string;
begin
  Result:= '';
  if pHalf = scText then
    Result:= if pValue = clBlack then SYSTEM_TEXT else ''
  else if pValue = clWhite then
    Result:= SYSTEM_WINDOW
  else if pValue = FACE_VALUE then
    Result:= SYSTEM_FACE;
end;

{ Two system colours that Windows makes for other partners: clWindowText on clInfoBk. }
function IsMixed(const pText, pBack: string): Boolean;
const
  OF_ITS_OWN = [cpHighlight, cpInfo];
begin
  var TextPair:= TextPairOf(pText);
  var BackPair:= BackPairOf(pBack);
  Result:= (BackPair = cpNone) or ((TextPair <> BackPair) and ((TextPair in OF_ITS_OWN) or (BackPair in OF_ITS_OWN)));
end;

{ Readable today and with every theme? }
function IsGood(const pText, pBack: string): Boolean;
begin
  var Text, Back: TColor;
  if FixedColour(pText, Text) then
    Exit(FixedColour(pBack) or ReadsOnBoth(Text));
  if FixedColour(pBack, Back) then
    Exit(CarriesBoth(Back));
  Result:= not IsMixed(pText, pBack);
end;

function ShownName(const pObj: TVisualObject): string;
begin
  Result:= if pObj.Key <> '' then pObj.Key else pObj.ObjName;
end;

{ ---------- the planner ---------- }

constructor TPlanner.Create(const pCtx: TV151ProjectCtx; const pScope: TColourScope);
begin
  inherited Create;
  FCtx:= pCtx;
  FScope:= pScope;
  FRun:= TVisualRun.Create(pCtx, True);
  FUnknown:= TStringList.Create(dupIgnore, True, False);
  FChanges:= TVisualChanges.Create(pCtx);
  FPrograms:= TColourPairs.Create(pCtx, FRun, FChanges);
  FMeanings:= MeaningNames(pCtx.Cfg, OPTION_RULE);
  FNodes:= TObjectDictionary<string, TNode>.Create([doOwnsValues]);
  FPairs:= TList<TPairOnForm>.Create;
  FUnits:= TObjectDictionary<string, TUnitColours>.Create([doOwnsValues]);
  FNewer:= TDictionary<string, Boolean>.Create;
  FIds:= TDictionary<string, Int64>.Create;
  FSides:= TDictionary<string, TArray<TSide>>.Create;
  for var Path in ChangedFilePaths(pCtx.Store) do
    FNewer.AddOrSetValue(LowerCase(Path), True);
  for var Id in pCtx.Store.GetAllFileIds do
    FIds.AddOrSetValue(LowerCase(pCtx.Store.GetFilePath(Id)), Id);
end;

destructor TPlanner.Destroy;
begin
  FUnknown.Free;
  FSides.Free;
  FIds.Free;
  FNewer.Free;
  FUnits.Free;
  FPairs.Free;
  FNodes.Free;
  FPrograms.Free;
  FChanges.Free;
  FRun.Free;
  inherited;
end;

function TPlanner.Unknown: TArray<string>;
begin
  Result:= FUnknown.ToStringArray;
end;

{ A unit is asked for with its form. }
function TPlanner.IsAsked(const pPath: string): Boolean;
begin
  var FormFile:= ChangeFileExt(pPath, '.dfm');
  Result:= FScope.Only = '';
  for var Name in FScope.Only.Split([';']) do
    Result:= Result or MatchText(Name.Trim, [FormFile, ExtractFileName(FormFile), ChangeFileExt(ExtractFileName(FormFile), '')]) or SameText(ExpandFileName(Name.Trim), FormFile);
  Result:= Result and (not Assigned(FScope.IsOurs) or FScope.IsOurs(pPath));
end;

function TPlanner.HasMeaning(const pName: string): Boolean;
begin
  Result:= False;
  for var Word in FMeanings do
    if ContainsText(pName, Word) then
      Exit(True);
end;

{ The control or a container around it whose name says that its colour is meant; '' = none. The form does not count: TErrorDialog has a
  white background like any other. }
function TPlanner.MeaningOf(const pObj: TVisualObject): string;
begin
  Result:= '';
  var Up:= pObj;
  while (Up <> nil) and (Up.Parent <> nil) do
  begin
    if HasMeaning(Up.ObjName) then
      Exit(Up.ObjName);
    Up:= Up.Parent;
  end;
end;

function TPlanner.ColoursOf(const pUnit: string): TUnitColours;
begin
  if FUnits.TryGetValue(pUnit, Result) then
    Exit;
  Result:= TUnitColours.Create;
  FUnits.Add(pUnit, Result);
  var Code:= FChanges.CodeOf(pUnit);
  if not ContainsText(Code, COLOUR) then
    Exit;
  if TNameRegEx.IsMatch(Code, '\bColor\s*:=', [roIgnoreCase]) then
  begin
    var Id: Int64;
    if not FIds.TryGetValue(pUnit, Id) then
      Id:= 0;
    Result.Statements:= TV300StyleCodeRules.StatementsOf(TV151FileCtx.Make(pUnit, FCtx.Cfg, FCtx.Store, Id, FCtx.LibStore, ''));
  end;
  for var Pattern in COMPARED do
    for var Match in TNameRegEx.Matches(Code, Pattern, [roIgnoreCase]) do
    begin
      var Owner:= Match.Groups[1].Value;
      var Other:= if Match.Groups.Count > 2 then Match.Groups[2].Value else '';
      if Pattern = COMPARED[1] then
      begin
        Owner:= Match.Groups[2].Value;
        Other:= Match.Groups[1].Value;
      end;
      { = clRed gives the same answer before and after }
      var Value: TColor;
      if FixedColour(Other, Value) and not IsGrey(Value) then
        Continue;
      Result.Compared:= Result.Compared + [LowerCase(Owner)];
    end;
end;

{ The node of a colour a form file stores. }
function TPlanner.NodeOf(const pObj: TVisualObject; const pProp: TVisualProp): TNode;
begin
  var Key:= Format('%s|%d|%s', [LowerCase(pProp.Path), pProp.Line, LowerCase(pProp.Name)]);
  if FNodes.TryGetValue(Key, Result) then
    Exit;
  Result:= TNode.Create;
  FNodes.Add(Key, Result);
  Result.Item.Path:= pProp.Path;
  Result.Item.Line:= pProp.Line;
  Result.Item.Control:= ShownName(pObj);
  Result.Item.Prop:= pProp.Name;
  Result.Item.OldValue:= pProp.Text;
  Result.Listed:= FixedColour(pProp.Text) and IsAsked(pProp.Path);
  if FRun.Tree.HasGap(pProp.Path) then
    Result.Refuse(coFormFile, 'the form file was not read to its end, so what else is in the form is not known')
  else if FRun.Tree.FormOf(pProp.Path).Utf16 then
    Result.Refuse(coFormFile, 'the form is UTF-16; Delphi loads a form in ANSI or UTF-8 only: save it as one of these first');
end;

{ The node of a statement. }
function TPlanner.CodeNode(const pObj: TVisualObject; const pUnit: string; const pStatement: TColourStatement): TNode;
begin
  var Key:= Format('%s|%d|%s|%d', [pUnit, pStatement.Line, LowerCase(pStatement.Colour), pStatement.Ordinal]);
  if FNodes.TryGetValue(Key, Result) then
    Exit;
  Result:= TNode.Create;
  FNodes.Add(Key, Result);
  Result.Item.Path:= if FIds.ContainsKey(pUnit) then FCtx.Store.GetFilePath(FIds[pUnit]) else pUnit;
  Result.Item.Line:= pStatement.Line;
  Result.Item.Control:= ShownName(pObj);
  Result.Item.Prop:= if pStatement.IsText then FONT_COLOUR else COLOUR;
  Result.Item.OldValue:= if pStatement.Token <> '' then pStatement.Token else pStatement.Colour;
  Result.Item.Ordinal:= pStatement.Ordinal;
  Result.Listed:= FScope.Code and FixedColour(pStatement.Colour) and IsAsked(pUnit);
end;

function TPlanner.SideOf(const pSource: TColourOrigin): TSide;
begin
  Result:= TSide.Make(pSource.Name);
  var Prop: TVisualProp;
  if (pSource.Obj <> nil) and pSource.Obj.Find(pSource.Prop, Prop) then
    Result.Node:= NodeOf(pSource.Obj, Prop);
end;

{ Is the object of a statement this control? }
function IsOwner(const pStatement: TColourStatement; const pObj: TVisualObject): Boolean;
begin
  var Owner:= pStatement.Owner;
  if Owner.StartsWith(SELF_PREFIX) then
    Owner:= Owner.Substring(SELF_PREFIX.Length);
  if (pStatement.OfClass <> '') and (pObj.Parent = nil) and not SameText(pStatement.OfClass, pObj.ClsName) then
    Exit(False);
  if pObj.Parent = nil then
    Exit(MatchText(Owner, ['', 'self', pObj.ObjName]));
  { with ColorDialog1 do Panel1.Color:= Color gives colordialog1.panel1 }
  Result:= (pObj.ObjName <> '') and (MatchText(Owner, [pObj.ObjName, pObj.Key]) or EndsText('.' + pObj.ObjName, Owner));
end;

{ The class an object in code is known by: TEdit(Sender), (Sender as TEdit), a variable with a declaration; '' = not known. }
function ClassInCode(const pOwner, pCode: string): string;
begin
  var Cast:= TNameRegEx.Match(pOwner, '^\(*(t\w+)\(|as(t\w+)\)$', [roIgnoreCase]);
  if Cast.Success then
    Exit(Cast.Groups[Cast.Groups.Count - 1].Value);
  Result:= '';
  if not TNameRegEx.IsMatch(pOwner, '^\w+$') then
    Exit;
  var Declared:= TNameRegEx.Match(pCode, Format('\b%s\b(?:\s*,\s*\w+)*\s*:\s*(\w+)', [pOwner]), [roIgnoreCase]);
  if Declared.Success then
    Result:= Declared.Groups[1].Value;
end;

{ Can an object that is no control of the form by its name be this control all the same? }
function MayBe(const pOwner, pCode: string; const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  var Owner:= if pOwner.StartsWith(SELF_PREFIX) then pOwner.Substring(SELF_PREFIX.Length) else pOwner;
  if (Owner = '') or (Owner = 'self') or TNameRegEx.IsMatch(Owner, NOT_A_CONTROL, [roIgnoreCase]) then
    Exit(False);
  for var Obj in pForm.Objects do
    if MatchText(Owner, [Obj.ObjName, Obj.Key]) then
      Exit(False);
  { a member of another object; ChangedAnotherWay looks for `Form2.Edit1` }
  if TNameRegEx.IsMatch(Owner, '^[\w\.]+\.\w+$') then
    Exit(False);
  var Known:= ClassInCode(Owner, pCode);
  Result:= (Known = '') or SameText(Known, pObj.ClsName) or MatchText(Known, ANY_CONTROL) or StartsText('TCustom', Known);
end;

{ The two halves of a control are asked for by every text on it. }
function TPlanner.CodeSides(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour): TArray<TSide>;
begin
  var Key:= Format('%p|%s', [Pointer(pObj), PROPS[pHalf]]);
  if FSides.TryGetValue(Key, Result) then
    Exit;
  Result:= ReadCodeSides(pForm, pObj, pHalf);
  FSides.Add(Key, Result);
end;

{ A form that inherits, and one with the frame, give the same answer as the file that declares the control. }
class function TPlanner.GroupOf(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour): string;
begin
  var Home:= if pObj.DeclaredIn <> '' then pObj.DeclaredIn else pForm.Path;
  Result:= Format('%s|%s|%s', [LowerCase(Home), LowerCase(pObj.ObjName), PROPS[pHalf]]);
end;

{ The colours code gives this half of a control. A value that is not known gives a side without a name. }
function TPlanner.ReadCodeSides(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour): TArray<TSide>;
begin
  Result:= nil;
  if FChanges.ChangedAnotherWay(pForm, pObj) then
    Exit(OneSide(TSide.Make('')));
  var UsesGraphics:= TNameRegEx.Create('\bGraphics\b', [roIgnoreCase]);
  for var CodeUnit in UnitsBeside(pForm, pObj) do
  begin
    var Code:= FChanges.CodeOf(CodeUnit);
    var KnowsNames: Boolean:= UsesGraphics.IsMatch(Code);
    for var Statement in ColoursOf(CodeUnit).Statements do
    begin
      if Statement.IsText <> (pHalf = scText) then
        Continue;
      if not IsOwner(Statement, pObj) then
      begin
        if not Statement.Paints and MayBe(Statement.Owner, Code, pForm, pObj) then
          Result:= Result + [TSide.Make('')];
        Continue;
      end;
      if Statement.Colour = '' then
      begin
        Result:= Result + [TSide.Make('')];
        Continue;
      end;
      var Node:= CodeNode(pObj, CodeUnit, Statement);
      Result:= Result + [TSide.Make(Statement.Colour, Node)];
      var Value: TColor;
      if not Node.Listed or not FixedColour(Statement.Colour, Value) then
        Continue;
      Node.Item.NewValue:= EqualSystemColour(Value, pHalf);
      if HasMeaning(Statement.Routine) then
        Node.Refuse(coMeaning, Format(MEANS_SOMETHING, [Statement.Routine]))
      else if not IsGrey(Value) or (Node.Item.NewValue = '') then
        Continue
      else if Statement.Token = '' then
        Node.Refuse(coCode, 'the value is not written as one name or number')
      else if not KnowsNames then
        Node.Refuse(coCode, 'the unit does not use Vcl.Graphics, where the names of the colours are');
    end;
  end;
end;

{ The colours the text of a control can have. }
function TPlanner.TextSides(const pForm: TVisualForm; const pObj: TVisualObject): TArray<TSide>;
begin
  if IsCx(pObj) then
  begin
    var Own:= TextSourceOf(pObj);
    Exit(OneSide(if Own.Name = '' then TSide.Make(SYSTEM_TEXT) else SideOf(Own)));
  end;
  if scText not in OwnColoursShown(pObj, False) then
    Exit(OneSide(TSide.Make(SYSTEM_TEXT)));
  Result:= [SideOf(TextSourceOf(pObj))];
  var Up:= pObj;
  while Up <> nil do
  begin
    Result:= Result + CodeSides(pForm, Up, scText);
    if Up.Has(FONT_COLOUR) or SameText(Up.Text('ParentFont'), 'False') then
      Break;
    Up:= Up.Parent;
  end;
end;

{ The colours that can lie behind it. }
function TPlanner.BackSides(const pForm: TVisualForm; const pObj: TVisualObject): TArray<TSide>;
begin
  Result:= nil;
  if pObj.Facts.Role in [vrButton, vrBar] then
    Exit(OneSide(TSide.Make(SYSTEM_FACE)));
  var OwnWindow: Boolean:= MatchText(pObj.ClsName, OWN_WINDOW);
  if ((pObj.Facts.Role in [vrUnknown, vrWindowed]) and not OwnWindow) or LiesOnPicture(pObj) then
    Exit(OneSide(TSide.Make('')));
  var Shown: Boolean:= IsCx(pObj) or (scBack in OwnColoursShown(pObj, False));
  if OwnWindow or not Shown then
  begin
    var Prop: TVisualProp;
    if not Shown and (pObj.Facts.Role = vrCheck) then
      Result:= nil
    else
    begin
      Result:= [if Shown and pObj.Find(COLOUR, Prop) then TSide.Make(Prop.Text, NodeOf(pObj, Prop)) else TSide.Make(SYSTEM_WINDOW)];
      if Shown then
        Result:= Result + CodeSides(pForm, pObj, scBack);
      if MatchText(pObj.ClsName, GRIDS) then
        Result:= Result + [if pObj.Find(FIXED_COLOUR, Prop) then TSide.Make(Prop.Text, NodeOf(pObj, Prop)) else TSide.Make(SYSTEM_FACE)];
      Exit;
    end;
  end;
  var Sources:= BehindSources(pObj);
  if Sources = nil then
    Exit(OneSide(TSide.Make('')));
  var IsOwn:= True;
  for var Source in Sources do
  begin
    Result:= Result + [SideOf(Source)];
    IsOwn:= IsOwn and ((Source.Obj = pObj) or ((Source.Obj = nil) and (pObj.Facts.Role = vrEdit)));
  end;
  { without the property a label is transparent with a theme of Windows and opaque without: both must work }
  var Own: TVisualProp;
  if (pObj.Facts.Role in [vrLabel, vrDataText]) and not pObj.Has('Transparent') and pObj.Find(COLOUR, Own) then
    Result:= Result + [TSide.Make(Own.Text, NodeOf(pObj, Own))];
  if not IsCx(pObj) then
    Result:= Result + CodeSides(pForm, pObj, scBack);
  if IsOwn then
    Exit;
  var Up:= pObj.Parent;
  while Up <> nil do
  begin
    Result:= Result + CodeSides(pForm, Up, scBack);
    Up:= Up.Parent;
  end;
end;

{ An event with which the program paints the control. }
function PaintEvent(const pObj: TVisualObject): string;
begin
  Result:= '';
  for var Prop in pObj.Props do
    if StartsText('On', Prop.Name) and (ContainsText(Prop.Name, 'Draw') or ContainsText(Prop.Name, 'Paint')) then
      Exit(Prop.Name);
end;

{ Is the colour read, apart from a comparison with a real colour? }
function ReadsMoreThanCompare(const pCode: string; const pRead: TNameRegEx): Boolean;
begin
  Result:= False;
  var Comparison:= TNameRegEx.Create('^\s*(?:=|<>)\s*(\w+)');
  for var Match in pRead.Matches(pCode) do
  begin
    var Behind:= Comparison.Match(pCode.Substring(Match.Index + Match.Length - 1, 60));
    var Value: TColor;
    if not (Behind.Success and FixedColour(Behind.Groups[1].Value, Value) and not IsGrey(Value)) then
      Exit(True);
  end;
end;

{ What code does with the colour. }
procedure TPlanner.JudgeCode(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour; const pNode: TNode);
begin
  for var CodeUnit in UnitsBeside(pForm, pObj) do
  begin
    if FNewer.ContainsKey(CodeUnit) then
      pNode.Refuse(coIndexOld, ExtractFileName(CodeUnit) + ' is newer than the index: run drag-lint index first');
    var Code:= FChanges.CodeOf(CodeUnit);
    for var Owner in ColoursOf(CodeUnit).Compared do
    begin
      var Statement:= Default(TColourStatement);
      Statement.Owner:= Owner;
      if IsOwner(Statement, pObj) or MayBe(Owner, Code, pForm, pObj) then
        pNode.Refuse(coCodeReads, ExtractFileName(CodeUnit) + ' compares or splits the colour, and clWindow is another value than clWhite');
    end;
  end;
  { a value the program works with: the colour field of a dialog }
  var IsRead:= TNameRegEx.Create(Format('\b%s\s*\.\s*%s\b(?!\s*:=)', [TNameRegEx.Escape(pObj.ObjName), if pHalf = scText then '(?:Font\s*\.\s*)Color' else 'Color']), [roIgnoreCase]);
  if pObj.ObjName <> '' then
    for var CodeUnit in UnitsBeside(pForm, pObj) do
      if ReadsMoreThanCompare(FChanges.CodeOf(CodeUnit), IsRead) then
        pNode.Refuse(coCodeReads, ExtractFileName(CodeUnit) + ' reads the colour');
  for var Side in CodeSides(pForm, pObj, pHalf) do
    if Side.Name = '' then
      pNode.Refuse(coCode, 'code changes the colour, and to which value is not known')
    else if not FScope.Code and (pNode.Item.Ordinal = 0) then
      pNode.Refuse(coCode, 'code sets this colour too: --code looks at both');
end;

{ Fills the system colour of a node and the first reason why it is not used. }
procedure TPlanner.Judge(const pForm: TVisualForm; const pObj: TVisualObject; pHalf: TShownColour; const pNode: TNode);
begin
  var Value: TColor;
  if not pNode.Listed or not FixedColour(pNode.Item.OldValue, Value) then
    Exit;
  pNode.Item.NewValue:= EqualSystemColour(Value, pHalf);
  pNode.Group:= GroupOf(pForm, pObj, pHalf);
  var Meant:= MeaningOf(pObj);
  if Meant <> '' then
    pNode.Refuse(coMeaning, Format(MEANS_SOMETHING, [Meant]));
  if not IsGrey(Value) then
    pNode.Refuse(coRealColour, 'a real colour, no colour of Windows');
  if IsCx(pObj) or StartsText('Tcx', pObj.ClsName) or StartsText('Tdx', pObj.ClsName) then
    pNode.Refuse(coDevExpress, 'a skin of DevExpress does not follow the colours of Windows: remove the value and let the skin decide');
  if pNode.Item.NewValue = '' then
    pNode.Refuse(coLooksDifferent, 'no colour of Windows has this value for this role');
  if FPrograms.SourceOf(pForm.Path) = csVclStyle then
    pNode.Refuse(coVclStyle, 'the program has a VCL style, and a colour of Windows does not follow it: let StyleElements decide');
  if (pObj.Facts.Role in [vrDecoration, vrGraphic]) or IsLineOrPicture(pObj) then
    pNode.Refuse(coPicture, 'a line, a picture or a chart, not the background of a text');
  if pHalf = scBack then
    for var Child in pObj.Children do
      if EndsText('Image', Child.ClsName) then
        pNode.Refuse(coPicture, Format('the picture %s lies on it, and its own background can be the same colour', [ShownName(Child)]));
  if pObj.Facts.Role = vrUnknown then
    pNode.Refuse(coClassNotKnown, Format('what %s does with the colour is not known', [pObj.ClsName]));
  var Event:= PaintEvent(pObj);
  if Event <> '' then
    pNode.Refuse(coDrawsItself, Format('code paints the control: %s', [Event]));
  if SameText(pForm.Root.Text('TransparentColor'), 'True') then
    pNode.Refuse(coTransparentColour, 'the form has a TransparentColor');
  if pNode.Item.Obstacle = coNone then
    JudgeCode(pForm, pObj, pHalf, pNode);
end;

procedure TPlanner.AddPairs(const pForm: TVisualForm; const pObj: TVisualObject);
begin
  var HasText: Boolean:= (pObj.Facts.Role in [vrUnknown, vrWindowed, vrLabel, vrStaticText, vrDataText, vrEdit, vrButton, vrCheck, vrGroup, vrBar]) or
    MatchText(pObj.ClsName, OWN_WINDOW) or ((pObj.Facts.Role = vrPanel) and ShowsCaption(pObj));
  if not HasText then
    Exit;
  var Backs:= BackSides(pForm, pObj);
  for var Text in TextSides(pForm, pObj) do
    for var Back in Backs do
    begin
      var Pair: TPairOnForm;
      Pair.Text:= Text;
      Pair.Back:= Back;
      Pair.Where:= ShownName(pObj);
      FPairs.Add(Pair);
      if (Back.Name <> '') or not FixedColour(Text.Name) then
        Continue;
      { a fixed text on a background nobody knows: it can be any container around it }
      var Up:= pObj.Parent;
      while Up <> nil do
      begin
        var Prop: TVisualProp;
        if Up.Find(COLOUR, Prop) then
          NodeOf(Up, Prop).Refuse(coBackground, Format('what lies behind %s, which has a fixed text colour, is not known', [Pair.Where]));
        Up:= Up.Parent;
      end;
    end;
end;

{ A form without one has nothing to repair and nothing that could suffer. }
function TPlanner.HasFixedColour(const pForm: TVisualForm): Boolean;
begin
  Result:= False;
  for var Obj in pForm.Objects do
    for var Prop in Obj.Props do
      if EndsText(COLOUR, Prop.Name) and FixedColour(Prop.Text) then
        Exit(True);
  if not FScope.Code then
    Exit;
  for var CodeUnit in UnitsBeside(pForm, pForm.Root) do
    for var Statement in ColoursOf(CodeUnit).Statements do
      if FixedColour(Statement.Colour) then
        Exit(True);
end;

procedure TPlanner.VisitForm(const pForm: TVisualForm);
begin
  FSides.Clear;
  if (pForm.Root = nil) or not HasFixedColour(pForm) then
    Exit;
  for var Obj in pForm.Objects do
  begin
    if (Obj.Facts.Role in [vrNonVisual, vrReport]) or (Obj.Shown = vsReport) then
      Continue;
    if (Obj.Facts.Role = vrUnknown) and IsAsked(pForm.Path) then
      FUnknown.Add(Obj.ClsName);
    var Shown:= OwnColoursShown(Obj, FPrograms.SourceOf(pForm.Path) = csVclStyle);
    for var Prop in Obj.Props do
    begin
      var IsText: Boolean:= SameText(Prop.Name, FONT_COLOUR) or MatchText(Prop.Name, CX_TEXTS);
      if not IsText and not SameText(Prop.Name, COLOUR) and not MatchText(Prop.Name, CX_BACKS) then
        Continue;
      var Half: TShownColour:= if IsText then scText else scBack;
      { nobody sees the colour: not worth a line }
      if MatchText(Prop.Name, PROPS) and (Half not in Shown) then
        NodeOf(Obj, Prop).Listed:= False;
      Judge(pForm, Obj, Half, NodeOf(Obj, Prop));
    end;
    for var Half in [scBack, scText] do
      for var Side in CodeSides(pForm, Obj, Half) do
        if Side.Node = nil then
          Continue
        else if Half in Shown then
          Judge(pForm, Obj, Half, Side.Node)
        else
          Side.Node.Listed:= False;
    AddPairs(pForm, Obj);
  end;
  var Source:= FRun.Tree.FormOf(pForm.Path);
  if Source = nil then
    Exit;
  for var Row in Source.Rows do
  begin
    if (Row.Depth = 0) or not MatchText(Row.Name, [COLOUR, FONT_COLOUR]) then
      Continue;
    var Grid:= pForm.Find(Source.Objects[Row.ObjectOrdinal].Name);
    var Prop: TVisualProp;
    if Grid <> nil then
      for var Name in PROPS do
        if Grid.Find(Name, Prop) then
          NodeOf(Grid, Prop).Refuse(coColumns, 'its columns or items have colours of their own');
  end;
end;

{ ---------- what stays readable ---------- }

{ One is refused: the others of the same half of the same control too, so that code and form never put two different whites on it. }
function TPlanner.DropGroups: Boolean;
begin
  Result:= False;
  var Refused:= TDictionary<string, TNode>.Create;
  try
    for var Node in FNodes.Values do
      if Node.Listed and (Node.Item.NewValue <> '') and (Node.Item.Obstacle <> coNone) then
        Refused.AddOrSetValue(Node.Group, Node);
    for var Node in FNodes.Values do
    begin
      var Other: TNode;
      if not Node.Listed or not Node.Item.Changes or not Refused.TryGetValue(Node.Group, Other) then
        Continue;
      Node.Refuse(Other.Item.Obstacle, Format('stays like the same colour in %s, line %d: %s', [ExtractFileName(Other.Item.Path), Other.Item.Line, Other.Item.Sentence]));
      Result:= True;
    end;
  finally
    Refused.Free;
  end;
end;

{ A colour that meets no text: a field that shows a colour, the paper of a preview, a frame around a picture. What it is for is not known. }
procedure TPlanner.DropWithoutText;
begin
  var Met:= TDictionary<TNode, Boolean>.Create;
  try
    for var Pair in FPairs do
      for var Side in [Pair.Text, Pair.Back] do
        if Side.Node <> nil then
          Met.AddOrSetValue(Side.Node, True);
    for var Node in FNodes.Values do
      if Node.Listed and Node.Item.Changes and not Met.ContainsKey(Node) then
        Node.Refuse(coNoText, 'no text lies on it or takes it, so what the colour is for is not known');
  finally
    Met.Free;
  end;
end;

procedure TPlanner.DropUnreadable;
begin
  var Again: Boolean;
  repeat
    Again:= DropGroups;
    for var Pair in FPairs do
    begin
      if not (Pair.Text.Moves or Pair.Back.Moves) then
        Continue;
      var Obstacle:= coPair;
      var Why:= '';
      if (Pair.Text.Name = '') or (Pair.Back.Name = '') then
      begin
        Obstacle:= coBackground;
        Why:= Format('the %s of %s is not known', [if Pair.Text.Name = '' then 'text colour' else 'background', Pair.Where]);
      end
      else
      begin
        { on a background that keeps a colour of its own the text keeps its own too, also where both could be read }
        if IsGood(Pair.Text.After, Pair.Back.After) and not (Pair.Text.Moves and FixedColour(Pair.Back.After)) then
          Continue;
        Why:= Format('%s has the text %s on %s: only one of the two would follow Windows', [Pair.Where, Pair.Text.Name, Pair.Back.Name]);
      end;
      if Pair.Text.Moves then
        Pair.Text.Node.Refuse(Obstacle, Why);
      if Pair.Back.Moves then
        Pair.Back.Node.Refuse(Obstacle, Why);
      Again:= True;
    end;
  until not Again;
end;

function TPlanner.Plan: TArray<TColourItem>;
begin
  FRun.ForEach(VisitForm);
  DropWithoutText;
  DropUnreadable;
  Result:= nil;
  for var Node in FNodes.Values do
    if Node.Listed and ((Node.Item.NewValue <> '') or (Node.Item.Obstacle <> coNone)) then
      Result:= Result + [Node.Item];
  TArray.Sort<TColourItem>(Result, TComparer<TColourItem>.Construct(
    function(const pA, pB: TColourItem): Integer
    begin
      Result:= CompareText(pA.Path, pB.Path);
      if Result = 0 then
        Result:= pA.Line - pB.Line;
      if Result = 0 then
        Result:= pA.Ordinal - pB.Ordinal;
    end));
end;

function TPlanner.Gaps: TArray<TFormGap>;
begin
  Result:= NameFormGaps(FRun.Tree.Gaps,
    function(pPath: string): Boolean
    begin
      Result:= IsAsked(pPath);
    end);
end;

function PlanColourRepair(const pCtx: TV151ProjectCtx; const pScope: TColourScope; out pGaps: TArray<TFormGap>; out pUnknown: TArray<string>): TArray<TColourItem>;
begin
  var Planner:= TPlanner.Create(pCtx, pScope);
  try
    Result:= Planner.Plan;
    pGaps:= Planner.Gaps;
    pUnknown:= Planner.Unknown;
  finally
    Planner.Free;
  end;
end;

end.
