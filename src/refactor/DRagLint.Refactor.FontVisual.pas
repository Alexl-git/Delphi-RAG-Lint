unit DRagLint.Refactor.FontVisual;

{ drag-lint 2.10, Form Check, lane FORM-V9 (V10): what the plan of `font-replace` does to the look of the forms. Every form that takes
  a changed value is tried with the new fonts, heirs and forms with a changed frame too, and a text that is cut then and was not cut before
  becomes a warning at the place that causes it. Reads the forms once more; writes nothing. }

interface

uses
  DRagLint.Refactor.FontReplace,  // dl:unit DRagLint.Refactor.FontReplace accepted -- CLIPPED_LEAD marks the warnings of the plan that this unit replaces
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Simulate;  // dl:unit DRagLint.Visual.Simulate accepted -- NO_OBJECT is a value of the findings read here

/// <summary>Adds the findings a plan makes to the warnings of its places, and counts them in the plan.</summary>
/// <param name="pPlan">The plan. Only its chosen places in forms are tried: a font that code sets has no place in a form file.</param>
/// <param name="pRun">The forms of the project; not owned.</param>
/// <param name="pChecks">The rules.</param>
/// <remarks>Fills Visual of the plan. A form that stores TextHeight gets a note at the place that changes its own font, and a warning when the value does not
/// fit the new font and the Delphi of the project multiplies the form by it (Delphi 5 and older). The forms are compared as that Delphi loads them.</remarks>
procedure AddVisualWarnings(var pPlan: TFontPlan; const pRun: TVisualRun; const pChecks: TArray<IVisualCheck>);

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.SysUtils,
  DRagLint.Lint.TargetCompiler,
  DRagLint.Visual.Model,
  DRagLint.Visual.TextPlace;

const
  NOBODY = -1;

type
  TFontTrial = class
  strict private
    FPlan: TFontPlan;
    FChecks: TArray<IVisualCheck>;
    FChange: TVisualChange;
    FLoading: TArray<TVisualChange>;
    FPlaces: TDictionary<string, Integer>; { file and line of a changed value -> place of the plan }
    FNoted: TDictionary<string, Boolean>;
    class function KeyOf(const pPath: string; pLine: Integer): string; static;
    function PlaceIn(const pObj: TVisualObject): Integer;
    function PlaceFor(const pForm: TVisualForm; pObjNo: Integer): Integer;
    function FirstPlace(const pForm: TVisualForm): Integer;
    function Where(const pForm: TVisualForm; pLine: Integer): string;
    procedure DropClipped(pNo: Integer);
    procedure AddWarning(const pForm: TVisualForm; const pFinding: TVisualFinding; const pLead: string);
    procedure AddLost(const pForm: TVisualForm; const pItems: TArray<TVisualNotJudged>);
    function LoadWarning(const pForm: TVisualForm; out pFits: Boolean): string;
    procedure AddTextHeight(const pForm: TVisualForm; pIsNamed: Boolean);
  public
    constructor Create(const pPlan: TFontPlan; const pLoading: TArray<TVisualChange>; const pChecks: TArray<IVisualCheck>);
    destructor Destroy; override;
    procedure CheckForm(const pForm: TVisualForm);
    property Plan: TFontPlan read FPlan;
  end;

