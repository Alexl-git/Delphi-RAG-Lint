unit DRagLint.Visual.LoadScale;

{ drag-lint 2.15, Form Check, lane FORMSCALE315: what a Delphi does with the sizes of a form while it loads it.

  A form file stores TextHeight, the height of a 0 in the font of the form when the file was saved. Delphi 5 measures it again when the form is
  loaded, once for each file of the form (an ancestor, then its heir): when the two differ and Scaled is not False, every control this file places is
  multiplied by real / stored. The window grows only when the file stores ClientWidth and ClientHeight. With Width and Height, which the designer
  writes when AutoScroll is True, it keeps its size and controls at the right and at the bottom can leave it.

  Where that comes from: Delphi 5 from the source text of its TCustomForm.ReadState, as a user reported it with a sample form; that numbers are
  multiplied the same way today was measured with ScaleControls of Delphi 13. Delphi 13 was measured with a program that loads the sample: it reads
  TextHeight and does not use it, only PixelsPerInch counts, and a stored Width and Height is not multiplied by that either. Every other version is
  not known here, and nothing is said about it.

  A control with a font of its own gets that font multiplied in points. The height of a one-line edit and of a combo box stays: it comes from the
  font. What Align places fills its parent again afterwards. }

interface

uses
  System.Types,
  DRagLint.Visual.Model;

type
  /// <summary>What a Delphi version does with TextHeight: it was not found out; it multiplies the form; it does not use the value.</summary>
  TLoadBehaviour = (lbNotKnown, lbScales, lbIgnores);

const
  /// <summary>The pixels per inch of a screen at 100 %.</summary>
  SCREEN_PIXELS = 96;

/// <summary>What the Delphi a project belongs to does with TextHeight.</summary>
/// <param name="pCompilerVersion">CompilerVersion: 13 = Delphi 5, 37 = Delphi 13; 0 = not known.</param>
/// <returns>lbScales up to Delphi 5, lbIgnores for Delphi 13, else lbNotKnown.</returns>
function LoadBehaviourOf(pCompilerVersion: Integer): TLoadBehaviour;

/// <summary>Gives a form the values it has after loading, and fills TVisualForm.Load.</summary>
/// <param name="pForm">The form after TVisualForm.Calculate. The caller puts the values back and calls Calculate again; a change of the kind vcLoad
/// does both.</param>
/// <param name="pCompilerVersion">See LoadBehaviourOf.</param>
/// <param name="pPixelsPerInch">Of the screen the form is loaded on.</param>
/// <returns>True when a value was changed. A font that is not installed here, or is only assumed and does not fit, changes nothing: Load.Why says
/// so.</returns>
function MakeLoaded(const pForm: TVisualForm; pCompilerVersion: Integer; pPixelsPerInch: Integer = SCREEN_PIXELS): Boolean;

/// <summary>The size inside a window whose file stores the outer size, as the form was drawn; it stays when the controls are multiplied.</summary>
/// <param name="pForm">The form after Calculate, before its values change.</param>
/// <returns>0 on an axis whose inner size is stored: that one is multiplied with the controls.</returns>
function FixedRoomOf(const pForm: TVisualForm): TPoint;

/// <summary>Places the aligned controls of a window again that kept its size while its controls were multiplied.</summary>
/// <param name="pChild">A control directly on the form, multiplied already.</param>
/// <param name="pRoom">From FixedRoomOf.</param>
/// <param name="pTo">Multiplied by this.</param>
/// <param name="pFrom">Divided by this.</param>
/// <param name="pLevels">As in DockAgain.</param>
procedure FitIntoWindow(const pChild: TVisualObject; const pRoom: TPoint; pTo, pFrom, pLevels: Integer);

/// <summary>What loading does to the form, for the user.</summary>
/// <param name="pForm">The form; TVisualForm.Load is read.</param>
/// <returns>One sentence without a full stop; '' when nothing was calculated, or everything fits.</returns>
function LoadText(const pForm: TVisualForm): string;

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Lint.TargetCompiler,
  DRagLint.Visual.Merge,
  DRagLint.Visual.Text,
  DRagLint.Visual.TextPlace,
  DRagLint.Visual.WindowSize;

