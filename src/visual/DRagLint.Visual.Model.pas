unit DRagLint.Visual.Model;

{ drag-lint 2.10, Form Check, lane FORM-V1: the layout of one form in design pixels, read from the form file, without starting
  the form. The file is read by TFormFile (text and binary). This unit adds what the numbers mean: the rectangle of each
  object, the area its children live in, what is hidden and why, pages, and what can grow with the window.

  What the file and the class facts do not say is "not known" with a reason. No caller may put a number of its own there.

  Who fills what:
    - TVisualForm.Read makes the tree of ONE file. An inherited form or a frame then has objects without their values.
    - DRagLint.Visual.Merge makes the same tree with ancestor forms, frames and style controllers put in.
    - DRagLint.Visual.ClassFacts implements IVisualClasses.
    - DRagLint.Visual.Text reads the texts and fonts from the objects; no text is measured here. }

interface

uses
  System.Types,
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>An answer that can be missing.</summary>
  TVisualAnswer = (vaNotKnown, vaNo, vaYes);

  /// <summary>Where a number comes from.</summary>
  /// <remarks>voStored: written in a form file. voDefault: the file omits it and the class default is known. voCalculated: from
  /// other known numbers. voAssumed: usable, but a report has to say "assumed".</remarks>
  TVisualOrigin = (voNotKnown, voStored, voDefault, voCalculated, voAssumed);

  /// <summary>A number of the layout, or the reason why it is not known.</summary>
  TVisualValue = record
    /// <summary>The number in design pixels; 0 and without meaning when Known is False.</summary>
    Value: Integer;
    /// <summary>Where it comes from.</summary>
    Origin: TVisualOrigin;
    /// <summary>For voNotKnown and voAssumed one sentence without a full stop; '' otherwise.</summary>
    Why: string;
    /// <summary>A known number.</summary>
    /// <param name="pValue">The number.</param>
    /// <param name="pOrigin">Where it comes from; not voNotKnown.</param>
    /// <param name="pWhy">The reason for voAssumed.</param>
    /// <returns>The value.</returns>
    class function Make(pValue: Integer; pOrigin: TVisualOrigin; const pWhy: string = ''): TVisualValue; static;
    /// <summary>A number that is not known.</summary>
    /// <param name="pWhy">The reason; never empty.</param>
    /// <returns>The value.</returns>
    class function NotKnown(const pWhy: string): TVisualValue; static;
    /// <summary>Can Value be used?</summary>
    /// <returns>True for every origin but voNotKnown.</returns>
    function Known: Boolean;
  end;

  /// <summary>A rectangle of the layout, or the reason why it is not known.</summary>
  TVisualRect = record
    /// <summary>The rectangle; Right and Bottom are the first pixel outside. Without meaning when Known is False.</summary>
    Rect: TRect;
    /// <summary>Can Rect be used?</summary>
    Known: Boolean;
    /// <summary>One sentence without a full stop when Known is False.</summary>
    Why: string;
    /// <summary>A known rectangle.</summary>
    /// <param name="pRect">The rectangle.</param>
    /// <returns>The value.</returns>
    class function Make(const pRect: TRect): TVisualRect; static;
    /// <summary>A rectangle that is not known.</summary>
    /// <param name="pWhy">The reason; never empty.</param>
    /// <returns>The value.</returns>
    class function NotKnown(const pWhy: string): TVisualRect; static;
  end;

  /// <summary>What a class is for the visual checks.</summary>
  /// <remarks>
  /// <para>vrUnknown: neither the index nor the table knows the class: an opaque box when it stores Width and Height.</para>
  /// <para>vrNonVisual: a component without a place on the form (timer, data set, menu) and a data module.</para>
  /// <para>vrForm: a form or frame. vrPages: holds pages (page control, notebook, card panel). vrPage: one page.</para>
  /// <para>vrScroll: content may be larger than the control. vrLayout: places its children itself (grid, flow, stack panel).</para>
  /// <para>vrRepeater: TDBCtrlGrid, one panel repeated. vrBar: tool bar, status bar, splitter. vrDecoration: bevel, shape,
  /// line, image. vrReport: report designers, skipped with all inside.</para>
  /// <para>vrWindowed / vrGraphic: any other TWinControl / TGraphicControl.</para>
  /// </remarks>
  TVisualRole = (vrUnknown, vrNonVisual, vrForm, vrLabel, vrStaticText, vrDataText, vrEdit, vrButton, vrCheck, vrGroup, vrPanel,
    vrPages, vrPage, vrScroll, vrLayout, vrRepeater, vrBar, vrDecoration, vrReport, vrWindowed, vrGraphic);

  /// <summary>What is known about a class.</summary>
  /// <remarks>A record without references to the index; it can be kept as long as wanted.</remarks>
  TVisualClassFacts = record
    /// <summary>The class as written in the form file.</summary>
    ClsName: string;
    /// <summary>What it is for the checks.</summary>
    Role: TVisualRole;
    /// <summary>Has it a window of its own? Windowed siblings always lie above graphic ones.</summary>
    Windowed: TVisualAnswer;
    /// <summary>Names of the published properties, also inherited ones.</summary>
    PublishedProps: TArray<string>;
    /// <summary>Default values as a form file would write them: AutoSize = True, Align = alTop, BevelOuter = bvRaised.</summary>
    Defaults: TArray<TPair<string, string>>;
    /// <summary>Distance from the border to the text on each side; read only when TextPaddingKnown.</summary>
    TextPadding: TRect;
    /// <summary>Is TextPadding measured or taken from the table?</summary>
    TextPaddingKnown: Boolean;
    /// <summary>For vrPages: from the border to the page on each side, tabs on top in one row, at 96 pixels per inch.</summary>
    ClientInset: TRect;
    /// <summary>Is ClientInset taken from the table?</summary>
    ClientInsetKnown: Boolean;
    /// <summary>Where the facts come from, or for vrUnknown why there are none.</summary>
    Why: string;
    /// <summary>The facts of a class nobody knows.</summary>
    /// <param name="pClass">The class.</param>
    /// <param name="pWhy">Why it is not known.</param>
    /// <returns>Role vrUnknown, everything else not known.</returns>
    class function Opaque(const pClass, pWhy: string): TVisualClassFacts; static;
    /// <summary>Does the class publish a property?</summary>
    /// <param name="pName">The property, any case.</param>
    /// <returns>vaNotKnown for vrUnknown.</returns>
    function Publishes(const pName: string): TVisualAnswer;
    /// <summary>The default value of a property.</summary>
    /// <param name="pName">The property, any case.</param>
    /// <param name="pValue">The value as in a form file; '' when the result is False.</param>
    /// <returns>False when the default is not known.</returns>
    function DefaultOf(const pName: string; out pValue: string): Boolean;
  end;

  /// <summary>Answers what a class is. Implemented by DRagLint.Visual.ClassFacts; tests use a small table.</summary>
  /// <remarks>The model asks for these defaults: Align, AutoScroll, BevelInner, BevelOuter, BevelWidth, BorderStyle, BorderWidth.
  /// A missing one makes the area that needs it "not known", for a panel or a scroll box for example.</remarks>
  IVisualClasses = interface
    ['{6C1B2E0A-6B0D-4E0B-9C55-2F1F1A7B3D10}']
    /// <summary>The facts of a class.</summary>
    /// <param name="pClass">The class as written in the form file.</param>
    /// <param name="pFormPath">The form file; the unit beside it decides which class of that name is meant.</param>
    /// <returns>The facts; TVisualClassFacts.Opaque when the class is not known. Never raises.</returns>
    function FactsOf(const pClass, pFormPath: string): TVisualClassFacts;
  end;

  /// <summary>One property value of an object.</summary>
  TVisualProp = record
    /// <summary>The property as written, dotted for sub-properties: Font.Name.</summary>
    Name: string;
    /// <summary>The value. A string is decoded, without quotes; everything else is as in the file.</summary>
    Text: string;
    /// <summary>The kind of the value as TDfmPropertyRow.ValueKind gives it: string, integer, float, ident, set ...</summary>
    Kind: string;
    /// <summary>The form file it is written in; after a merge often the file of an ancestor or frame.</summary>
    Path: string;
    /// <summary>Its line there, 1-based.</summary>
    Line: Integer;
  end;

  /// <summary>Does an object take part in the checks?</summary>
  /// <remarks>vsShown: also on a page that is not the active one, see OnActivePage. vsNotVisible: Visible = False.
  /// vsPageNotVisible: TabVisible = False. vsInsideHidden: an enclosing object is one of these. vsReport: inside a report
  /// designer. vsNoControl: no place on the form.</remarks>
  TVisualShown = (vsShown, vsNotVisible, vsPageNotVisible, vsInsideHidden, vsReport, vsNoControl);

  /// <summary>The sides an object is tied to.</summary>
  TVisualAnchor = (anLeft, anTop, anRight, anBottom);
  /// <summary>Set of TVisualAnchor.</summary>
  TVisualAnchors = set of TVisualAnchor;

  /// <summary>One object of a form.</summary>
  /// <remarks>Owned by its TVisualForm. The layout properties are filled by TVisualForm.Calculate and empty before. Coordinates
  /// count from the top left corner of the parent's client area. Not thread-safe.</remarks>
  TVisualObject = class
  strict private
    FObjName, FClsName, FKind, FKey, FPath: string;
    FLine, FIndex: Integer;
    FParent, FPage, FStyleController: TVisualObject;
    FChildren: TList<TVisualObject>;
    FProps: TList<TVisualProp>;
    FFacts: TVisualClassFacts;
    FLeft, FTop, FWidth, FHeight: TVisualValue;
    FBounds, FClient, FInner, FOnForm: TVisualRect;
    FShown: TVisualShown;
    FWhyNotShown, FAlign, FStyleControllerWhy: string;
    FAnchors: TVisualAnchors;
    FScrolls: Boolean;
    FGrowsWide, FGrowsHigh, FOnActivePage: TVisualAnswer;
  private
    function IndexOfProp(const pName: string): Integer;
  public
    /// <summary>Makes an object without values. Use TVisualForm.AddObject.</summary>
    /// <param name="pName">The component name; '' is possible (the pages of a TNotebook).</param>
    /// <param name="pClass">The class as written.</param>
    /// <param name="pKind">object, inherited or inline.</param>
    /// <param name="pParent">The enclosing object; nil for the form. The new object becomes its last child.</param>
    constructor Create(const pName, pClass, pKind: string; const pParent: TVisualObject);
    /// <summary>Frees the lists; children are owned by the form.</summary>
    destructor Destroy; override;

    /// <summary>Is the property written in a form file?</summary>
    /// <param name="pName">The property, any case, dotted for sub-properties.</param>
    /// <returns>True also for a value an ancestor form gave.</returns>
    function Has(const pName: string): Boolean;
    /// <summary>The written value.</summary>
    /// <param name="pName">The property.</param>
    /// <returns>The value; '' when no file writes it: ask Has, or TextOr for the class default.</returns>
    function Text(const pName: string): string;
    /// <summary>The written value, else the class default.</summary>
    /// <param name="pName">The property.</param>
    /// <param name="pValue">The value; '' when the result is False.</param>
    /// <returns>False when the file omits it and the class facts give no default.</returns>
    function TextOrDefault(const pName: string; out pValue: string): Boolean;
    /// <summary>The written value as a number, else the class default.</summary>
    /// <param name="pName">The property.</param>
    /// <returns>Not known, with the reason, when neither gives a whole number.</returns>
    function Number(const pName: string): TVisualValue;
    /// <summary>The written value of a Boolean property, else the class default.</summary>
    /// <param name="pName">The property.</param>
    /// <returns>vaNotKnown when neither gives True or False.</returns>
    function Flag(const pName: string): TVisualAnswer;
    /// <summary>The place a value is written, for a message or a fix.</summary>
    /// <param name="pName">The property.</param>
    /// <param name="pProp">The property with its file and line.</param>
    /// <returns>False when no file writes it.</returns>
    function Find(const pName: string; out pProp: TVisualProp): Boolean;
    /// <summary>Sets or replaces a value. Call TVisualForm.Calculate afterwards.</summary>
    /// <param name="pProp">The value; a later one wins, as an heir wins over its ancestor.</param>
    procedure SetProp(const pProp: TVisualProp);
    /// <summary>Is this object inside another one, at any depth?</summary>
    /// <param name="pOuter">The other object.</param>
    /// <returns>False for the object itself.</returns>
    function IsInside(const pOuter: TVisualObject): Boolean;

    /// <summary>The component name.</summary>
    property ObjName: string read FObjName;
    /// <summary>The class as written in the form file.</summary>
    property ClsName: string read FClsName;
    /// <summary>object, inherited or inline.</summary>
    property Kind: string read FKind write FKind;
    /// <summary>The name inside the form: '' for the form, Label1, Frame1.Label1 for a part of a frame.</summary>
    property Key: string read FKey write FKey;
    /// <summary>The form file that finds report at: the one that was asked for, when it mentions the object.</summary>
    property Path: string read FPath write FPath;
    /// <summary>The line of the object header in Path, 1-based.</summary>
    property Line: Integer read FLine write FLine;
    /// <summary>Position in TVisualForm.Objects: a parent comes before its children. For siblings of the same kind (both
    /// windowed or both graphic) the later one lies above.</summary>
    property Index: Integer read FIndex write FIndex;
    /// <summary>The enclosing object; nil for the form.</summary>
    property Parent: TVisualObject read FParent;
    /// <summary>The objects directly inside, in creation order. Not owned.</summary>
    property Children: TList<TVisualObject> read FChildren;
    /// <summary>The written values.</summary>
    property Props: TList<TVisualProp> read FProps;
    /// <summary>What the class is.</summary>
    property Facts: TVisualClassFacts read FFacts write FFacts;

    /// <summary>Left as written.</summary>
    property Left: TVisualValue read FLeft write FLeft;
    /// <summary>Top as written.</summary>
    property Top: TVisualValue read FTop write FTop;
    /// <summary>Width as written; the designer stored it after Align and Anchors were applied. Not known for a TcxLabel
    /// with AutoSize, which stores none: the text gives it.</summary>
    property Width: TVisualValue read FWidth write FWidth;
    /// <summary>Height as written, see Width.</summary>
    property Height: TVisualValue read FHeight write FHeight;
    /// <summary>Left, Top, Width and Height as one rectangle in the parent's client area. For the form: 0, 0 and its size.</summary>
    property Bounds: TVisualRect read FBounds write FBounds;
    /// <summary>The area Windows shows children in, from 0, 0: without the frame of the window, of a bsSingle border and of the
    /// tabs. The bevel of a panel is inside it. For a repeater: one panel.</summary>
    property Client: TVisualRect read FClient write FClient;
    /// <summary>Client without BorderWidth, bevels and Padding of a panel: where aligned children go and where nothing
    /// covers the bevel. In the coordinates of Client. Equal to Client for other parents without Padding; for a group box
    /// without its caption line it is not known here, that needs the font.</summary>
    property Inner: TVisualRect read FInner write FInner;
    /// <summary>Bounds in the client area of the form, for a picture.</summary>
    property OnForm: TVisualRect read FOnForm write FOnForm;
    /// <summary>Can the content be larger than the client area (scroll box, form with AutoScroll)?</summary>
    property Scrolls: Boolean read FScrolls write FScrolls;

    /// <summary>Does it take part in the checks?</summary>
    property Shown: TVisualShown read FShown write FShown;
    /// <summary>For everything but vsShown the reason in one sentence, naming the object that hides it.</summary>
    property WhyNotShown: string read FWhyNotShown write FWhyNotShown;
    /// <summary>The innermost page it is on; nil when it is on none. A page is its own parent: objects of different pages are
    /// never siblings.</summary>
    property Page: TVisualObject read FPage write FPage;
    /// <summary>Is every page around it the one the form opens with? vaYes when it is on none.</summary>
    property OnActivePage: TVisualAnswer read FOnActivePage write FOnActivePage;
    /// <summary>alNone, alTop ...; '' when the file omits it and the default of the class is not known.</summary>
    property Align: string read FAlign write FAlign;
    /// <summary>The sides it is tied to; left and top when the file says nothing.</summary>
    property Anchors: TVisualAnchors read FAnchors write FAnchors;
    /// <summary>Can it become wider when the user enlarges the window?</summary>
    property GrowsWide: TVisualAnswer read FGrowsWide write FGrowsWide;
    /// <summary>Can it become higher when the user enlarges the window?</summary>
    property GrowsHigh: TVisualAnswer read FGrowsHigh write FGrowsHigh;

    /// <summary>The object Style.StyleController names, also in another form or data module; its Style.Font.* values are the
    /// font. nil when none is named or it is not found. Owned by the form.</summary>
    property StyleController: TVisualObject read FStyleController write FStyleController;
    /// <summary>Why a named style controller was not found; '' otherwise.</summary>
    property StyleControllerWhy: string read FStyleControllerWhy write FStyleControllerWhy;
  end;

  /// <summary>Something the model cannot say about an object.</summary>
  TVisualNote = record
    /// <summary>The object. Owned by the form.</summary>
    Obj: TVisualObject;
    /// <summary>What is not known: Bounds, Client, Inner, StyleController, Ancestor, Frame.</summary>
    What: string;
    /// <summary>The reason.</summary>
    Why: string;
  end;

  /// <summary>The layout of one form.</summary>
  /// <remarks>Owns its objects. Not thread-safe; different forms can be used from different threads.</remarks>
  TVisualForm = class
  strict private
    FPath: string;
    FClasses: IVisualClasses;
    FObjects: TObjectList<TVisualObject>;
    FOthers: TObjectList<TVisualObject>;
    FNotes: TList<TVisualNote>;
    function GetRoot: TVisualObject;
  public
    /// <summary>Makes an empty form. Fill it with AddObject and SetProp, then call Calculate.</summary>
    /// <param name="pPath">The form file; not read here.</param>
    /// <param name="pClasses">Answers what a class is; nil makes every class unknown.</param>
    constructor Create(const pPath: string; const pClasses: IVisualClasses);
    /// <summary>Frees the objects.</summary>
    destructor Destroy; override;
    /// <summary>Reads one form file and calculates its layout. No ancestor form, no frame: TVisualMerge does that.</summary>
    /// <param name="pPath">The .dfm, text or binary.</param>
    /// <param name="pClasses">Answers what a class is; nil makes every class unknown.</param>
    /// <returns>The form; owned by the caller. An `inherited` or `inline` part without its values is "not known".</returns>
    /// <exception cref="EDfmReadError">The file is missing, damaged or holds no object.</exception>
    class function Read(const pPath: string; const pClasses: IVisualClasses): TVisualForm; static;
    /// <summary>Adds an object behind the last child of its parent.</summary>
    /// <param name="pParent">The enclosing object; nil for the form itself, once.</param>
    /// <param name="pName">The component name.</param>
    /// <param name="pClass">The class as written.</param>
    /// <param name="pKind">object, inherited or inline.</param>
    /// <returns>The object; owned by the form.</returns>
    function AddObject(const pParent: TVisualObject; const pName, pClass, pKind: string): TVisualObject;
    /// <summary>Adds an object of another file that is no part of the layout: a style controller.</summary>
    /// <param name="pName">The component name.</param>
    /// <param name="pClass">Its class.</param>
    /// <returns>The object; owned by the form, not in Objects.</returns>
    function AddOther(const pName, pClass: string): TVisualObject;
    /// <summary>Calculates every layout property of every object from the values. Can be called again after a change.</summary>
    /// <remarks>Stored rectangles are used as they are; docking is not calculated again.</remarks>
    procedure Calculate;
    /// <summary>An object by its key.</summary>
    /// <param name="pKey">See TVisualObject.Key, any case.</param>
    /// <returns>The object; nil when there is none.</returns>
    function Find(const pKey: string): TVisualObject;
    /// <summary>The pixels per inch the numbers belong to.</summary>
    /// <returns>As written; 96 as default for a form, because Delphi omits only 96; 96 assumed for a frame.</returns>
    function PixelsPerInch: TVisualValue;
    /// <summary>Notes something the caller could not find out (merge, style controller).</summary>
    /// <param name="pObj">The object.</param>
    /// <param name="pWhat">See TVisualNote.What.</param>
    /// <param name="pWhy">The reason.</param>
    /// <remarks>Notes about Bounds, Client and Inner are made by Calculate and replaced by its next call; all others stay.</remarks>
    procedure AddNote(const pObj: TVisualObject; const pWhat, pWhy: string);
    /// <summary>The form file.</summary>
    property Path: string read FPath;
    /// <summary>The form object; nil while the form is empty.</summary>
    property Root: TVisualObject read GetRoot;
    /// <summary>All objects, a parent before its children.</summary>
    property Objects: TObjectList<TVisualObject> read FObjects;
    /// <summary>What is not known, in the order of the objects. A class that is no control gives no note.</summary>
    property Notes: TList<TVisualNote> read FNotes;
  end;

