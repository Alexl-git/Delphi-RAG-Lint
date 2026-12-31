unit DRagLint.V300.VisualLoad;

{ dfm-scaled-at-load (2.15, category visual, OFF): TextHeight of a form file does not fit the font of the form, and the Delphi of the project multiplies
  every control by real / stored when it loads the form.

  THREE CASES.
  - Error: the controls become larger, the file stores Width and Height, so the window keeps its size, and a control leaves its parent.
  - Warning: the same, but every control stays inside.
  - Warning: the controls become smaller than their font, so texts can be cut.
  A window that stores ClientWidth and ClientHeight grows with its controls; then nothing is lost and nothing is said.

  SILENT with Scaled = False, when TextHeight fits, when the font is not installed here (the user can name one that stands in for it, option font_as), and
  for every Delphi that was not found to multiply: DRagLint.Visual.LoadScale says which.

  One finding for each form file, at its TextHeight. That of an ancestor is reported in the file of the ancestor. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Simulate;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rule needs the ancestor forms, so it runs in lint-all only.</remarks>
  TV300VisualLoadRules = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the forms of a project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>One finding per form file, error or warning; one 'info' finding 'NOT RUN' when the class table is missing or damaged.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>The rule for one form at a time, as SimulateChange needs it.</summary>
    /// <param name="pRun">The forms of the project; not owned, must live longer than the result.</param>
    /// <returns>The check. It reads TVisualForm.Load, so the form must be loaded: TVisualRun.Loading.</returns>
    class function CheckOf(const pRun: TVisualRun): IVisualCheck; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  DRagLint.Lint.RuleCatalog,
  DRagLint.Lint.TargetCompiler,
  DRagLint.Storage.SQLite,
  DRagLint.V270.Support,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.LoadScale,
  DRagLint.Visual.Model;

const
  CATEGORY_VISUAL = 'visual';
  LEVEL_ERROR = 'error';
  LEVEL_WARNING = 'warning';
  { rounding moves a side by one pixel }
  PIXELS_OUTSIDE = 2;
  { the controls a message names }
  NAMES_SHOWN = 3;

type
  TLoadCheck = class(TInterfacedObject, IVisualCheck)
  strict private
    FRun: TVisualRun;
    FFindings: TArray<TLintFinding>;
    function Leaving(const pForm: TVisualForm): TArray<string>;
    function Judge(const pForm: TVisualForm; const pLevel: TVisualLoadLevel; out pSeverity: string): string;
    procedure CheckForm(const pForm: TVisualForm);
  public
    constructor Create(const pRun: TVisualRun);
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
    function Run: TArray<TLintFinding>;
  end;

constructor TLoadCheck.Create(const pRun: TVisualRun);
begin
  inherited Create;
  FRun:= pRun;
end;

{ The file of the form itself, when its TextHeight multiplies something. }
function OwnLevel(const pForm: TVisualForm; out pLevel: TVisualLoadLevel): Boolean;
begin
  Result:= False;
  for var Level in pForm.Load.Levels do
    if Level.Scales and SameText(Level.Path, pForm.Path) then
    begin
      pLevel:= Level;
      Result:= True;
    end;
end;

function IsPlaced(const pObj: TVisualObject): Boolean;
begin
  var Up:= pObj.Parent;
  if (Up = nil) or (pObj.Shown <> vsShown) or not SameText(pObj.Align, 'alNone') or not pObj.Bounds.Known or pObj.Bounds.Rect.IsEmpty then
    Exit(False);
  Result:= (pObj.Facts.Role not in [vrBar, vrDecoration, vrPage]) and (Up.Facts.Role in [vrForm, vrPanel, vrGroup, vrPage]) and ((Up.Parent = nil) or not Up.Scrolls);
end;

{ The controls that were inside their parent in the form file and end outside it after loading. }
function TLoadCheck.Leaving(const pForm: TVisualForm): TArray<string>;
begin
  Result:= nil;
  var Load:= pForm.Load;
  var Window:= Point(0, 0);
  if not pForm.Root.Client.Known then
    Window:= FixedRoomOf(pForm);
  for var Obj in pForm.Objects do
  begin
    if not IsPlaced(Obj) or not Load.Bounds[Obj.Index].Known then
      Continue;
    var Before, After: TPoint;
    if (Obj.Parent.Parent = nil) and not Obj.Parent.Client.Known then
    begin
      Before:= Window;
      After:= Window;
    end
    else if Obj.Parent.Client.Known and Load.Client[Obj.Parent.Index].Known then
    begin
      Before:= Load.Client[Obj.Parent.Index].Rect.BottomRight;
      After:= Obj.Parent.Client.Rect.BottomRight;
    end
    else
      Continue;
    var Own:= Load.Bounds[Obj.Index].Rect;
    var Now:= Obj.Bounds.Rect;
    var Side:= '';
    if (Now.Right - After.X >= PIXELS_OUTSIDE) and (Own.Right <= Before.X) then
      Side:= Format('ends at %d of %d px in width', [Now.Right, After.X])
    else if (Now.Bottom - After.Y >= PIXELS_OUTSIDE) and (Own.Bottom <= Before.Y) then
      Side:= Format('ends at %d of %d px in height', [Now.Bottom, After.Y]);
    if (Side <> '') and (FRun.ChangesInCode(pForm, Obj, [ccSize, ccPlace]) = []) then
      Result:= Result + [Format('%s (%s) %s', [if Obj.Key <> '' then Obj.Key else 'a control', Obj.ClsName, Side])];
  end;
end;

{ '' = nothing to say. }
function TLoadCheck.Judge(const pForm: TVisualForm; const pLevel: TVisualLoadLevel; out pSeverity: string): string;
begin
  pSeverity:= LEVEL_WARNING;
  Result:= '';
  var Delphi:= CompilerDisplayName(pForm.Load.Compiler);
  var What:= Format('TextHeight = %d, but a line of %s is %d px high here, so %s multiplies the controls of this form by %d/%d when it loads it', [pLevel.Stored, pLevel.FontText, pLevel.Real,
    Delphi, pLevel.Real, pLevel.Stored]);
  if pLevel.Real < pLevel.Stored then
  begin
    { on a screen with fewer pixels per inch the font becomes smaller too }
    if pLevel.Real >= MulDiv(pLevel.Stored, pForm.Load.PixelsPerInch, pLevel.PixelsPerInch) - 1 then
      Exit;
    Exit(What + '. They become smaller, their font does not: texts can be cut. Store Scaled = False or the right TextHeight.');
  end;
  if pForm.Root.Has('ClientWidth') and pForm.Root.Has('ClientHeight') then
    Exit;
  Result:= What + '. The window keeps its stored Width and Height';
  var Lost:= Leaving(pForm);
  if Lost = nil then
    Exit(Result + ', so the controls stand closer to its edges than in the designer. Store Scaled = False or the right TextHeight.');
  pSeverity:= LEVEL_ERROR;
  Result:= Format('%s: %s%s. Store Scaled = False, as drag-lint form-realign does, or ClientWidth and ClientHeight with AutoScroll = False.', [Result,
    string.Join(', ', Copy(Lost, 0, NAMES_SHOWN)), if Length(Lost) > NAMES_SHOWN then Format(' and %d more', [Length(Lost) - NAMES_SHOWN]) else '']);
end;

procedure TLoadCheck.CheckForm(const pForm: TVisualForm);
begin
  var Level: TVisualLoadLevel;
  if not pForm.Load.Scaled or not OwnLevel(pForm, Level) then
    Exit;
  var Severity: string;
  var Text:= Judge(pForm, Level, Severity);
  if Text = '' then
    Exit;
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= RULE_SCALED_AT_LOAD;
  Finding.Severity:= Severity;
  Finding.FilePath:= pForm.Path;
  Finding.StartLine:= Level.Line;
  Finding.StartCol:= 1;
  Finding.EndLine:= Level.Line;
  Finding.EndCol:= 1;
  Finding.Message:= Text;
  FFindings:= FFindings + [Finding];
end;

function TLoadCheck.Run: TArray<TLintFinding>;
begin
  FFindings:= nil;
  if LoadBehaviourOf(FRun.Compiler) = lbScales then
    FRun.ForEachLoaded(CheckForm);
  Result:= FFindings;
end;

procedure TLoadCheck.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  if pForm.Load.Why <> '' then
    pLook.AddNotJudged(RULE_SCALED_AT_LOAD, pForm.Root, pForm.Load.Why);
  FFindings:= nil;
  CheckForm(pForm);
  for var Found in FFindings do
  begin
    var Finding:= TVisualFinding.Make(RULE_SCALED_AT_LOAD, pForm, pForm.Root, Found.Message);
    Finding.Line:= Found.StartLine;
    pLook.Add(Finding);
  end;
end;

class function TV300VisualLoadRules.CheckOf(const pRun: TVisualRun): IVisualCheck;
begin
  Result:= TLoadCheck.Create(pRun);
end;

class procedure TV300VisualLoadRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  var Option:= Default(TRuleParam);
  Option.Name:= OPTION_FONT_AS;
  Option.ParamType:= 'string';
  ADecls.Add(V151Rule(RULE_SCALED_AT_LOAD, CATEGORY_VISUAL, LEVEL_WARNING, 'TextHeight does not fit the font of the form, so the Delphi of the project (Delphi 5 and older) multiplies every ' +
    'control when it loads the form: controls leave the window (error), or stand closer to its edge or get too small for their text (warning); lint-all only', False, [Option]));
end;

class function TV300VisualLoadRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ACtx.Wants(RULE_SCALED_AT_LOAD) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  try
    var Hold:= TVisualSharing.Take(ACtx);
    var Check:= TLoadCheck.Create(Hold.Run);
    try
      Result:= Check.Run;
    finally
      Check.Free;
    end;
  except
    on E: EVisualClassTable do
      Result:= NotRunFinding(ACtx.Store, RULE_SCALED_AT_LOAD, 'the table of control classes: ' + E.Message);
  end;
end;

end.