const
  DELPHI_5 = 13;
  DELPHI_13 = 37;
  POINTS_PER_INCH = 72;
  PROP_LEFT = 'Left';
  PROP_TOP = 'Top';
  PROP_WIDTH = 'Width';
  PROP_HEIGHT = 'Height';
  PROP_CLIENT_WIDTH = 'ClientWidth';
  PROP_CLIENT_HEIGHT = 'ClientHeight';
  PROP_TEXT_HEIGHT = 'TextHeight';
  PROP_PIXELS = 'PixelsPerInch';
  PROP_DESIGN_SIZE = 'DesignSize';
  FONT_HEIGHT = 'Font.Height';
  FONT_SIZE = 'Font.Size';
  KIND_INLINE = 'inline';
  { Controls.pas of Delphi 5: the form docks its aligned controls before their children remember the size of the parent, so an anchor acts one level deeper }
  ANCHOR_LEVELS = 2;
  { csFixedHeight: the control takes its height from its font }
  FIXED_HEIGHT: array[0..10] of string = ('TEdit', 'TMaskEdit', 'TDBEdit', 'TLabeledEdit', 'TComboBox', 'TDBComboBox', 'TComboBoxEx', 'TDriveComboBox', 'TFilterComboBox',
    'TDateTimePicker', 'THotKey');

type
  { Multiplies one form. }
  TLoader = class
  strict private
    FForm: TVisualForm;
    FLoad: TVisualLoad;
    FRoom: TPoint;
    FChanged: Boolean;
    function LevelOf(const pLevel: TVisualObject): TVisualLoadLevel;
    function FileOf(const pPath: string): Integer;
    function LevelFor(const pObj: TVisualObject; const pProp: TVisualProp): Integer;
    procedure SetNumber(const pObj: TVisualObject; const pProp: TVisualProp; pValue: Integer);
    procedure ScaleNumber(const pObj: TVisualObject; const pName: string);
    procedure ScaleSide(const pObj: TVisualObject; const pPlace, pSize: string; pKeepsSize: Boolean);
    procedure ScaleFont(const pObj: TVisualObject);
    procedure ScaleObject(const pObj: TVisualObject);
    procedure ScaleFormFont;
    procedure Fit(const pChild: TVisualObject);
    procedure ReadLevels;
  public
    constructor Create(const pForm: TVisualForm; pCompilerVersion, pPixelsPerInch: Integer);
    function Run: Boolean;
  end;

function LoadBehaviourOf(pCompilerVersion: Integer): TLoadBehaviour;
begin
  if (pCompilerVersion > 0) and (pCompilerVersion <= DELPHI_5) then
    Result:= lbScales
  else if pCompilerVersion = DELPHI_13 then
    Result:= lbIgnores
  else
    Result:= lbNotKnown;
end;

function FixedRoomOf(const pForm: TVisualForm): TPoint;
begin
  Result:= Point(0, 0);
  var Root:= pForm.Root;
  if (pForm.RootKind <> rkForm) or not Root.Bounds.Known then
    Exit;
  var Window:= TWindowSize.OfForm(pForm);
  var Room:= if Window.Known then Window.Drawn else Root.Bounds.Rect.BottomRight;
  if not Root.Has(PROP_CLIENT_WIDTH) then
    Result.X:= Room.X;
  if not Root.Has(PROP_CLIENT_HEIGHT) then
    Result.Y:= Room.Y;
end;

procedure FitIntoWindow(const pChild: TVisualObject; const pRoom: TPoint; pTo, pFrom, pLevels: Integer);
begin
  DockAgain(pChild, Point(pRoom.X - MulDiv(pRoom.X, pTo, pFrom), pRoom.Y - MulDiv(pRoom.Y, pTo, pFrom)), pLevels, '');