implementation

uses
  DRagLint.FieldRepo.DfmRead,
  DRagLint.Report.FormTree;

{ ---------- values ---------- }

class function TVisualValue.Make(pValue: Integer; pOrigin: TVisualOrigin; const pWhy: string): TVisualValue;
begin
  Result.Value:= pValue;
  Result.Origin:= pOrigin;
  Result.Why:= pWhy;
end;

class function TVisualValue.NotKnown(const pWhy: string): TVisualValue;
begin
  Result:= Make(0, voNotKnown, pWhy);
end;

function TVisualValue.Known: Boolean;
begin
  Result:= Origin <> voNotKnown;
end;

class function TVisualRect.Make(const pRect: TRect): TVisualRect;
begin
  Result.Rect:= pRect;
  Result.Known:= True;
  Result.Why:= '';
end;

class function TVisualRect.NotKnown(const pWhy: string): TVisualRect;
begin
  Result.Rect:= TRect.Empty;
  Result.Known:= False;
  Result.Why:= pWhy;
end;

{ ---------- class facts ---------- }

class function TVisualClassFacts.Opaque(const pClass, pWhy: string): TVisualClassFacts;
begin
  Result:= Default(TVisualClassFacts);
  Result.ClsName:= pClass;
  Result.Why:= pWhy;
