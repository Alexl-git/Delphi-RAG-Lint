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
    /// <summary>The control; '' for the form.</summary>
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
  { the measured ones: their children stand at (0, 0) of the control when it has no border }
  CONTAINER_CLASSES: array[0..1] of string = ('TPanel', 'TGroupBox');
  { controls that leave their children where the numbers say }
  PLAIN_PARENTS: array[0..2] of string = ('TPanel', 'TGroupBox', 'TTabSheet');
  FORM_ANCESTORS: array[0..1] of string = ('TForm', 'TFrame');
  { end with the container and have no effect on what is inside }
  OWN_PROPS: array[0..24] of string = ('Left', 'Top', 'Width', 'Height', 'Caption', 'ShowCaption', 'TabOrder', 'Alignment', 'VerticalAlignment', 'BevelInner',
    'BevelOuter', 'BevelWidth', 'BorderWidth', 'BevelEdges', 'Color', 'ParentColor', 'ParentFont', 'ParentBackground', 'FullRepaint', 'UseDockManager', 'DesignSize',
    'ExplicitLeft', 'ExplicitTop', 'ExplicitWidth', 'ExplicitHeight');
  { end with it as long as they have this value }
  OWN_VALUES: array[0..11, 0..1] of string = (('Align', 'alNone'), ('Anchors', '[akLeft,akTop]'), ('AutoSize', 'False'), ('BevelKind', 'bkNone'), ('BorderStyle', 'bsNone'),
    ('Enabled', 'True'), ('Visible', 'True'), ('TabStop', 'False'), ('Tag', '0'), ('Locked', 'False'), ('DoubleBuffered', 'False'), ('ParentDoubleBuffered', 'True'));
  FONT_PROPS: array[0..4] of string = ('Font.Charset', 'Font.Color', 'Font.Height', 'Font.Name', 'Font.Style');
  PLACE_PROPS: array[0..3] of string = ('Left', 'Top', 'Width', 'Height');
  DEFAULT_ANCHORS = '[akLeft,akTop]';
  DEFAULT_COLOUR = 'clBtnFace';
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
    procedure PlaceChanges(pObject, pChild: Integer; var pPlan: TContainerPlan);
    procedure TabChanges(pObject: Integer; var pPlan: TContainerPlan);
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
  if not MatchText(Item.ObjClass, CONTAINER_CLASSES) then
    AddInForm(FFacts.ObjectLine(pObject), Format('where a %s puts its controls is not known here; only %s are taken away', [Item.ObjClass, string.Join(' and ', CONTAINER_CLASSES)]))
  else
  begin
    var Home:= DeclaredHere(Item.ObjClass);
    if Home <> '' then
      AddInForm(FFacts.ObjectLine(pObject), Format('%s of the project declares a %s of its own', [Home, Item.ObjClass]));
  end;
  for var Prop in Item.Props do
  begin
    var Why:= WhyKept(Prop.Name, FFacts.Value(pObject, Prop.Name));
    if Why <> '' then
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
  if (pObject > 0) and (SameText(pFacts.Value(pObject, 'ParentColor'), 'True') or not SameText(pFacts.Doc.Objects[pObject].ObjClass, 'TPanel')) then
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
  if not MatchText(FFacts.Value(pChild, 'Align'), ['', 'alNone']) then
    AddInForm(FFacts.PropLine(pChild, 'Align'), Format('%s gets its place from Align', [Item.Name]));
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
  { the container keeps its size for ever, so a control tied to its right side stands as still as one tied to the left; in the new parent it would move }
  var Anchors:= FFacts.Value(pChild, 'Anchors');
  if (Anchors <> '') and not SameText(Anchors, DEFAULT_ANCHORS) then
    pPlan.Changes:= pPlan.Changes + [ChangeOf(Name, 'Anchors', FFacts.PropLine(pChild, 'Anchors'), Anchors, '')];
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
  Result.OwnColour:= SameText(Follows, 'False') or (Follows = '') and ((FFacts.PropAt(pObject, 'Color') >= 0) or SameText(Doc.Objects[pObject].ObjClass, 'TPanel'));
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
  TabChanges(pObject, Plan);
  FFound.AddRange(FCode.InOwnUnit(Names));
  { these read the whole project, so only for a container that is still in question }
  if FFound.Count = 0 then
    FFound.AddRange(FCode.InOtherUnits(Names));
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
