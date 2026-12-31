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
  System.Generics.Collections,
  DRagLint.Core.Model;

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
  /// <remarks>The model asks for these defaults: Align (of a bar), AutoScroll, AutoSize, PageIndex, BevelInner, BevelOuter, BevelWidth, BorderStyle, BorderWidth.
  /// A missing one makes the area that needs it "not known", for a panel or a scroll box for example.</remarks>
  IVisualClasses = interface
    ['{6C1B2E0A-6B0D-4E0B-9C55-2F1F1A7B3D10}']
    /// <summary>The facts of a class.</summary>
    /// <param name="pClass">The class as written in the form file.</param>
    /// <param name="pFormPath">The form file; the unit beside it decides which class of that name is meant.</param>
    /// <returns>The facts; TVisualClassFacts.Opaque when the class is not known. Never raises.</returns>
    function FactsOf(const pClass, pFormPath: string): TVisualClassFacts;
  end;

  /// <summary>One column of a grid, a list view or a header that keeps its columns in a collection.</summary>
  TVisualColumn = record
    /// <summary>Title.Caption, Caption or Text; '' = not written, a grid then shows the name of the field.</summary>
    Caption: string;
    /// <summary>FieldName.</summary>
    FieldName: string;
    /// <summary>Width; 0 = not written.</summary>
    Width: Integer;
    /// <summary>False only when Visible = False is written.</summary>
    Visible: Boolean;
    /// <summary>Title.Font.Name; '' = that of the grid.</summary>
    FontName: string;
    /// <summary>Title.Font.Height; 0 = that of the grid.</summary>
    FontHeight: Integer;
    /// <summary>Title.Font.Style, read only when HasStyle.</summary>
    FontStyle: string;
    /// <summary>Is Title.Font.Style written?</summary>
    HasStyle: Boolean;
    /// <summary>The title has a picture, takes the width it needs or is drawn by the program.</summary>
    IsSpecial: Boolean;
    /// <summary>The line of the item, 1-based.</summary>
    Line: Integer;
  end;

  /// <summary>One property value of an object.</summary>
  TVisualProp = record
    /// <summary>The property as written, dotted for sub-properties: Font.Name.</summary>
    Name: string;
    /// <summary>The value. A string is decoded, without quotes; a list of whole numbers has them with a blank between, Lines.Strings and
    /// TitleCaptions.Strings have one text in each line; any other list, a collection is ''; the bitmap of a button is its size, 16x16, any other picture ''; everything else is as in the file.</summary>
    Text: string;
    /// <summary>The items of the property Columns or Sections.</summary>
    Columns: TArray<TVisualColumn>;
    /// <summary>The kind of the value as TDfmPropertyRow.ValueKind gives it: string, integer, float, ident, set ...</summary>
    Kind: string;
    /// <summary>The form file it is written in; after a merge often the file of an ancestor or frame.</summary>
    Path: string;
    /// <summary>Its line there, 1-based.</summary>
    Line: Integer;
    /// <summary>The value a row of the form reader stands for.</summary>
    /// <param name="pRows">All rows of the form file.</param>
    /// <param name="pAt">Index of a row of the object itself, Depth 0.</param>
    /// <param name="pPath">The form file.</param>
    /// <returns>The value.</returns>
    class function FromRow(const pRows: TArray<TDfmPropertyRow>; pAt: Integer; const pPath: string): TVisualProp; static;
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
    FObjName, FClsName, FKind, FKey, FPath, FDeclaredIn: string;
    FLine, FIndex: Integer;
    FParent, FPage, FStyleController, FDefaultController: TVisualObject;
    FChildren: TList<TVisualObject>;
    FProps: TList<TVisualProp>;
    FFacts: TVisualClassFacts;
    FLeft, FTop, FWidth, FHeight: TVisualValue;
    FBounds, FClient, FInner, FOnForm: TVisualRect;
    FShown: TVisualShown;
    FWhyNotShown, FAlign, FStyleControllerWhy: string;
    FAnchors: TVisualAnchors;
    FScrolls: Boolean;
    FIncomplete: Boolean;
    FCaptionStays: Boolean;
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
    /// <summary>Takes a written value away, so the object is as if no file wrote it.</summary>
    /// <param name="pName">The property; nothing happens when it is not written.</param>
    procedure RemoveProp(const pName: string);
    /// <summary>DesignSize: the client area at the moment the form was saved. The VCL stores it for a parent of a control that is tied to
    /// another side than left and top, and moves such a control at load by the difference to the real area.</summary>
    /// <param name="pSize">Width and height; meaningless when the result is False.</param>
    /// <returns>False when no file writes it.</returns>
    function DesignSize(out pSize: TPoint): Boolean;
    /// <summary>Is this object inside another one, at any depth?</summary>
    /// <param name="pOuter">The other object.</param>
    /// <returns>False for the object itself.</returns>
    function IsInside(const pOuter: TVisualObject): Boolean;

    /// <summary>Does the user see the caption of the file, although it looks like a place holder? Set by whoever knows that no code gives the control
    /// another one, or that this text is one the code gives it.</summary>
    property CaptionStays: Boolean read FCaptionStays write FCaptionStays;
    /// <summary>The component name.</summary>
    property ObjName: string read FObjName;
    /// <summary>The class as written in the form file.</summary>
    property ClsName: string read FClsName;
    /// <summary>object, inherited or inline.</summary>
    property Kind: string read FKind write FKind;
    /// <summary>Are values missing that another file gives: an ancestor form or the file of a frame? True for every inherited and
    /// inline object until a merge puts them in. Values that Has denies, Visible for example, may then still be set elsewhere.</summary>
    property Incomplete: Boolean read FIncomplete write FIncomplete;
    /// <summary>The name inside the form: '' for the form, Label1, Frame1.Label1 for a part of a frame.</summary>
    property Key: string read FKey write FKey;
    /// <summary>The form file that finds report at: the one that was asked for, when it mentions the object.</summary>
    property Path: string read FPath write FPath;
    /// <summary>The form file that creates the object, an ancestor form or a frame for example; '' = Path. The unit beside it says which class of
    /// that name is meant: an heir that mentions the object can use another one.</summary>
    property DeclaredIn: string read FDeclaredIn write FDeclaredIn;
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
    /// <summary>The area Windows shows children in, from 0, 0: without the frame of the window, of a bsSingle border and of the tabs. For a page, and
    /// where the frame is not known, it is the DesignSize the file stores. The bevel of a panel is inside it. For a repeater: one panel.</summary>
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
    /// <summary>The TcxDefaultEditStyleController of the program: its Style.Font.* values are the font of a DevExpress editor that has none of
    /// its own and none from StyleController. Set by whoever knows the whole program; nil = there is none. Owned by the form.</summary>
    property DefaultController: TVisualObject read FDefaultController write FDefaultController;
  end;

  /// <summary>What the root of a form file is.</summary>
  /// <remarks>rkNotKnown: an inherited root whose ancestor was not read, or a file that shows neither.</remarks>
  TVisualRootKind = (rkNotKnown, rkForm, rkFrame, rkDataModule);

  /// <summary>Something the model cannot say about an object.</summary>
  TVisualNote = record
    /// <summary>The object. Owned by the form.</summary>
    Obj: TVisualObject;
    /// <summary>What is not known: Bounds, Client, Inner, StyleController, Ancestor, Frame.</summary>
    What: string;
    /// <summary>The reason.</summary>
    Why: string;
  end;

  /// <summary>One file of a form with a TextHeight of its own, when the form is loaded.</summary>
  TVisualLoadLevel = record
    /// <summary>The form file.</summary>
    Path: string;
    /// <summary>The line of its TextHeight, 1-based.</summary>
    Line: Integer;
    /// <summary>TextHeight: how high a 0 was in the font of the form when the file was saved.</summary>
    Stored: Integer;
    /// <summary>How high it is here, at the pixels per inch the form is loaded for; 0 = not known.</summary>
    Real: Integer;
    /// <summary>The font measured, for the user.</summary>
    FontText: string;
    /// <summary>PixelsPerInch of the file.</summary>
    PixelsPerInch: Integer;
    /// <summary>Is everything this file places multiplied by Real / Stored? False also when both are the same.</summary>
    Scales: Boolean;
  end;

  /// <summary>What a Delphi does with the sizes of a form while it loads it.</summary>
  TVisualLoad = record
    /// <summary>Did the calculation run? False: the form has the numbers of its files.</summary>
    Done: Boolean;
    /// <summary>Is anything multiplied?</summary>
    Scaled: Boolean;
    /// <summary>The CompilerVersion it was made for.</summary>
    Compiler: Integer;
    /// <summary>The pixels per inch of the screen.</summary>
    PixelsPerInch: Integer;
    /// <summary>Why it is not known what the form looks like, without a full stop; '' = known. Then nothing is multiplied.</summary>
    Why: string;
    /// <summary>The files with a TextHeight, an ancestor first.</summary>
    Levels: TArray<TVisualLoadLevel>;
    /// <summary>TVisualObject.Bounds of every object as the files give it, by Index.</summary>
    Bounds: TArray<TVisualRect>;
    /// <summary>TVisualObject.Client, the same way.</summary>
    Client: TArray<TVisualRect>;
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
    FLevels: TArray<TVisualObject>;
    FLoad: TVisualLoad;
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
    /// <summary>Form, frame or data module, from what the file stores and from the class facts.</summary>
    /// <returns>The kind.</returns>
    function RootKind: TVisualRootKind;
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
    /// <summary>The form object as each file leaves it, an ancestor first; the last one is the file itself. Path is the file. Empty when the form
    /// was read without its ancestors. Made with AddOther.</summary>
    property Levels: TArray<TVisualObject> read FLevels write FLevels;
    /// <summary>What loading made of the sizes; Done is only True inside a change of the kind vcLoad.</summary>
    property Load: TVisualLoad read FLoad write FLoad;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.StrUtils,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.Report.FormTree,
  DRagLint.Visual.TextPlace; { how high a line of the tabs is }  // dl:ok circular-uses@dd86 -- REVIEWED 2026-12-28 FORMS311: TextPlace needs the types, the model one number of it; only through the implementation section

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