end;

function TVisualClassFacts.Publishes(const pName: string): TVisualAnswer;
begin
  if Role = vrUnknown then
    Exit(vaNotKnown);
  Result:= vaNo;
  for var Name in PublishedProps do
    if SameText(Name, pName) then
      Exit(vaYes);
end;

function TVisualClassFacts.DefaultOf(const pName: string; out pValue: string): Boolean;
begin
  pValue:= '';
  for var Item in Defaults do
    if SameText(Item.Key, pName) then
    begin
      pValue:= Item.Value;
      Exit(True);
    end;
  Result:= False;
end;

{ ---------- one object ---------- }

constructor TVisualObject.Create(const pName, pClass, pKind: string; const pParent: TVisualObject);
begin
  inherited Create;
  FObjName:= pName;
  FClsName:= pClass;
  FKind:= pKind;
  FParent:= pParent;
  FChildren:= TList<TVisualObject>.Create;
  FProps:= TList<TVisualProp>.Create;
  if pParent <> nil then
    pParent.Children.Add(Self);
end;

destructor TVisualObject.Destroy;
begin
  FProps.Free;
  FChildren.Free;
  inherited;
end;

function TVisualObject.IndexOfProp(const pName: string): Integer;
begin
  for var I:= 0 to FProps.Count - 1 do
    if SameText(FProps[I].Name, pName) then
      Exit(I);
  Result:= -1;
