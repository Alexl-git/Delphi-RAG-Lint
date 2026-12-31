unit DRagLint.Refactor.RemoveContainer;

{ drag-lint 2.14: takes a container (TPanel, TGroupBox) off a form and leaves its controls where they stand on the screen. This unit reads and plans;
  DRagLint.Refactor.RemoveContainerWrite makes and writes the new files.

  WHAT CHANGES. The object and its field go. Its controls take its place in the file, so what lies above what stays the same, and get
  Left + container.Left, Top + container.Top. A font of the container goes to the controls that took it from there. The container had one place in the
  tab order; its controls get that place in their order and the later controls beside it move on.

  WHAT IS REFUSED. Everything about the container that is not on a short list of properties that end with it, and everything whose effect is not
  known: see FormObstacles, ContainerObstacles, ChildObstacles, SiblingObstacles and the unit RemoveContainerCode. Each has its file and line. }

interface

uses
  System.SysUtils,
  DRagLint.Refactor.RemoveContainerCode,
  DRagLint.Report.FormSource,
  DRagLint.V151.Api;

type
  /// <summary>One property of a control that stays: a new value, a new line, or no line any more.</summary>
  TContainerChange = record
    /// <summary>The control.</summary>
    Control: string;
    /// <summary>The property as the form file writes it.</summary>
    Prop: string;
    /// <summary>1-based line of the property; for a new one the line of the control.</summary>
    Line: Integer;
    /// <summary>The value now; '' = the property is not there.</summary>
    OldValue: string;
    /// <summary>The new value; '' = the property goes.</summary>
    NewValue: string;
  end;

  /// <summary>What becomes of one container.</summary>
  TContainerPlan = record
    /// <summary>The form file and its unit.</summary>
    FormPath, UnitPath: string;
    /// <summary>The class of the form.</summary>
    FormClass: string;
    /// <summary>The container, its class, and the object it stands in ('' = the form).</summary>
    Name, ClsName, ParentName: string;
    /// <summary>Its line in the form file.</summary>
    Line: Integer;
    /// <summary>The controls directly inside it.</summary>
    Children: TArray<string>;
    /// <summary>The reasons not to do it; nil = it can go.</summary>
    Obstacles: TArray<TContainerObstacle>;
    /// <summary>The changes of the controls that stay.</summary>
    Changes: TArray<TContainerChange>;
    /// <summary>What the user should know, one sentence each.</summary>
    Notes: TArray<string>;
    /// <summary>The form file as it was read for the plan.</summary>
    FormBytes: TBytes;
    /// <summary>The unit as it was read for the plan.</summary>
    UnitBytes: TBytes;
    /// <summary>Can the container go?</summary>
    /// <returns>True when nothing speaks against it.</returns>
    function CanGo: Boolean;
  end;

/// <summary>Plans the removal of a container, or judges every panel and group box.</summary>
/// <param name="pCtx">The project; Store must be a SQLite index.</param>
/// <param name="pForm">A form file or its name without path; '' = every form.</param>
/// <param name="pName">The container; '' = every panel, group box and scroll box of these forms.</param>
/// <param name="pIsOurs">Says whether a form belongs to the project and not to a library it uses; nil = every form does.</param>
/// <param name="pGaps">Receives the forms asked for that were not read, or only partly. They are named by NameFormGaps too.</param>
/// <returns>One plan per container. Nothing is written.</returns>
/// <exception cref="EVisualClassTable">rules\visual-classes.json is missing or damaged.</exception>
function PlanContainers(const pCtx: TV151ProjectCtx; const pForm, pName: string; const pIsOurs: TPredicate<string>; out pGaps: TArray<TFormGap>): TArray<TContainerPlan>;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.Types,
  Winapi.Windows,
  DRagLint.Core.Encoding,
  DRagLint.Core.Model,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.Index.Freshness,
  DRagLint.Query.NamedInStrings,
  DRagLint.Refactor.DeleteComponent,
  DRagLint.Refactor.RemoveContainerPlace,
  DRagLint.Storage.SQLite,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model;

const
  UNIT_EXTENSION = '.pas';
  INCLUDE_EXTENSION = '.inc';
  LINE_FEED = 10;
  KIND_OBJECT = 'object';
  KIND_INLINE = 'inline';
  FONT_PREFIX = 'Font.';
  RAIZE_PANEL = 'TRzPanel';
  { the measured ones: their children stand at (0, 0) of the control when it has no border }
  CONTAINER_CLASSES: array[0..2] of string = ('TPanel', 'TGroupBox', RAIZE_PANEL);
  { their background and their margins come from a skin or a look, which the form file does not hold }
  SKINNED_CONTAINERS: array[0..4] of string = ('TcxGroupBox', 'TdxPanel', 'TcxDBGroupBox', 'TdxLayoutControl', 'TcxScrollBox');
  { what only a Raize panel has; it ends with the panel }
  RAIZE_PROPS: array[0..16] of string = ('BorderInner', 'BorderOuter', 'BorderSides', 'BorderColor', 'BorderHighlight', 'BorderShadow', 'FlatColor', 'FlatColorAdjustment',
    'AlignmentVertical', 'TextMargin', 'TextMarginVertical', 'WordWrap', 'GridColor', 'GridStyle', 'GridXSize', 'GridYSize', 'ShowGrid');
  { the width of a Raize frame, TRzCustomPanel.FixClientRect: one line, BevelWidth, or two lines }
  RAIZE_THIN = 'fsFlat';
  RAIZE_BEVEL: array[0..1] of string = ('fsStatus', 'fsPopup');
  RAIZE_THICK: array[0..7] of string = ('fsGroove', 'fsBump', 'fsLowered', 'fsRaised', 'fsButtonDown', 'fsButtonUp', 'fsFlatBold', 'fsFlatRounded');
  { controls that leave their children where the numbers say }
  PLAIN_PARENTS: array[0..3] of string = ('TPanel', 'TGroupBox', 'TTabSheet', RAIZE_PANEL);
  FORM_ANCESTORS: array[0..1] of string = ('TForm', 'TFrame');
  { end with the container and have no effect on what is inside }
  OWN_PROPS: array[0..27] of string = ('Align', 'Anchors', 'AlignWithMargins', 'Left', 'Top', 'Width', 'Height', 'Caption', 'ShowCaption', 'TabOrder', 'Alignment', 'VerticalAlignment', 'BevelInner',
    'BevelOuter', 'BevelWidth', 'BorderWidth', 'BevelEdges', 'Color', 'ParentColor', 'ParentFont', 'ParentBackground', 'FullRepaint', 'UseDockManager', 'DesignSize',
    'ExplicitLeft', 'ExplicitTop', 'ExplicitWidth', 'ExplicitHeight');
  { end with it as long as they have this value }
  OWN_VALUES: array[0..9, 0..1] of string = (('AutoSize', 'False'), ('BevelKind', 'bkNone'), ('BorderStyle', 'bsNone'),
    ('Enabled', 'True'), ('Visible', 'True'), ('TabStop', 'False'), ('Tag', '0'), ('Locked', 'False'), ('DoubleBuffered', 'False'), ('ParentDoubleBuffered', 'True'));
  FONT_PROPS: array[0..4] of string = ('Font.Charset', 'Font.Color', 'Font.Height', 'Font.Name', 'Font.Style');
  PLACE_PROPS: array[0..3] of string = ('Left', 'Top', 'Width', 'Height');
  PROP_ALIGN = 'Align';
  PROP_ANCHORS = 'Anchors';
  PROP_AUTOSIZE = 'AutoSize';
  VALUE_TRUE = 'True';
  VALUE_FALSE = 'False';
  VCL_MARGIN = 3; { of every side, when the file names none }
  { a parent whose room for docked controls is not known: no docked control fits into it }
  NO_ROOM: TRect = (Left: -9999; Top: -9999; Right: -9999; Bottom: -9999);  DEFAULT_COLOUR = 'clBtnFace';
  DESIGN_PIXELS = '96';
  { a click in the container reaches its parent afterwards }
  MOUSE_PROPS: array[0..10] of string = ('OnClick', 'OnDblClick', 'OnMouseDown', 'OnMouseUp', 'OnMouseMove', 'OnMouseEnter', 'OnMouseLeave', 'OnDragOver', 'OnDragDrop', 'OnGesture', 'DragMode');
  { controls of the VCL with Font and ParentFont, for a run without a library index }
  WITH_FONT: array[0..33] of string = ('TLabel', 'TEdit', 'TMemo', 'TButton', 'TBitBtn', 'TCheckBox', 'TComboBox', 'TListBox', 'TPanel', 'TGroupBox', 'TRadioGroup', 'TStaticText',
    'TDBEdit', 'TDBText', 'TDBMemo', 'TDBComboBox', 'TDBCheckBox', 'TDBListBox', 'TDBRadioGroup', 'TMaskEdit', 'TSpeedButton', 'TStringGrid', 'TDrawGrid', 'TListView', 'TTreeView',
    'TRichEdit', 'TCheckListBox', 'TDBGrid', 'TDBLookupComboBox', 'TDBLookupListBox', 'TDateTimePicker', 'TPageControl', 'TSpinEdit', 'TScrollBox');
  { graphic controls that draw no text }
  WITHOUT_TEXT: array[0..2] of string = ('TImage', 'TShape', 'TBevel');
  SCREENS: array[0..2] of Integer = (120, 144, 192);
  PERCENT = 100;