{ The elements of the list at pAt, `100 50`; '' when one of them is no whole number. }
function NumbersOf(const pRows: TArray<TDfmPropertyRow>; pAt: Integer): string;
begin
  var Numbers: TArray<string>:= nil;
  for var I:= pAt + 1 to High(pRows) do
  begin
    if pRows[I].Depth <= pRows[pAt].Depth then
      Break;
    if not SameText(pRows[I].ValueKind, 'integer') then
      Exit('');
    Numbers:= Numbers + [pRows[I].ValueText];
  end;
  Result:= string.Join(' ', Numbers);
end;

{ The texts of the list at pAt, one in each line. }
function TextsOf(const pRows: TArray<TDfmPropertyRow>; pAt: Integer): string;
begin
  var Texts: TArray<string>:= nil;
  for var I:= pAt + 1 to High(pRows) do
  begin
    if pRows[I].Depth <= pRows[pAt].Depth then
      Break;
    Texts:= Texts + [pRows[I].ValueText];
  end;
  Result:= string.Join(sLineBreak, Texts);
end;

{ The items of the collection at pAt. }
function ColumnsOf(const pRows: TArray<TDfmPropertyRow>; pAt: Integer): TArray<TVisualColumn>;
begin
  Result:= nil;
  for var I:= pAt + 1 to High(pRows) do
  begin
    var Row:= pRows[I];
    if Row.Depth <= pRows[pAt].Depth then
      Break;
    if Row.Depth = pRows[pAt].Depth + 1 then
    begin
      var Column:= Default(TVisualColumn);
      Column.Visible:= True;
      Column.Line:= Row.StartLine;
      Result:= Result + [Column];
    end
    else if (Result <> nil) and (Row.Depth = pRows[pAt].Depth + 2) then
      case IndexText(Row.Name, ['Title.Caption', 'FieldName', 'Width', 'Visible', 'Title.Font.Name', 'Title.Font.Height', 'Title.Font.Style', 'Caption', 'Text', 'AutoSize', 'ImageIndex',
        'ImageName', 'Style']) of
        0, 7, 8: Result[High(Result)].Caption:= Row.ValueText;
        1: Result[High(Result)].FieldName:= Row.ValueText;
        2: Result[High(Result)].Width:= StrToIntDef(Row.ValueText, 0);
        3: Result[High(Result)].Visible:= not SameText(Row.ValueText, 'False');
        4: Result[High(Result)].FontName:= Row.ValueText;
        5: Result[High(Result)].FontHeight:= StrToIntDef(Row.ValueText, 0);
        6:
          begin
            Result[High(Result)].FontStyle:= Row.ValueText;
            Result[High(Result)].HasStyle:= True;
          end;
        9..12: Result[High(Result)].IsSpecial:= Result[High(Result)].IsSpecial or not MatchText(Row.ValueText, ['', 'False', '-1', 'hsText']);
      end;
  end;
end;

class function TVisualProp.FromRow(const pRows: TArray<TDfmPropertyRow>; pAt: Integer; const pPath: string): TVisualProp;
begin
  Result.Columns:= if MatchText(pRows[pAt].Name, ['Columns', 'Sections']) and SameText(pRows[pAt].ValueKind, 'collection') then ColumnsOf(pRows, pAt) else nil;
  Result.Name:= pRows[pAt].Name;
  Result.Kind:= pRows[pAt].ValueKind;
  Result.Text:= if not SameText(Result.Kind, 'list') then pRows[pAt].ValueText else if MatchText(Result.Name, ['Lines.Strings', 'TitleCaptions.Strings']) then TextsOf(pRows, pAt) else NumbersOf(pRows, pAt);
  Result.Path:= pPath;
  Result.Line:= pRows[pAt].StartLine;
end;

{ ---------- one object ---------- }

const
  KIND_INHERITED = 'inherited';
  KIND_INLINE = 'inline';
  PROP_DESIGN_SIZE = 'DesignSize';

constructor TVisualObject.Create(const pName, pClass, pKind: string; const pParent: TVisualObject);
begin
  inherited Create;
  FObjName:= pName;
  FClsName:= pClass;
  FKind:= pKind;
  FParent:= pParent;
  FIncomplete:= MatchText(pKind, [KIND_INHERITED, KIND_INLINE]);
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

procedure TVisualObject.RemoveProp(const pName: string);
begin
  var At:= IndexOfProp(pName);
  if At >= 0 then
    FProps.Delete(At);
end;

