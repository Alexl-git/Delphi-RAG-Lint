unit DRagLint.V300.VisualRun;

{ drag-lint 2.10 -- Form Check: what the rules of the category visual share in one lint-all. The forms of the project with ancestors,
  frames and style controllers put in, the facts of their classes, a text meter, and the controls whose text, font or size the
  code sets: for those the form file does not say what the user sees. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Report.FormTree,
  DRagLint.V151.Api,
  DRagLint.V270.Support,
  DRagLint.V312.ShownByCode,
  DRagLint.Visual.Merge,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate,
  DRagLint.Visual.Text,
  DRagLint.Visual.TextPlace;

type
  /// <summary>Looks at one form.</summary>
  /// <param name="pForm">The form with its layout calculated; freed by the caller afterwards.</param>
  TVisualVisit = procedure(const pForm: TVisualForm) of object;

  /// <summary>What code does with a control: sets its text; its size; its place, parent or order; its font; shows or hides it; hands it to a
  /// routine or puts it into a list; names it in a with statement.</summary>
  TCodeChange = (ccText, ccSize, ccPlace, ccFont, ccShown, ccHanded, ccWith);

  /// <summary>Several of them.</summary>
  TCodeChanges = set of TCodeChange;

const
  /// <summary>Rule id: the Delphi of the project multiplies the controls of a form when it loads it, because TextHeight does not fit the font.</summary>
  RULE_SCALED_AT_LOAD = 'dfm-scaled-at-load';
  /// <summary>Option of that rule, and what --font-as sets: fonts that stand in for others, "Old=New", several with ';' between them. It counts for
  /// every visual rule.</summary>
  OPTION_FONT_AS = 'font_as';
  /// <summary>The same option as an environment variable, which beats the configuration: form-check hands it to the lint-all it starts.</summary>
  ENV_FONT_AS = 'DRAGLINT_FONT_AS';
  /// <summary>What makes the text, the font or the size of a control another one than in the form file.</summary>
  LOOK_CHANGES = [ccText, ccSize, ccFont, ccHanded, ccWith];

type
  /// <summary>The forms of one project for the visual rules.</summary>
  /// <remarks>Reads the form files and units once, in Create. Not thread-safe.</remarks>
  TVisualRun = class
  strict private
    type
      { What the TcxDefaultEditStyleController of the program does: there is none or it has no font; it gives FDefaultFont; it cannot be said. }
      TDefaultStyle = (dsNoFont, dsFont, dsNotKnown);
      { One write of a property in code: `Form2.Label1.Caption:= ..` gives Name = label1, Before = form2. }
      TCodeWrite = record
        Place: TShownWrite;
        Before: string;
        What: TCodeChange;
      end;
    var
      FProject: TV151ProjectCtx;
      FTree: TFormTree;
      FClasses: IVisualClasses;
      FMerge: TVisualMerge;
      FMeter: TVisualTextMeter;
      FIndex: TIndexReader;
      FWrites: TObjectDictionary<string, TList<TCodeWrite>>;
      FFormNames: TDictionary<string, Boolean>;
      FShown: TShownByCode;
      FDefaultStyle: TDefaultStyle;
      FDefaultFont: TArray<TVisualProp>;
      { by the path of the form file; nil = cannot be read; not assigned when every ForEach reads again }
      FKept: TObjectDictionary<string, TVisualForm>;
      FCompiler: Integer;
      FStandIns: TArray<TVisualChange>;
      FVisit: TVisualVisit; { while ForEachLoaded runs }
    function CompilerOfProject: Integer;
    procedure VisitLoaded(const pForm: TVisualForm);
    function GetLoading: TArray<TVisualChange>;
    function ReadForm(const pPath: string): TVisualForm;
    procedure ReadDefaultStyle;
    function IsCreated(const pClass: string): Boolean;
    procedure GiveDefaultStyle(const pForm: TVisualForm);
    procedure LoadWrites;
    procedure AddWrite(const pPlace: TShownWrite; const pReceiver: string);
    procedure FindCaptionsThatStay(const pForm: TVisualForm);
    function HandedOn(const pUnit, pName: string): TCodeChanges;
    function IsAbout(const pWrite: TCodeWrite; const pForm: TVisualForm; const pUnits: TArray<string>): Boolean;
    function WrittenFor(const pForm: TVisualForm; const pUnits: TArray<string>; const pObj: TVisualObject): TCodeChanges;
  public
    /// <summary>Reads the project.</summary>
    /// <param name="pCtx">The project; Store must be a SQLite index.</param>
    /// <param name="pKnowsStandard">Without a library index the controls that come with Delphi are known all the same, by their names.</param>
    /// <exception cref="EVisualClassTable">rules\visual-classes.json is missing or damaged.</exception>
    constructor Create(const pCtx: TV151ProjectCtx; pKnowsStandard: Boolean = False);
    /// <summary>Frees the forms.</summary>
    destructor Destroy; override;
    /// <summary>Calls pVisit for every form, frame and data module that could be read, in the order of the files. A form file that
    /// cannot be read is left out: Tree.Gaps names it, and the forms of which a part is missing.</summary>
    /// <param name="pVisit">Gets the form with its layout calculated. It is freed afterwards, or after KeepForms given to the next
    /// ForEach: a rule that changes a form must put it back.</param>
    procedure ForEach(const pVisit: TVisualVisit);
    /// <summary>As ForEach, but pVisit sees each form as the user does: after Loading. For a rule about places and sizes; one that repairs the file
    /// needs the numbers of the file and takes ForEach.</summary>
    /// <param name="pVisit">See ForEach. The form has the values of its files again afterwards.</param>
    procedure ForEachLoaded(const pVisit: TVisualVisit);
    /// <summary>Lets installed fonts stand in for others.</summary>
    /// <param name="pText">"Old=New", several with ';' between them; '' = none.</param>
    /// <returns>'' or what is wrong with the text.</returns>
    function UseFontsAs(const pText: string): string;
    /// <summary>Reads the text of --font-as.</summary>
    /// <param name="pText">'Old=New', more than one with a semicolon between them.</param>
    /// <param name="pChanges">The changes.</param>
    /// <returns>'' or what is wrong with it.</returns>
    class function ReadFontsAs(const pText: string; out pChanges: TArray<TVisualChange>): string; static;
    /// <summary>From now on ForEach keeps the forms for the next one, for several rules in one lint-all. Costs memory.</summary>
    procedure KeepForms;
    /// <summary>Is a finding about this object to be made in this form? One of an ancestor form or a frame is made there.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <returns>True for an object the form file declares, and for an inherited one whose text, font or size it changes.</returns>
    class function BelongsTo(const pForm: TVisualForm; const pObj: TVisualObject): Boolean; static;
    /// <summary>Can code change the text, font or size of the control before the user sees it?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <returns>True for a write of such a property (index), and when its form's unit or that of an ancestor or frame names it
    /// in a with statement or hands it to a routine (source text).</returns>
    function ChangedInCode(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    /// <summary>What code does with the control, for a check that only some of it concerns.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <param name="pWanted">What the caller asks for.</param>
    /// <returns>The part of pWanted that was found. Where: see ChangedInCode.</returns>
    function ChangesInCode(const pForm: TVisualForm; const pObj: TVisualObject; pWanted: TCodeChanges): TCodeChanges;
    /// <summary>The statements that change a control.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <param name="pWanted">What the caller asks for; ccHanded and ccWith are no statements of the index.</param>
    /// <returns>The places, in the order of the files.</returns>
    function WritesOf(const pForm: TVisualForm; const pObj: TVisualObject; pWanted: TCodeChanges): TArray<TShownWrite>;
    /// <summary>The texts code gives a control.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">The control.</param>
    /// <param name="pTexts">What could be read, in the order of the source.</param>
    /// <returns>True when that is every place that sets the text.</returns>
    function TextsInCode(const pForm: TVisualForm; const pObj: TVisualObject; out pTexts: TArray<TShownText>): Boolean;
    /// <summary>Is the text of a memo the one of the form file for as long as the form is open?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">The memo.</param>
    /// <returns>False when a unit names its lines or its text, hands it on, or reaches controls by number or name.</returns>
    function LinesStay(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    /// <summary>Does something while a control has another caption, one the user sees.</summary>
    /// <param name="pObj">The control; it has its own caption again afterwards.</param>
    /// <param name="pText">The caption.</param>
    /// <param name="pDo">What is done.</param>
    class procedure WithCaption(const pObj: TVisualObject; const pText: string; const pDo: TProc); static;
    /// <summary>Does something while the font of a control has another height.</summary>
    /// <param name="pObj">The control; it has its own font again afterwards.</param>
    /// <param name="pHeight">Font.Height as a form file writes it.</param>
    /// <param name="pDo">What is done.</param>
    class procedure WithFontHeight(const pObj: TVisualObject; pHeight: Integer; const pDo: TProc); static;
    /// <summary>Are two controls of one parent, both visible in the form file, seen at the same time?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pA">The first control.</param>
    /// <param name="pB">The second one.</param>
    /// <returns>stTogether when no code shows or hides them.</returns>
    function SeenTogether(const pForm: TVisualForm; const pA, pB: TVisualObject): TSeenTogether;
    /// <summary>Does the user never see the control, because one with a window of its own lies wholly on it?</summary>
    /// <param name="pForm">The form with its layout calculated.</param>
    /// <param name="pObj">A control without a window.</param>
    /// <returns>False also when code moves, shows or hides one of the two.</returns>
    function IsCovered(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    /// <summary>The first of the changes in words.</summary>
    /// <param name="pChanges">From ChangesInCode.</param>
    /// <returns>A sentence without a full stop, 'code sets its text' for example; '' for an empty set.</returns>
    class function InWords(pChanges: TCodeChanges): string; static;
    /// <summary>The place of the text of a control, when everything it depends on is known.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <param name="pGuess">See PlaceText.</param>
    /// <returns>Known = False with the reason also for: a font that is only assumed, a font or value of an ancestor that was not
    /// found, a DevExpress control that takes its font from a TcxDefaultEditStyleController when the program does not create that at its start,
    /// has several with different fonts or was not saved at 96 pixels per inch, AutoSize whose default is not known,
    /// a class that was not drawn and measured: a descendant of a measured class can draw in its own way.</returns>
    function PlaceOf(const pForm: TVisualForm; const pObj: TVisualObject; pGuess: Boolean = False): TVisualTextPlace;
    /// <summary>CompilerVersion of the Delphi of the project: that of the run (--target-compiler, the lint configuration), else the one the index was
    /// built for, else the newest one.</summary>
    property Compiler: Integer read FCompiler write FCompiler;
    /// <summary>What turns the values of the files into what the user sees: the fonts that stand in for others, and what the Delphi of the project does
    /// when it loads a form. Empty for most projects. SimulateChange takes it as pAlways.</summary>
    property Loading: TArray<TVisualChange> read GetLoading;
    /// <summary>The project the run was made for.</summary>
    property Project: TV151ProjectCtx read FProject;
    /// <summary>Measures texts.</summary>
    property Meter: TVisualTextMeter read FMeter;
    /// <summary>The index of the project; owned by this object.</summary>
    property Index: TIndexReader read FIndex;
    /// <summary>The form files, their ancestors and heirs. Owned by the run.</summary>
    property Tree: TFormTree read FTree;
    /// <summary>What the classes of the project are.</summary>
    property Classes: IVisualClasses read FClasses;
  end;

  /// <summary>Keeps a TVisualRun alive.</summary>
  /// <remarks>The run is freed with the last reference.</remarks>
  IVisualRunHold = interface
    ['{6E0B6C1D-0C0E-4C0B-9B0E-6A6A3F6B2D51}']
    /// <summary>The run.</summary>
    /// <returns>Never nil; owned by the hold.</returns>
    function Run: TVisualRun;
  end;

  /// <summary>One reading of the form files for all visual rules of a lint-all.</summary>
  /// <remarks>Between Open and Close every Take of the same thread gives the same run, made by the first Take: a lint-all without a
  /// visual rule reads no form. Outside, every Take makes a run of its own. State per thread.</remarks>
  TVisualSharing = class
  public
    /// <summary>Starts to share. The caller must call Close in a finally block.</summary>
    class procedure Open; static;
    /// <summary>Ends sharing and frees the shared run unless a hold still refers to it.</summary>
    class procedure Close; static;
    /// <summary>The run for a rule.</summary>
    /// <param name="pCtx">The project; while sharing, it must be the project of the first Take.</param>
    /// <returns>The hold; keep it as long as the run is used.</returns>
    /// <exception cref="EVisualClassTable">rules\visual-classes.json is missing or damaged.</exception>
    class function Take(const pCtx: TV151ProjectCtx): IVisualRunHold; static;
  end;

implementation

uses
  System.RegularExpressions,
  DRagLint.Core.NameRegEx,
  System.StrUtils,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.Lint.TargetCompiler,  // dl:unit DRagLint.Lint.TargetCompiler accepted -- default_target_compiler belongs to the interface of that unit
  DRagLint.Report.FormSource,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.LoadScale;

const
  FORM_EXTENSION = '.dfm';
  UNIT_EXTENSION = '.pas';
  DEFAULT_STYLE_CLASS = 'TcxDefaultEditStyleController';
  STYLE_CONTROLLER = 'Style.StyleController';
  STYLE_FONT = 'Style.Font.';
  PIXELS_PER_INCH = 'PixelsPerInch';
  DEFAULT_PIXELS = '96';
  SELF_NAME = 'Self';
  GAP = '   ';
  { a time of day, a binding in braces, a line of signs }
  WRITTEN_LATER = '\d:\d\d|\{.+\}|^[^\w]*$|^_+$';
  { the classes whose text was compared with the drawn control; TDBCheckBox and TDBRadioGroup leave the drawing to the same ancestor as TCheckBox and TRadioGroup }
  MEASURED: array[0..17] of string = ('TLabel', 'TStaticText', 'TButton', 'TBitBtn', 'TSpeedButton', 'TCheckBox', 'TRadioButton', 'TGroupBox', 'TRadioGroup',
    'TRzGroupBox', 'TRzRadioGroup', 'TRzDBRadioGroup',
    'TDBCheckBox', 'TDBRadioGroup', 'TcxLabel', 'TcxButton', 'TcxCheckBox', 'TcxGroupBox');
  { what decides the text, its font and its room }
  DECIDING: array[0..16] of string = ('Caption', 'Width', 'Height', 'Align', 'AutoSize', 'WordWrap', 'Alignment', 'Layout', 'ParentFont',
    'Font.', 'Style.', 'Properties.', 'ShowAccelChar', 'GroupStyle', 'ShowCheckBox', 'CaptionFont.', 'TitleCaptions.');
  SQL_WRITES = 'SELECT f.path, COALESCE(r.receiver_text, ''''), LOWER(r.name_text), r.start_line, COALESCE(s.impl_start_line, 0) FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
    'WHERE COALESCE(r.receiver_text, '''') <> '''' AND ' +
    '(((r.kind = ''write'' OR r.access_mode = ''write'') AND LOWER(r.name_text) IN (''caption'', ''text'', ''width'', ''height'', ''boundsrect'', ' +
    '''align'', ''autosize'', ''wordwrap'', ''font'', ''style'', ''parentfont'', ''name'', ''size'', ''action'', ''properties'', ''stylecontroller'', ' +
    '''defaultrowheight'', ''rowheights'', ''visible'', ''left'', ''top'', ''parent'', ''anchors'', ''groupstyle'', ''showcheckbox'')) ' +
    'OR LOWER(r.name_text) IN (''setbounds'', ''settextbuf'', ''assign'', ''show'', ''hide'', ''bringtofront'', ''sendtoback'')) ORDER BY f.path, r.start_line';
  { what a write of a property or a call of a method changes; every other name of SQL_WRITES is about the font }
  TEXT_NAMES: array[0..3] of string = ('caption', 'text', 'action', 'settextbuf');
  SIZE_NAMES: array[0..10] of string = ('defaultrowheight', 'rowheights', 'width', 'height', 'boundsrect', 'align', 'autosize', 'wordwrap', 'setbounds', 'groupstyle', 'showcheckbox');
  PLACE_NAMES: array[0..5] of string = ('left', 'top', 'parent', 'anchors', 'bringtofront', 'sendtoback');
  SHOWN_NAMES: array[0..2] of string = ('visible', 'show', 'hide');
  FONT_PART = 'font';
  WORDS: array[TCodeChange] of string = ('code sets its text', 'code sets its size', 'code sets its place', 'code sets its font', 'code shows or hides it',
    'code hands it to a routine or puts it into a list', 'code names it in a with statement');

constructor TVisualRun.Create(const pCtx: TV151ProjectCtx; pKnowsStandard: Boolean);
begin
  inherited Create;
  FProject:= pCtx;
  var Table:= TVisualClassTable.Create;
  try
    Table.LoadFromFile(TVisualClassTable.DefaultPath);
  except
    Table.Free;
    raise;
  end;
  FClasses:= TVisualClassFactsReader.Create(pCtx.Store, pCtx.LibStore, Table, pKnowsStandard and (pCtx.LibStore = nil));
  FMeter:= TVisualTextMeter.Create;
  FIndex:= TIndexReader.Create(pCtx.Store);
  FShown:= TShownByCode.Create(FIndex);
  FWrites:= TObjectDictionary<string, TList<TCodeWrite>>.Create([doOwnsValues]);
  FFormNames:= TDictionary<string, Boolean>.Create;
  var Files:= TList<string>.Create;
  try
    for var Path in pCtx.FilePaths do
    begin
      if not SameText(ExtractFileExt(Path), UNIT_EXTENSION) then
        Continue;
      Files.Add(Path);
      if FileExists(ChangeFileExt(Path, FORM_EXTENSION)) then
        Files.Add(ChangeFileExt(Path, FORM_EXTENSION));
    end;
    FTree:= TFormTree.Create(Files.ToArray);
  finally
    Files.Free;
  end;
  FMerge:= TVisualMerge.Create(FTree, FClasses);
  for var Form in FTree.Forms do
    if Length(Form.Objects) > 0 then
      FFormNames.AddOrSetValue(LowerCase(Form.Objects[0].Name), True);
  ReadDefaultStyle;
  LoadWrites;
  FCompiler:= CompilerOfProject;
  var Given:= GetEnvironmentVariable(ENV_FONT_AS);
  UseFontsAs(if Given <> '' then Given else pCtx.Cfg.RuleParam(RULE_SCALED_AT_LOAD, OPTION_FONT_AS, ''));
end;

{ A run that names no compiler has the number of the newest one: then the index says for which it was built. }
function TVisualRun.CompilerOfProject: Integer;
const
  BUILD_OPTIONS = 'index_build_options'; { 'ext=.dpr;target=5;..', as given to --target-compiler, written by the index run }
  TARGET = 'target=';
begin
  Result:= ActiveTargetCompiler;
  if (Result <> DEFAULT_TARGET_COMPILER) or (FProject.Store = nil) then
    Exit;
  for var Part in FProject.Store.GetMetaValue(BUILD_OPTIONS).Split([';']) do
    if Part.StartsWith(TARGET) then
    begin
      var Version: Integer;
      var Why: string;
      if ParseCompilerToken(Part.Substring(TARGET.Length), Version, Why) then
        Exit(Version);
    end;
end;

function TVisualRun.UseFontsAs(const pText: string): string;
begin
  Result:= ReadFontsAs(pText, FStandIns);
end;

class function TVisualRun.ReadFontsAs(const pText: string; out pChanges: TArray<TVisualChange>): string;
begin
  Result:= '';
  pChanges:= nil;
  for var Pair in pText.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Sides:= Pair.Split(['=']);
    if (Length(Sides) <> 2) or (Sides[0].Trim = '') or (Sides[1].Trim = '') then
      Exit(Format('a font that stands in is written "Old=New": %s', [Pair]));
    pChanges:= pChanges + [TVisualChange.FontAs(Sides[0].Trim, Sides[1].Trim)];
  end;
end;

function TVisualRun.GetLoading: TArray<TVisualChange>;
begin
  Result:= FStandIns;
  if LoadBehaviourOf(FCompiler) = lbScales then
    Result:= Result + [TVisualChange.Load(FCompiler)];
end;

procedure TVisualRun.VisitLoaded(const pForm: TVisualForm);
begin
  WhileChanged(pForm, Loading,
    procedure
    begin
      FVisit(pForm);
    end);
end;

procedure TVisualRun.ForEachLoaded(const pVisit: TVisualVisit);
begin
  if Loading = nil then
  begin
    ForEach(pVisit);
    Exit;
  end;
  FVisit:= pVisit;
  try
    ForEach(VisitLoaded);
  finally
    FVisit:= nil;
  end;
end;

{ One font for the whole program: every controller stores the same one, completely, and the form of one is made when the program starts. }
procedure TVisualRun.ReadDefaultStyle;
const
  TEXT_STYLE = 'Style.TextStyle';
begin
  var Fonts:= '';
  var Created:= False;
  for var Form in FTree.Forms do
    for var I:= 1 to High(Form.Objects) do
    begin
      if not SameText(Form.Objects[I].ClassName, DEFAULT_STYLE_CLASS) then
        Continue;
      var Font: TArray<TVisualProp>:= nil;
      for var J:= 0 to High(Form.Rows) do
        if (Form.Rows[J].ObjectOrdinal = I) and (Form.Rows[J].Depth = 0) and StartsText(STYLE_FONT, Form.Rows[J].Name) then
          Font:= Font + [TVisualProp.FromRow(Form.Rows, J, Form.Path)];
      if (Font = nil) and (Form.Value(I, TEXT_STYLE) = '') then
        Continue;
      var Pixels:= Form.Value(0, PIXELS_PER_INCH);
      var Same:= string.Join('|', [Form.Value(I, STYLE_FONT + 'Name'), Form.Value(I, STYLE_FONT + 'Height'), Form.Value(I, STYLE_FONT + 'Style')]);
      FDefaultStyle:= dsNotKnown;
      var Whole: Boolean:= (Form.Value(I, STYLE_FONT + 'Name') <> '') and (Form.Value(I, STYLE_FONT + 'Height') <> '') and (Form.Value(I, TEXT_STYLE) = '');
      var Differs: Boolean:= (Fonts <> '') and (Fonts <> Same);
      if not Whole or Differs or not MatchStr(Pixels, ['', DEFAULT_PIXELS]) then
        Exit;
      Fonts:= Same;
      FDefaultFont:= Font;
      Created:= Created or IsCreated(Form.Objects[0].ClassName);
    end;
  if Created then
    FDefaultStyle:= dsFont;
end;

{ `Application.CreateForm(TStyles, Styles)` in a program file. }
function TVisualRun.IsCreated(const pClass: string): Boolean;
const
  CREATE_FORM = 'CreateForm(';
  SQL_PROGRAMS = 'SELECT path FROM files WHERE LOWER(path) LIKE ''%.dpr''';
begin
  Result:= False;
  if not FIndex.Ready then
    Exit;
  var Query:= FIndex.Open(SQL_PROGRAMS, []);
  try
    while not Query.Eof do
    begin
      var Source:= FIndex.TextOf(Query.Fields[0].AsString);
      for var Place in Source.Places(pClass) do
        if not Place.InText and EndsText(CREATE_FORM, Source.CodeOf(Place.Line, Place.Line).Substring(0, Place.Col - 1).Replace(' ', '')) then
          Exit(True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

procedure TVisualRun.GiveDefaultStyle(const pForm: TVisualForm);
begin
  if (FDefaultStyle <> dsFont) or not pForm.PixelsPerInch.Known or (pForm.PixelsPerInch.Value <> DEFAULT_PIXELS.ToInteger) then
    Exit;
  var Controller: TVisualObject:= nil;
  for var Obj in pForm.Objects do
    if Obj.Facts.Publishes(STYLE_CONTROLLER) = vaYes then
    begin
      if Controller = nil then
      begin
        Controller:= pForm.AddOther(DEFAULT_STYLE_CLASS, DEFAULT_STYLE_CLASS);
        Controller.Key:= DEFAULT_STYLE_CLASS;
        Controller.Path:= FDefaultFont[0].Path;
        Controller.Line:= FDefaultFont[0].Line;
        for var Prop in FDefaultFont do
          Controller.SetProp(Prop);
      end;
      Obj.DefaultController:= Controller;
    end;
end;

destructor TVisualRun.Destroy;
begin
  FKept.Free; { before the tree the forms are made from }
  FMerge.Free;
  FTree.Free;
  FFormNames.Free;
  FWrites.Free;
  FShown.Free;
  FIndex.Free;
  FMeter.Free;
  inherited;
end;

procedure TVisualRun.LoadWrites;
begin
  if not FIndex.Ready then
    Exit;
  var Query:= FIndex.Open(SQL_WRITES, []);
  try
    while not Query.Eof do
    begin
      var Place:= Default(TShownWrite);
      Place.FilePath:= Query.Fields[0].AsString;
      Place.Name:= Query.Fields[2].AsString;
      Place.Line:= Query.Fields[3].AsInteger;
      Place.RoutineLine:= Query.Fields[4].AsInteger;
      AddWrite(Place, Query.Fields[1].AsString);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ `Label1.Font.Height:= 12` is about the font, `Memo1.Lines.Assign(..)` about the text. }
function ChangeOf(const pReceiver, pName: string): TCodeChange;
begin
  if EndsText('.' + FONT_PART, pReceiver) then
    Result:= ccFont
  else if MatchStr(pName, TEXT_NAMES) or (pName = 'assign') and pReceiver.Contains('.') then
    Result:= ccText
  else if MatchStr(pName, SIZE_NAMES) then
    Result:= ccSize
  else if MatchStr(pName, PLACE_NAMES) then
    Result:= ccPlace
  else if MatchStr(pName, SHOWN_NAMES) then
    Result:= ccShown
  else
    Result:= ccFont;
end;

{ Every part of the receiver counts: the label of `Form2.Label1.Font` is its second one. }
procedure TVisualRun.AddWrite(const pPlace: TShownWrite; const pReceiver: string);
begin
  var What:= ChangeOf(pReceiver, pPlace.Name);
  var Before:= '';
  for var Part in pReceiver.Split(['.']) do
  begin
    var Name:= LowerCase(Part.Trim);
    if Name = LowerCase(SELF_NAME) then
      Continue;
    var Writes: TList<TCodeWrite>;
    if not FWrites.TryGetValue(Name, Writes) then
    begin
      Writes:= TList<TCodeWrite>.Create;
      FWrites.Add(Name, Writes);
    end;
    var Write: TCodeWrite;
    Write.Place:= pPlace;
    Write.Before:= Before;
    Write.What:= What;
    Writes.Add(Write);
    Before:= Name;
  end;
end;

procedure TVisualRun.KeepForms;
begin
  if FKept = nil then
    FKept:= TObjectDictionary<string, TVisualForm>.Create([doOwnsValues]);
end;

{ nil for a form that cannot be read. }
function TVisualRun.ReadForm(const pPath: string): TVisualForm;
begin
  if (FKept <> nil) and FKept.TryGetValue(pPath, Result) then
    Exit;
  try
    Result:= FMerge.Read(pPath);
    GiveDefaultStyle(Result);
    FindCaptionsThatStay(Result);
  except
    on EDfmReadError do  // a template or a damaged file: nothing is known about this form, the others are checked
      Result:= nil;
  end;
  if FKept <> nil then
    FKept.Add(pPath, Result);
end;

procedure TVisualRun.ForEach(const pVisit: TVisualVisit);
begin
  for var Source in FTree.Forms do
  begin
    if Length(Source.Objects) = 0 then
      Continue;
    var Form:= ReadForm(Source.Path);
    if Form = nil then
      Continue;
    try
      pVisit(Form);
    finally
      if FKept = nil then
        Form.Free;
    end;
  end;
end;
function Decides(const pName: string): Boolean;
begin
  Result:= False;
  for var Word in DECIDING do
    if SameText(pName, Word) or (Word.EndsWith('.') and StartsText(Word, pName)) then
      Exit(True);
end;

{ After the merge an inherited object looks like one of the form itself; its values still know the file they are written in. }
class function TVisualRun.BelongsTo(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  if not SameText(pObj.Path, pForm.Path) then
    Exit(False);
  var Inherits:= False;
  for var Prop in pObj.Props do
    if not SameText(Prop.Path, pForm.Path) then
      Inherits:= True
    else if Decides(Prop.Name) then
      Exit(True);
  Result:= not Inherits;
end;

{ The units beside every form file that gives the object a value, and beside the form itself. }
function UnitsOf(const pObj: TVisualObject; const pForm: TVisualForm): TArray<string>;
begin
  Result:= [ChangeFileExt(pForm.Path, UNIT_EXTENSION)];
  for var Prop in pObj.Props do
  begin
    var Beside:= ChangeFileExt(Prop.Path, UNIT_EXTENSION);
    if not MatchText(Beside, Result) then
      Result:= Result + [Beside];
  end;
end;

{ Behind the name of another form of the project the name is never this control: `Form2.Label1`. In another unit it needs a name before it. }
function TVisualRun.IsAbout(const pWrite: TCodeWrite; const pForm: TVisualForm; const pUnits: TArray<string>): Boolean;
begin
  var IsHere: Boolean:= MatchText(pWrite.Place.FilePath, pUnits);
  if pWrite.Before = '' then
    Exit(IsHere);
  { a frame on this form can have the name of a form file }
  Result:= SameText(pWrite.Before, pForm.Root.ObjName) or not FFormNames.ContainsKey(pWrite.Before) or IsHere and (pForm.Find(pWrite.Before) <> nil);
end;

function TVisualRun.WrittenFor(const pForm: TVisualForm; const pUnits: TArray<string>; const pObj: TVisualObject): TCodeChanges;
begin
  Result:= [];
  var Writes: TList<TCodeWrite>;
  if not FWrites.TryGetValue(LowerCase(pObj.ObjName), Writes) then
    Exit;
  for var Write in Writes do
    if IsAbout(Write, pForm, pUnits) then
      Include(Result, Write.What);
end;

function TVisualRun.WritesOf(const pForm: TVisualForm; const pObj: TVisualObject; pWanted: TCodeChanges): TArray<TShownWrite>;
begin
  Result:= nil;
  var Writes: TList<TCodeWrite>;
  if (pObj.ObjName = '') or not FWrites.TryGetValue(LowerCase(pObj.ObjName), Writes) then
    Exit;
  var Units:= UnitsOf(pObj, pForm);
  for var Write in Writes do
    if (Write.What in pWanted) and IsAbout(Write, pForm, Units) then
    begin
      var Place:= Write.Place;
      Place.IsUncertain:= (Write.Before <> '') and not SameText(Write.Before, pForm.Root.ObjName) and (pForm.Find(Write.Before) = nil);
      Result:= Result + [Place];
    end;
end;

function TVisualRun.TextsInCode(const pForm: TVisualForm; const pObj: TVisualObject; out pTexts: TArray<TShownText>): Boolean;
begin
  pTexts:= nil;
  Result:= True;
  for var Write in WritesOf(pForm, pObj, [ccText]) do
  begin
    var Text: TShownText;
    if not Write.IsUncertain and FShown.TextOf(pObj.ObjName, Write, Text) then
      pTexts:= pTexts + [Text]
    else
      Result:= False;
  end;
end;

function TVisualRun.LinesStay(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= pObj.ObjName <> '';
  for var CodeUnit in UnitsOf(pObj, pForm) do
    Result:= Result and not FShown.Reaches(CodeUnit, pObj.ObjName, pObj.ClsName) and not FShown.IsUsed(CodeUnit, pObj.ObjName) and not FShown.ChangesLines(CodeUnit, pObj.ObjName);
end;

{ Does something while the control has another value of one property. }
procedure WithValue(const pObj: TVisualObject; const pName, pText: string; const pDo: TProc);
begin
  var Own: TVisualProp;
  var HasOwn:= pObj.Find(pName, Own);
  var Given:= if HasOwn then Own else Default(TVisualProp);
  Given.Name:= pName;
  Given.Text:= pText;
  pObj.SetProp(Given);
  try
    pDo();
  finally
    if HasOwn then
      pObj.SetProp(Own)
    else
      pObj.RemoveProp(pName);
  end;
end;

class procedure TVisualRun.WithCaption(const pObj: TVisualObject; const pText: string; const pDo: TProc);
begin
  var Stays:= pObj.CaptionStays;
  pObj.CaptionStays:= True;
  try
    WithValue(pObj, 'Caption', pText, pDo);
  finally
    pObj.CaptionStays:= Stays;
  end;
end;

{ Font.Height counts before Font.Size when both are there. }
class procedure TVisualRun.WithFontHeight(const pObj: TVisualObject; pHeight: Integer; const pDo: TProc);
begin
  WithValue(pObj, 'Font.Height', pHeight.ToString, pDo);
end;

function TVisualRun.SeenTogether(const pForm: TVisualForm; const pA, pB: TVisualObject): TSeenTogether;
begin
  Result:= FShown.Compare(pA.ObjName, pB.ObjName, WritesOf(pForm, pA, [ccShown]), WritesOf(pForm, pB, [ccShown]));
end;

{ `Label24` with the caption Label24, and no code knows it: that is what the user sees. }
procedure TVisualRun.FindCaptionsThatStay(const pForm: TVisualForm);
begin
  var Later:= TRegEx.Create(WRITTEN_LATER);
  for var Obj in pForm.Objects do
  begin
    if (Obj.Facts.Role not in [vrLabel, vrStaticText]) or (Obj.ObjName = '') or not IsPlaceholderCaption(Obj.Text('Caption'), Obj.ObjName, Obj.ClsName) or
      Obj.Text('Caption').Trim.Contains(GAP) or { a hole between words is made for another control }
      Later.IsMatch(Obj.Text('Caption')) then
      Continue;
    var IsTouched: Boolean:= WritesOf(pForm, Obj, [ccText]) <> nil;
    for var CodeUnit in UnitsOf(Obj, pForm) do
      IsTouched:= IsTouched or FShown.Reaches(CodeUnit, Obj.ObjName, Obj.ClsName) or FShown.IsUsed(CodeUnit, Obj.ObjName);
    Obj.CaptionStays:= not IsTouched;
  end;
end;

{ Is the name behind pBefore one in a list in brackets? A declaration `Label1, Label2: TLabel;` has no bracket, a comparison hands nothing on. }
function IsArgument(const pBefore: string): Boolean;
begin
  Result:= pBefore.Contains('(') or pBefore.Contains('[');
  if pBefore.EndsWith('=') or pBefore.EndsWith('<>') then
    Result:= False;
end;

{ `with Label1 do`, `Translate(Label1)`, `[Label1, Label2]`: what happens to the control there is not followed. }
function TVisualRun.HandedOn(const pUnit, pName: string): TCodeChanges;
begin
  Result:= [];
  var Source:= FIndex.TextOf(pUnit);
  for var Place in Source.Places(pName) do
  begin
    if Place.InText then
      Continue;
    var Line:= Source.CodeOf(Place.Line, Place.Line);
    var Before:= Line.Substring(0, Place.Col - 1).TrimRight;
    var After:= (Line.Substring(Place.Col - 1 + pName.Length) + ' ' + Source.CodeOf(Place.Line + 1, Place.Line + 1)).TrimLeft;
    if After.StartsWith('.') or After.StartsWith(':') then
      Continue;
    if EndsText('with', Before) or StartsText('do', After) then
    begin
      if FShown.WithChangesLook(pUnit, Place.Line) then
        Include(Result, ccWith);
    end
    else if After.StartsWith(']') or (After.StartsWith(')') or After.StartsWith(',')) and IsArgument(Before) then
      Include(Result, ccHanded);
  end;
end;

function TVisualRun.ChangesInCode(const pForm: TVisualForm; const pObj: TVisualObject; pWanted: TCodeChanges): TCodeChanges;
begin
  if pObj.ObjName = '' then
    Exit([]);
  var Units:= UnitsOf(pObj, pForm);
  Result:= WrittenFor(pForm, Units, pObj) * pWanted;
  if pWanted * [ccHanded, ccWith] <> [] then
    for var CodeUnit in Units do
      Result:= Result + HandedOn(CodeUnit, pObj.ObjName) * pWanted;
end;

function TVisualRun.IsCovered(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
const
  MOVES = [ccSize, ccPlace, ccShown, ccHanded, ccWith];
begin
  Result:= False;
  if (pObj.Parent = nil) or (pObj.Facts.Windowed <> vaNo) or not pObj.Bounds.Known or pObj.Bounds.Rect.IsEmpty or (ChangesInCode(pForm, pObj, MOVES) <> []) then
    Exit;
  for var Other in pObj.Parent.Children do
    if (Other.Facts.Windowed = vaYes) and (Other.Shown = vsShown) and Other.Bounds.Known and Other.Bounds.Rect.Contains(pObj.Bounds.Rect) and
      (ChangesInCode(pForm, Other, MOVES) = []) then
      Exit(True);
end;

function TVisualRun.ChangedInCode(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= (ChangesInCode(pForm, pObj, LOOK_CHANGES - [ccHanded, ccWith]) <> []) or (ChangesInCode(pForm, pObj, [ccHanded, ccWith]) <> []);
end;

class function TVisualRun.InWords(pChanges: TCodeChanges): string;
begin
  Result:= '';
  for var Change in pChanges do
    Exit(WORDS[Change]);
end;

function HasWholeFont(const pObj: TVisualObject): Boolean;
begin
  Result:= pObj.Has(STYLE_FONT + 'Name') and pObj.Has(STYLE_FONT + 'Height');
end;

function TVisualRun.PlaceOf(const pForm: TVisualForm; const pObj: TVisualObject; pGuess: Boolean): TVisualTextPlace;  // dl:ok too-many-exit-points@ee2a -- REVIEWED 2026-12-28 FORMS311: one guard clause per unknown, each with its reason

  function Unknown(const pWhy: string): TVisualTextPlace;
  begin
    Result:= Default(TVisualTextPlace);
    Result.Why:= pWhy;
  end;

begin
  if pObj.Shown <> vsShown then
    Exit(Unknown(pObj.WhyNotShown));
  if pObj.Incomplete then
    Exit(Unknown('the form or frame the control comes from was not found'));
  if not MatchText(pObj.ClsName, MEASURED) and not (pGuess and (pObj.Facts.Role = vrLabel)) then
    Exit(Unknown(if pObj.Facts.Role = vrDataText then 'its text is data of the program' else 'how ' + pObj.ClsName + ' draws its text was not measured'));
  var Pixels:= pForm.PixelsPerInch;
  if not Pixels.Known then
    Exit(Unknown(Pixels.Why));
  if (pObj.Facts.Publishes('AutoSize') <> vaNo) and (pObj.Flag('AutoSize') = vaNotKnown) then
    Exit(Unknown('whether ' + pObj.ClsName + ' takes the size of its text by itself is not known'));
  var OwnFont: Boolean:= HasWholeFont(pObj) or ((pObj.StyleController <> nil) and HasWholeFont(pObj.StyleController));
  var Doubtful: Boolean:= (FDefaultStyle <> dsNoFont) and (pObj.DefaultController = nil);
  if Doubtful and not pGuess and not OwnFont and (pObj.Facts.Publishes(STYLE_CONTROLLER) = vaYes) then
    Exit(Unknown('the project has a ' + DEFAULT_STYLE_CLASS + ', which can give the font'));
  Result:= PlaceText(FMeter, pObj, Pixels.Value, DefaultFormFont(0), pGuess);
  if not Result.Known or pGuess then
    Exit;
  if Result.Why <> '' then
    Exit(Unknown(Result.Why));
  var Up:= pObj;
  while (Up <> nil) and (Up <> Result.Font.From) do
  begin
    Up:= Up.Parent;
    if (Up <> nil) and Up.Incomplete then
      Exit(Unknown('the font of ' + Up.ObjName + ' comes from a form that was not found'));
  end;
end;

type
  TVisualRunHold = class(TInterfacedObject, IVisualRunHold)
  strict private
    FRun: TVisualRun;
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TVisualRun;
  end;

threadvar
  GSharing: Boolean;
  GShared: IVisualRunHold; { set to nil by Close: a threadvar is not finalized }  // dl:ok threadvar-managed@75b0 -- REVIEWED 2026-12-27 INT30: Close sets it to nil on the same thread, in a finally

constructor TVisualRunHold.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FRun:= TVisualRun.Create(pCtx);
end;

destructor TVisualRunHold.Destroy;
begin
  FRun.Free;
  inherited;
end;

function TVisualRunHold.Run: TVisualRun;
begin
  Result:= FRun;
end;

class procedure TVisualSharing.Open;
begin
  GShared:= nil;
  GSharing:= True;
end;

class procedure TVisualSharing.Close;
begin
  GSharing:= False;
  GShared:= nil;
end;

class function TVisualSharing.Take(const pCtx: TV151ProjectCtx): IVisualRunHold;
begin
  if GShared <> nil then
    Exit(GShared);
  Result:= TVisualRunHold.Create(pCtx);
  if GSharing then
  begin
    Result.Run.KeepForms;
    GShared:= Result;
    NameFormGaps(Result.Run.Tree.Gaps, nil); { once for all rules of the lint-all; other callers know which forms they were asked for }
  end;
end;

end.