end;

constructor TLoader.Create(const pForm: TVisualForm; pCompilerVersion, pPixelsPerInch: Integer);
begin
  inherited Create;
  FForm:= pForm;
  FLoad.Done:= True;
  FLoad.Compiler:= pCompilerVersion;
  FLoad.PixelsPerInch:= pPixelsPerInch;
end;

{ How a file of the form fits the font it gives the form. }
function TLoader.LevelOf(const pLevel: TVisualObject): TVisualLoadLevel;
begin
  Result:= Default(TVisualLoadLevel);
  Result.Path:= pLevel.Path;
  var Height: TVisualProp;
  { a value that comes from an ancestor was used up when that was read }
  if not pLevel.Find(PROP_TEXT_HEIGHT, Height) or not SameText(Height.Path, pLevel.Path) or not TryStrToInt(Height.Text, Result.Stored) or (Result.Stored <= 0) then
    Exit;
  Result.Line:= Height.Line;
  Result.PixelsPerInch:= FForm.PixelsPerInch.Value;
  var Answer:= EffectiveFont(pLevel, Result.PixelsPerInch, DefaultFormFont(FLoad.Compiler));
  if not Answer.Known or (pLevel.Incomplete and (Answer.Why <> '')) then
  begin
    FLoad.Why:= 'the font of the form comes from a file that was not found';
    Exit;
  end;
  var Font:= Answer.Font;
  Font.Height:= MulDiv(Font.Height, FLoad.PixelsPerInch, Result.PixelsPerInch);
  Result.FontText:= Format('%s %d', [Font.Name, MulDiv(Abs(Font.Height), POINTS_PER_INCH, FLoad.PixelsPerInch)]);
  if Font.Bold then
    Result.FontText:= Result.FontText + ' bold';
  Result.Real:= LineHeightOf(Font);
  Result.Scales:= (Result.Real <> Result.Stored) and (pLevel.Flag('Scaled') <> vaNo);
  if not Result.Scales then
    Exit;
  if Result.Real <= 0 then
    FLoad.Why:= Format('the font of the form, %s, is not installed here, so its real height is not known', [Font.Name])
  else if Answer.Why <> '' then
    FLoad.Why:= Answer.Why;
end;

procedure TLoader.ReadLevels;
begin
  var Levels:= FForm.Levels;
  if Levels = nil then
    Levels:= [FForm.Root];
  for var Level in Levels do
  begin
    var Item:= LevelOf(Level);
    if Item.Stored = 0 then
      Continue;
    FLoad.Levels:= FLoad.Levels + [Item];
    FLoad.Scaled:= FLoad.Scaled or Item.Scales;
  end;
  if FLoad.Why <> '' then
  begin
    FLoad.Scaled:= False;
    for var I:= 0 to High(FLoad.Levels) do
      FLoad.Levels[I].Scales:= False;
  end;
end;

{ The index of a file among those of the form; -1 for the file of a frame. }
function TLoader.FileOf(const pPath: string): Integer;
begin
  Result:= -1;
  for var I:= 0 to High(FLoad.Levels) do
    if SameText(FLoad.Levels[I].Path, pPath) then
      Exit(I);
end;

{ The file whose loading multiplies a value: the one that writes it. What a frame brings waits for the form that puts the frame on. -1 = none. }
function TLoader.LevelFor(const pObj: TVisualObject; const pProp: TVisualProp): Integer;
begin
  Result:= FileOf(pProp.Path);
  var Up:= pObj;
  while (Result < 0) and (Up <> nil) do
  begin
    if SameText(Up.Kind, KIND_INLINE) then
      Result:= FileOf(Up.DeclaredIn);
    Up:= Up.Parent;
  end;
  if (Result >= 0) and not FLoad.Levels[Result].Scales then
    Result:= -1;
end;