function TVisualObject.DesignSize(out pSize: TPoint): Boolean;
begin
  pSize:= TPoint.Zero;
  var Numbers:= Text(PROP_DESIGN_SIZE).Split([' ']);
  Result:= (Length(Numbers) = 2) and TryStrToInt(Numbers[0], pSize.X) and TryStrToInt(Numbers[1], pSize.Y);
end;

function TVisualObject.IsInside(const pOuter: TVisualObject): Boolean;
begin
  var Up:= FParent;
  while (Up <> nil) and (Up <> pOuter) do
    Up:= Up.Parent;
  Result:= (Up <> nil) and (Up = pOuter);
end;

{ ---------- the form ---------- }

const
  NOTE_BOUNDS = 'Bounds';
  NOTE_CLIENT = 'Client';
  NOTE_INNER = 'Inner';
  PROP_LEFT = 'Left';
  PROP_TOP = 'Top';
  PROP_WIDTH = 'Width';
  PROP_HEIGHT = 'Height';
  PROP_PPI = 'PixelsPerInch';
  PROP_BORDER_STYLE = 'BorderStyle';
  PROP_BORDER_WIDTH = 'BorderWidth';
  PROP_AUTO_SCROLL = 'AutoScroll';
  DEFAULT_PPI = 96;
  EDGE_3D = 2;   { WS_EX_CLIENTEDGE, what bsSingle becomes with Ctl3D }
  EDGE_FLAT = 1; { WS_BORDER }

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
  var Source:= TFormFile.Create(pPath, nil);
  try
    if Length(Source.Objects) = 0 then
      raise EDfmReadError.CreateFmt('no object in the form file: %s', [pPath]);
    Result:= TVisualForm.Create(pPath, pClasses);
    try
      for var I:= 0 to High(Source.Objects) do
      begin
        var Row:= Source.Objects[I];
        { a second object without a parent is no part of the form }
        if (I > 0) and (Source.Parents[I] < 0) then
          raise EDfmReadError.CreateFmt('more than one form in the form file: %s', [pPath]);
        var Up:= if I = 0 then nil else Result.FObjects[Source.Parents[I]];
        { the pages of a TNotebook have no name: object TPage; the parser then gives the class as the name }
        var NoName:= Row.ClassName = '';
        Result.AddObject(Up, if NoName then '' else Row.Name, if NoName then Row.Name else Row.ClassName, Row.ObjKind).Line:= Row.StartLine;
      end;
      var Rows:= Source.Rows;
      for var I:= 0 to High(Rows) do
        if (Rows[I].Depth = 0) and InRange(Rows[I].ObjectOrdinal, 0, Result.FObjects.Count - 1) then
          Result.FObjects[Rows[I].ObjectOrdinal].SetProp(TVisualProp.FromRow(Rows, I, pPath));
      Result.Calculate;
    except
      Result.Free;
      raise;
    end;
  finally
    Source.Free;
  end;
end;

{ The name inside the form: below a frame the key of the frame and the own name; a page without a name by its number. }
function KeyFor(const pObj: TVisualObject): string;
begin
  if pObj.Parent = nil then
    Exit('');
  if pObj.ObjName = '' then
    Exit(Format('%s[%d]', [pObj.Parent.Key, pObj.Parent.Children.Count - 1]));
  Result:= pObj.ObjName;
  var Up:= pObj.Parent;
  while Up.Parent <> nil do
  begin
    if SameText(Up.Kind, KIND_INLINE) then
      Exit(Up.Key + '.' + Result);
    Up:= Up.Parent;
  end;
end;

function TVisualForm.AddObject(const pParent: TVisualObject; const pName, pClass, pKind: string): TVisualObject;
begin
  Result:= TVisualObject.Create(pName, pClass, pKind, pParent);
  Result.Index:= FObjects.Add(Result);
  Result.Path:= FPath;
  Result.Key:= KeyFor(Result);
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

function TVisualForm.RootKind: TVisualRootKind;
begin
  if Root = nil then
    Exit(rkNotKnown);
  if Root.Facts.Role = vrNonVisual then
    Exit(rkDataModule);
  { TCustomForm writes TextHeight for every form and ClientWidth or Width; TFrame has neither TextHeight nor ClientWidth }
  if Root.Has('TextHeight') or Root.Has('ClientWidth') or Root.Has('ClientHeight') then
    Exit(rkForm);
  if Root.Incomplete then
    Exit(rkNotKnown);
  if Root.Has('TabOrder') and Root.Has(PROP_WIDTH) then
    Exit(rkFrame);
  Result:= rkNotKnown;
end;

function TVisualForm.PixelsPerInch: TVisualValue;
begin
  if Root = nil then
    Exit(TVisualValue.NotKnown('the form is empty'));
  if Root.Has(PROP_PPI) then
    Exit(Root.Number(PROP_PPI));
  if Root.Incomplete then
    Exit(TVisualValue.Make(DEFAULT_PPI, voAssumed, 'the ancestor form was not read'));
  Result:= if RootKind = rkForm then TVisualValue.Make(DEFAULT_PPI, voDefault)
    else TVisualValue.Make(DEFAULT_PPI, voAssumed, 'a frame does not store ' + PROP_PPI);
end;

{ ---------- the calculation ---------- }

type
  /// The layout of one form. The passes run in the order of the objects, a parent before its children.
  TVisualCalculator = class
  private type
    TAxis = record
      Aligns: TArray<string>; { an object aligned so is stretched along the axis }
      Sides: TVisualAnchors;  { an object tied to both sides is stretched }
      MaxProp: string;
    end;
  private
    FForm: TVisualForm;
    FKind: TVisualRootKind;
    FOrigins: TArray<TVisualRect>; { of each object: the top left corner of its client area in the form; only Left, Top }
    function OwnFrame(const pObj: TVisualObject; out pEdge: Integer; out pWhy: string): Boolean;
    class function Ctl3D(const pObj: TVisualObject): Boolean; static;
    class function BorderWidth(const pObj: TVisualObject): TVisualValue; static;
    class function BevelWidth(const pObj: TVisualObject; const pSide: string): TVisualValue; static;
    class function StoredArea(const pObj: TVisualObject; out pSize: TPoint): Boolean; static;
    class function PageWithArea(const pPage: TVisualObject; out pSize: TPoint): TVisualObject; static;
    class function StoredPage(const pPage: TVisualObject; out pOrigin: TVisualOrigin): TVisualRect; static;
    class function TabsOf(const pPages: TVisualObject): TArray<TVisualObject>; static;
    function TabHeight(const pPages: TVisualObject; pAtSide: Boolean; out pWhy: string): Integer;
    function PageBounds(const pPage: TVisualObject; out pOrigin: TVisualOrigin; out pWhy: string): TVisualRect;
    function ClientOf(const pObj: TVisualObject): TVisualRect;
    function InnerOf(const pObj: TVisualObject): TVisualRect;
    class function BarsAppear(const pObj: TVisualObject; const pClient: TRect): Boolean; static;
    class function ActivePageOf(const pPages: TVisualObject): TVisualObject; static;
    function RootGrows: TVisualAnswer;
    class function Grows(const pObj: TVisualObject; const pAxis: TAxis; const pParent: TVisualAnswer; const pSize: TVisualValue): TVisualAnswer; static;
    function EditHeight(const pObj: TVisualObject): TVisualValue;
    procedure SetSize(const pObj: TVisualObject);
    procedure SetRootSize(const pObj: TVisualObject);
    procedure SetPlace(const pObj: TVisualObject);
    procedure SetShown(const pObj: TVisualObject);
    procedure SetPage(const pObj: TVisualObject);
    procedure SetTies(const pObj: TVisualObject);
    procedure AddNotes(const pObj: TVisualObject);
  public
    constructor Create(const pForm: TVisualForm);
    procedure Run;
  end;