type
  { one form with everything that is asked about it }
  TFormFacts = class
  strict private
    FLines: TArray<Integer>;
    procedure ReadLines;
  public
    Path, UnitPath: string;
    Bytes: TBytes;
    Doc: TDfmDocument;
    Units: TDfmUnitDocument;
    UnitBytes: TBytes;
    Visual: TVisualForm; { not owned }
    { why the form as a whole cannot be changed }
    Obstacles: TArray<TContainerObstacle>;
    constructor Create(const pVisual: TVisualForm);
    destructor Destroy; override;
    function LineAt(pPos: Integer): Integer;
    function PropAt(pObject: Integer; const pName: string): Integer;
    function Value(pObject: Integer; const pName: string): string;
    function PropLine(pObject: Integer; const pName: string): Integer;
    function ObjectLine(pObject: Integer): Integer;
    function Number(pObject: Integer; const pName: string; out pValue: Integer): Boolean;
    function ChildrenOf(pObject: Integer): TArray<Integer>;
    function VisualOf(pObject: Integer): TVisualObject;
  end;

  TPlanner = class  // dl:ok high-response@8062 -- REVIEWED 2026-12-29 ORMCONT314: one method per group of refusals; the responses are the questions they ask about the form
  strict private
    FCtx: TV151ProjectCtx;
    FRun: TVisualRun;
    FCode: TContainerCode;
    FForm, FName: string;
    FIsOurs: TPredicate<string>;
    FPlans: TList<TContainerPlan>;
    FFacts: TFormFacts; { of the form at hand }
    FChanged: TArray<string>;
    FFound: TList<TContainerObstacle>;
    FDocked: TArray<string>; { controls that must not move while the program runs, or the others follow }
    FDeclared: TDictionary<string, string>; { class, lower case -> the unit of the project that declares it }
    function IsAsked(const pPath: string): Boolean;
    function IsContainer(pObject: Integer): Boolean;
    procedure AddInForm(pLine: Integer; const pText: string);
    procedure FormObstacles;
    procedure HeirObstacles;
    procedure UnitObstacles;
    procedure ContainerObstacles(pObject: Integer);
    procedure ParentObstacles(pObject: Integer);
    procedure ColourObstacle(pObject: Integer);
    procedure ReferenceObstacles(pObject: Integer);
    procedure FieldObstacles(pObject: Integer);
    procedure ChildObstacles(pObject, pChild: Integer);
    procedure SiblingObstacles(pObject: Integer);
    procedure FontChanges(pObject, pChild: Integer; var pPlan: TContainerPlan);
    function DockOf(pObject: Integer): string;
    function IsDockedIn(pParent: Integer): Boolean;
    function HasPlace(pObject: Integer): Boolean;
    function TryPlaced(pObject: Integer; out pPlaced: TPlacedControl): Boolean;
    function MarginsOf(pObject: Integer): TRect;
    function TryRaizeInset(pObject: Integer; out pInset: TRect): Boolean;
    function InsetOf(pObject: Integer; out pInset: TRect): string;
    function TryBeside(pObject: Integer; var pRoom: TContainerRoom; out pObjects: TArray<Integer>): Boolean;
    function TryRoom(pObject: Integer; out pRoom: TContainerRoom; out pBeside: TArray<Integer>): Boolean;
    function RestlessWhy(pObject: Integer): string;
    procedure DockedObstacles(const pObjects: TArray<Integer>);
    procedure NewAlign(pChild: Integer; const pOld, pNew: TPlacedControl; var pPlan: TContainerPlan);
    procedure LayoutChanges(pObject: Integer; var pPlan: TContainerPlan);
    procedure PlaceChanges(pObject, pChild: Integer; var pPlan: TContainerPlan);    procedure TabChanges(pObject: Integer; var pPlan: TContainerPlan);
    procedure AddNotes(pObject: Integer; var pPlan: TContainerPlan);
    function DeclaredHere(const pClass: string): string;
    function FactsOf(pObject: Integer): TVisualClassFacts;
    function NamesOf(pObject: Integer): TContainerNames;
    procedure PlanObject(pObject: Integer);
    procedure PlanForm(const pForm: TVisualForm);
  public
    constructor Create(const pCtx: TV151ProjectCtx; const pForm, pName: string; const pIsOurs: TPredicate<string>);
    destructor Destroy; override;
    function Plans: TArray<TContainerPlan>;
    function Gaps: TArray<TFormGap>;
  end;

function TContainerPlan.CanGo: Boolean;
begin
  Result:= Obstacles = nil;
end;

{ ---------- one form ---------- }

constructor TFormFacts.Create(const pVisual: TVisualForm);
begin
  inherited Create;
  Visual:= pVisual;
  Path:= pVisual.Path;
  UnitPath:= ChangeFileExt(Path, UNIT_EXTENSION);
  Bytes:= TSourceFile.ReadAllBytes(Path);
  ReadLines;
  Doc:= TDfmDocument.Create(Bytes, Path);
  UnitBytes:= TSourceFile.ReadAllBytes(UnitPath);
  Units:= TDfmUnitDocument.Create(UnitBytes, UnitPath);
end;

destructor TFormFacts.Destroy;
begin
  Units.Free;
  Doc.Free;
  inherited;
end;

procedure TFormFacts.ReadLines;
begin
  var Starts:= TList<Integer>.Create;
  try
    Starts.Add(0);
    for var I:= 0 to High(Bytes) do
      if Bytes[I] = LINE_FEED then
        Starts.Add(I + 1);
    FLines:= Starts.ToArray;
  finally
    Starts.Free;
  end;
end;

function TFormFacts.LineAt(pPos: Integer): Integer;
begin
  if not TArray.BinarySearch<Integer>(FLines, pPos, Result) then
    Dec(Result);
  Inc(Result);
end;

function TFormFacts.PropAt(pObject: Integer; const pName: string): Integer;
begin
  for Result:= 0 to High(Doc.Objects[pObject].Props) do
    if SameText(Doc.Objects[pObject].Props[Result].Name, pName) then
      Exit;
  Result:= -1;
end;

{ '' = the property is not there. Without the blanks of a set. }
function TFormFacts.Value(pObject: Integer; const pName: string): string;
begin
  Result:= '';
  var At:= PropAt(pObject, pName);
  if At < 0 then
    Exit;
  var Prop:= Doc.Objects[pObject].Props[At];
  Result:= TSourcePage.ByteText(Bytes, Prop.ValueStart, Prop.ValueEnd - Prop.ValueStart).Trim;
  if Result.StartsWith('[') then
    Result:= Result.Replace(' ', '');
end;

function TFormFacts.ObjectLine(pObject: Integer): Integer;
begin
  Result:= LineAt(Doc.Objects[pObject].Start);
end;

function TFormFacts.PropLine(pObject: Integer; const pName: string): Integer;
begin
  var At:= PropAt(pObject, pName);
  Result:= if At < 0 then ObjectLine(pObject) else LineAt(Doc.Objects[pObject].Props[At].Start);
end;

function TFormFacts.Number(pObject: Integer; const pName: string; out pValue: Integer): Boolean;
begin
  Result:= TryStrToInt(Value(pObject, pName), pValue);
end;