procedure TLoader.SetNumber(const pObj: TVisualObject; const pProp: TVisualProp; pValue: Integer);
begin
  if pProp.Text = IntToStr(pValue) then
    Exit;
  var Changed:= pProp;
  Changed.Text:= IntToStr(pValue);
  pObj.SetProp(Changed);
  FChanged:= True;
end;

procedure TLoader.ScaleNumber(const pObj: TVisualObject; const pName: string);
begin
  var Prop: TVisualProp;
  var Value: Integer;
  if not pObj.Find(pName, Prop) or not TryStrToInt(Prop.Text, Value) then
    Exit;
  var Level:= LevelFor(pObj, Prop);
  if Level >= 0 then
    SetNumber(pObj, Prop, MulDiv(Value, FLoad.Levels[Level].Real, FLoad.Levels[Level].Stored));
end;

{ TControl.ChangeScale: with place and size from one file the far edge is multiplied and the size is what lies between. }
procedure TLoader.ScaleSide(const pObj: TVisualObject; const pPlace, pSize: string; pKeepsSize: Boolean);
begin
  var Place, Size: TVisualProp;
  var At, Pixels: Integer;
  var Level:= -1;
  var Both: Boolean:= pObj.Find(pPlace, Place) and pObj.Find(pSize, Size) and TryStrToInt(Place.Text, At) and TryStrToInt(Size.Text, Pixels);
  if Both then
    Level:= LevelFor(pObj, Place);
  Both:= Both and (Level >= 0) and (LevelFor(pObj, Size) = Level) and not pKeepsSize;
  if Both then
  begin
    var To_:= FLoad.Levels[Level].Real;
    var From:= FLoad.Levels[Level].Stored;
    SetNumber(pObj, Size, MulDiv(At + Pixels, To_, From) - MulDiv(At, To_, From));
  end
  else if not pKeepsSize then
    ScaleNumber(pObj, pSize);
  ScaleNumber(pObj, pPlace);
end;

{ Font.Size:= MulDiv(Font.Size, new, old): whole points, so the height jumps. }
procedure TLoader.ScaleFont(const pObj: TVisualObject);
begin
  var Prop: TVisualProp;
  var Value: Integer;
  if (pObj.Flag('ParentFont') = vaYes) and pObj.Has('ParentFont') then
    Exit;
  if pObj.Find(FONT_HEIGHT, Prop) and TryStrToInt(Prop.Text, Value) then
  begin
    var Level:= LevelFor(pObj, Prop);
    if Level < 0 then
      Exit;
    var Points:= -MulDiv(Value, POINTS_PER_INCH, FLoad.PixelsPerInch);
    SetNumber(pObj, Prop, TVisualFont.HeightOfSize(MulDiv(Points, FLoad.Levels[Level].Real, FLoad.Levels[Level].Stored), FLoad.PixelsPerInch));
  end
  else
    ScaleNumber(pObj, FONT_SIZE);
end;

procedure TLoader.ScaleObject(const pObj: TVisualObject);
const
  LENGTHS: array[0..5] of string = (PROP_CLIENT_WIDTH, PROP_CLIENT_HEIGHT, 'ClientRectLeft', 'ClientRectTop', 'ClientRectRight', 'ClientRectBottom');
begin
  for var Name in LENGTHS do
    ScaleNumber(pObj, Name);
  var Area: TPoint;
  var Prop: TVisualProp;
  if pObj.DesignSize(Area) and pObj.Find(PROP_DESIGN_SIZE, Prop) and ((pObj.Parent <> nil) or pObj.Has(PROP_CLIENT_WIDTH)) then
  begin
    var Level:= LevelFor(pObj, Prop);
    if Level >= 0 then
    begin
      Prop.Text:= Format('%d %d', [MulDiv(Area.X, FLoad.Levels[Level].Real, FLoad.Levels[Level].Stored), MulDiv(Area.Y, FLoad.Levels[Level].Real, FLoad.Levels[Level].Stored)]);
      pObj.SetProp(Prop);
    end;
  end;
  if pObj.Parent = nil then
    Exit;
  ScaleSide(pObj, PROP_LEFT, PROP_WIDTH, False);
  ScaleSide(pObj, PROP_TOP, PROP_HEIGHT, MatchText(pObj.ClsName, FIXED_HEIGHT) and (pObj.Text('AutoSize') <> 'False'));
  ScaleFont(pObj);