constructor TVisualCalculator.Create(const pForm: TVisualForm);
begin
  inherited Create;
  FForm:= pForm;
end;

function MissingWhy(const pObj: TVisualObject; const pName: string): string;
begin
  if pObj.Incomplete and SameText(pObj.Kind, KIND_INHERITED) then
    Exit(pName + ' comes from the ancestor form, which was not read');
  if pObj.Incomplete then
    Exit(pName + ' comes from the file of the frame, which was not read');
  if pObj.Flag('AutoSize') = vaYes then
    Exit('the form file stores no ' + pName + ': with AutoSize the text gives it');
  Result:= 'the form file does not store ' + pName;
end;

function StoredNumber(const pObj: TVisualObject; const pName: string): TVisualValue;
begin
  Result:= pObj.Number(pName);
  if not Result.Known and not pObj.Has(pName) then
    Result.Why:= MissingWhy(pObj, pName);
end;

{ Written, else 0: for numbers every TControl / TWinControl starts with at 0. }
function NumberOrZero(const pObj: TVisualObject; const pName: string): TVisualValue;
begin
  Result:= pObj.Number(pName);
  if not Result.Known and not pObj.Has(pName) then
    Result:= TVisualValue.Make(0, voDefault);
end;

function FirstUnknown(const pValues: TArray<TVisualValue>; out pWhy: string): Boolean;
begin
  for var Value in pValues do
    if not Value.Known then
    begin
      pWhy:= Value.Why;
      Exit(True);
    end;
  Result:= False;
end;

procedure TVisualCalculator.SetRootSize(const pObj: TVisualObject);
begin
  pObj.Left:= StoredNumber(pObj, PROP_LEFT);
  pObj.Top:= StoredNumber(pObj, PROP_TOP);
  var ClientStored:= (FKind = rkForm) and (pObj.Has('ClientWidth') or pObj.Has('ClientHeight'));
  pObj.Width:= StoredNumber(pObj, if ClientStored then 'ClientWidth' else PROP_WIDTH);
  pObj.Height:= StoredNumber(pObj, if ClientStored then 'ClientHeight' else PROP_HEIGHT);
  var Why: string;
  pObj.Bounds:= if FirstUnknown([pObj.Width, pObj.Height], Why) then TVisualRect.NotKnown(Why)
    else TVisualRect.Make(Rect(0, 0, pObj.Width.Value, pObj.Height.Value));
  { TCustomForm writes the size with the frame only when it scrolls: AutoScroll or a scroll bar with a range }
  pObj.Scrolls:= (pObj.Flag(PROP_AUTO_SCROLL) = vaYes) or (FKind = rkForm) and not ClientStored and pObj.Has(PROP_WIDTH);
end;

{ A one-line edit of DevExpress takes the height of its font and a frame, and its form file has no Height then. Measured with 20 classes in 8 looks and 15 skins, in five fonts: the
  smallest frame of all is used, so that what is too close here is too close everywhere. Only the skin WXI has a larger frame, 12 pixels. }
function TVisualCalculator.EditHeight(const pObj: TVisualObject): TVisualValue;
const
  EDITS: array[0..30] of string = ('TcxTextEdit', 'TcxDBTextEdit', 'TcxMaskEdit', 'TcxDBMaskEdit', 'TcxComboBox', 'TcxDBComboBox', 'TcxSpinEdit', 'TcxDBSpinEdit', 'TcxDateEdit',
    'TcxDBDateEdit', 'TcxCalcEdit', 'TcxDBCalcEdit', 'TcxCurrencyEdit', 'TcxDBCurrencyEdit', 'TcxMRUEdit', 'TcxDBMRUEdit', 'TcxTimeEdit', 'TcxDBTimeEdit', 'TcxButtonEdit',
    'TcxDBButtonEdit', 'TcxPopupEdit', 'TcxDBPopupEdit', 'TcxHyperLinkEdit', 'TcxDBHyperLinkEdit', 'TcxLookupComboBox', 'TcxDBLookupComboBox', 'TcxExtLookupComboBox',
    'TcxDBExtLookupComboBox', 'TcxCheckComboBox', 'TcxDBCheckComboBox', 'TcxColorComboBox');
  FRAME = 8;
begin
  Result:= StoredNumber(pObj, PROP_HEIGHT);
  if Result.Known or pObj.Incomplete or pObj.Has(PROP_HEIGHT) then Exit;
  if not FForm.PixelsPerInch.Known or not MatchText(pObj.ClsName, EDITS) or SameText(pObj.Text('AutoSize'), 'False') then Exit;
  { these change the frame or the height of the line }
  for var Prop: TVisualProp in pObj.Props do
    if MatchText(Prop.Name, ['Style.BorderStyle', 'Properties.Images', 'Properties.AutoHeight']) then Exit;
  var Why: string;
  var Line: Integer:= LineHeightOf(pObj, FForm.PixelsPerInch.Value, Why);
  if Line > 0 then
    Result:= TVisualValue.Make(Line + FRAME, voAssumed, 'the form file stores no Height: ' + pObj.ClsName + ' takes the height of its font and a frame, whose size depends on the look');
end;

procedure TVisualCalculator.SetSize(const pObj: TVisualObject);
begin
  if pObj.Parent = nil then
  begin
    SetRootSize(pObj);
    Exit;
  end;
  if (pObj.Facts.Role = vrPage) and not (pObj.Has(PROP_WIDTH) and pObj.Has(PROP_HEIGHT)) then
  begin
    var Origin: TVisualOrigin;
    var Why: string;
    pObj.Bounds:= PageBounds(pObj, Origin, Why);
    if pObj.Bounds.Known then
    begin
      pObj.Left:= TVisualValue.Make(pObj.Bounds.Rect.Left, Origin, Why);
      pObj.Top:= TVisualValue.Make(pObj.Bounds.Rect.Top, Origin, Why);
      pObj.Width:= TVisualValue.Make(pObj.Bounds.Rect.Width, Origin, Why);
      pObj.Height:= TVisualValue.Make(pObj.Bounds.Rect.Height, Origin, Why);
    end
    else
    begin
      pObj.Left:= TVisualValue.NotKnown(pObj.Bounds.Why);
      pObj.Top:= pObj.Left;
      pObj.Width:= pObj.Left;
      pObj.Height:= pObj.Left;
    end;
    Exit;
  end;
  pObj.Left:= StoredNumber(pObj, PROP_LEFT);
  pObj.Top:= StoredNumber(pObj, PROP_TOP);
  pObj.Width:= StoredNumber(pObj, PROP_WIDTH);
  pObj.Height:= EditHeight(pObj);
  var Why: string;
  pObj.Bounds:= if FirstUnknown([pObj.Left, pObj.Top, pObj.Width, pObj.Height], Why) then TVisualRect.NotKnown(Why)
    else TVisualRect.Make(TRect.Create(Point(pObj.Left.Value, pObj.Top.Value), pObj.Width.Value, pObj.Height.Value));
  pObj.Scrolls:= (pObj.Facts.Role = vrScroll) or (pObj.Facts.Role = vrForm) and (pObj.Flag(PROP_AUTO_SCROLL) = vaYes);