function TFormFacts.ChildrenOf(pObject: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var I:= 0 to High(Doc.Objects) do
    if Doc.Objects[I].Parent = pObject then
      Result:= Result + [I];
end;

{ The same object in the model with the calculated places; nil inside a frame. }
function TFormFacts.VisualOf(pObject: Integer): TVisualObject;
begin
  Result:= if pObject = 0 then Visual.Root else Visual.Find(Doc.Objects[pObject].Name);
end;

{ ---------- the run ---------- }

constructor TPlanner.Create(const pCtx: TV151ProjectCtx; const pForm, pName: string; const pIsOurs: TPredicate<string>);
begin
  inherited Create;
  FCtx:= pCtx;
  FForm:= pForm;
  FName:= pName;
  FIsOurs:= pIsOurs;
  FPlans:= TList<TContainerPlan>.Create;
  FFound:= TList<TContainerObstacle>.Create;
  FDeclared:= TDictionary<string, string>.Create;
  FRun:= TVisualRun.Create(pCtx, True);
  var Includes: TArray<string>:= nil;
  for var FileId in pCtx.Store.GetAllFileIds do
  begin
    var Path:= pCtx.Store.GetFilePath(FileId);
    if SameText(ExtractFileExt(Path), INCLUDE_EXTENSION) then
      Includes:= Includes + [Path];
  end;
  FCode:= TContainerCode.Create(pCtx.FilePaths, Includes);
  FChanged:= ChangedFilePaths(pCtx.Store);
end;

destructor TPlanner.Destroy;
begin
  FCode.Free;
  FRun.Free;
  FFound.Free;
  FDeclared.Free;
  FPlans.Free;
  inherited;
end;

function TPlanner.IsAsked(const pPath: string): Boolean;
begin
  Result:= (FForm = '') or MatchText(FForm, [pPath, ExtractFileName(pPath), ChangeFileExt(ExtractFileName(pPath), '')]) or SameText(ExpandFileName(FForm), pPath);
end;

procedure TPlanner.AddInForm(pLine: Integer; const pText: string);
begin
  FFound.Add(TContainerObstacle.Make(FFacts.Path, pLine, pText));
end;

function TPlanner.FactsOf(pObject: Integer): TVisualClassFacts;
begin
  Result:= FRun.Classes.FactsOf(FFacts.Doc.Objects[pObject].ObjClass, FFacts.Path);
end;

{ The unit of the project that declares a class of this name; '' = none does. }
function TPlanner.DeclaredHere(const pClass: string): string;
begin
  if FDeclared.TryGetValue(LowerCase(pClass), Result) then
    Exit;
  Result:= '';
  for var Symbol in FCtx.Store.FindSymbolsByNameAnyCase(pClass) do
    if (Symbol.Kind in [skClass, skTypeAlias]) and (Result = '') then
      Result:= ExtractFileName(FCtx.Store.GetFilePath(Symbol.FileId));
  FDeclared.Add(LowerCase(pClass), Result);
end;

{ ---------- the form as a whole ---------- }

procedure TPlanner.FormObstacles;
begin
  var Doc:= FFacts.Doc;
  if Doc.Objects[0].Kind <> KIND_OBJECT then
    AddInForm(1, 'the form inherits from another form, and what comes from there is not judged');
  for var Name in ['BiDiMode', 'ParentBiDiMode', 'OnPaint', 'AutoSize', 'AutoScroll'] do
    if (FFacts.PropAt(0, Name) >= 0) and not MatchText(FFacts.Value(0, Name), ['bdLeftToRight', 'False']) then
      AddInForm(FFacts.PropLine(0, Name), Format('the form sets %s', [Name]));
  if (FFacts.PropAt(0, 'PixelsPerInch') >= 0) and (FFacts.Value(0, 'PixelsPerInch') <> DESIGN_PIXELS) then
    AddInForm(FFacts.PropLine(0, 'PixelsPerInch'), Format('the form was saved at %s pixels per inch; its numbers are scaled when it is loaded, and nested controls are rounded another way',
      [FFacts.Value(0, 'PixelsPerInch')]));
  HeirObstacles;
  UnitObstacles;
end;

procedure TPlanner.HeirObstacles;
begin
  var Source:= FRun.Tree.FormOf(FFacts.Path);
  if (Source = nil) or FRun.Tree.HasGap(FFacts.Path) then
    AddInForm(1, 'the form file was not read to its end')
  else
    for var Heir in FRun.Tree.HeirsOf(Source, '') do
    begin
      var Line:= 1;
      for var I:= 0 to High(Heir.Form.Keys) do
        if SameText(Heir.Form.Keys[I], Heir.Key) then
          Line:= Heir.Form.Objects[I].StartLine;
      FFound.Add(TContainerObstacle.Make(Heir.Form.Path, Line, Format('%s inherits this form or holds it as a frame', [ExtractFileName(Heir.Form.Path)])));
    end;
end;

procedure TPlanner.UnitObstacles;
begin
  for var Path in FChanged do
    if MatchText(ExtractFileExt(Path), [UNIT_EXTENSION, '.dfm', '.dpr', INCLUDE_EXTENSION]) then
      FFound.Add(TContainerObstacle.Make(Path, 1, 'the file is newer than the index: run drag-lint index first'));
  for var Path in [FFacts.Path, FFacts.UnitPath] do
  begin
    var Why:= TSourcePage.WriteRefusal(Path, if Path = FFacts.Path then FFacts.Bytes else FFacts.UnitBytes);
    if Why <> '' then
      FFound.Add(TContainerObstacle.Make(Path, 1, Why));
  end;
  { class(TForm) and class(TFrame): a class between them could look after the controls }
  var ClassOfForm:= FFacts.Doc.Objects[0].ObjClass;
  var Found:= False;
  for var Symbol in FCtx.Store.FindSymbolsByFile(FFacts.UnitPath) do
    if (Symbol.Kind in [skClass, skForm]) and SameText(Symbol.Name, ClassOfForm) then
    begin
      Found:= True;
      var Text:= TSourceFile.ReadAllText(FFacts.UnitPath).Replace(#13#10, #10).Split([#10]);
      var Header:= if InRange(Symbol.StartLine, 1, Length(Text)) then Text[Symbol.StartLine - 1] else '';
      var Parts:= Header.Split(['(', ')', ',']);
      var Ancestor:= if Length(Parts) > 1 then Parts[1].Trim else '';
      Ancestor:= Ancestor.Substring(Ancestor.LastIndexOf('.') + 1);
      if not MatchText(Ancestor, FORM_ANCESTORS) then
        FFound.Add(TContainerObstacle.Make(FFacts.UnitPath, Symbol.StartLine, Format('the class of the form comes from %s and not from TForm or TFrame, and what that class does with the controls is not judged',
          [if Ancestor = '' then 'another line' else Ancestor])));
    end;
  if not Found then
    FFound.Add(TContainerObstacle.Make(FFacts.UnitPath, 1, Format('the index does not know %s in this unit', [ClassOfForm])));
end;

{ ---------- the container ---------- }

{ '' when the property ends with the container and nothing inside notices. }
function WhyKept(const pName, pValue: string): string;
begin
  Result:= '';
  if MatchText(pName, OWN_PROPS) or StartsText(FONT_PREFIX, pName) or StartsText('Margins.', pName) or StartsText('Padding.', pName) then
    Exit;
  for var I:= Low(OWN_VALUES) to High(OWN_VALUES) do
    if SameText(pName, OWN_VALUES[I, 0]) and SameText(pValue, OWN_VALUES[I, 1]) then
      Exit;
  Result:= if StartsText('On', pName) then Format('the container has an event, %s', [pName])
    else Format('the container sets %s = %s, and what that means for its controls or for the code is not kept', [pName, pValue.Substring(0, 60)]);
end;

procedure TPlanner.ContainerObstacles(pObject: Integer);
begin
  var Item:= FFacts.Doc.Objects[pObject];
  if Item.Kind <> KIND_OBJECT then
    AddInForm(FFacts.ObjectLine(pObject), Format('the container is %s from another form', [Item.Kind]));
  if MatchText(Item.ObjClass, SKINNED_CONTAINERS) then
    AddInForm(FFacts.ObjectLine(pObject), Format('the background and the inner margins of a %s come from its skin, so how its controls look and where they stand without it is not known; only %s are taken away',
      [Item.ObjClass, string.Join(', ', CONTAINER_CLASSES)]))
  else if not MatchText(Item.ObjClass, CONTAINER_CLASSES) then    AddInForm(FFacts.ObjectLine(pObject), Format('where a %s puts its controls is not known here; only %s are taken away', [Item.ObjClass, string.Join(', ', CONTAINER_CLASSES)]))
  else
  begin
    var Home:= DeclaredHere(Item.ObjClass);
    if Home <> '' then
      AddInForm(FFacts.ObjectLine(pObject), Format('%s of the project declares a %s of its own', [Home, Item.ObjClass]));
  end;
  for var Prop in Item.Props do
  begin
    var Why:= WhyKept(Prop.Name, FFacts.Value(pObject, Prop.Name));
    if (Why <> '') and not (SameText(Item.ObjClass, RAIZE_PANEL) and MatchText(Prop.Name, RAIZE_PROPS)) then
      AddInForm(FFacts.LineAt(Prop.Start), Why);
  end;
  var Number: Integer;
  for var Name in PLACE_PROPS do
    if not FFacts.Number(pObject, Name, Number) then
      AddInForm(FFacts.ObjectLine(pObject), Format('%s of the container is not in the file', [Name]));
  if not FFacts.Number(pObject, 'TabOrder', Number) then
    AddInForm(FFacts.ObjectLine(pObject), 'TabOrder of the container is not in the file');
  { the font that its controls take over }
  var Fonts:= 0;
  for var Prop in Item.Props do
    if MatchText(Prop.Name, FONT_PROPS) then
      Inc(Fonts);
  var IsParentFont:= FFacts.Value(pObject, 'ParentFont');
  if (Fonts <> 0) and ((Fonts <> Length(FONT_PROPS)) or SameText(IsParentFont, 'True')) or (Fonts = 0) and SameText(IsParentFont, 'False') then
    AddInForm(FFacts.PropLine(pObject, 'ParentFont'), 'the font of the container is not written in full, so what its controls take from it is not known');
end;

{ The object the controls go to. }
procedure TPlanner.ParentObstacles(pObject: Integer);
begin
  var Parent:= FFacts.Doc.Objects[pObject].Parent;
  var Item:= FFacts.Doc.Objects[Parent];
  if Parent > 0 then
  begin
    if (Item.Kind <> KIND_OBJECT) or not MatchText(Item.ObjClass, PLAIN_PARENTS) then
      AddInForm(FFacts.ObjectLine(Parent), Format('the container stands in %s: %s, and whether that leaves controls where their numbers say is not known', [Item.Name, Item.ObjClass]))
    else
    begin
      var Home:= DeclaredHere(Item.ObjClass);
      if Home <> '' then
        AddInForm(FFacts.ObjectLine(Parent), Format('%s of the project declares a %s of its own', [Home, Item.ObjClass]));
    end;
    if SameText(FFacts.Value(Parent, 'AutoSize'), 'True') then
      AddInForm(FFacts.PropLine(Parent, 'AutoSize'), Format('%s sets AutoSize, so its size depends on the container', [Item.Name]));
  end;
  for var Name in MOUSE_PROPS do
    if FFacts.PropAt(Parent, Name) >= 0 then
      AddInForm(FFacts.PropLine(Parent, Name), Format('%s has %s, which would answer where the container stands now', [if Parent = 0 then 'the form' else Item.Name, Name]));
  var Up:= Parent;
  while Up > 0 do
  begin
    for var Name in ['BiDiMode', 'ParentBiDiMode'] do
      if FFacts.PropAt(Up, Name) >= 0 then
        AddInForm(FFacts.PropLine(Up, Name), Format('%s sets %s, which can mirror places', [FFacts.Doc.Objects[Up].Name, Name]));
    if FFacts.Doc.Objects[Up].Kind = KIND_INLINE then
      AddInForm(FFacts.ObjectLine(Up), 'the container stands inside a frame');
    Up:= FFacts.Doc.Objects[Up].Parent;
  end;
  var Box:= FFacts.VisualOf(pObject);
  var Around:= FFacts.VisualOf(Parent);
  if (Box = nil) or (Around = nil) or not Box.Bounds.Known or not Around.Client.Known then
    AddInForm(FFacts.ObjectLine(pObject), 'the room in which the container stands is not known' + (if (Around <> nil) and (Around.Client.Why <> '') then ': ' + Around.Client.Why else ''))
  else if not Around.Client.Rect.Contains(Box.Bounds.Rect) then
    AddInForm(FFacts.ObjectLine(pObject), 'the container reaches over the edge of its parent');
end;

{ The colour behind a control: of the container, or the one its parent gives. }
function ColourOf(const pFacts: TFormFacts; pObject: Integer): string;
begin
  Result:= pFacts.Value(pObject, 'Color');
  if Result <> '' then
    Exit;
  if (pObject > 0) and (SameText(pFacts.Value(pObject, 'ParentColor'), 'True') or not MatchText(pFacts.Doc.Objects[pObject].ObjClass, ['TPanel', RAIZE_PANEL])) then
    Exit(ColourOf(pFacts, pFacts.Doc.Objects[pObject].Parent));
  Result:= DEFAULT_COLOUR;
end;

procedure TPlanner.ColourObstacle(pObject: Integer);
begin
  var Parent:= FFacts.Doc.Objects[pObject].Parent;
  var Own:= ColourOf(FFacts, pObject);
  var Around:= ColourOf(FFacts, Parent);
  if not SameText(Own, Around) then
    AddInForm(FFacts.PropLine(pObject, 'Color'), Format('the container has the colour %s and its parent %s, so its controls would stand on another background', [Own, Around]))
  else if (Parent > 0) and SameText(FFacts.Value(pObject, 'ParentBackground'), 'False') then
    AddInForm(FFacts.PropLine(pObject, 'ParentBackground'), 'the container hides the background of its parent');
end;

{ Other components that name the container, and strings with its name. }
procedure TPlanner.ReferenceObstacles(pObject: Integer);
begin
  var Doc:= FFacts.Doc;
  var Name:= Doc.Objects[pObject].Name;
  for var Link in Doc.ReferencesTo(Name) do
  begin
    var Line:= FFacts.ObjectLine(pObject);
    for var I:= 0 to High(Doc.Objects) do
      if Link.StartsWith(Doc.Objects[I].Name + '.') and (FFacts.PropAt(I, Link.Substring(Doc.Objects[I].Name.Length + 1)) >= 0) then
        Line:= FFacts.PropLine(I, Link.Substring(Doc.Objects[I].Name.Length + 1));
    AddInForm(Line, Format('%s names the container', [Link]));
  end;
  for var Text in Doc.Strings do
  begin
    if Text.ObjectIndex = pObject then
      Continue;
    var IsText: Boolean:= MatchText(Text.ItemProp, ['Caption', 'Text', 'Hint']);
    var Names: Boolean:= MatchText(Name, Text.Text.Split([' ', '.', ',', ';', '=', '(', ')', '/', '\', '|', ':', '"', '''', #9, #10, #13]));
    if Names or (not IsText and MatchText(Text.Text, CONTAINER_PLACE_MEMBERS)) then
      AddInForm(FFacts.PropLine(Text.ObjectIndex, Text.Prop), Format('a string of %s.%s can stand for the container or for places of controls', [Doc.Objects[Text.ObjectIndex].Name, Text.Prop]));
  end;
  { a pair such as TUpDown.Associate works only below one parent }
  for var I:= 1 to High(Doc.Objects) do
  begin
    var Other:= FFacts.Value(I, 'Associate');
    if Other = '' then
      Continue;
    for var J:= 1 to High(Doc.Objects) do
      if SameText(Doc.Objects[J].Name, Other) and ((Doc.Objects[I].Parent = pObject) <> (Doc.Objects[J].Parent = pObject)) then
        AddInForm(FFacts.PropLine(I, 'Associate'), Format('%s and %s are a pair, and only one of them is in the container', [Doc.Objects[I].Name, Other]));
  end;
end;

{ The field can go alone, and the class of the container stays known to the form when another object needs it. }
procedure TPlanner.FieldObstacles(pObject: Integer);
begin
  var Item:= FFacts.Doc.Objects[pObject];
  var ClassOfForm:= FFacts.Doc.Objects[0].ObjClass;
  try
    var Fields:= FFacts.Units.Declarations(ClassOfForm);
    var At:= IndexOfDecl(Fields, Item.Name);
    if At < 0 then
    begin
      FFound.Add(TContainerObstacle.Make(FFacts.UnitPath, 1, Format('%s does not declare %s among its components', [ClassOfForm, Item.Name])));
      Exit;
    end;
    var DeclClass:= Fields[At].DeclClass;
    if not SameText(DeclClass.Substring(DeclClass.LastIndexOf('.') + 1), Item.ObjClass) then
      FFound.Add(TContainerObstacle.Make(FFacts.UnitPath, 1, Format('%s is a %s in the class and a %s in the form file', [Item.Name, DeclClass, Item.ObjClass])));
    { reads the whole unit again, so only for a container that is still in question }
    if FFound.Count = 0 then
    begin
      var Probe:= TDfmUnitDocument.Create(FFacts.UnitBytes, FFacts.UnitPath);
      try
        Probe.RemoveField(ClassOfForm, Item.Name); { raises when other text is on its line }
      finally
        Probe.Free;
      end;
    end;
    { Delphi finds the class of an object without a field through the fields of the others }
    var StillKnown:= False;
    for var I:= 0 to High(Fields) do
      if (I <> At) and SameText(Fields[I].DeclClass, DeclClass) then
        StillKnown:= True;
    for var I:= 1 to High(FFacts.Doc.Objects) do
      if not StillKnown and (I <> pObject) and SameText(FFacts.Doc.Objects[I].ObjClass, Item.ObjClass) then
        AddInForm(FFacts.ObjectLine(I), Format('%s has no field, and Delphi finds its class through the field of the container', [FFacts.Doc.Objects[I].Name]));
  except
    on E: EDfmWriteError do
      FFound.Add(TContainerObstacle.Make(FFacts.UnitPath, 1, E.Message));
  end;
end;

{ ---------- the controls inside ---------- }

procedure TPlanner.ChildObstacles(pObject, pChild: Integer);
begin
  var Item:= FFacts.Doc.Objects[pChild];
  var Line:= FFacts.ObjectLine(pChild);
  if (Item.Kind <> KIND_OBJECT) or (Item.Name = '') then
  begin
    AddInForm(Line, Format('%s %s: %s stands in the container, and what it takes from its parent is not known', [Item.Kind, Item.Name, Item.ObjClass]));
    Exit;
  end;
  if TSourcePage.ByteText(FFacts.Bytes, Item.Start, Item.HeaderEnd - Item.Start).Contains('[') then
    AddInForm(Line, Format('%s has a creation order in its first line', [Item.Name]));
  var Home:= DeclaredHere(Item.ObjClass);
  if Home <> '' then
    AddInForm(Line, Format('%s is a %s, a class of %s; what it asks its parent is not judged', [Item.Name, Item.ObjClass, Home]));
  var Facts:= FactsOf(pChild);
  if (Facts.Role in [vrUnknown, vrNonVisual]) or (Facts.Windowed = vaNotKnown) then
    AddInForm(Line, Format('the class %s of %s is not known', [Item.ObjClass, Item.Name]));
  if ContainsText(Item.ObjClass, 'Radio') and not ContainsText(Item.ObjClass, 'Group') then
    AddInForm(Line, Format('%s is a radio button, and its parent is its group', [Item.Name]));
  if not MatchText(FFacts.Value(pChild, 'GroupIndex'), ['', '0']) then
    AddInForm(FFacts.PropLine(pChild, 'GroupIndex'), Format('%s has a GroupIndex, and its parent is its group', [Item.Name]));
  for var Prop in Item.Props do
    if StartsText('EditLabel.', Prop.Name) or MatchText(Prop.Name, ['BiDiMode', 'ParentBiDiMode', 'AnchorX', 'AnchorY', 'OnPaint']) and not SameText(Item.ObjClass, 'TPaintBox') then
    begin
      AddInForm(FFacts.LineAt(Prop.Start), Format('%s sets %s, which decides about its place or about places beside it', [Item.Name, Prop.Name]));
      Break;
    end;
  var Order: Integer;
  if (Facts.Windowed = vaYes) and not FFacts.Number(pChild, 'TabOrder', Order) then
    AddInForm(Line, Format('%s has no TabOrder in the file', [Item.Name]));
  var Place: array[0..3] of Integer;
  for var I:= Low(PLACE_PROPS) to High(PLACE_PROPS) do
    if not FFacts.Number(pChild, PLACE_PROPS[I], Place[I]) then
    begin
      AddInForm(Line, Format('%s of %s is not in the file', [PLACE_PROPS[I], Item.Name]));
      Exit;
    end;
  var Width, Height: Integer;
  if FFacts.Number(pObject, 'Width', Width) and FFacts.Number(pObject, 'Height', Height) and
    not TRect.Create(0, 0, Width, Height).Contains(TRect.Create(Place[0], Place[1], Place[0] + Place[2], Place[1] + Place[3])) then
    AddInForm(Line, Format('%s reaches over the edge of the container, which cuts it now', [Item.Name]));
end;

{ What lies over or under the container would be seen another way. }
procedure TPlanner.SiblingObstacles(pObject: Integer);
begin
  var Box:= FFacts.VisualOf(pObject);
  var Seen: TArray<Integer>:= nil;
  for var Sibling in FFacts.ChildrenOf(FFacts.Doc.Objects[pObject].Parent) do
  begin
    var Order: Integer;
    if (FFacts.PropAt(Sibling, 'TabOrder') >= 0) then
      if not FFacts.Number(Sibling, 'TabOrder', Order) or (Order < 0) or TArray.Contains<Integer>(Seen, Order) then
        AddInForm(FFacts.PropLine(Sibling, 'TabOrder'), 'the tab order beside the container is not clear in the file')
      else
        Seen:= Seen + [Order];
    if Sibling = pObject then
      Continue;
    var Item:= FFacts.Doc.Objects[Sibling];
    var Facts:= FactsOf(Sibling);
    var HasSize: Boolean:= (FFacts.PropAt(Sibling, 'Width') >= 0) or (FFacts.PropAt(Sibling, 'Height') >= 0);
    if (Facts.Role = vrNonVisual) or (Facts.Role = vrUnknown) and not HasSize and (FFacts.PropAt(Sibling, 'TabOrder') < 0) and (FFacts.ChildrenOf(Sibling) = nil) then
      Continue; { TTimer, TDataSource }
    var Other:= FFacts.VisualOf(Sibling);
    if (Other = nil) or not Other.Bounds.Known then
      AddInForm(FFacts.ObjectLine(Sibling), Format('where %s stands is not known, so it can lie under the container', [Item.Name]))
    else if (Box <> nil) and Box.Bounds.Known and Other.Bounds.Rect.IntersectsWith(Box.Bounds.Rect) then
      AddInForm(FFacts.ObjectLine(Sibling), Format('%s and the container overlap', [Item.Name]));
  end;
  { the controls inside: 0, 1, 2 .. }
  var Count:= 0;
  Seen:= nil;
  for var Child in FFacts.ChildrenOf(pObject) do
  begin
    var Order: Integer;
    if FFacts.PropAt(Child, 'TabOrder') < 0 then
      Continue;
    Inc(Count);
    if FFacts.Number(Child, 'TabOrder', Order) and not TArray.Contains<Integer>(Seen, Order) then
      Seen:= Seen + [Order];
  end;
  if (Length(Seen) <> Count) or (Count > 0) and ((MinIntValue(Seen) <> 0) or (MaxIntValue(Seen) <> Count - 1)) then
    AddInForm(FFacts.ObjectLine(pObject), 'the tab order inside the container is not clear in the file');
end;

{ ---------- the changes ---------- }

function ChangeOf(const pControl, pProp: string; pLine: Integer; const pOld, pNew: string): TContainerChange;
begin
  Result.Control:= pControl;
  Result.Prop:= pProp;
  Result.Line:= pLine;
  Result.OldValue:= pOld;
  Result.NewValue:= pNew;
end;

procedure TPlanner.PlaceChanges(pObject, pChild: Integer; var pPlan: TContainerPlan);
begin
  var Name:= FFacts.Doc.Objects[pChild].Name;
  for var Prop in ['Left', 'Top'] do
  begin
    var Outer, Inner: Integer;
    if FFacts.Number(pObject, Prop, Outer) and FFacts.Number(pChild, Prop, Inner) and (Outer <> 0) then
      pPlan.Changes:= pPlan.Changes + [ChangeOf(Name, Prop, FFacts.PropLine(pChild, Prop), IntToStr(Inner), IntToStr(Inner + Outer))];
  end;
end;

{ ---------- Align and Anchors ---------- }

{ alNone for a control that is not docked; '' when the class has a default that is not known. }
function TPlanner.DockOf(pObject: Integer): string;
begin
  var Visual:= FFacts.VisualOf(pObject);
  Result:= if Visual = nil then FFacts.Value(pObject, PROP_ALIGN) else Visual.Align;
end;

{ Is the object itself or a control in it docked, or could it be? }
function TPlanner.IsDockedIn(pParent: Integer): Boolean;
begin
  Result:= not SameText(DockOf(pParent), ALIGN_NONE);
  for var Child in FFacts.ChildrenOf(pParent) do
    Result:= Result or not SameText(DockOf(Child), ALIGN_NONE);
end;

function TPlanner.MarginsOf(pObject: Integer): TRect;
begin
  Result:= TRect.Empty;
  if not SameText(FFacts.Value(pObject, 'AlignWithMargins'), VALUE_TRUE) then
    Exit;
  Result:= Rect(VCL_MARGIN, VCL_MARGIN, VCL_MARGIN, VCL_MARGIN);
  var Side: Integer;
  if FFacts.Number(pObject, 'Margins.Left', Side) then
    Result.Left:= Side;
  if FFacts.Number(pObject, 'Margins.Top', Side) then
    Result.Top:= Side;
  if FFacts.Number(pObject, 'Margins.Right', Side) then
    Result.Right:= Side;
  if FFacts.Number(pObject, 'Margins.Bottom', Side) then
    Result.Bottom:= Side;
end;

{ False when a number is not in the file; ContainerObstacles and ChildObstacles say which. }
function TPlanner.HasPlace(pObject: Integer): Boolean;
begin
  Result:= True;
  var Number: Integer;
  for var Name in PLACE_PROPS do
    Result:= Result and FFacts.Number(pObject, Name, Number);
end;

{ The control as numbers; False with an obstacle when the file does not say enough. }
function TPlanner.TryPlaced(pObject: Integer; out pPlaced: TPlacedControl): Boolean;
begin
  Result:= False;
  pPlaced:= Default(TPlacedControl);
  var Item:= FFacts.Doc.Objects[pObject];
  var Visual:= FFacts.VisualOf(pObject);
  if (Visual = nil) or not Visual.Bounds.Known then
    AddInForm(FFacts.ObjectLine(pObject), Format('the place of %s is not known', [Item.Name]))
  else if not TryPlaceAlign(Visual.Align, pPlaced.Align) then
    AddInForm(FFacts.PropLine(pObject, PROP_ALIGN), if Visual.Align = '' then Format('%s: %s has no Align in the file, and the default of its class is not known', [Item.Name, Item.ObjClass])
      else Format('%s has Align = %s, and its place is calculated by code', [Item.Name, Visual.Align]))
  else if (pPlaced.Align <> paNone) and Visual.Has(PROP_ANCHORS) and (Visual.Anchors <> ANCHORS_OF_ALIGN[pPlaced.Align]) then
    AddInForm(FFacts.PropLine(pObject, PROP_ANCHORS), Format('%s has Align and Anchors that do not fit together', [Item.Name]))
  else if (pPlaced.Align <> paNone) and SameText(FFacts.Value(pObject, 'Visible'), VALUE_FALSE) then
    AddInForm(FFacts.PropLine(pObject, 'Visible'), Format('%s is hidden and has Align; its place, and that of the controls beside it, is found when it is shown', [Item.Name]))
  else
    Result:= True;
  if not Result then
    Exit;
  pPlaced.Anchors:= Visual.Anchors;
  pPlaced.Place:= Visual.Bounds.Rect;
  pPlaced.Margins:= MarginsOf(pObject);
end;

{ The room a Raize panel keeps free on each side: its two frames, the border and the padding. False when the file has a value that is not known here. }
function TPlanner.TryRaizeInset(pObject: Integer; out pInset: TRect): Boolean;

  function NumberOr(const pName: string; pDefault: Integer): Integer;
  begin
    if not FFacts.Number(pObject, pName, Result) then
      Result:= pDefault;
  end;

  function FrameWidth(const pName, pDefault: string): Integer;
  begin
    var Style:= FFacts.Value(pObject, pName);
    if Style = '' then
      Style:= pDefault;
    Result:= if SameText(Style, 'fsNone') then 0 else if SameText(Style, RAIZE_THIN) then 1 else if MatchText(Style, RAIZE_BEVEL) then NumberOr('BevelWidth', 1)
      else if MatchText(Style, RAIZE_THICK) then 2 else -1;
  end;

begin
  var Outer:= FrameWidth('BorderOuter', 'fsRaised');
  var Within:= FrameWidth('BorderInner', 'fsNone');
  Result:= (Outer >= 0) and (Within >= 0);
  if not Result then
    Exit;
  var Sides:= FFacts.Value(pObject, 'BorderSides');
  var HasAll: Boolean:= Sides = '';
  var Edge:= NumberOr('BorderWidth', 0);
  pInset.Left:= Edge + NumberOr('Padding.Left', 0) + (if HasAll or ContainsText(Sides, 'sdLeft') then Outer + Within else 0);
  pInset.Top:= Edge + NumberOr('Padding.Top', 0) + (if HasAll or ContainsText(Sides, 'sdTop') then Outer + Within else 0);
  pInset.Right:= Edge + NumberOr('Padding.Right', 0) + (if HasAll or ContainsText(Sides, 'sdRight') then Outer + Within else 0);
  pInset.Bottom:= Edge + NumberOr('Padding.Bottom', 0) + (if HasAll or ContainsText(Sides, 'sdBottom') then Outer + Within else 0);
end;

{ How far the room for docked controls lies inside the client area; the answer is the reason when that is not known. }
function TPlanner.InsetOf(pObject: Integer; out pInset: TRect): string;
begin
  Result:= '';
  pInset:= NO_ROOM;
  if SameText(FFacts.Doc.Objects[pObject].ObjClass, RAIZE_PANEL) and TryRaizeInset(pObject, pInset) then
    Exit;
  var Visual:= FFacts.VisualOf(pObject);
  if not Visual.Inner.Known or not Visual.Client.Known then
    Exit(Visual.Inner.Why);
  var Client:= Visual.Client.Rect;
  var Inner:= Visual.Inner.Rect;
  pInset:= Rect(Inner.Left - Client.Left, Inner.Top - Client.Top, Client.Right - Inner.Right, Client.Bottom - Inner.Bottom);
end;

{ The controls beside the container; they matter only when something is docked. }
function TPlanner.TryBeside(pObject: Integer; var pRoom: TContainerRoom; out pObjects: TArray<Integer>): Boolean;
begin
  Result:= True;
  pObjects:= nil;
  for var Sibling in FFacts.ChildrenOf(FFacts.Doc.Objects[pObject].Parent) do
  begin
    if Sibling = pObject then
    begin
      pRoom.BoxAt:= Length(pObjects);
      Continue;
    end;
    if SameText(DockOf(Sibling), ALIGN_NONE) or (FactsOf(Sibling).Role = vrNonVisual) or (FactsOf(Sibling).Role = vrUnknown) and
      (FFacts.PropAt(Sibling, 'Width') < 0) and (FFacts.PropAt(Sibling, PROP_ALIGN) < 0) then
      Continue; { it moves by its anchors only, with or without the container }
    var Placed: TPlacedControl;
    if TryPlaced(Sibling, Placed) then
    begin
      pRoom.Beside:= pRoom.Beside + [Placed];
      pObjects:= pObjects + [Sibling];
    end
    else
      Result:= False;
  end;
end;

function TPlanner.TryRoom(pObject: Integer; out pRoom: TContainerRoom; out pBeside: TArray<Integer>): Boolean;
begin
  pRoom:= Default(TContainerRoom);
  pBeside:= nil;
  var Parent:= FFacts.Doc.Objects[pObject].Parent;
  var Around:= FFacts.VisualOf(Parent);
  if (Around = nil) or not Around.Client.Known or not MatchText(FFacts.Doc.Objects[pObject].ObjClass, CONTAINER_CLASSES) then
    Exit(False); { ParentObstacles and ContainerObstacles say why }
  Result:= HasPlace(pObject) and TryPlaced(pObject, pRoom.Box);
  for var Child in FFacts.ChildrenOf(pObject) do
  begin
    var Placed: TPlacedControl;
    Result:= HasPlace(Child) and TryPlaced(Child, Placed) and Result;
    pRoom.Inside:= pRoom.Inside + [Placed];
  end;
  if not Result then
    Exit;
  pRoom.Size:= Around.Client.Rect.BottomRight;
  var Why:= InsetOf(Parent, pRoom.Inset);
  if (Why <> '') and (pRoom.Box.Align <> paNone) then
  begin
    AddInForm(FFacts.ObjectLine(pObject), 'the container has Align, and the room for it is not known: ' + Why);
    Exit(False);
  end;
  if (Why = '') and IsDockedIn(pObject) and not TryBeside(pObject, pRoom, pBeside) then
    Exit(False);
  Why:= InsetOf(pObject, pRoom.BoxInset);
  if Why <> '' then
    for var I:= 0 to High(pRoom.Inside) do
      if pRoom.Inside[I].Align <> paNone then
      begin
        var Child:= FFacts.ChildrenOf(pObject)[I];
        AddInForm(FFacts.PropLine(Child, PROP_ALIGN), Format('%s has Align, and the room for it is not known: %s', [FFacts.Doc.Objects[Child].Name, Why]));
        Exit(False);
      end;
end;

{ Why a docked control can take more or less room without a word in the code; '' = it does not. }
function TPlanner.RestlessWhy(pObject: Integer): string;
begin
  Result:= '';
  var Item:= FFacts.Doc.Objects[pObject];
  var Visual:= FFacts.VisualOf(pObject);
  if ContainsText(Item.ObjClass, 'Splitter') then
    Exit(Format('the user moves %s, and the controls docked beside it follow', [Item.Name]));
  if Visual.Has('Action') then
    Exit(Format('an action can hide %s, and the controls docked beside it follow', [Item.Name]));
  var Sizes: string;
  if not Visual.TextOrDefault(PROP_AUTOSIZE, Sizes) or not SameText(Sizes, VALUE_TRUE) or (Visual.Facts.Role = vrEdit) then
    Exit;
  if (Visual.Facts.Role <> vrLabel) or SameText(FFacts.Value(pObject, 'WordWrap'), VALUE_TRUE) or MatchText(Visual.Align, ['alLeft', 'alRight']) then
    Result:= Format('%s sets its own size, and the controls docked beside it follow', [Item.Name]);
end;

{ The places are right as long as each of these keeps its size. }
procedure TPlanner.DockedObstacles(const pObjects: TArray<Integer>);
begin
  for var Obj in pObjects do
  begin
    var Why:= RestlessWhy(Obj);
    if Why <> '' then
      AddInForm(FFacts.ObjectLine(Obj), Why);
    FDocked:= FDocked + [FFacts.Doc.Objects[Obj].Name];
  end;
end;

{ Another Align for a control: allowed when nothing but its place depends on it. }
procedure TPlanner.NewAlign(pChild: Integer; const pOld, pNew: TPlacedControl; var pPlan: TContainerPlan);
begin
  var Item:= FFacts.Doc.Objects[pChild];
  var Visual:= FFacts.VisualOf(pChild);
  var Line:= FFacts.ObjectLine(pChild);
  var IsRow: Boolean:= (pOld.Align in [paTop, paBottom]) and (pNew.Align in [paTop, paBottom, paNone]);
  var Usual: string;
  if (Visual.Facts.Role = vrBar) or Visual.Facts.DefaultOf(PROP_ALIGN, Usual) and not SameText(Usual, ALIGN_NONE) then
    AddInForm(Line, Format('%s: %s would need another Align, and what it does then is not known', [Item.Name, Item.ObjClass]));
  for var Prop in Item.Props do
    if StartsText('Constraints.', Prop.Name) or SameText(Prop.Name, 'IntegralHeight') and not SameText(FFacts.Value(pChild, Prop.Name), VALUE_FALSE) then
      AddInForm(FFacts.LineAt(Prop.Start), Format('%s has Align and sets %s; without the Align it could take another size', [Item.Name, Prop.Name]));
  if ContainsText(Item.ObjClass, 'Combo') and not IsRow then
    AddInForm(Line, Format('%s sets its own height when it does not fill the container', [Item.Name]));
  var Sizes: string;
  var IsSizing: Boolean:= if Visual.TextOrDefault(PROP_AUTOSIZE, Sizes) then SameText(Sizes, VALUE_TRUE) else Visual.Facts.Publishes(PROP_AUTOSIZE) = vaYes;
  if IsSizing and not (IsRow and (Visual.Facts.Role = vrEdit)) then
    if (Visual.Facts.Role = vrLabel) and not SameText(FFacts.Value(pChild, 'WordWrap'), VALUE_TRUE) then
      pPlan.Changes:= pPlan.Changes + [ChangeOf(Item.Name, PROP_AUTOSIZE, FFacts.PropLine(pChild, PROP_AUTOSIZE), FFacts.Value(pChild, PROP_AUTOSIZE), VALUE_FALSE)]
    else
      AddInForm(Line, Format('%s sets its own size when it does not fill the container', [Item.Name]));
  pPlan.Changes:= pPlan.Changes + [ChangeOf(Item.Name, PROP_ALIGN, FFacts.PropLine(pChild, PROP_ALIGN), FFacts.Value(pChild, PROP_ALIGN),
    if pNew.Align = paNone then '' else AlignText(pNew.Align))];
end;

{ Align and Anchors of the controls, so that they stand at the same pixels at every size of the parent. }
procedure TPlanner.LayoutChanges(pObject: Integer; var pPlan: TContainerPlan);
begin
  FDocked:= nil;
  var Room: TContainerRoom;
  var Beside: TArray<Integer>;
  if not TryRoom(pObject, Room, Beside) then
    Exit;
  var Children:= FFacts.ChildrenOf(pObject);
  var Wrong: Integer;
  var IsInside: Boolean;
  if not Room.IsAsStored(Wrong, IsInside) then
  begin
    var Obj:= if IsInside then Children[Wrong] else if Wrong < 0 then pObject else Beside[Wrong];
    AddInForm(FFacts.ObjectLine(Obj), Format('%s has Align, and Delphi puts it at another place than the file says', [FFacts.Doc.Objects[Obj].Name]));
    Exit;
  end;
  var New: TArray<TPlacedControl>;
  var IsSteady: Boolean;
  if not Room.TryWithout(New, IsSteady) then
  begin
    AddInForm(FFacts.ObjectLine(pObject), if (Room.Box.Align <> paNone) and (Beside <> nil) then
      'the container has Align, and without it the controls docked beside it would take its room'
      else 'a control of the container keeps to the middle of it, and no Align or Anchors in the parent do the same');
    Exit;
  end;
  if not IsSteady then
  begin
    var Docked:= Beside;
    for var I:= 0 to High(Children) do
      if Room.Inside[I].Align <> paNone then
        Docked:= Docked + [Children[I]];
    DockedObstacles(Docked);
  end;
  for var I:= 0 to High(Children) do
  begin
    if New[I].Align <> Room.Inside[I].Align then
      NewAlign(Children[I], Room.Inside[I], New[I], pPlan);
    var Old:= FFacts.Value(Children[I], PROP_ANCHORS);
    var IsDefault: Boolean:= (New[I].Align <> paNone) or (New[I].Anchors = STILL_ANCHORS);
    if (New[I].Align = Room.Inside[I].Align) and (New[I].Anchors = Room.Inside[I].Anchors) or IsDefault and (Old = '') then
      Continue;
    pPlan.Changes:= pPlan.Changes + [ChangeOf(FFacts.Doc.Objects[Children[I]].Name, PROP_ANCHORS, FFacts.PropLine(Children[I], PROP_ANCHORS), Old,
      if IsDefault then '' else AnchorsText(New[I].Anchors))];
  end;
end;

{ A control without a font of its own had the one of the container. }
procedure TPlanner.FontChanges(pObject, pChild: Integer; var pPlan: TContainerPlan);
begin
  if FFacts.PropAt(pObject, FONT_PROPS[0]) < 0 then
    Exit;
  var Item:= FFacts.Doc.Objects[pChild];
  var Line:= FFacts.ObjectLine(pChild);
  if SameText(FFacts.Value(pChild, 'ParentFont'), 'False') then
    Exit;
  var Fonts:= 0;
  for var Prop in Item.Props do
    if StartsText(FONT_PREFIX, Prop.Name) then
      Inc(Fonts);
  if (Fonts >= Length(FONT_PROPS)) and (FFacts.PropAt(pChild, 'ParentFont') < 0) then
    Exit; { Delphi ends ParentFont when it reads a font }
  if MatchText(Item.ObjClass, WITHOUT_TEXT) then
    Exit;
  var Facts:= FactsOf(pChild);
  if (Fonts <> 0) or not (MatchText(Item.ObjClass, WITH_FONT) or (Facts.Publishes('ParentFont') = vaYes) and (Facts.Publishes('Font') = vaYes)) then
  begin
    AddInForm(Line, Format('the container has a font, and how %s takes it over is not known', [Item.Name]));
    Exit;
  end;
  for var Prop in FFacts.Doc.Objects[pObject].Props do
    if StartsText(FONT_PREFIX, Prop.Name) then
      pPlan.Changes:= pPlan.Changes + [ChangeOf(Item.Name, Prop.Name, Line, '', FFacts.Value(pObject, Prop.Name))];
  pPlan.Changes:= pPlan.Changes + [ChangeOf(Item.Name, 'ParentFont', FFacts.PropLine(pChild, 'ParentFont'), FFacts.Value(pChild, 'ParentFont'), 'False')];
end;

procedure TPlanner.TabChanges(pObject: Integer; var pPlan: TContainerPlan);
begin
  var Start, Order: Integer;
  if not FFacts.Number(pObject, 'TabOrder', Start) then
    Exit;
  var Count:= 0;
  for var Child in FFacts.ChildrenOf(pObject) do
    if FFacts.Number(Child, 'TabOrder', Order) then
    begin
      Inc(Count);
      if Start <> 0 then
        pPlan.Changes:= pPlan.Changes + [ChangeOf(FFacts.Doc.Objects[Child].Name, 'TabOrder', FFacts.PropLine(Child, 'TabOrder'), IntToStr(Order), IntToStr(Order + Start))];
    end;
  if Count = 1 then
    Exit;
  for var Sibling in FFacts.ChildrenOf(FFacts.Doc.Objects[pObject].Parent) do
    if (Sibling <> pObject) and FFacts.Number(Sibling, 'TabOrder', Order) and (Order > Start) then
      pPlan.Changes:= pPlan.Changes + [ChangeOf(FFacts.Doc.Objects[Sibling].Name, 'TabOrder', FFacts.PropLine(Sibling, 'TabOrder'), IntToStr(Order), IntToStr(Order + Count - 1))];
end;

procedure TPlanner.AddNotes(pObject: Integer; var pPlan: TContainerPlan);
begin
  var Caption:= FFacts.Value(pObject, 'Caption');
  if (Caption <> '') and not SameText(FFacts.Value(pObject, 'ShowCaption'), 'False') then
    pPlan.Notes:= pPlan.Notes + [Format('its caption goes with it: %s', [Caption])];
  { a place is rounded twice in a container and once without }
  var Off: TArray<string>:= nil;
  for var Screen in SCREENS do
  begin
    var Count:= 0;
    for var Child in FFacts.ChildrenOf(pObject) do
    begin
      var Differs:= False;
      for var Prop in ['Left', 'Top'] do
      begin
        var Outer, Inner: Integer;
        if FFacts.Number(pObject, Prop, Outer) and FFacts.Number(Child, Prop, Inner) then
          Differs:= Differs or (MulDiv(Outer, Screen, DESIGN_PIXELS.ToInteger) + MulDiv(Inner, Screen, DESIGN_PIXELS.ToInteger) <> MulDiv(Outer + Inner, Screen, DESIGN_PIXELS.ToInteger));
      end;
      if Differs then
        Inc(Count);
    end;
    if Count > 0 then
      Off:= Off + [Format('%d %%: %d', [Screen * PERCENT div DESIGN_PIXELS.ToInteger, Count])];
  end;
  if Off <> nil then
    pPlan.Notes:= pPlan.Notes + ['on a scaled screen some controls stand one pixel beside their old place, because Delphi rounds once and not twice (' + string.Join(', ', Off) + ')'];
end;

{ ---------- one container ---------- }

function TPlanner.NamesOf(pObject: Integer): TContainerNames;
begin
  Result:= Default(TContainerNames);
  var Doc:= FFacts.Doc;
  Result.UnitPath:= FFacts.UnitPath;
  Result.FormClass:= Doc.Objects[0].ObjClass;
  Result.FormName:= Doc.Objects[0].Name;
  Result.Container:= Doc.Objects[pObject].Name;
  Result.Around:= if Doc.Objects[pObject].Parent = 0 then '' else Doc.Objects[Doc.Objects[pObject].Parent].Name;
  { a panel keeps its colour unless the form file says something else, a group box follows }
  var Follows:= FFacts.Value(pObject, 'ParentColor');
  Result.OwnColour:= SameText(Follows, 'False') or (Follows = '') and ((FFacts.PropAt(pObject, 'Color') >= 0) or MatchText(Doc.Objects[pObject].ObjClass, ['TPanel', RAIZE_PANEL]));
  Result.ContainerClass:= Doc.Objects[pObject].ObjClass;
  for var I:= 1 to High(Doc.Objects) do
    if Doc.Objects[I].Name <> '' then
      Result.Components:= Result.Components + [Doc.Objects[I].Name];
  for var Child in FFacts.ChildrenOf(pObject) do
  begin
    Result.Children:= Result.Children + [Doc.Objects[Child].Name];
  end;
end;

procedure TPlanner.PlanObject(pObject: Integer);
begin
  var Plan:= Default(TContainerPlan);
  var Names:= NamesOf(pObject);
  Plan.FormPath:= FFacts.Path;
  Plan.UnitPath:= FFacts.UnitPath;
  Plan.FormClass:= Names.FormClass;
  Plan.Name:= Names.Container;
  Plan.ClsName:= Names.ContainerClass;
  Plan.ParentName:= if FFacts.Doc.Objects[pObject].Parent = 0 then '' else FFacts.Doc.Objects[FFacts.Doc.Objects[pObject].Parent].Name;
  Plan.Line:= FFacts.ObjectLine(pObject);
  Plan.Children:= Names.Children;
  Plan.FormBytes:= FFacts.Bytes;
  Plan.UnitBytes:= FFacts.UnitBytes;
  FFound.Clear;
  FFound.AddRange(FFacts.Obstacles);
  ContainerObstacles(pObject);
  ParentObstacles(pObject);
  ColourObstacle(pObject);
  ReferenceObstacles(pObject);
  FieldObstacles(pObject);
  SiblingObstacles(pObject);
  for var Child in FFacts.ChildrenOf(pObject) do
  begin
    ChildObstacles(pObject, Child);
    PlaceChanges(pObject, Child, Plan);
    FontChanges(pObject, Child, Plan);
  end;
  LayoutChanges(pObject, Plan);
  TabChanges(pObject, Plan);
  FFound.AddRange(FCode.InOwnUnit(Names));
  { these read the whole project, so only for a container that is still in question }
  if FFound.Count = 0 then
    FFound.AddRange(FCode.InOtherUnits(Names));
  if (FFound.Count = 0) and (FDocked <> nil) then
    FFound.AddRange(FCode.WhereDockedMove(Names, FDocked));
  if FFound.Count = 0 then
  begin
    for var Place in NamedInStringsOf((FCtx.Store as TSQLiteSymbolStore).GetConnection, Names.Container, nil) do
      FFound.Add(TContainerObstacle.Make(Place.FilePath, Place.Line, 'a string holds the name of the container'));
    var Why:= NeededElsewhere(FCtx.Store, FFacts.Path, Names.FormClass, Names.FormName, Names.Container);
    if Why <> '' then
      AddInForm(Plan.Line, Why);
  end;
  Plan.Obstacles:= FFound.ToArray;
  if Plan.CanGo then
    AddNotes(pObject, Plan)
  else
    Plan.Changes:= nil;
  FPlans.Add(Plan);
end;

function TPlanner.IsContainer(pObject: Integer): Boolean;
begin
  var Item:= FFacts.Doc.Objects[pObject];
  if FName <> '' then
    Exit(SameText(Item.Name, FName));
  Result:= (Item.Name <> '') and (FactsOf(pObject).Role in [vrPanel, vrGroup, vrScroll]) and not MatchText(Item.ObjClass, ['TRadioGroup', 'TDBRadioGroup']);
  var Up:= Item.Parent;
  while Result and (Up > 0) do
  begin
    Result:= FFacts.Doc.Objects[Up].Kind <> KIND_INLINE; { the objects of a frame belong to the frame }
    Up:= FFacts.Doc.Objects[Up].Parent;
  end;
end;

procedure TPlanner.PlanForm(const pForm: TVisualForm);
begin
  if (pForm.Root = nil) or not IsAsked(pForm.Path) then
    Exit;
  if Assigned(FIsOurs) and not FIsOurs(pForm.Path) then
    Exit;
  FFacts:= nil;
  try try
    FFacts:= TFormFacts.Create(pForm);
    if Length(FFacts.Doc.Objects) < 2 then
      Exit;
    FFound.Clear;
    FormObstacles;
    FFacts.Obstacles:= FFound.ToArray;
    for var I:= 1 to High(FFacts.Doc.Objects) do
      if IsContainer(I) then
        PlanObject(I);
  except
    on E: Exception do { a binary form, a unit that is not there or cannot be read: one refusal for the form }
    begin
      if (E is not EDfmWriteError) and (E is not EStreamError) and (E is not EInOutError) then
        raise;
      var Plan:= Default(TContainerPlan);
      Plan.FormPath:= pForm.Path;
      Plan.UnitPath:= ChangeFileExt(pForm.Path, UNIT_EXTENSION);
      Plan.Name:= if FName = '' then '*' else FName;
      Plan.Line:= 1;
      Plan.Obstacles:= [TContainerObstacle.Make(pForm.Path, 1, E.Message)];
      FPlans.Add(Plan);
    end;
  end;
  finally
    FreeAndNil(FFacts);
  end;
end;

function TPlanner.Gaps: TArray<TFormGap>;
begin
  Result:= NameFormGaps(FRun.Tree.Gaps,
    function(pPath: string): Boolean
    begin
      Result:= IsAsked(pPath) and (not Assigned(FIsOurs) or FIsOurs(pPath));
    end);
end;

function TPlanner.Plans: TArray<TContainerPlan>;
begin
  FRun.ForEach(PlanForm);
  Result:= FPlans.ToArray;
end;

function PlanContainers(const pCtx: TV151ProjectCtx; const pForm, pName: string; const pIsOurs: TPredicate<string>; out pGaps: TArray<TFormGap>): TArray<TContainerPlan>;
begin
  var Planner:= TPlanner.Create(pCtx, pForm, pName, pIsOurs);
  try
    Result:= Planner.Plans;
    pGaps:= Planner.Gaps;
  finally
    Planner.Free;
  end;
end;

end.