end;

function TVisualObject.Has(const pName: string): Boolean;
begin
  Result:= IndexOfProp(pName) >= 0;
end;

function TVisualObject.Find(const pName: string; out pProp: TVisualProp): Boolean;
begin
  var At:= IndexOfProp(pName);
  Result:= At >= 0;
  pProp:= if Result then FProps[At] else Default(TVisualProp);
end;

function TVisualObject.Text(const pName: string): string;
begin
  var Prop: TVisualProp;
  Find(pName, Prop);
  Result:= Prop.Text;
end;

function TVisualObject.TextOrDefault(const pName: string; out pValue: string): Boolean;
begin
  var Prop: TVisualProp;
  Result:= Find(pName, Prop);
  if Result then
    pValue:= Prop.Text
  else
    Result:= FFacts.DefaultOf(pName, pValue);
end;

function TVisualObject.Number(const pName: string): TVisualValue;
begin
  var Written: string;
  var Value: Integer;
  if not TextOrDefault(pName, Written) then
    Exit(TVisualValue.NotKnown('the form file does not store ' + pName));
  if not TryStrToInt(Written, Value) then
    Exit(TVisualValue.NotKnown(pName + ' is no whole number: ' + Written));
  Result:= TVisualValue.Make(Value, if Has(pName) then voStored else voDefault);