constructor TFontTrial.Create(const pPlan: TFontPlan; const pLoading: TArray<TVisualChange>; const pChecks: TArray<IVisualCheck>);
begin
  inherited Create;
  FLoading:= pLoading;
  FPlan:= pPlan;
  { the plan is a copy: the caller's warnings must not change before all forms are done }
  FPlan.Changes:= Copy(pPlan.Changes);
  FChecks:= pChecks;
  FPlaces:= TDictionary<string, Integer>.Create;
  FNoted:= TDictionary<string, Boolean>.Create;
  var Edits: TArray<TVisualEdit>:= nil;
  for var Edit in FPlan.FormEdits do
  begin
    Edits:= Edits + [Edit.Edit];
    FPlaces.AddOrSetValue(KeyOf(Edit.Edit.Path, Edit.Edit.Line), Edit.ChangeNo);
  end;
  FChange:= TVisualChange.Edits(Edits);
end;

destructor TFontTrial.Destroy;
begin
  FNoted.Free;
  FPlaces.Free;
  inherited;
end;

class function TFontTrial.KeyOf(const pPath: string; pLine: Integer): string;
begin
  Result:= LowerCase(pPath) + '|' + IntToStr(pLine);
end;

{ The place that changes a value of this object; NOBODY when none does. }
function TFontTrial.PlaceIn(const pObj: TVisualObject): Integer;
begin
  for var Prop in pObj.Props do
    if FPlaces.TryGetValue(KeyOf(Prop.Path, Prop.Line), Result) then
      Exit;
  Result:= NOBODY;
end;

{ The changed place the font of an object comes from: itself, its style controller or the nearest object around it. }
function TFontTrial.PlaceFor(const pForm: TVisualForm; pObjNo: Integer): Integer;
begin
  Result:= NOBODY;
  if pObjNo = NO_OBJECT then
    Exit;
  var Obj:= pForm.Objects[pObjNo];
  var Source:= EffectiveFont(Obj, pForm.PixelsPerInch.Value, DefaultFormFont(0)).From;
  while (Source <> nil) and (Result = NOBODY) do
  begin
    Result:= PlaceIn(Source);
    Source:= if (Source = Obj.StyleController) or (Source = Obj.DefaultController) then Obj.Parent else Source.Parent;
  end;
end;

function TFontTrial.FirstPlace(const pForm: TVisualForm): Integer;
begin
  Result:= NOBODY;
  for var Obj in pForm.Objects do
  begin
    Result:= PlaceIn(Obj);
    if (Result = NOBODY) and (Obj.StyleController <> nil) then
      Result:= PlaceIn(Obj.StyleController);
    if Result <> NOBODY then
      Exit;
  end;
end;

function TFontTrial.Where(const pForm: TVisualForm; pLine: Integer): string;
begin
  var Source:= FPlan.Request.Source;
  var Folder:= if TDirectory.Exists(Source) then Source else ExtractFilePath(Source);
  Result:= Format('%s:%d', [ExtractRelativePath(IncludeTrailingPathDelimiter(Folder), pForm.Path), pLine]);
end;

procedure TFontTrial.DropClipped(pNo: Integer);
begin
  var Kept: TArray<string>:= nil;
  for var Warning in FPlan.Changes[pNo].Warnings do
    if not Warning.StartsWith(CLIPPED_LEAD) then
      Kept:= Kept + [Warning];
  FPlan.Changes[pNo].Warnings:= Kept;
end;

procedure TFontTrial.AddWarning(const pForm: TVisualForm; const pFinding: TVisualFinding; const pLead: string);
begin
  var No:= PlaceFor(pForm, pFinding.ObjNo);
  if (No <> NOBODY) and (PlaceIn(pForm.Objects[pFinding.ObjNo]) = No) then
    DropClipped(No);
  if No = NOBODY then
    No:= PlaceFor(pForm, pFinding.OtherNo);
  if No = NOBODY then
    No:= FirstPlace(pForm);
  FPlan.Changes[No].Warnings:= FPlan.Changes[No].Warnings + [Format('%s%s %s [%s]', [pLead, Where(pForm, pFinding.Line), pFinding.Text, pFinding.Rule])];
end;

{ One note per form and reason, not one per control. }
procedure TFontTrial.AddLost(const pForm: TVisualForm; const pItems: TArray<TVisualNotJudged>);
begin
  var Counts:= TDictionary<string, Integer>.Create;
  try
    for var Item in pItems do
    begin
      var Count:= 0;
      Counts.TryGetValue(Item.Why, Count);
      Counts.AddOrSetValue(Item.Why, Count + 1);
      if Count = 0 then
      begin
        var Total:= 0;
        for var Other in pItems do
          if Other.Why = Item.Why then
            Inc(Total);
        FPlan.Notes:= FPlan.Notes + [Format('%s: %d control(s) not checked with the new font: %s', [Where(pForm, 1), Total, Item.Why])];
      end;
    end;
  finally
    Counts.Free;
  end;
end;

{ What the Delphi of the project does with the TextHeight that stays; '' = nothing, or it is not known. }
function TFontTrial.LoadWarning(const pForm: TVisualForm; out pFits: Boolean): string;
begin
  var Text:= '';
  var Fits:= False;
  WhileChanged(pForm, [FChange] + FLoading,
    procedure
    begin
      for var Level in pForm.Load.Levels do
        if SameText(Level.Path, pForm.Path) then
        begin
          Fits:= Level.Stored = Level.Real;
          if Level.Scales then
            Text:= Format('TextHeight = %d stays, but a line of %s is %d px high: %s multiplies every control of the form by %d/%d when it loads it; store TextHeight = %d or Scaled = False',
              [Level.Stored, Level.FontText, Level.Real, CompilerDisplayName(pForm.Load.Compiler), Level.Real, Level.Stored, Level.Real]);
        end;
    end);
  pFits:= Fits;
  Result:= Text;
end;

{ Only at the form that stores the value: heirs take it from there. pIsNamed: the rule about it has a warning at this form already. }
procedure TFontTrial.AddTextHeight(const pForm: TVisualForm; pIsNamed: Boolean);
begin
  var No:= PlaceIn(pForm.Root);
  if (No = NOBODY) or not SameText(FPlan.Changes[No].FilePath, pForm.Path) or not FNoted.TryAdd(LowerCase(pForm.Path), True) then
    Exit;
  var Fits: Boolean;
  var Warning:= LoadWarning(pForm, Fits);
  if (Warning <> '') and not pIsNamed then
    FPlan.Changes[No].Warnings:= FPlan.Changes[No].Warnings + [Warning];
  if (Warning <> '') or Fits then
    Exit;
  var Note:= TextHeightNote(pForm, 0);
  if Note <> '' then
    FPlan.Changes[No].Notes:= FPlan.Changes[No].Notes + [Note];
end;

{ Two rules can fail on one control: it counts once. }
function ByControl(const pItems: TArray<TVisualNotJudged>): TArray<TVisualNotJudged>;
begin
  Result:= nil;
  var Last:= NO_OBJECT;
  for var Item in pItems do { sorted by control }
    if Item.ObjNo <> Last then
    begin
      Last:= Item.ObjNo;
      Result:= Result + [Item];
    end;
end;

procedure TFontTrial.CheckForm(const pForm: TVisualForm);
begin
  var Answer:= SimulateChange(pForm, [FChange], FChecks, FLoading);
  if not Answer.Touched then
    Exit;
  Answer.NoLonger:= ByControl(Answer.NoLonger);
  Inc(FPlan.Visual.Forms);
  Inc(FPlan.Visual.NewFindings, Length(Answer.New));
  Inc(FPlan.Visual.NotChecked, Length(Answer.NoLonger));
  var IsNamed:= False;
  for var Finding in Answer.New do
  begin
    AddWarning(pForm, Finding, '');
    IsNamed:= IsNamed or SameText(Finding.Rule, RULE_SCALED_AT_LOAD);
  end;
  for var Finding in Answer.Unsure do
    AddWarning(pForm, Finding, 'perhaps not new: ');
  AddLost(pForm, Answer.NoLonger);
  AddTextHeight(pForm, IsNamed);
end;

procedure AddVisualWarnings(var pPlan: TFontPlan; const pRun: TVisualRun; const pChecks: TArray<IVisualCheck>);
begin
  var Trial:= TFontTrial.Create(pPlan, pRun.Loading, pChecks);
  try
    if pPlan.FormEdits <> nil then
      pRun.ForEach(Trial.CheckForm);
    pPlan:= Trial.Plan;
    pPlan.Visual.Checked:= True;
  finally
    Trial.Free;
  end;
end;

end.