end;

{ DesignSize, when it belongs to the size the object has here. An heir can give another size without a DesignSize of its own: the VCL
  compares the value it has read, not the area. }
class function TVisualCalculator.StoredArea(const pObj: TVisualObject; out pSize: TPoint): Boolean;
const
  SIZES: array[0..3] of string = (PROP_WIDTH, PROP_HEIGHT, 'ClientWidth', 'ClientHeight');
begin
  Result:= pObj.DesignSize(pSize) and (pSize.X > 0) and (pSize.Y > 0);
  if not Result then
    Exit;
  var Design, Size: TVisualProp;
  pObj.Find(PROP_DESIGN_SIZE, Design);
  var Sized:= if pObj.Facts.Role = vrPage then pObj.Parent else pObj; { a page has the size its page control gives it }
  for var Name in SIZES do
    if Sized.Find(Name, Size) and not SameText(Size.Path, Design.Path) then
      Exit(False);
end;

{ The page itself, else another page of the same control, that stores its area: all pages of a control have one size. nil = none does. }
class function TVisualCalculator.PageWithArea(const pPage: TVisualObject; out pSize: TPoint): TVisualObject;
begin
  if StoredArea(pPage, pSize) then
    Exit(pPage);
  for var Other in pPage.Parent.Children do
    if (Other.Facts.Role = vrPage) and StoredArea(Other, pSize) then
      Exit(Other);
  Result:= nil;
end;

{ The place of a page whose area is stored. Not known, without a reason, when none is or when the tabs stand at the left or right. }
class function TVisualCalculator.StoredPage(const pPage: TVisualObject; out pOrigin: TVisualOrigin): TVisualRect;
begin
  pOrigin:= voAssumed;
  Result:= Default(TVisualRect);
  var Pages:= pPage.Parent;
  var Tabs:= if Pages.Has('TabPosition') then Pages.Text('TabPosition') else 'tpTop';
  if not Pages.Client.Known or not MatchText(Tabs, ['tpTop', 'tpBottom']) then
    Exit;
  var Size: TPoint;
  var From:= PageWithArea(pPage, Size);
  if From = nil then
    Exit;
  var Around:= NumberOrZero(From, PROP_BORDER_WIDTH);
  Size.Offset(2 * Around.Value, 2 * Around.Value);
  var Room:= Pages.Client.Rect;
  if not Around.Known or (Size.X > Room.Width) or (Size.Y > Room.Height) then
    Exit;
  var Side: Integer:= (Room.Width - Size.X) div 2; { the edge is the same at both sides and opposite the tabs }
  var Top: Integer:= if SameText(Tabs, 'tpTop') then Max(0, Room.Height - Size.Y - Side) else Min(Side, Room.Height - Size.Y);
  pOrigin:= if From = pPage then voStored else voCalculated;
  Result:= TVisualRect.Make(TRect.Create(Point(Side, Top), Size.X, Size.Y));
end;

{ The pages whose tab is drawn. }
class function TVisualCalculator.TabsOf(const pPages: TVisualObject): TArray<TVisualObject>;
begin
  Result:= nil;
  for var Page in pPages.Children do
    if (Page.Facts.Role = vrPage) and not SameText(Page.Text('TabVisible'), 'False') then
      Result:= Result + [Page];
end;

{ The height of one tab of a TPageControl, measured on Windows 11 with and without a theme in four fonts from 8 to 24 points: the line and 5 pixels, 7 when
  the tabs stand at a side, 8 when they are buttons; a picture and 3 pixels when that is more. 0 when no tab is drawn. -1 = not known. }
function TVisualCalculator.TabHeight(const pPages: TVisualObject; pAtSide: Boolean; out pWhy: string): Integer;
const
  AT_TOP = 5;
  AT_SIDE = 7;
  AS_BUTTON = 8;
  AT_PICTURE = 3;
  PICTURE = 16; { TCustomImageList omits it }
  MOST_SEEN = 144; { form files of 120 and 144 pixels per inch store pages that fit these numbers }
begin
  pWhy:= '';
  if TabsOf(pPages) = nil then
    Exit(0);
  var Given:= NumberOrZero(pPages, 'TabHeight');
  if Given.Known and (Given.Value > 0) then
    Exit(Given.Value);
  var Line:= LineHeightOf(pPages, FForm.PixelsPerInch.Value, pWhy);
  if Line = 0 then
    Exit(-1);
  if (pWhy = '') and (FForm.PixelsPerInch.Value > MOST_SEEN) then
    pWhy:= Format('the height of the tabs was compared up to %d pixels per inch only', [MOST_SEEN]);
  if pAtSide and (pWhy = '') then
    pWhy:= 'the letters of tabs at a side are turned: their line can be 4 pixels higher or lower';
  var IsTab: Boolean:= not pPages.Has('Style') or SameText(pPages.Text('Style'), 'tsTabs');
  Result:= Line + if not IsTab then AS_BUTTON else if pAtSide then AT_SIDE else AT_TOP;
  if pPages.Text('Images') = '' then
    Exit;
  var Images:= FForm.Find(pPages.Text('Images'));
  if pAtSide or not IsTab or (Images = nil) then
  begin
    pWhy:= Format('the pictures of the tabs of %s have a size that is not known', [pPages.ObjName]);
    Exit(-1);
  end;
  Result:= Max(Result, StrToIntDef(Images.Text(PROP_HEIGHT), PICTURE) + AT_PICTURE);
end;

{ A page fills its page control but for the tabs. }
function TVisualCalculator.PageBounds(const pPage: TVisualObject; out pOrigin: TVisualOrigin; out pWhy: string): TVisualRect;  // dl:ok too-many-exit-points@0cf1 -- FORMS311: one guard for each reason why it is not known
const
  CX_SIDES: array[0..3] of string = ('ClientRectLeft', 'ClientRectTop', 'ClientRectRight', 'ClientRectBottom');
  AROUND = 4;     { the edge at the sides without tabs }
  BESIDE = 4;     { between the tabs and the page }
  BELOW_TOP = 6;  { the same for tabs at the top }
  BETWEEN_BUTTONS = 3; { between two rows of them }