end;

function TVisualObject.Flag(const pName: string): TVisualAnswer;
begin
  var Written: string;
  Result:= vaNotKnown;
  if TextOrDefault(pName, Written) then
    if SameText(Written, 'True') then
      Result:= vaYes
    else if SameText(Written, 'False') then
      Result:= vaNo;
end;

procedure TVisualObject.SetProp(const pProp: TVisualProp);
begin
  var At:= IndexOfProp(pProp.Name);
  if At >= 0 then
    FProps[At]:= pProp
  else
    FProps.Add(pProp);
end;

function TVisualObject.IsInside(const pOuter: TVisualObject): Boolean;
begin
  var Up:= FParent;
  while (Up <> nil) and (Up <> pOuter) do
    Up:= Up.Parent;
  Result:= (Up <> nil) and (Up = pOuter);
end;

{ ---------- the form ---------- }

constructor TVisualForm.Create(const pPath: string; const pClasses: IVisualClasses);
begin
  inherited Create;
  FPath:= pPath;
  FClasses:= pClasses;
  FObjects:= TObjectList<TVisualObject>.Create;
  FOthers:= TObjectList<TVisualObject>.Create;
  FNotes:= TList<TVisualNote>.Create;
end;

destructor TVisualForm.Destroy;
begin
  FNotes.Free;
  FOthers.Free;
  FObjects.Free;
  inherited;
