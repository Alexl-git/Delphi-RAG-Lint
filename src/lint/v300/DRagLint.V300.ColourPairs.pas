unit DRagLint.V300.ColourPairs;

{ drag-lint 2.10, lane STYLE300: colours of a form that a dark style, a skin or a high-contrast theme takes apart. DRagLint.V300.VisualIdeas
  calls it and reports; this unit only finds.

  What the sources of the components say (Delphi 13 VCL, DevExpress VCL):
    - An active VCL style draws the background and the text of a control in its own colours while StyleElements holds seClient and seFont, the
      default: Color and Font.Color are then not used. What happens without one of the two depends on the class, see StyledHalf.
    - A skin of DevExpress gives the text colour unless TextColor itself is assigned; Font.Color does not count
      (TcxContainerViewInfo.CalculateTextColor, TcxViewParams).
    - Without a style the system colours change with a high-contrast theme of Windows only. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Interfaces,
  DRagLint.V151.Api,
  DRagLint.V300.VisualColours,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model;

type
  /// <summary>One colour, or one control, that a rule speaks about.</summary>
  TColourHit = record
    /// <summary>The control; nil for an item of a collection (a grid column).</summary>
    Obj: TVisualObject;
    /// <summary>The line in the form file, 1-based.</summary>
    Line: Integer;
    /// <summary>What the message says about it: `Edit1.Color clYellow`.</summary>
    Text: string;
  end;

  /// <summary>Who changes the colours of a form.</summary>
  /// <remarks>csSystem: Windows only. csVclStyle: a VCL style is linked into the program; it is on from the start, or the user can choose it.</remarks>
  TColourSource = (csSystem, csVclStyle);

  /// <summary>Which programs of a project set a VCL style.</summary>
  /// <remarks>Reads the project options and the calls of the index once, in Create.</remarks>
  TStylePrograms = class
  strict private
    FStyled: TDictionary<string, Boolean>; { by the folder of a program: does every program in it set a VCL style? }
    procedure AddProgram(const pPath: string);
    procedure AddCalls(const pStore: ISymbolStore);
  public
    /// <summary>Reads the .dproj beside every program, and which unit calls TStyleManager.SetStyle or TrySetStyle.</summary>
    /// <param name="pProject">The project of the run; may be empty.</param>
    /// <param name="pFiles">The files of the index; only .dpr counts.</param>
    /// <param name="pStore">The index. A call counts for the program in the folder of the unit or in the nearest one above; from any other folder only
    /// when there is one program.</param>
    constructor Create(const pProject: string; const pFiles: TArray<string>; const pStore: ISymbolStore);
    /// <summary>Frees the list.</summary>
    destructor Destroy; override;
    /// <summary>Who changes the colours of a unit or form.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>csVclStyle when the program in its folder, or in the nearest one above, sets a style; for a file of another folder
    /// only when all programs do.</returns>
    function SourceOf(const pPath: string): TColourSource;
  end;

  /// <summary>Finds colours of a form that do not go together.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TColourPairs = class
  strict private
    FRun: TVisualRun;
    FChanges: TVisualChanges;
    FPrograms: TStylePrograms;
    FController: TArray<TVisualProp>;
    FControllers: Integer;
    procedure ReadControllers;
    function Changed(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    class function CxHalf(const pObj: TVisualObject; const pStyle: string; out pHit: TColourHit): Boolean;
    class function VclHalf(const pForm: TVisualForm; const pObj: TVisualObject; out pHit: TColourHit): Boolean;
    class function StyledHalf(const pForm: TVisualForm; const pObj: TVisualObject; out pHit: TColourHit): Boolean;
    function SurfaceHalf(const pForm: TVisualForm; const pObj: TVisualObject; out pHit: TColourHit): Boolean;
    function ColumnHalves(const pForm: TVisualForm): TArray<TColourHit>;
  public
    /// <summary>Reads which programs set a VCL style, and the skin controllers.</summary>
    /// <param name="pCtx">The project.</param>
    /// <param name="pRun">Its forms; not owned.</param>
    /// <param name="pChanges">What code changes; not owned.</param>
    constructor Create(const pCtx: TV151ProjectCtx; const pRun: TVisualRun; const pChanges: TVisualChanges);
    /// <summary>Frees the list of programs.</summary>
    destructor Destroy; override;
    /// <summary>Who changes the colours of a form.</summary>
    /// <param name="pPath">The form file.</param>
    /// <returns>csVclStyle when the program nearest to it sets a VCL style in its project options.</returns>
    function SourceOf(const pPath: string): TColourSource;
    /// <summary>Controls with one fixed colour whose other half follows Windows, the style or the skin.</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>One per control. Silent when the pair stays readable, when code sets a colour, and when it is hard to read today
    /// already: dfm-text-low-contrast says so.</returns>
    function HalfPairs(const pForm: TVisualForm): TArray<TColourHit>;
    /// <summary>Controls with a system background and the text colour of another background.</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>One per control; only selection and hint colours, the pairs of window and button are mixed by the VCL itself.</returns>
    function MixedPairs(const pForm: TVisualForm): TArray<TColourHit>;
    /// <summary>Controls with a real colour that the VCL style of the program never shows.</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>One per control; no greys, black or white: nobody misses those.</returns>
    function Ignored(const pForm: TVisualForm): TArray<TColourHit>;
    /// <summary>DevExpress controls with a skin setting of their own that differs from the controller of the program.</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>One per control; none when the program has no controller, or several that differ.</returns>
    function OwnSkins(const pForm: TVisualForm): TArray<TColourHit>;
  end;

/// <summary>Whether a TcxStyle serves only places without a text: the background and the indicator of a grid.</summary>
/// <param name="pForm">The form or data module with the style; uses in other forms are not seen.</param>
/// <param name="pStyle">The style.</param>
/// <returns>False when nothing in this form uses it.</returns>
function StyleWithoutText(const pForm: TVisualForm; const pStyle: TVisualObject): Boolean;

/// <summary>Whether a panel shows a caption that somebody wrote.</summary>
/// <param name="pPanel">The panel.</param>
/// <returns>False without a caption, with ShowCaption = False, and when the caption is still the name the designer gave.</returns>
function ShowsCaption(const pPanel: TVisualObject): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Vcl.Graphics,
  DRagLint.Core.Encoding,
  DRagLint.Hover.Contrast,
  DRagLint.Visual.Colours; // dl:unit DRagLint.Visual.Colours accepted -- the contrast limits travel with the colour functions this unit calls

const
  COLOUR = 'Color';
  FONT_COLOUR = 'Font.Color';
  TEXT_COLOUR = 'TextColor';
  STYLE_ELEMENTS = 'StyleElements';
  ASSIGNED_VALUES = 'AssignedValues';
  CX_STYLE = 'TcxStyle';
  LOOK = 'LookAndFeel.';
  LOOK_VALUES: array[0..2] of string = ('NativeStyle', 'SkinName', 'Kind');
  SKIN_CONTROLLERS: array[0..1] of string = ('TdxSkinController', 'TcxLookAndFeelController');
  { classes that show text on their own Color; looked up in the VCL source }
  TEXT_FIELDS: array[0..19] of string = ('TEdit', 'TMemo', 'TMaskEdit', 'TLabeledEdit', 'TButtonedEdit', 'TComboBox', 'TListBox', 'TCheckListBox',
    'TRichEdit', 'TListView', 'TTreeView', 'TStringGrid', 'TDBGrid', 'TDBEdit', 'TDBMemo', 'TDBComboBox', 'TDBLookupComboBox', 'TDBListBox', 'TSpinEdit', 'TDBRichEdit');
  SURFACES: array[0..3] of string = ('TPanel', 'TGroupBox', 'TRadioGroup', 'TScrollBox');
  TEXTS_ON_IT: array[0..5] of string = ('TLabel', 'TDBText', 'TCheckBox', 'TRadioButton', 'TDBCheckBox', 'TGroupBox');
  { drawn with a dark style: a colour of their own shows only without seClient, and the text then still comes from the style }
  STYLED_BACK_ONLY: array[0..5] of string = ('TPanel', 'TTreeView', 'TListView', 'TStringGrid', 'TDrawGrid', 'TDBGrid');
  STYLED_TEXTS: array[0..3] of string = ('TPanel', 'TCheckBox', 'TRadioButton', 'TDBCheckBox');
  NAMED_TEXTS = 2;
  { of C:\ }
  ROOT_LENGTH = 3;
  EXT_PROJECT = '.dproj';
  STYLE_MANAGER = 'TStyleManager';
  THEMES_UNITS: array[0..1] of string = ('Vcl.Themes', 'Themes');
  { lower case, as FindRefsNamingInFiles wants them }
  SET_STYLE: TArray<string> = ['trysetstyle', 'setstyle'];

function Hit(const pObj: TVisualObject; pLine: Integer; const pText: string): TColourHit;
begin
  Result.Obj:= pObj;
  Result.Line:= pLine;
  Result.Text:= pText;
end;

{ The line of a written value when it stands in this form, else that of the control. }
function LineOf(const pForm: TVisualForm; const pObj: TVisualObject; const pName: string): Integer;
begin
  var Prop: TVisualProp;
  Result:= if pObj.Find(pName, Prop) and SameText(Prop.Path, pForm.Path) then Prop.Line else pObj.Line;
end;

function NameOf(const pObj: TVisualObject): string;
begin
  Result:= if pObj.Key <> '' then pObj.Key else pObj.ObjName;
end;

{ Written in this form, not in an ancestor or a frame: there it is reported once. }
function IsOwn(const pForm: TVisualForm; const pObj: TVisualObject; const pName: string): Boolean;
begin
  var Prop: TVisualProp;
  Result:= pObj.Find(pName, Prop) and SameText(Prop.Path, pForm.Path);
end;

function ShowsCaption(const pPanel: TVisualObject): Boolean;
begin
  var Caption:= Trim(pPanel.Text('Caption'));
  Result:= (Caption <> '') and not SameText(Caption, pPanel.ObjName) and not SameText(pPanel.Text('ShowCaption'), 'False');
end;

{ A panel as a line or a frame has no text whose colour could clash or get lost. }
function PanelWithoutText(const pObj: TVisualObject): Boolean;
begin
  Result:= SameText(pObj.ClsName, 'TPanel') and not ShowsCaption(pObj);
  for var Child in pObj.Children do
    Result:= Result and not ((Child.Shown = vsShown) and MatchText(Child.ClsName, TEXTS_ON_IT));
end;

procedure TStylePrograms.AddProgram(const pPath: string);
const
  STYLES_TAG = '<Custom_Styles>';
begin
  var ProjectFile:= ChangeFileExt(pPath, EXT_PROJECT);
  if not FileExists(ProjectFile) then
    Exit;
  var Text:= TSourceFile.TextOrSkip(ProjectFile);
  var At:= Text.IndexOf(STYLES_TAG);
  var Styled: Boolean:= (At >= 0) and (Text.Substring(At + STYLES_TAG.Length, 1) <> '<');
  var Folder:= LowerCase(ExtractFilePath(pPath));
  var Known: Boolean;
  FStyled.AddOrSetValue(Folder, Styled and (not FStyled.TryGetValue(Folder, Known) or Known));
end;

{ TStyleManager.TrySetStyle('...') in a unit: its program has a style, whatever the project options say. }
procedure TStylePrograms.AddCalls(const pStore: ISymbolStore);
begin
  { only a unit that uses the unit of TStyleManager can call it: few files, so no search over all references }
  var Users: TArray<Int64>:= nil;
  for var Id in pStore.GetAllFileIds do
    for var Used in pStore.GetUnitUsesForFile(Id) do
      if MatchText(Used.UnitName, THEMES_UNITS) then
      begin
        Users:= Users + [Id];
        Break;
      end;
  for var Call in pStore.FindRefsNamingInFiles(Users, SET_STYLE) do
  begin
    if not MatchText(Call.NameText, SET_STYLE) or not EndsText(STYLE_MANAGER, Call.ReceiverText) then
      Continue;
    var Folder:= LowerCase(ExtractFilePath(pStore.GetFilePath(Call.FileId)));
    while (Folder.Length > ROOT_LENGTH) and not FStyled.ContainsKey(Folder) do
      Folder:= ExtractFilePath(ExcludeTrailingPathDelimiter(Folder));
    if FStyled.ContainsKey(Folder) then
      FStyled[Folder]:= True
    else if FStyled.Count = 1 then
      FStyled[FStyled.Keys.ToArray[0]]:= True;
  end;
end;

constructor TStylePrograms.Create(const pProject: string; const pFiles: TArray<string>; const pStore: ISymbolStore);
begin
  inherited Create;
  FStyled:= TDictionary<string, Boolean>.Create;
  if pProject <> '' then
    AddProgram(pProject);
  for var Path in pFiles do
    if SameText(ExtractFileExt(Path), '.dpr') then
      AddProgram(Path);
  if (pStore <> nil) and (FStyled.Count > 0) then
    AddCalls(pStore);
end;

destructor TStylePrograms.Destroy;
begin
  FStyled.Free;
  inherited;
end;

function TStylePrograms.SourceOf(const pPath: string): TColourSource;
begin
  Result:= csSystem;
  var Folder:= LowerCase(ExtractFilePath(pPath));
  while Folder.Length > ROOT_LENGTH do
  begin
    var Styled: Boolean;
    if FStyled.TryGetValue(Folder, Styled) then
      Exit(if Styled then csVclStyle else csSystem);
    Folder:= ExtractFilePath(ExcludeTrailingPathDelimiter(Folder));
  end;
  { a unit of another folder: only when all programs agree }
  for var Pair in FStyled do
    if not Pair.Value then
      Exit;
  if FStyled.Count > 0 then
    Result:= csVclStyle;
end;

constructor TColourPairs.Create(const pCtx: TV151ProjectCtx; const pRun: TVisualRun; const pChanges: TVisualChanges);
begin
  inherited Create;
  FRun:= pRun;
  FChanges:= pChanges;
  FPrograms:= TStylePrograms.Create(pCtx.ProjectPath, pCtx.FilePaths, pCtx.Store);
  ReadControllers;
end;

destructor TColourPairs.Destroy;
begin
  FPrograms.Free;
  inherited;
end;

function TColourPairs.SourceOf(const pPath: string): TColourSource;
begin
  Result:= FPrograms.SourceOf(pPath);
end;

{ The settings of the skin controller; none when two of them differ. }
procedure TColourPairs.ReadControllers;
begin
  var First:= '';
  for var Form in FRun.Tree.Forms do
    for var I:= 1 to High(Form.Objects) do
    begin
      if not MatchText(Form.Objects[I].ClassName, SKIN_CONTROLLERS) then
        Continue;
      var Values: TArray<TVisualProp>:= nil;
      var All:= '';
      for var Name in LOOK_VALUES do
      begin
        var Value:= Default(TVisualProp);
        Value.Name:= Name;
        Value.Text:= Form.Value(I, Name);
        if Value.Text <> '' then
          Values:= Values + [Value];
        All:= All + '|' + LowerCase(Value.Text);
      end;
      Inc(FControllers);
      if (FControllers > 1) and (All <> First) then
      begin
        FController:= nil;
        Exit;
      end;
      First:= All;
      FController:= Values;
    end;
end;

{ ---------- half a pair ---------- }

function TColourPairs.Changed(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= FChanges.ChangedInCode(pForm, pObj, chColour);
end;

{ pStyle is '' for a TcxStyle and 'Style.' for an editor. }
class function TColourPairs.CxHalf(const pObj: TVisualObject; const pStyle: string; out pHit: TColourHit): Boolean;

  function IsSet(const pName: string): Boolean;
  begin
    Result:= pObj.Has(pStyle + pName) and not SameText(pObj.Text(pStyle + pName), 'clDefault');
    if not Result and (pStyle <> '') and (pObj.StyleController <> nil) then
      Result:= pObj.StyleController.Has(pStyle + pName);
  end;

begin
  Result:= False;
  pHit:= Default(TColourHit);
  var Value: TColor;
  var Back:= pObj.Text(pStyle + COLOUR);
  var Text:= pObj.Text(pStyle + TEXT_COLOUR);
  if (pStyle = '') and (pObj.Has(COLOUR) and not ContainsText(pObj.Text(ASSIGNED_VALUES), 'svColor')) then
    Exit;
  var Prop: TVisualProp;
  { a skin draws the inside of a group box itself: InternalDrawBackgroundByPainter in cxGroupBox }
  var ShowsBack: Boolean:= not ContainsText(pObj.ClsName, 'Group');
  if ShowsBack and FixedColour(Back, Value) and not IsSet(TEXT_COLOUR) and not CarriesBoth(Value) and pObj.Find(pStyle + COLOUR, Prop) then
  begin
    pHit:= Hit(pObj, Prop.Line, Format('%s: %s%s = %s without %1:sTextColor, which a skin gives', [NameOf(pObj), pStyle, COLOUR, Back]));
    Exit(True);
  end;
  if FixedColour(Text, Value) and not IsSet(COLOUR) and not ReadsOnBoth(Value) and pObj.Find(pStyle + TEXT_COLOUR, Prop) then
  begin
    pHit:= Hit(pObj, Prop.Line, Format('%s: %s%s = %s without %1:sColor, which a skin gives', [NameOf(pObj), pStyle, TEXT_COLOUR, Text]));
    Result:= True;
  end;
end;

{ An edit, a list or a grid with a colour of its own, in a program without a VCL style. }
class function TColourPairs.VclHalf(const pForm: TVisualForm; const pObj: TVisualObject; out pHit: TColourHit): Boolean;
begin
  Result:= False;
  var Back, Text: TColor;
  if not MatchText(pObj.ClsName, TEXT_FIELDS) then
    Exit;
  var BackName:= if pObj.Has(COLOUR) then pObj.Text(COLOUR) else 'clWindow';
  var TextName:= TextColourOf(pObj);
  if (TextName = '') or SameText(pObj.Text('ParentColor'), 'True') or not ColourOf(BackName, Back) or not ColourOf(TextName, Text) or
    (ContrastRatio(Text, Back) < LEAST_CONTRAST) then
    Exit;
  { black, white and grey have a system colour that looks the same: dfm-colour-fixed names it }
  if FixedColour(BackName) and SystemColour(TextName) and not CarriesBoth(Back) and (SystemColourFor(Back, False, True) = '') and IsOwn(pForm, pObj, COLOUR) then
  begin
    pHit:= Hit(pObj, LineOf(pForm, pObj, COLOUR), Format('%s: the background stays %s, the text colour comes from Windows', [NameOf(pObj), BackName]));
    Exit(True);
  end;
  if SystemColour(BackName) and FixedColour(TextName) and not ReadsOnBoth(Text) and (SystemColourFor(Text, True, True) = '') and IsOwn(pForm, pObj, FONT_COLOUR) then
  begin
    pHit:= Hit(pObj, LineOf(pForm, pObj, FONT_COLOUR), Format('%s: the text stays %s, the background comes from Windows', [NameOf(pObj), TextName]));
    Result:= True;
  end;
end;

{ The same in a program with a VCL style. Drawn and looked at with a dark style: a label that is not transparent always shows its Color; a panel,
  tree, list view and grid do without seClient; an edit, memo, list box and check box then take the text colour from Font too. System colours count as
  well: the control asks Windows for them, not the style. }
class function TColourPairs.StyledHalf(const pForm: TVisualForm; const pObj: TVisualObject; out pHit: TColourHit): Boolean;
begin
  Result:= False;
  var IsLabel:= SameText(pObj.ClsName, 'TLabel');
  if not (IsLabel or MatchText(pObj.ClsName, TEXT_FIELDS) or MatchText(pObj.ClsName, STYLED_TEXTS)) or PanelWithoutText(pObj) then
    Exit;
  var Elements:= pObj.Text(STYLE_ELEMENTS);
  var ClientOn: Boolean:= not pObj.Has(STYLE_ELEMENTS) or ContainsText(Elements, 'seClient');
  var FontOn: Boolean:= not pObj.Has(STYLE_ELEMENTS) or ContainsText(Elements, 'seFont');
  var OwnBack: Boolean:= if IsLabel then SameText(pObj.Text('Transparent'), 'False') else not ClientOn;
  var TakesBoth: Boolean:= OwnBack and not IsLabel and not MatchText(pObj.ClsName, STYLED_BACK_ONLY);
  if TakesBoth or (OwnBack <> FontOn) then
    Exit;
  var Value: TColor;
  if OwnBack then
  begin
    var BackName:= pObj.Text(COLOUR);
    if not IsOwn(pForm, pObj, COLOUR) or not ColourOf(BackName, Value) or CarriesBoth(Value) or (ContrastRatio(clWhite, Value) >= LEAST_CONTRAST) then
      Exit;
    pHit:= Hit(pObj, LineOf(pForm, pObj, COLOUR), Format('%s: the background stays %s, the text colour comes from the style', [NameOf(pObj), BackName]));
    Exit(True);
  end;
  var TextName:= TextColourOf(pObj);
  if (TextName = '') or not ColourOf(TextName, Value) or (ContrastRatio(Value, DARK_WINDOW) >= LEAST_CONTRAST) or
    not (IsOwn(pForm, pObj, STYLE_ELEMENTS) or IsOwn(pForm, pObj, FONT_COLOUR)) then
    Exit;
  pHit:= Hit(pObj, LineOf(pForm, pObj, STYLE_ELEMENTS), Format('%s: the text stays %s, the background comes from the style', [NameOf(pObj), TextName]));
  Result:= True;
end;

{ A form or panel with a colour of its own and texts on it that follow Windows. }
function TColourPairs.SurfaceHalf(const pForm: TVisualForm; const pObj: TVisualObject; out pHit: TColourHit): Boolean;
begin
  Result:= False;
  var Back, Text: TColor;
  if not (MatchText(pObj.ClsName, SURFACES) or (pObj.Parent = nil)) or pObj.Has('OnPaint') then
    Exit;
  if not IsOwn(pForm, pObj, COLOUR) or not FixedColour(pObj.Text(COLOUR), Back) or CarriesBoth(Back) or (SystemColourFor(Back, False, False) <> '') then
    Exit;
  { with a theme of Windows a panel shows the background of its parent unless this is off }
  if (pObj.Parent <> nil) and not SameText(pObj.Text('ParentBackground'), 'False') then
    Exit;
  var Names: TArray<string>:= nil;
  var Count:= 0;
  for var Child in pObj.Children do
  begin
    if (Child.Shown <> vsShown) or not MatchText(Child.ClsName, TEXTS_ON_IT) or Child.Has(COLOUR) or not (Child.Has('Caption') or Child.Has('DataField')) then
      Continue;
    var TextName:= TextColourOf(Child);
    if not SystemColour(TextName) or not ColourOf(TextName, Text) or (ContrastRatio(Text, Back) < LEAST_CONTRAST) or Changed(pForm, Child) or LiesOnPicture(Child) then
      Continue;
    Inc(Count);
    if Count <= NAMED_TEXTS then
      Names:= Names + [NameOf(Child)];
  end;
  if Count = 0 then
    Exit;
  pHit:= Hit(pObj, LineOf(pForm, pObj, COLOUR), Format('%s: the background stays %s, the colour of %d text(s) on it comes from Windows (%s%s)', [NameOf(pObj),
    pObj.Text(COLOUR), Count, string.Join(', ', Names), if Count > NAMED_TEXTS then ' ...' else '']));
  Result:= True;
end;

{ Columns of a TDBGrid: items of a collection, which the layout model does not keep. A VCL style draws them all in its own colours. }
function TColourPairs.ColumnHalves(const pForm: TVisualForm): TArray<TColourHit>;
begin
  Result:= nil;
  var Source:= FRun.Tree.FormOf(pForm.Path);
  if (Source = nil) or (SourceOf(pForm.Path) = csVclStyle) then
    Exit;
  for var I:= 0 to High(Source.Rows) do
  begin
    var Row:= Source.Rows[I];
    var Back: TColor;
    if (Row.Depth = 0) or not SameText(Row.Name, COLOUR) or not SameText(Source.Objects[Row.ObjectOrdinal].ClassName, 'TDBGrid') or
      not FixedColour(Row.ValueText, Back) or CarriesBoth(Back) then
      Continue;
    var Text:= '';
    for var J:= I + 1 to High(Source.Rows) do
      if Source.Rows[J].ObjectOrdinal <> Row.ObjectOrdinal then
        Break
      else if (Source.Rows[J].Parent = Row.Parent) and SameText(Source.Rows[J].Name, FONT_COLOUR) then
        Text:= Source.Rows[J].ValueText;
    if (Text <> '') and FixedColour(Text) then
      Continue;
    Result:= Result + [Hit(nil, Row.StartLine, Format('a column of %s: the background stays %s, the text colour comes from Windows',
      [Source.Objects[Row.ObjectOrdinal].Name, Row.ValueText]))];
  end;
end;

function StyleWithoutText(const pForm: TVisualForm; const pStyle: TVisualObject): Boolean;
const
  NO_TEXT: array[0..1] of string = ('Background', '.Indicator');
begin
  Result:= False;
  for var Obj in pForm.Objects do
    for var Prop in Obj.Props do
      if SameText(Prop.Text, pStyle.ObjName) and ContainsText(Prop.Name, 'Styles.') then
      begin
        Result:= False;
        for var Place in NO_TEXT do
          Result:= Result or EndsText(Place, Prop.Name);
        if not Result then
          Exit;
      end;
end;

function TColourPairs.HalfPairs(const pForm: TVisualForm): TArray<TColourHit>;
begin
  Result:= nil;
  var One: TColourHit;
  for var Obj in pForm.Objects do
  begin
    if SameText(Obj.ClsName, CX_STYLE) then
    begin
      if SameText(Obj.Path, pForm.Path) and CxHalf(Obj, '', One) and not Changed(pForm, Obj) and not StyleWithoutText(pForm, Obj) then
        Result:= Result + [One];
      Continue;
    end;
    if (pForm.RootKind = rkDataModule) or ((Obj.Shown <> vsShown) and (Obj.Parent <> nil)) then
      Continue;
    var Found: Boolean:= if IsCx(Obj) then (IsOwn(pForm, Obj, 'Style.Color') or IsOwn(pForm, Obj, 'Style.TextColor')) and CxHalf(Obj, 'Style.', One)
      else if SourceOf(pForm.Path) = csVclStyle then StyledHalf(pForm, Obj, One) else VclHalf(pForm, Obj, One) or SurfaceHalf(pForm, Obj, One);
    if Found and not Changed(pForm, Obj) then
      Result:= Result + [One];
  end;
  if pForm.RootKind <> rkDataModule then
    Result:= Result + ColumnHalves(pForm);
end;

{ ---------- the other rules ---------- }

function TColourPairs.MixedPairs(const pForm: TVisualForm): TArray<TColourHit>;
begin
  Result:= nil;
  for var Obj in pForm.Objects do
  begin
    if (Obj.Shown <> vsShown) or IsCx(Obj) or (Obj.Facts.Role not in [vrLabel, vrStaticText, vrDataText, vrEdit, vrPanel]) or
      not (IsOwn(pForm, Obj, COLOUR) or IsOwn(pForm, Obj, FONT_COLOUR)) then
      Continue;
    if (Obj.Facts.Role in [vrLabel, vrStaticText, vrPanel]) and not Obj.Has('Caption') then
      Continue;
    var Text:= TextColourOf(Obj);
    var TextPair:= TextPairOf(Text);
    var Behind:= BehindText(Obj);
    if (Length(Behind) <> 1) or (TextPair = cpNone) then
      Continue;
    var BackPair:= BackPairOf(Behind[0]);
    if (BackPair = cpNone) or (BackPair = TextPair) or not ((BackPair in [cpHighlight, cpInfo]) or (TextPair in [cpHighlight, cpInfo])) or Changed(pForm, Obj) then
      Continue;
    Result:= Result + [Hit(Obj, Obj.Line, Format('%s: %s on %s, which belongs to %s', [NameOf(Obj), Text, Behind[0], TextOfPair(BackPair)]))];
  end;
end;

function TColourPairs.Ignored(const pForm: TVisualForm): TArray<TColourHit>;
begin
  Result:= nil;
  if (SourceOf(pForm.Path) <> csVclStyle) or (pForm.RootKind = rkDataModule) then
    Exit;
  for var Obj in pForm.Objects do
  begin
    if (Obj.Shown <> vsShown) or not (MatchText(Obj.ClsName, TEXT_FIELDS) or MatchText(Obj.ClsName, TEXTS_ON_IT) or MatchText(Obj.ClsName, SURFACES)) then
      Continue;
    var Elements:= Obj.Text(STYLE_ELEMENTS);
    for var Name in [COLOUR, FONT_COLOUR] do
    begin
      var Element:= if Name = COLOUR then 'seClient' else 'seFont';
      var Value: TColor;
      { the Color of a label shows when it is not transparent, with or without a style }
      if (Name = COLOUR) and MatchText(Obj.ClsName, ['TLabel', 'TDBText']) then
        Continue;
      if not IsOwn(pForm, Obj, Name) or (Obj.Has(STYLE_ELEMENTS) and not ContainsText(Elements, Element)) or not FixedColour(Obj.Text(Name), Value) or
        IsGrey(Value) then
        Continue;
      if (Name = FONT_COLOUR) and PanelWithoutText(Obj) then
        Continue;
      Result:= Result + [Hit(Obj, LineOf(pForm, Obj, Name), Format('%s.%s = %s (%s is in StyleElements)', [NameOf(Obj), Name, Obj.Text(Name), Element]))];
      Break;
    end;
  end;
end;

function TColourPairs.OwnSkins(const pForm: TVisualForm): TArray<TColourHit>;
begin
  Result:= nil;
  if FController = nil then
    Exit;
  for var Obj in pForm.Objects do
  begin
    if MatchText(Obj.ClsName, SKIN_CONTROLLERS) or (Obj.Facts.Role = vrReport) then
      Continue;
    var Differs:= False;
    for var Prop in Obj.Props do
      if not Differs and SameText(Prop.Path, pForm.Path) then
        for var Wanted in FController do
          if EndsText(LOOK + Wanted.Name, Prop.Name) and (Prop.Text <> '') and not SameText(Prop.Text, Wanted.Text) then
          begin
            Result:= Result + [Hit(Obj, Prop.Line, Format('%s: %s = %s, the controller has %s', [NameOf(Obj), Prop.Name, Prop.Text, Wanted.Text]))];
            Differs:= True;
            Break;
          end;
  end;
end;

end.