begin
  pWhy:= '';
  var Pages:= pPage.Parent;
  if Pages.Has(CX_SIDES[2]) then { the cx page control stores the area of its pages; it omits a side that is 0 }
  begin
    pOrigin:= voStored;
    var Sides: array[0..3] of TVisualValue;
    var Fault: string;
    for var I:= 0 to High(CX_SIDES) do
      Sides[I]:= NumberOrZero(Pages, CX_SIDES[I]);
    if FirstUnknown([Sides[0], Sides[1], Sides[2], Sides[3]], Fault) then
      Exit(TVisualRect.NotKnown(Fault));
    Exit(TVisualRect.Make(Rect(Sides[0].Value, Sides[1].Value, Sides[2].Value, Sides[3].Value)));
  end;
  Result:= StoredPage(pPage, pOrigin);
  if Result.Known then
    Exit;
  if not Pages.Client.Known then
    Exit(TVisualRect.NotKnown(Pages.Client.Why));
  if not Pages.Facts.ClientInsetKnown then
    Exit(TVisualRect.NotKnown('the height of the tabs of ' + Pages.ClsName + ' is not known'));
  var Side:= if Pages.Has('TabPosition') then IndexText(Pages.Text('TabPosition'), ['tpTop', 'tpBottom', 'tpLeft', 'tpRight']) else 0;
  var AtSide: Boolean:= Side > 1;
  var Ppi:= FForm.PixelsPerInch;
  if not Ppi.Known then
    Exit(TVisualRect.NotKnown(Ppi.Why));
  if Pages.Facts.ClientInset.Top = 0 then { a class without tabs: TNotebook }
  begin
    pOrigin:= voCalculated;
    Exit(Pages.Client);
  end;
  var Tab:= TabHeight(Pages, AtSide, pWhy);
  if (Side < 0) or (Tab < 0) then
    Exit(TVisualRect.NotKnown(if pWhy <> '' then pWhy else 'TabPosition = ' + Pages.Text('TabPosition') + ' is not known'));
  pOrigin:= if pWhy = '' then voCalculated else voAssumed;
  var Area:= Pages.Client.Rect;
  if (Tab > 0) and (AtSide or (Pages.Flag('MultiLine') = vaYes)) then
  begin
    { a descendant can put its tabs at a side by a property of its own }
    if not SameText(Pages.ClsName, 'TPageControl') and (Length(TabsOf(Pages)) > 1) then
      Exit(TVisualRect.NotKnown(Format('the tabs of %s can stand in more than one row, which was not measured for %s', [Pages.ObjName, Pages.ClsName])));
    var Why: string;
    var Rows:= TabRowsOf(Pages, TabsOf(Pages), Ppi.Value, if AtSide then Area.Height else Area.Width, AtSide, Why);
    if Rows = 0 then
      Exit(TVisualRect.NotKnown(Why));
    if pWhy = '' then
      pWhy:= Why;
    if Why <> '' then
      pOrigin:= voAssumed;
    var Apart: Integer:= if not Pages.Has('Style') or SameText(Pages.Text('Style'), 'tsTabs') then 0 else BETWEEN_BUTTONS;
    Tab:= Rows * Tab + (Rows - 1) * Apart;
  end;
  Area.Inflate(-AROUND, -AROUND);
  case Side of
    0: Area.Top:= Tab + BELOW_TOP;
    1: Area.Bottom:= Pages.Client.Rect.Bottom - Tab - BESIDE;
    2: Area.Left:= Tab + BESIDE;
  else
    Area.Right:= Pages.Client.Rect.Right - Tab - BESIDE;
  end;
  if (Area.Width < 0) or (Area.Height < 0) then
    Exit(TVisualRect.NotKnown(Pages.ObjName + ' is smaller than its tabs'));
  Result:= TVisualRect.Make(Area);
end;

class function TVisualCalculator.Ctl3D(const pObj: TVisualObject): Boolean;
begin
  var Up:= pObj; { ParentCtl3D is True until Ctl3D is written; a form starts with True }
  while Up <> nil do
  begin
    if Up.Has('Ctl3D') then
      Exit(Up.Flag('Ctl3D') <> vaNo);
    Up:= Up.Parent;
  end;
  Result:= True;
end;

{ BorderWidth of TWinControl takes room outside the client area; TCustomPanel has one of its own that is painted inside. }
class function TVisualCalculator.BorderWidth(const pObj: TVisualObject): TVisualValue;
begin
  Result:= NumberOrZero(pObj, PROP_BORDER_WIDTH);
end;