end;

function TVisualForm.GetRoot: TVisualObject;
begin
  Result:= if FObjects.Count > 0 then FObjects[0] else nil;
end;

class function TVisualForm.Read(const pPath: string; const pClasses: IVisualClasses): TVisualForm;
begin
  Result:= TVisualForm.Create(pPath, pClasses);
end;

function TVisualForm.AddObject(const pParent: TVisualObject; const pName, pClass, pKind: string): TVisualObject;
begin
  Result:= TVisualObject.Create(pName, pClass, pKind, pParent);
  Result.Index:= FObjects.Add(Result);
end;

function TVisualForm.AddOther(const pName, pClass: string): TVisualObject;
begin
  Result:= TVisualObject.Create(pName, pClass, 'object', nil);
  Result.Index:= -1;
  FOthers.Add(Result);
end;

procedure TVisualForm.AddNote(const pObj: TVisualObject; const pWhat, pWhy: string);
begin
  var Note: TVisualNote;
  Note.Obj:= pObj;
  Note.What:= pWhat;
  Note.Why:= pWhy;
  FNotes.Add(Note);
end;

function TVisualForm.Find(const pKey: string): TVisualObject;
begin
  for var Obj in FObjects do
    if SameText(Obj.Key, pKey) then
      Exit(Obj);
  Result:= nil;
end;

function TVisualForm.PixelsPerInch: TVisualValue;
begin
  Result:= TVisualValue.NotKnown('not calculated');
end;

procedure TVisualForm.Calculate;
begin
  { FORM-V1: follows }
end;

end.