end;

{ The font of the form follows the screen, not TextHeight. }
procedure TLoader.ScaleFormFont;
begin
  var Pixels:= FForm.PixelsPerInch.Value;
  if (Pixels = FLoad.PixelsPerInch) or (FLoad.Levels = nil) then
    Exit;
  var Root:= FForm.Root;
  var Prop: TVisualProp;
  var Height: Integer;
  if Root.Find(FONT_HEIGHT, Prop) and TryStrToInt(Prop.Text, Height) then
    SetNumber(Root, Prop, MulDiv(Height, FLoad.PixelsPerInch, Pixels));
  if Root.Find(PROP_PIXELS, Prop) then
    SetNumber(Root, Prop, FLoad.PixelsPerInch);
end;

procedure TLoader.Fit(const pChild: TVisualObject);
begin
  var Prop: TVisualProp;
  if not pChild.Find(PROP_WIDTH, Prop) then
    Exit;
  var Level:= LevelFor(pChild, Prop);
  if Level >= 0 then
    FitIntoWindow(pChild, FRoom, FLoad.Levels[Level].Real, FLoad.Levels[Level].Stored, ANCHOR_LEVELS);
end;

function TLoader.Run: Boolean;
begin
  if (FForm.Root <> nil) and (FForm.RootKind = rkForm) and FForm.PixelsPerInch.Known and (FForm.PixelsPerInch.Value > 0) and
    (LoadBehaviourOf(FLoad.Compiler) = lbScales) then
    ReadLevels;
  if FLoad.Scaled then
  begin
    SetLength(FLoad.Bounds, FForm.Objects.Count);
    SetLength(FLoad.Client, FForm.Objects.Count);
    for var Obj in FForm.Objects do
    begin
      FLoad.Bounds[Obj.Index]:= Obj.Bounds;
      FLoad.Client[Obj.Index]:= Obj.Client;
    end;
    FRoom:= FixedRoomOf(FForm);
    for var Obj in FForm.Objects do
      ScaleObject(Obj);
    for var Child in FForm.Root.Children do
      Fit(Child);
  end;
  if FLoad.Why = '' then
    ScaleFormFont;
  FForm.Load:= FLoad;
  Result:= FChanged;
end;

function MakeLoaded(const pForm: TVisualForm; pCompilerVersion, pPixelsPerInch: Integer): Boolean;
begin
  var Loader:= TLoader.Create(pForm, pCompilerVersion, pPixelsPerInch);
  try
    Result:= Loader.Run;
  finally
    Loader.Free;
  end;
end;

function LoadText(const pForm: TVisualForm): string;
begin
  Result:= '';
  var Load:= pForm.Load;
  if not Load.Done then
    Exit;
  if Load.Why <> '' then
    Exit(Format('not known what %s makes of this form at load: %s', [CompilerDisplayName(Load.Compiler), Load.Why]));
  var Parts: TArray<string>:= [];
  for var Level in Load.Levels do
    if Level.Scales then
      Parts:= Parts + [Format('TextHeight = %d%s, but a line of %s is %d px high, so its controls are multiplied by %d/%d', [Level.Stored,
        if SameText(Level.Path, pForm.Path) then '' else ' in ' + ExtractFileName(Level.Path), Level.FontText, Level.Real, Level.Real, Level.Stored])];
  if Parts <> nil then
    Result:= Format('as %s makes it at load: %s; the window %s', [CompilerDisplayName(Load.Compiler), string.Join('; ', Parts),
      if pForm.Root.Has(PROP_CLIENT_WIDTH) then 'grows with them' else 'keeps its Width and Height']);
end;

end.