{ The edge around the client area that is the control's own window frame. }
function TVisualCalculator.OwnFrame(const pObj: TVisualObject; out pEdge: Integer; out pWhy: string): Boolean;  // dl:ok too-many-exit-points@e773 -- REVIEWED 2026-12-26 FORM-V1: one guard for each reason why it is not known
begin
  pEdge:= 0;
  pWhy:= '';
  var Facts:= pObj.Facts;
  if Facts.Role = vrUnknown then
  begin
    pWhy:= 'the class ' + pObj.ClsName + ' is not known';
    Exit(False);
  end;
  if (Facts.Windowed = vaNo) or (Facts.Role in [vrLabel, vrDataText, vrDecoration, vrGraphic, vrGroup]) then
    Exit(True);
  if pObj.Has('BevelKind') and not SameText(pObj.Text('BevelKind'), 'bkNone') then
  begin
    pWhy:= 'BevelKind of ' + pObj.ObjName + ' takes room';
    Exit(False);
  end;
  var Style: string;
  if Facts.Role not in [vrPages, vrPage, vrForm] then
    if pObj.TextOrDefault(PROP_BORDER_STYLE, Style) then
    begin
      if SameText(Style, 'bsSingle') then
        pEdge:= if Ctl3D(pObj) then EDGE_3D else EDGE_FLAT
      else if not SameText(Style, 'bsNone') then
      begin
        pWhy:= Format('%s = %s is not known', [PROP_BORDER_STYLE, Style]);
        Exit(False);
      end;
    end
    else if Facts.Publishes(PROP_BORDER_STYLE) <> vaNo then
    begin
      pWhy:= Format('the default of %s of %s is not known', [PROP_BORDER_STYLE, pObj.ClsName]);
      Exit(False);
    end;
  if Facts.Role <> vrPanel then
  begin
    var Width:= BorderWidth(pObj);
    pWhy:= Width.Why;
    if not Width.Known then
      Exit(False);
    Inc(pEdge, Width.Value);
  end;
  Result:= True;
end;

{ A scroll bar takes room as soon as a child reaches over the edge. }
class function TVisualCalculator.BarsAppear(const pObj: TVisualObject; const pClient: TRect): Boolean;
begin
  if pObj.Has('HorzScrollBar.Range') or pObj.Has('VertScrollBar.Range') then
    Exit(True);
  for var Child in pObj.Children do
    if Child.Facts.Role <> vrNonVisual then
    begin
      var X:= Child.Number(PROP_LEFT);
      var Y:= Child.Number(PROP_TOP);
      var W:= Child.Number(PROP_WIDTH);
      var H:= Child.Number(PROP_HEIGHT);
      if X.Known and W.Known and (X.Value + W.Value > pClient.Right) then
        Exit(True);
      if Y.Known and H.Known and (Y.Value + H.Value > pClient.Bottom) then
        Exit(True);
    end;
  Result:= False;
end;

function TVisualCalculator.ClientOf(const pObj: TVisualObject): TVisualRect;  // dl:ok too-many-exit-points@a54f -- REVIEWED 2026-12-27 FORM-V8: one guard for each reason why it is not known
begin
  if not pObj.Bounds.Known then
    Exit(TVisualRect.NotKnown(pObj.Bounds.Why));
  var Stored: TPoint;
  if pObj.Parent = nil then
    case FKind of
      rkForm:
        if pObj.Has('ClientWidth') then
          Exit(pObj.Bounds)
        else if StoredArea(pObj, Stored) then
          Exit(TVisualRect.Make(Rect(0, 0, Stored.X, Stored.Y)))
        else
          Exit(TVisualRect.NotKnown('the form scrolls, so the file stores its size with the window frame, which depends on Windows'));
      rkFrame: Exit(pObj.Bounds);
      rkDataModule: Exit(TVisualRect.NotKnown('a data module has no client area'));
    else
      Exit(TVisualRect.NotKnown('the file does not say whether it is a form or a frame'));
    end;
  if pObj.Facts.Role = vrRepeater then
  begin
    var Wide:= StoredNumber(pObj, 'PanelWidth');
    var Tall:= StoredNumber(pObj, 'PanelHeight');
    var Fault: string;
    if FirstUnknown([Wide, Tall], Fault) then
      Exit(TVisualRect.NotKnown(Fault));
    Exit(TVisualRect.Make(Rect(0, 0, Wide.Value, Tall.Value)));
  end;
  var Edge: Integer;
  var Why: string;
  if not OwnFrame(pObj, Edge, Why) then { a known frame is surer: a DesignSize that differs from it is that of another size of the control }
    if StoredArea(pObj, Stored) and (Stored.X <= pObj.Width.Value) and (Stored.Y <= pObj.Height.Value) then
      Exit(TVisualRect.Make(Rect(0, 0, Stored.X, Stored.Y)))
    else
      Exit(TVisualRect.NotKnown(Why));
  var Area:= Rect(0, 0, Max(0, pObj.Width.Value - 2 * Edge), Max(0, pObj.Height.Value - 2 * Edge));
  if pObj.Scrolls and BarsAppear(pObj, Area) then
    Exit(TVisualRect.NotKnown('scroll bars take room in ' + pObj.ObjName));
  Result:= TVisualRect.Make(Area);
end;

class function TVisualCalculator.BevelWidth(const pObj: TVisualObject; const pSide: string): TVisualValue;
begin
  var Style: string;
  if not pObj.TextOrDefault(pSide, Style) then
    Exit(if pObj.Facts.Publishes(pSide) = vaNo then TVisualValue.Make(0, voDefault)
      else TVisualValue.NotKnown(Format('the default of %s of %s is not known', [pSide, pObj.ClsName])));
  if SameText(Style, 'bvNone') then
    Exit(TVisualValue.Make(0, voCalculated));
  Result:= pObj.Number('BevelWidth');
  if not Result.Known then
    Result.Why:= Format('the default of BevelWidth of %s is not known', [pObj.ClsName]);
end;

function TVisualCalculator.InnerOf(const pObj: TVisualObject): TVisualRect;
begin
  if not pObj.Client.Known then
    Exit(TVisualRect.NotKnown(pObj.Client.Why));
  if pObj.Facts.Role = vrGroup then
    Exit(TVisualRect.NotKnown('the caption line of a group box depends on its font'));
  if (pObj.Facts.Role = vrPanel) and (pObj.Facts.Publishes('BorderOuter') = vaYes) then
    Exit(TVisualRect.NotKnown('the frame of ' + pObj.ClsName + ' is not known'));
  var Edge:= 0;
  var Why: string;
  if pObj.Facts.Role = vrPanel then
  begin
    var Border:= BorderWidth(pObj);
    var Outer:= BevelWidth(pObj, 'BevelOuter');
    var Within:= BevelWidth(pObj, 'BevelInner');
    if FirstUnknown([Border, Outer, Within], Why) then
      Exit(TVisualRect.NotKnown(Why));
    Edge:= Border.Value + Outer.Value + Within.Value;
  end;
  var Pads: TArray<TVisualValue>:= [NumberOrZero(pObj, 'Padding.Left'), NumberOrZero(pObj, 'Padding.Top'),
    NumberOrZero(pObj, 'Padding.Right'), NumberOrZero(pObj, 'Padding.Bottom')];
  if FirstUnknown(Pads, Why) then
    Exit(TVisualRect.NotKnown(Why));
  var Area:= pObj.Client.Rect;
  Area.Left:= Area.Left + Edge + Pads[0].Value;
  Area.Top:= Area.Top + Edge + Pads[1].Value;
  Area.Right:= Max(Area.Left, Area.Right - Edge - Pads[2].Value);
  Area.Bottom:= Max(Area.Top, Area.Bottom - Edge - Pads[3].Value);
  Result:= TVisualRect.Make(Area);
end;

{ The place on the form and where the client area begins there. }
procedure TVisualCalculator.SetPlace(const pObj: TVisualObject);
begin
  if pObj.Parent = nil then
  begin
    pObj.OnForm:= pObj.Client;
    FOrigins[0]:= TVisualRect.Make(TRect.Empty);
    Exit;
  end;
  var Base:= FOrigins[pObj.Parent.Index];
  var Why: string;
  if not Base.Known then
  begin
    pObj.OnForm:= TVisualRect.NotKnown(Base.Why);
    FOrigins[pObj.Index]:= Base;
    Exit;
  end;
  if pObj.Bounds.Known then
  begin
    var Area:= pObj.Bounds.Rect;
    Area.Offset(Base.Rect.TopLeft);
    pObj.OnForm:= TVisualRect.Make(Area);
  end
  else
    pObj.OnForm:= TVisualRect.NotKnown(pObj.Bounds.Why);
  var Edge: Integer;
  if FirstUnknown([pObj.Left, pObj.Top], Why) or not OwnFrame(pObj, Edge, Why) then
    FOrigins[pObj.Index]:= TVisualRect.NotKnown(Why)
  else
  begin
    var Corner:= Rect(pObj.Left.Value + Edge, pObj.Top.Value + Edge, 0, 0);
    Inc(Corner.Left, Base.Rect.Left);
    Inc(Corner.Top, Base.Rect.Top);
    FOrigins[pObj.Index]:= TVisualRect.Make(Corner);
  end;
end;

procedure TVisualCalculator.SetShown(const pObj: TVisualObject);
begin
  pObj.Shown:= vsShown;
  pObj.WhyNotShown:= '';
  var Role:= pObj.Facts.Role;
  var Up:= pObj.Parent;
  if Up = nil then { Visible of a form says when it opens, not whether }
  begin
    if FKind = rkDataModule then
    begin
      pObj.Shown:= vsNoControl;
      pObj.WhyNotShown:= 'a data module has no window';
    end;
    Exit;
  end;
  if Role = vrNonVisual then
  begin
    pObj.Shown:= vsNoControl;
    pObj.WhyNotShown:= pObj.ClsName + ' is no control';
  end
  else if (Role = vrUnknown) and not pObj.Incomplete and not (pObj.Has(PROP_WIDTH) and pObj.Has(PROP_HEIGHT)) then
  begin
    pObj.Shown:= vsNoControl;
    pObj.WhyNotShown:= 'the class ' + pObj.ClsName + ' is not known and stores no size';
  end
  else if Up.Shown <> vsShown then
  begin
    pObj.Shown:= if Up.Shown in [vsReport, vsNoControl] then Up.Shown else vsInsideHidden;
    pObj.WhyNotShown:= Up.WhyNotShown;
  end
  else if Role = vrReport then
  begin
    pObj.Shown:= vsReport;
    pObj.WhyNotShown:= pObj.Key + ' belongs to a report designer';
  end
  else if pObj.Flag('Visible') = vaNo then
  begin
    pObj.Shown:= vsNotVisible;
    pObj.WhyNotShown:= pObj.Key + ' has Visible = False';
  end
  else if pObj.Flag('TabVisible') = vaNo then
  begin
    pObj.Shown:= vsPageNotVisible;
    pObj.WhyNotShown:= pObj.Key + ' has TabVisible = False';
  end;
end;

{ The page the form opens with; nil when the file does not say. }
class function TVisualCalculator.ActivePageOf(const pPages: TVisualObject): TVisualObject;
const
  BY_NAME: array[0..2] of string = ('ActivePage', 'Properties.ActivePage', 'ActiveCard');
begin
  for var Name in BY_NAME do
    if pPages.Has(Name) then
    begin
      for var Child in pPages.Children do
        if (Child.ObjName <> '') and SameText(Child.ObjName, pPages.Text(Name)) then
          Exit(Child);
      Exit(nil);
    end;
  var No:= pPages.Number('PageIndex'); { TNotebook }
  Result:= if No.Known and InRange(No.Value, 0, pPages.Children.Count - 1) then pPages.Children[No.Value] else nil;
end;

procedure TVisualCalculator.SetPage(const pObj: TVisualObject);
begin
  pObj.Page:= nil;
  pObj.OnActivePage:= vaYes;
  var Up:= pObj.Parent;
  if Up = nil then
    Exit;
  pObj.Page:= Up.Page;
  pObj.OnActivePage:= Up.OnActivePage;
  if pObj.Facts.Role <> vrPage then
    Exit;
  pObj.Page:= pObj;
  if Up.OnActivePage = vaNo then
    Exit;
  var Active:= ActivePageOf(Up);
  if Active = nil then
    pObj.OnActivePage:= vaNotKnown
  else if Active <> pObj then
    pObj.OnActivePage:= vaNo;
end;

function AnchorsOf(const pObj: TVisualObject): TVisualAnchors;
const
  NAMES: array[TVisualAnchor] of string = ('akLeft', 'akTop', 'akRight', 'akBottom');
begin
  var Written: string;
  if not pObj.TextOrDefault('Anchors', Written) then
    Exit([anLeft, anTop]);
  Result:= [];
  for var Part in Written.Split([',', '[', ']', ' ', #10, #13]) do
    for var Side:= Low(TVisualAnchor) to High(TVisualAnchor) do
      if SameText(Part, NAMES[Side]) then
        Include(Result, Side);
end;

function TVisualCalculator.RootGrows: TVisualAnswer;  // dl:ok too-many-exit-points@2123 -- REVIEWED 2026-12-26 FORM-V1: one guard for each reason why it is not known
begin
  if FKind <> rkForm then
    Exit(vaNotKnown); { a frame grows when the form it lies on lets it }
  var Form:= FForm.Root;
  if Form.Incomplete and not Form.Has(PROP_BORDER_STYLE) then
    Exit(vaNotKnown);
  if SameText(Form.Text('WindowState'), 'wsMaximized') then
    Exit(vaYes);
  var Style:= if Form.Has(PROP_BORDER_STYLE) then Form.Text(PROP_BORDER_STYLE) else 'bsSizeable';
  if MatchText(Style, ['bsSizeable', 'bsSizeToolWin']) then
    Exit(vaYes);
  if MatchText(Style, ['bsDialog', 'bsToolWindow']) then
    Exit(vaNo);
  if SameText(Style, 'bsSingle') then { no edge to pull, but a button to maximise unless it is taken away }
    Exit(if not Form.Has('BorderIcons') or ContainsText(Form.Text('BorderIcons'), 'biMaximize') then vaYes else vaNo);
  Result:= vaNotKnown; { bsNone: code places it }
end;

class function TVisualCalculator.Grows(const pObj: TVisualObject; const pAxis: TAxis; const pParent: TVisualAnswer;
  const pSize: TVisualValue): TVisualAnswer;
begin
  if pParent = vaNo then
    Exit(vaNo);
  var Limit:= pObj.Number(pAxis.MaxProp);
  if Limit.Known and pSize.Known and (Limit.Value > 0) and (Limit.Value <= pSize.Value) then
    Exit(vaNo);
  if (pObj.Parent.Facts.Role in [vrLayout, vrRepeater, vrUnknown]) and (pObj.Parent.Parent <> nil) then
    Exit(vaNotKnown);
  if (pObj.Align = '') or SameText(pObj.Align, 'alCustom') or pObj.Incomplete and SameText(pObj.Align, 'alNone') and not pObj.Has('Anchors') then
    Exit(vaNotKnown);
  var Stretched:= if SameText(pObj.Align, 'alNone') then pAxis.Sides <= pObj.Anchors else MatchText(pObj.Align, pAxis.Aligns);
  Result:= if Stretched then pParent else vaNo;
end;

procedure TVisualCalculator.SetTies(const pObj: TVisualObject);
begin
  pObj.Anchors:= AnchorsOf(pObj);
  var Written: string;
  if pObj.Facts.Role = vrPage then
    pObj.Align:= 'alClient'
  else if pObj.TextOrDefault('Align', Written) then
    pObj.Align:= Written
  else { a bar has a default of its own; without it the answer is open, as for a class nobody knows }
    pObj.Align:= if (pObj.Parent <> nil) and (pObj.Facts.Role in [vrBar, vrUnknown]) or pObj.Incomplete then ''
      else 'alNone';
  if pObj.Parent = nil then
  begin
    pObj.GrowsWide:= RootGrows;
    pObj.GrowsHigh:= pObj.GrowsWide;
    Exit;
  end;
  var Axis: TAxis;
  Axis.Aligns:= ['alTop', 'alBottom', 'alClient'];
  Axis.Sides:= [anLeft, anRight];
  Axis.MaxProp:= 'Constraints.MaxWidth';
  pObj.GrowsWide:= Grows(pObj, Axis, pObj.Parent.GrowsWide, pObj.Width);
  Axis.Aligns:= ['alLeft', 'alRight', 'alClient'];
  Axis.Sides:= [anTop, anBottom];
  Axis.MaxProp:= 'Constraints.MaxHeight';
  pObj.GrowsHigh:= Grows(pObj, Axis, pObj.Parent.GrowsHigh, pObj.Height);
end;

procedure TVisualCalculator.AddNotes(const pObj: TVisualObject);
begin
  if pObj.Shown = vsNoControl then
    Exit;
  if not pObj.Bounds.Known then
  begin
    FForm.AddNote(pObj, NOTE_BOUNDS, pObj.Bounds.Why);
    Exit; { the areas inside are not known for the same reason }
  end;
  if pObj.Children.Count = 0 then
    Exit;
  if not pObj.Client.Known then
    FForm.AddNote(pObj, NOTE_CLIENT, pObj.Client.Why)
  else if not pObj.Inner.Known then
    FForm.AddNote(pObj, NOTE_INNER, pObj.Inner.Why);
end;

procedure TVisualCalculator.Run;
begin
  FKind:= FForm.RootKind;
  SetLength(FOrigins, FForm.Objects.Count);
  for var I:= FForm.Notes.Count - 1 downto 0 do
    if MatchText(FForm.Notes[I].What, [NOTE_BOUNDS, NOTE_CLIENT, NOTE_INNER]) then
      FForm.Notes.Delete(I);
  for var Obj in FForm.Objects do
  begin
    SetSize(Obj);
    Obj.Client:= ClientOf(Obj);
    Obj.Inner:= InnerOf(Obj);
    SetPlace(Obj);
    SetShown(Obj);
    SetPage(Obj);
    SetTies(Obj);
    AddNotes(Obj);
  end;
end;

procedure TVisualForm.Calculate;
begin
  if FObjects.Count = 0 then
    Exit;
  for var Obj in FObjects do
    Obj.Facts:= if FClasses = nil then TVisualClassFacts.Opaque(Obj.ClsName, 'no class facts were given')
      else FClasses.FactsOf(Obj.ClsName, if Obj.DeclaredIn = '' then Obj.Path else Obj.DeclaredIn);
  var Calculator:= TVisualCalculator.Create(Self);
  try
    Calculator.Run;
  finally
    Calculator.Free;
  end;
end;

end.
