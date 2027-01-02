unit DRagLint.Refactor.FormRealignProject;

{ drag-lint 2.10 -- Form Check, lane FORM-V14: the forms of a project for `form-realign`. Asks the rules for the findings, turns each
  into the ways to repair it, and says where the code or another form decides the place of a control. Reads only. }

interface

uses
  System.SysUtils,
  System.Types,
  DRagLint.Refactor.FormRealign,
  DRagLint.Report.FormSource,
  DRagLint.V151.Api,
  DRagLint.Visual.Text;

type
  /// <summary>One control of a picture.</summary>
  TRealignShape = record
    /// <summary>Its name inside the form.</summary>
    Key: string;
    /// <summary>Its place in the client area of the form.</summary>
    Box: TRect;
    /// <summary>Drawn as: form, frame (group box, panel, pages), label, button, check, field.</summary>
    Look: string;
    /// <summary>The caption; '' when it is not known.</summary>
    Text: string;
    /// <summary>The text box, in the client area of the form; empty when the text was not measured.</summary>
    TextBox: TRect;
    /// <summary>The font of the text.</summary>
    Font: TVisualFont;
    /// <summary>Does the plan change it?</summary>
    Changed: Boolean;
  end;

  /// <summary>A form as a list of rectangles, a parent before its children.</summary>
  TRealignPicture = TArray<TRealignShape>;

  /// <summary>The plan of one form with its look before and after.</summary>
  TRealignFormPlan = record
    /// <summary>The plan.</summary>
    Plan: TRealignPlan;
    /// <summary>The form as it is.</summary>
    Before: TRealignPicture;
    /// <summary>The form with the planned numbers.</summary>
    After: TRealignPicture;
  end;

/// <summary>The rules whose findings form-realign repairs. Form Check has more
/// rules; a report of the plan says that they were not looked at.</summary>
/// <returns>Rule ids.</returns>
function RealignRules: TArray<string>;

/// <summary>Plans the repairs of all forms of a project.</summary>
/// <param name="pCtx">The project; Store must be a SQLite index.</param>
/// <param name="pLimits">How far a form may grow.</param>
/// <param name="pOnly">A form file or its name without path, more than one with a semicolon between them; '' for all forms.</param>
/// <param name="pIsOurs">Says whether a form belongs to the project and not to a library it uses; nil = every form does.</param>
/// <param name="pGaps">Receives those of the forms asked for that were not read or only partly. They are named by NameFormGaps too.</param>
/// <returns>One plan for every form with a finding. Nothing is written. In a form with a gap and in one that Delphi cannot load nothing
/// is repaired.</returns>
/// <exception cref="EVisualClassTable">rules\visual-classes.json is missing or damaged.</exception>
function PlanProjectRealign(const pCtx: TV151ProjectCtx; const pLimits: TRealignLimits; const pOnly: string; const pIsOurs: TPredicate<string>;
  out pGaps: TArray<TFormGap>): TArray<TRealignFormPlan>;

implementation

uses
  System.Generics.Collections,
  System.Math,
  System.RegularExpressions,
  DRagLint.Core.NameRegEx,
  System.StrUtils,
  DRagLint.Index.Freshness,
  DRagLint.V270.Support,
  DRagLint.V300.VisualCut,
  DRagLint.V300.VisualLoad,
  DRagLint.V300.VisualOutside,  // dl:unit DRagLint.V300.VisualOutside accepted -- the name of the rule belongs to that unit
  DRagLint.V300.VisualOverlap,  // dl:unit DRagLint.V300.VisualOverlap accepted -- the names of these constants belong to that unit
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate,
  DRagLint.Visual.TextPlace,
  DRagLint.Visual.WindowSize;

const
  UNIT_EXTENSION = '.pas';
  SELF_NAME = 'self';
  { no edit of one line is higher with a font of up to 18 points }
  EDIT_HEIGHT = 40;
  USUAL_HEIGHT = 24;
  PLACE_NAMES: array[0..7] of string = ('left', 'top', 'width', 'height', 'align', 'anchors', 'anchorx', 'anchory');
  SCALING: array[0..3] of string = ('scaleby', 'scaleforppi', 'changescale', 'scalecontrols');
  FORM_SIZE: array[0..5] of string = ('width', 'height', 'clientwidth', 'clientheight', 'setbounds', 'boundsrect');
  { written without a name in front, these are the form's own place on the screen unless a with statement is around them }
  FORM_PLACE: array[0..2] of string = ('left', 'top', 'parent');
  OF_FORM = ' of the form';
  LIST_OF_CONTROLS: array[0..1] of string = ('controls[', 'components[');
  SQL_PLACES = 'SELECT f.path, LOWER(r.name_text), LOWER(COALESCE(r.receiver_text, '''')), COALESCE(r.receiver_type_text, ''''), r.start_line, COALESCE(s.impl_start_line, 1) FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE ((r.kind = ''write'' OR r.access_mode = ''write'') AND LOWER(r.name_text) IN ' +
    '(''left'', ''top'', ''width'', ''height'', ''align'', ''anchors'', ''boundsrect'', ''clientwidth'', ''clientheight'', ''parent'')) ' +
    'OR LOWER(r.name_text) IN (''setbounds'', ''scaleby'', ''scaleforppi'', ''changescale'', ''scalecontrols'')';

type
  { a place in code that sets where a control is }
  TPlaceWrite = record
    FilePath, Name, Receiver, TypeName: string;
    { its line and the first line of the routine it is in }
    Line, RoutineLine: Integer;
    { the last name of the receiver }
    function Target: string;
  end;

  { a control that code places: one of the form at hand, or one that code makes inside Home }
  TPlacedInCode = record
    Obj: TVisualObject;
    Home: TVisualObject;
    Sentence: string;
    { the code gives it a size that is not smaller than the one of the form file, so what fits into it in the file fits there too }
    NotSmaller: Boolean;
    { raOnlyWide or raOnlyHigh when the code changes one axis only }
    Only: TRealignAllowances;
  end;

  THost = class(TInterfacedObject, IRealignHost) // dl:ok high-response@ed94 -- REVIEWED 2027-01-01 FORMS320: it answers the planner from the index, the source and the fonts, one short method each
  strict private
    FRun: TVisualRun; { not owned }
    FOverlaps: IVisualLabelOverlaps;
    FRooms: IVisualRoomSeeker;
    FIndex: TIndexReader;
    FWrites: TObjectDictionary<string, TList<TPlaceWrite>>; { by the lower-case path of the unit }
    FChanged: TDictionary<string, Boolean>;                 { units that are newer than the index }
    FPlaced: TList<TPlacedInCode>;                          { filled by FormObstacle, for that form }
    FSized: string;                                         { the sentence when code sets the size of that form }
    FGone: TArray<string>;                                  { findings of the form at hand that are none after loading }
    function AllNeeds(const pForm: TVisualForm): TArray<TRealignNeed>;
    procedure LoadWrites;
    function InWith(const pWrite: TPlaceWrite): Boolean;
    function SetsPlace(const pForm: TVisualForm; const pWrite: TPlaceWrite; out pControl: TVisualObject): string;
    function SetsFromOutside(const pForm: TVisualForm; const pWrite: TPlaceWrite; out pControl: TVisualObject): string;
    function IsNotSmaller(const pForm: TVisualForm; const pWrite: TPlaceWrite; const pObj: TVisualObject): Boolean;
    function HomesOf(const pForm: TVisualForm; const pWrite: TPlaceWrite): TArray<TVisualObject>;
    function CodeObstacle(const pObj: TVisualObject; pAllow: TRealignAllowances): TRealignRefusal;
    procedure AddContainers(const pForm: TVisualForm; const pNeeds: TList<TRealignNeed>);
    procedure AddOverlaps(const pForm: TVisualForm; const pNeeds: TList<TRealignNeed>);
    function HeirObstacle(const pForm: TVisualForm; const pObj: TVisualObject): TRealignRefusal;
  public
    constructor Create(const pCtx: TV151ProjectCtx; const pRun: TVisualRun);
    destructor Destroy; override;
    procedure LeaveOutWhatLoadingCures(const pForm: TVisualForm);
    procedure TakeAll;
    function ScalesInCode(const pForm: TVisualForm): TRealignRefusal;
    function Needs(const pForm: TVisualForm): TArray<TRealignNeed>;
    function PlaceOf(const pForm: TVisualForm; const pObj: TVisualObject): TVisualRect;
    function FormObstacle(const pForm: TVisualForm): TRealignRefusal;
    function ControlObstacle(const pForm: TVisualForm; const pObj: TVisualObject; pAllow: TRealignAllowances): TRealignRefusal;
    function NarrowWays(const pForm: TVisualForm; const pObj: TVisualObject): TArray<TRealignWay>;
  end;

  TProject = class
  strict private
    FRun: TVisualRun;
    FReal: THost;        { FHost as the class }
    FHost: IRealignHost;
    FLoad: IVisualCheck; { dfm-scaled-at-load }
    FWindowButtons: IVisualWindowButtons;
    FLimits: TRealignLimits;
    FOnly: string;
    FIsOurs: TPredicate<string>;
    FPlans: TList<TRealignFormPlan>;
    function IsAsked(const pPath: string): Boolean;
    function PlanScaled(const pForm: TVisualForm; out pItem: TRealignItem; out pScaled: TRealignScaled): Boolean;
    procedure PlanForm(const pForm: TVisualForm);
    procedure PlanWindow(const pForm: TVisualForm; const pLost: TPoint; const pButtons: TArray<TVisualFinding>; var pPlan: TRealignPlan);
    function DrawnBox(const pForm: TVisualForm; const pObj: TVisualObject; out pBox: TRect; out pOrigin: TPoint): Boolean;
    function PictureOf(const pForm: TVisualForm; const pPlan: TRealignPlan): TRealignPicture;
  public
    constructor Create(const pCtx: TV151ProjectCtx; const pLimits: TRealignLimits; const pOnly: string; const pIsOurs: TPredicate<string>);
    destructor Destroy; override;
    function Plans: TArray<TRealignFormPlan>;
    function Gaps: TArray<TFormGap>;
  end;

{ ---------- the code of the project ---------- }

function TPlaceWrite.Target: string;
begin
  var Parts:= Receiver.Split(['.']);
  Result:= if Parts = nil then '' else Parts[High(Parts)].Trim;
end;

{ The units beside the form and the forms it takes values from. }
function UnitsOf(const pForm: TVisualForm): TArray<string>;
begin
  Result:= [LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION))];
  for var Prop in pForm.Root.Props do
  begin
    var Beside:= LowerCase(ChangeFileExt(Prop.Path, UNIT_EXTENSION));
    if not MatchStr(Beside, Result) then
      Result:= Result + [Beside];
  end;
end;

constructor THost.Create(const pCtx: TV151ProjectCtx; const pRun: TVisualRun);
begin
  inherited Create;
  FRun:= pRun;
  FOverlaps:= TV300VisualOverlapRules.LabelOverlapsOf(pRun);
  FRooms:= TV300VisualOutsideRules.RoomSeekerOf(pRun);
  FIndex:= TIndexReader.Create(pCtx.Store);
  FWrites:= TObjectDictionary<string, TList<TPlaceWrite>>.Create([doOwnsValues]);
  FChanged:= TDictionary<string, Boolean>.Create;
  FPlaced:= TList<TPlacedInCode>.Create;
  for var Path in ChangedFilePaths(pCtx.Store) do
    FChanged.AddOrSetValue(LowerCase(Path), True);
  LoadWrites;
end;

destructor THost.Destroy;
begin
  FPlaced.Free;
  FChanged.Free;
  FWrites.Free;
  FIndex.Free;
  inherited;
end;

procedure THost.LoadWrites;
begin
  if not FIndex.Ready then
    Exit;
  var Query:= FIndex.Open(SQL_PLACES, []);
  try
    while not Query.Eof do
    begin
      var Write: TPlaceWrite;
      Write.FilePath:= LowerCase(Query.Fields[0].AsString);
      Write.Name:= Query.Fields[1].AsString;
      Write.Receiver:= Query.Fields[2].AsString.Trim;
      Write.TypeName:= Query.Fields[3].AsString;
      Write.Line:= Query.Fields[4].AsInteger;
      Write.RoutineLine:= Query.Fields[5].AsInteger;
      var Writes: TList<TPlaceWrite>;
      if not FWrites.TryGetValue(Write.FilePath, Writes) then
      begin
        Writes:= TList<TPlaceWrite>.Create;
        FWrites.Add(Write.FilePath, Writes);
      end;
      Writes.Add(Write);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ Is there a with statement before the write in its routine? }
function THost.InWith(const pWrite: TPlaceWrite): Boolean;
begin
  Result:= False;
  for var Place in FIndex.TextOf(pWrite.FilePath).Places('with') do
    if not Place.InText and (Place.Line >= pWrite.RoutineLine) and (Place.Line <= pWrite.Line) then
      Exit(True);
end;

{ The control of the form an object name stands for; nil also for a component that has no place. }
function ControlNamed(const pForm: TVisualForm; const pName: string): TVisualObject;
begin
  Result:= nil;
  if pName = '' then
    Exit;
  for var Obj in pForm.Objects do
    if (Obj.Parent <> nil) and SameText(Obj.ObjName, pName) and (Obj.Facts.Role <> vrNonVisual) then
      Exit(Obj);
end;

{ What a write in a unit of the form sets; '' when it is no place of a control. pControl: the only control it is about, when that is known. }
function THost.SetsPlace(const pForm: TVisualForm; const pWrite: TPlaceWrite; out pControl: TVisualObject): string;
begin
  Result:= '';
  pControl:= nil;
  var Target:= pWrite.Target;
  var OfForm: Boolean:= (Target = '') or (Target = SELF_NAME) or SameText(Target, pForm.Root.ObjName);
  if MatchStr(pWrite.Name, SCALING) then
    Exit('it calls ' + pWrite.Name);
  if OfForm then
  begin
    if MatchStr(pWrite.Name, FORM_SIZE) then
      Result:= 'it sets ' + pWrite.Name + OF_FORM
    else if (Target = '') and (not MatchStr(pWrite.Name, FORM_PLACE) or InWith(pWrite)) then
      Result:= 'it sets ' + pWrite.Name + ' of the form or, in a with statement, of a control';
    Exit;
  end;
  pControl:= ControlNamed(pForm, Target);
  if pControl <> nil then
    Exit(Format('it sets %s of %s', [pWrite.Name, pControl.ObjName]));
  if pForm.Find(Target) <> nil then
    Exit; { a component without a place }
  if ContainsText(pWrite.Receiver, LIST_OF_CONTROLS[0]) or ContainsText(pWrite.Receiver, LIST_OF_CONTROLS[1]) then
    Exit(Format('it sets %s of controls in a loop', [pWrite.Name]));
  if pWrite.TypeName <> '' then
  begin
    if FRun.Classes.FactsOf(pWrite.TypeName, pForm.Path).Role not in [vrUnknown, vrNonVisual, vrForm] then
      Result:= Format('it sets %s of a control (%s)', [pWrite.Name, pWrite.Receiver]);
  end
  else if MatchStr(pWrite.Name, ['align', 'anchors', 'setbounds', 'boundsrect']) then
    Result:= Format('it sets %s of %s, which may be a control', [pWrite.Name, pWrite.Receiver]);
end;

{ Does the line give the control a Width or Height that is a plain number and not smaller than the one of the form file? Only for a form that Delphi does not scale:
  in another one the number of the file grows with the screen and the one in the code does not. }
function THost.IsNotSmaller(const pForm: TVisualForm; const pWrite: TPlaceWrite; const pObj: TVisualObject): Boolean;
const
  ASSIGNED = '\b%s\s*\.\s*%s\s*:=\s*';
  A_NUMBER = '(\d+)\s*(?:;|\belse\b|\bend\b)';
begin
  if not MatchStr(pWrite.Name, ['width', 'height']) or (pForm.Root.Flag('Scaled') <> vaNo) then
    Exit(False);
  var Stored:= pObj.Number(pWrite.Name);
  var Code:= FIndex.TextOf(pWrite.FilePath).CodeOf(pWrite.Line, pWrite.Line);
  var Head:= Format(ASSIGNED, [TRegEx.Escape(pObj.ObjName), pWrite.Name]);
  var Numbers:= TRegEx.Matches(Code, Head + A_NUMBER, [roIgnoreCase]);
  Result:= Stored.Known and (Numbers.Count > 0) and (Numbers.Count = TRegEx.Matches(Code, Head, [roIgnoreCase]).Count);
  for var Number in Numbers do
    Result:= Result and (StrToIntDef(Number.Groups[1].Value, -1) >= Stored.Value);
end;

{ The controls of the form that become the parent of what the write is about, from the Parent assignments of the same name in its unit.
  nil when there is none or when one is not known. }
function THost.HomesOf(const pForm: TVisualForm; const pWrite: TPlaceWrite): TArray<TVisualObject>;
const
  ASSIGN = ':=';
begin
  Result:= nil;
  for var Item in FWrites[pWrite.FilePath] do
  begin
    if (Item.Name <> 'parent') or (Item.Receiver <> pWrite.Receiver) then
      Continue;
    var Code:= FIndex.TextOf(Item.FilePath).CodeOf(Item.Line, Item.Line);
    var Parts:= LowerCase(Code).Split([ASSIGN, ';']);
    var Value:= if Length(Parts) > 1 then Parts[1].Trim else '';
    if Value.StartsWith(SELF_NAME + '.') then
      Value:= Value.Substring(SELF_NAME.Length + 1);
    var Home:= if (Value = SELF_NAME) or SameText(Value, pForm.Root.ObjName) then pForm.Root else ControlNamed(pForm, Value);
    if Home = nil then
    begin
      Result:= nil;
      Exit;
    end;
    Result:= Result + [Home];
  end;
end;

{ Another unit: only `Form1.Label1.Left` and `Form1.Width` are about this form. }
function THost.SetsFromOutside(const pForm: TVisualForm; const pWrite: TPlaceWrite; out pControl: TVisualObject): string;
begin
  Result:= '';
  pControl:= nil;
  var Parts:= pWrite.Receiver.Split(['.']);
  if (pForm.Root.ObjName = '') or not MatchText(pForm.Root.ObjName, Parts) then
    Exit;
  if SameText(pWrite.Target, pForm.Root.ObjName) then
  begin
    if MatchStr(pWrite.Name, FORM_SIZE) or MatchStr(pWrite.Name, SCALING) then
      Result:= pWrite.Name + OF_FORM;
    Exit;
  end;
  pControl:= ControlNamed(pForm, pWrite.Target);
  if pControl <> nil then
    Result:= pWrite.Name + ' of ' + pControl.ObjName;
end;

{ The axis a write is about; [] when it can change both. }
function AxisOf(const pWrite: TPlaceWrite): TRealignAllowances;
begin
  if MatchStr(pWrite.Name, ['left', 'width', 'clientwidth']) then
    Result:= [raOnlyWide]
  else if MatchStr(pWrite.Name, ['top', 'height', 'clientheight']) then
    Result:= [raOnlyHigh]
  else
    Result:= [];
end;

function THost.FormObstacle(const pForm: TVisualForm): TRealignRefusal;
begin
  Result:= TRealignRefusal.None;
  FPlaced.Clear;
  FSized:= '';
  if FRun.Tree.HasGap(pForm.Path) then
    Exit(TRealignRefusal.Make(rrFormFile, 'the form file was not read to its end, so what else is in the form is not known'));
  if FRun.Tree.FormOf(pForm.Path).Utf16 then
    Exit(TRealignRefusal.Make(rrFormFile, 'the form is UTF-16; Delphi loads a form in ANSI or UTF-8 only: save it as one of these first'));
  var Placed:= Default(TPlacedInCode);
  var Units:= UnitsOf(pForm);
  for var CodeUnit in Units do
  begin
    var Name:= ExtractFileName(CodeUnit);
    if FChanged.ContainsKey(CodeUnit) then
      Exit(TRealignRefusal.Make(rrIndexOld, Name + ' is newer than the index: run drag-lint index first'));
    var Writes: TList<TPlaceWrite>;
    if FWrites.TryGetValue(CodeUnit, Writes) then
      for var Write in Writes do
      begin
        var What:= SetsPlace(pForm, Write, Placed.Obj);
        if What = '' then
          Continue;
        Placed.Sentence:= Format('the code of %s decides where controls are: %s', [Name, What]);
        if What.EndsWith(OF_FORM) then
        begin
          FSized:= Placed.Sentence;
          Continue;
        end;
        if Placed.Obj = nil then
        begin
          var Homes:= if Write.Receiver = '' then nil else HomesOf(pForm, Write);
          if Homes = nil then
            Exit(TRealignRefusal.Make(rrCodeSetsPlace, Placed.Sentence));
          for var Home in Homes do
          begin
            Placed.Home:= Home;
            FPlaced.Add(Placed);
          end;
          Placed.Home:= nil;
          Continue;
        end;
        Placed.NotSmaller:= IsNotSmaller(pForm, Write, Placed.Obj);
        Placed.Only:= AxisOf(Write);
        FPlaced.Add(Placed);
        Placed.NotSmaller:= False;
        Placed.Only:= [];
      end;
  end;
  for var Pair in FWrites do
    if not MatchStr(Pair.Key, Units) then
      for var Write in Pair.Value do
      begin
        var What:= SetsFromOutside(pForm, Write, Placed.Obj);
        if What = '' then
          Continue;
        Placed.Sentence:= Format('%s sets %s', [ExtractFileName(Pair.Key), What]);
        if What.EndsWith(OF_FORM) then
        begin
          FSized:= Placed.Sentence;
          Continue;
        end;
        FPlaced.Add(Placed);
      end;
end;

{ ---------- controls ---------- }

{ Does the size of the form reach the room the control is in? Not when a frame around it keeps its place and size. }
function DependsOnForm(const pObj: TVisualObject): Boolean;
begin
  var Up:= pObj.Parent;
  while (Up <> nil) and (Up.Parent <> nil) do
  begin
    if SameText(Up.Align, 'alNone') and (Up.Anchors = [anLeft, anTop]) then
      Exit(False);
    Up:= Up.Parent;
  end;
  Result:= True;
end;

{ Code that places the control, one beside it, or a frame around it: the numbers of the form file are not the last word there. }
function THost.CodeObstacle(const pObj: TVisualObject; pAllow: TRealignAllowances): TRealignRefusal;
begin
  Result:= TRealignRefusal.None;
  if (FSized <> '') and DependsOnForm(pObj) then
    Exit(TRealignRefusal.Make(rrCodeSetsPlace, FSized));
  for var Placed in FPlaced do
  begin
    if (if Placed.Home <> nil then Placed.Home else Placed.Obj.Parent) = pObj.Parent then
      Exit(TRealignRefusal.Make(rrCodeSetsPlace, Placed.Sentence));
    if (Placed.Home <> nil) or (raLarger in pAllow) and Placed.NotSmaller or (Placed.Only * pAllow <> []) then
      Continue;
    var Up:= pObj.Parent;
    while (Up <> nil) and (Up <> Placed.Obj) do
      Up:= Up.Parent;
    if Up <> nil then
      Exit(TRealignRefusal.Make(rrCodeSetsPlace, Placed.Sentence));
  end;
end;

{ Another form that takes this control and gives it a place of its own, or puts controls of its own beside it. }
function THost.HeirObstacle(const pForm: TVisualForm; const pObj: TVisualObject): TRealignRefusal;
begin
  Result:= TRealignRefusal.None;
  var Source:= FRun.Tree.FormOf(pForm.Path);
  if (Source = nil) or (pObj.Parent = nil) then
    Exit;
  for var Heir in FRun.Tree.HeirsOf(Source, pObj.Key) do
  begin
    var Outer:= Copy(Heir.Key, 1, Heir.Key.Length - pObj.Key.Length) + pObj.Parent.Key;
    if pObj.Parent.Parent = nil then
      Outer:= Copy(Heir.Key, 1, Heir.Key.Length - pObj.Key.Length).TrimRight(['.']);
    for var I:= 0 to High(Heir.Form.Objects) do
    begin
      if SameText(Heir.Form.Keys[I], Heir.Key) then
        for var Name in PLACE_NAMES do
          if Heir.Form.Value(I, Name) <> '' then
            Exit(TRealignRefusal.Make(rrHeir, Format('%s sets %s of %s itself', [ExtractFileName(Heir.Form.Path), Name, pObj.Key])));
      if (Heir.Form.Parents[I] >= 0) and SameText(Heir.Form.Keys[Heir.Form.Parents[I]], Outer) and Heir.Form.Visual[I] and
        SameText(Heir.Form.Objects[I].ObjKind, 'object') then
        Exit(TRealignRefusal.Make(rrHeir, Format('%s puts %s beside %s', [ExtractFileName(Heir.Form.Path), Heir.Form.Objects[I].Name, pObj.Key])));
    end;
  end;
end;

function THost.ControlObstacle(const pForm: TVisualForm; const pObj: TVisualObject; pAllow: TRealignAllowances): TRealignRefusal;
begin
  Result:= CodeObstacle(pObj, pAllow);
  if not Result.Refused then
    Result:= HeirObstacle(pForm, pObj);
  if Result.Refused or (pObj.Facts.Role not in [vrLabel, vrStaticText]) or (pObj.Flag('AutoSize') = vaNo) or not SameText(pObj.Align, 'alNone') then
    Exit;
  var Place:= FRun.PlaceOf(pForm, pObj);
  if pObj.Shown <> vsShown then
    Exit;
  if not Place.Known then
    Result:= TRealignRefusal.Make(rrSizeNotKnown, Format('where %s ends is not known: %s', [pObj.Key, Place.Why]))
  else if FRun.ChangedInCode(pForm, pObj) then
    Result:= TRealignRefusal.Make(rrSizeNotKnown, Format('where %s ends is not known: code changes its text or font', [pObj.Key]));
end;

{ The largest place of a control whose file stores everything but the height, as many edits with AutoSize do: down to the end of the parent.
  An edit whose AutoSize gives the height ends after EDIT_HEIGHT unless it has a large font of its own.
  Known, with Why set. What fits beside this box fits beside the control. }
function AtMost(const pForm: TVisualForm; const pObj: TVisualObject; const pWhy: string): TVisualRect;
begin
  Result:= TVisualRect.NotKnown(pWhy);
  if pObj.Parent = nil then
    Exit;
  var Room:= if pObj.Parent = pForm.Root then RoomForRepair(pForm) else pObj.Parent.Client;
  if not Room.Known or not SameText(pObj.Align, 'alNone') or pObj.Has('Height') then
    Exit;
  var Left:= pObj.Number('Left');
  var Top:= pObj.Number('Top');
  var Width:= pObj.Number('Width');
  if not (Left.Known and Top.Known and Width.Known) then
    Exit;
  var Bottom:= Max(Top.Value + 1, Room.Rect.Bottom);
  if (pObj.Facts.Role = vrEdit) and (pObj.Flag('AutoSize') = vaYes) and not pObj.Has('Font.Height') and not pObj.Has('Style.Font.Height') then
    Bottom:= Min(Bottom, Top.Value + EDIT_HEIGHT);
  Result:= TVisualRect.Make(TRect.Create(Left.Value, Top.Value, Left.Value + Width.Value, Bottom));
  Result.Why:= pWhy;
end;

function THost.PlaceOf(const pForm: TVisualForm; const pObj: TVisualObject): TVisualRect;
begin
  Result:= pObj.Bounds;
  { the model gives a DevExpress edit without a stored height the smallest one of all looks; nothing may be moved into the pixels that a larger look needs }
  if not Result.Known or (pObj.Facts.Role = vrEdit) and (pObj.Height.Origin = voAssumed) then
    Result:= AtMost(pForm, pObj, if Result.Known then pObj.Height.Why else Result.Why);
  if (pObj.Facts.Role not in [vrLabel, vrStaticText, vrCheck]) or (pObj.Flag('AutoSize') <> vaYes) or not SameText(pObj.Align, 'alNone') then
    Exit;
  var Place:= FRun.PlaceOf(pForm, pObj);
  if Place.Known then
    Result:= TVisualRect.Make(Place.Bounds)
  else if not Result.Known then
    Result:= TVisualRect.NotKnown(Place.Why);
end;

{ ---------- findings and ways ---------- }

function RealignRules: TArray<string>;
begin
  Result:= [RULE_TEXT_CUT, RULE_CAPTION_CUT, RULE_LABEL_OVERLAP, RULE_SCALED_AT_LOAD, RULE_OUTSIDE_PARENT, RULE_CUT_AT_OPEN];
end;

function BothWays(pAcross, pDown: Integer): TRealignWay;
begin
  Result:= TRealignWay.Enlarge(raAcross, pAcross);
  Include(Result.Axes, raDown);
  Result.Grow[raDown]:= pDown;
end;

{ A text of one line becomes wider, one of several lines higher; the other way round when that does not work. }
function WaysOf(const pRun: TVisualRun; const pObj: TVisualObject; const pPlace: TVisualTextPlace; const pCut: TVisualCut): TArray<TRealignWay>;
begin
  var Across:= pPlace.Size.Width - pPlace.Room.Width;
  var Down:= pPlace.Size.Height - pPlace.Room.Height;
  if not pPlace.Style.WordWrap or (pCut.Kind = ckWidth) then
  begin
    if pCut.Kind <> ckWidth then
    begin
      Result:= [TRealignWay.Enlarge(raDown, Max(1, Down))];
      Exit;
    end;
    Result:= [TRealignWay.Enlarge(raAcross, Max(1, Across))];
    if (Down > 0) and (pObj.Facts.Role <> vrGroup) then
      Result:= Result + [BothWays(Max(1, Across), Down)];
    Exit;
  end;
  Result:= [TRealignWay.Enlarge(raDown, Max(1, Down))];
  var Style:= pPlace.Style;
  Style.WordWrap:= False;
  var Whole:= pRun.Meter.Measure(pPlace.Font.Font, pPlace.Text, Style);
  if not Whole.Measured or (Whole.Width <= pPlace.Room.Width) or (Whole.Height > pPlace.Room.Height + 1) then
    Exit;
  var Wider:= TRealignWay.Enlarge(raAcross, Whole.Width - pPlace.Room.Width);
  if pPlace.Room.Height < 2 * pPlace.Size.LineHeight then
    Result:= [Wider] + Result
  else
    Result:= Result + [Wider];
end;

{ The step is looked for pixel by pixel: where a text breaks does not follow from its size. }
function THost.NarrowWays(const pForm: TVisualForm; const pObj: TVisualObject): TArray<TRealignWay>;
const
  AT_A_HYPHEN = 8; { a text that has room as one line can still be broken; it stays whole with a little more }
begin
  Result:= nil;
  var Place: TVisualTextPlace;
  var Cut: TVisualCut;
  var NotJudged: string;
  if not TV300VisualCutRules.FindCut(FRun, pForm, pObj, Place, Cut, NotJudged) or not Place.Style.WordWrap or (Cut.Kind = ckWidth) then
    Exit;
  var Style:= Place.Style;
  Style.WordWrap:= False;
  var Whole:= FRun.Meter.Measure(Place.Font.Font, Place.Text, Style);
  if not Whole.Measured then
    Exit;
  Style:= Place.Style;
  for var More:= 1 to Max(0, Whole.Width - Place.Room.Width) + AT_A_HYPHEN do
  begin
    Style.BoxWidth:= Place.Style.BoxWidth + More;
    var Size:= FRun.Meter.Measure(Place.Font.Font, Place.Text, Style);
    if Size.Measured and (Size.Height <= Place.Room.Height) and (Size.Width <= Place.Room.Width + More) then
      Exit(TArray<TRealignWay>.Create(TRealignWay.Enlarge(raAcross, More)));
  end;
end;

{ What dfm-label-overlap finds; the label can be repaired when the other control starts behind it. }
procedure THost.AddOverlaps(const pForm: TVisualForm; const pNeeds: TList<TRealignNeed>);
begin
  for var Overlap in FOverlaps.Find(pForm) do
  begin
    var Need:= Default(TRealignNeed);
    Need.Rule:= RULE_LABEL_OVERLAP;
    Need.Obj:= Overlap.Obj;
    Need.Other:= Overlap.Other;
    Need.Text:= Overlap.Text;
    var Ink:= Overlap.Ink;
    var Box:= Overlap.Target;
    if (Box.Left > Ink.Left) and (Box.Left > Overlap.Place.Bounds.Left) then
      Need.Ways:= [TRealignWay.PushAway(raAcross)];
    if (Box.Top > Ink.Top) and (Box.Top > Overlap.Place.Bounds.Top) then
      if Ink.Bottom - Box.Top < Ink.Right - Box.Left then
        Need.Ways:= [TRealignWay.PushAway(raDown)] + Need.Ways
      else
        Need.Ways:= Need.Ways + [TRealignWay.PushAway(raDown)];
    pNeeds.Add(Need);
  end;
end;

{ The ways for a container that cuts pRoom.Obj off. A control tied to the edge it passes is pulled in, or the container grows and the control stays where the file says; then
  all controls of the container count at once, because the second time they would follow the edge. One that lies wholly outside is not pulled in: the container is the mistake. }
function ContainerWays(const pRooms: TArray<TVisualRoomWanted>; const pRoom: TVisualRoomWanted): TArray<TRealignWay>;
begin
  var Way:= Default(TRealignWay);
  Way.Grow[raAcross]:= Max(pRoom.Across, pRoom.Tied.X);
  Way.Grow[raDown]:= Max(pRoom.Down, pRoom.Tied.Y);
  for var Axis:= Low(TRealignAxis) to High(TRealignAxis) do
    if Way.Grow[Axis] > 0 then
      Include(Way.Axes, Axis);
  var Inside:= Way;
  if pRoom.Tied.X > 0 then
    Include(Inside.Inward, raAcross);
  if pRoom.Tied.Y > 0 then
    Include(Inside.Inward, raDown);
  var Across: Integer:= Way.Grow[raAcross];
  var Down: Integer:= Way.Grow[raDown];
  var IsAway:= False;
  for var Other in pRooms do
    if (Other.Parent = pRoom.Parent) and (Other.Why = '') then
    begin
      Across:= Max(Across, Max(Other.Across, Other.Tied.X));
      Down:= Max(Down, Max(Other.Down, Other.Tied.Y));
      if Other.Tied <> TPoint.Zero then
        Way.Stay:= Way.Stay + [Other.Obj];
      IsAway:= IsAway or Other.Away;
    end;
  if Way.Stay <> nil then
  begin
    Way.Grow[raAcross]:= Across;
    Way.Grow[raDown]:= Down;
  end;
  Result:= [Way];
  if (Inside.Inward <> []) and not IsAway then
    Result:= [Inside, Way];
end;

{ What dfm-control-outside-parent and dfm-control-cut-at-open find: the container has to grow. }
procedure THost.AddContainers(const pForm: TVisualForm; const pNeeds: TList<TRealignNeed>);
begin
  var Rooms:= FRooms.Wanted(pForm);
  for var Room in Rooms do
  begin
    var Need:= Default(TRealignNeed);
    Need.Rule:= Room.Rule;
    Need.Obj:= Room.Obj;
    Need.Text:= Room.Text;
    Need.Container:= Room.Parent;
    Need.NoWay:= Room.Why;
    if Room.Why = '' then
      Need.Ways:= ContainerWays(Rooms, Room);
    pNeeds.Add(Need);
  end;
end;

{ A form that its Delphi multiplies when it is loaded, and that stays so: a text that has its room then needs no repair. Asked for every form anew. }
procedure THost.LeaveOutWhatLoadingCures(const pForm: TVisualForm);
begin
  FGone:= nil;
  if FRun.Loading = nil then
    Exit;
  var Loaded: TArray<string>:= nil;
  var Scaled:= False;
  WhileChanged(pForm, FRun.Loading,
    procedure
    begin
      Scaled:= pForm.Load.Scaled;
      if Scaled then
        for var Need in AllNeeds(pForm) do
          Loaded:= Loaded + [Need.Id];
    end);
  if not Scaled then
    Exit;
  for var Need in AllNeeds(pForm) do
    if not MatchStr(Need.Id, Loaded) then
      FGone:= FGone + [Need.Id];
end;

procedure THost.TakeAll;
begin
  FGone:= nil;
end;

{ Code that multiplies the controls itself may do it because of what the loading did. }
function THost.ScalesInCode(const pForm: TVisualForm): TRealignRefusal;
begin
  Result:= TRealignRefusal.None;
  for var CodeUnit in UnitsOf(pForm) do
  begin
    var Writes: TList<TPlaceWrite>;
    if not FWrites.TryGetValue(CodeUnit, Writes) then
      Continue;
    for var Write in Writes do
      if MatchStr(Write.Name, SCALING) then
        Exit(TRealignRefusal.Make(rrCodeSetsPlace, Format('the code of %s scales controls itself: it calls %s', [ExtractFileName(CodeUnit), Write.Name])));
  end;
end;
function THost.Needs(const pForm: TVisualForm): TArray<TRealignNeed>;
begin
  Result:= nil;
  for var Need in AllNeeds(pForm) do
    if not MatchStr(Need.Id, FGone) then
      Result:= Result + [Need];
end;

function THost.AllNeeds(const pForm: TVisualForm): TArray<TRealignNeed>;
begin
  var Found:= TList<TRealignNeed>.Create;
  try
    for var Obj in pForm.Objects do
    begin
      var Place: TVisualTextPlace;
      var Cut: TVisualCut;
      var NotJudged: string;
      if (Obj.Parent <> nil) and TV300VisualCutRules.FindCut(FRun, pForm, Obj, Place, Cut, NotJudged) then
      begin
        var Need:= Default(TRealignNeed);
        Need.Rule:= TV300VisualCutRules.RuleOf(Obj);
        Need.Obj:= Obj;
        Need.Text:= TV300VisualCutRules.Describe(Place, Cut);
        Need.Ways:= WaysOf(FRun, Obj, Place, Cut);
        Found.Add(Need);
      end;
    end;
    AddOverlaps(pForm, Found);
    AddContainers(pForm, Found);
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

{ ---------- the project ---------- }

constructor TProject.Create(const pCtx: TV151ProjectCtx; const pLimits: TRealignLimits; const pOnly: string; const pIsOurs: TPredicate<string>);
begin
  inherited Create;
  FLimits:= pLimits;
  FOnly:= pOnly;
  FIsOurs:= pIsOurs;
  FPlans:= TList<TRealignFormPlan>.Create;
  FRun:= TVisualRun.Create(pCtx);
  if pLimits.Compiler > 0 then
    FRun.Compiler:= pLimits.Compiler;
  FReal:= THost.Create(pCtx, FRun);
  FHost:= FReal;
  FLoad:= TV300VisualLoadRules.CheckOf(FRun);
  FWindowButtons:= TV300VisualOutsideRules.WindowButtonsOf(FRun);
end;

destructor TProject.Destroy;
begin
  FLoad:= nil;
  FWindowButtons:= nil;
  FHost:= nil;
  FRun.Free;
  FPlans.Free;
  inherited;
end;

function LookOf(const pObj: TVisualObject): string;
begin
  case pObj.Facts.Role of
    vrForm: Result:= 'form';
    vrGroup, vrPanel, vrPages, vrPage, vrScroll, vrLayout, vrRepeater, vrDecoration, vrBar: Result:= 'frame';
    vrLabel, vrStaticText, vrDataText: Result:= 'label';
    vrButton: Result:= 'button';
    vrCheck: Result:= 'check';
  else
    Result:= 'field';
  end;
end;

{ Of a page control one page is drawn: the first one with a finding, else the one the form opens with. }
function DrawnPages(const pForm: TVisualForm; const pPlan: TRealignPlan): TDictionary<TVisualObject, TVisualObject>;
begin
  Result:= TDictionary<TVisualObject, TVisualObject>.Create;
  for var Item in pPlan.Items do
  begin
    var Up:= pForm.Find(Item.Key);
    while (Up <> nil) and (Up.Parent <> nil) do
    begin
      if (Up.Facts.Role = vrPage) and not Result.ContainsKey(Up.Parent) then
        Result.Add(Up.Parent, Up);
      Up:= Up.Parent;
    end;
  end;
  for var Obj in pForm.Objects do
    if (Obj.Facts.Role = vrPage) and (Obj.Parent <> nil) and (Obj.OnActivePage = vaYes) and not Result.ContainsKey(Obj.Parent) then
      Result.Add(Obj.Parent, Obj);
end;

function IsDrawn(const pObj: TVisualObject; const pPages: TDictionary<TVisualObject, TVisualObject>): Boolean;
begin
  Result:= pObj.Shown = vsShown;
  var Up:= pObj;
  while Result and (Up.Parent <> nil) do
  begin
    var Page: TVisualObject;
    if Up.Facts.Role = vrPage then
      Result:= pPages.TryGetValue(Up.Parent, Page) and (Page = Up);
    Up:= Up.Parent;
  end;
end;

{ Where the client area of the parent starts on the form; seen from the control or from one beside it. }
function OriginOf(const pObj: TVisualObject; out pOrigin: TPoint): Boolean;
begin
  var Around: TArray<TVisualObject>:= [pObj];
  Around:= Around + pObj.Parent.Children.ToArray;
  for var Child in Around do
    if Child.OnForm.Known and Child.Bounds.Known then
    begin
      pOrigin:= Child.OnForm.Rect.TopLeft - Child.Bounds.Rect.TopLeft;
      Exit(True);
    end;
  Result:= False;
end;

{ The place of a control in the picture. A height the form file does not store is drawn as the one of a usual edit. }
function TProject.DrawnBox(const pForm: TVisualForm; const pObj: TVisualObject; out pBox: TRect; out pOrigin: TPoint): Boolean;
begin
  pOrigin:= TPoint.Zero;
  pBox:= pObj.OnForm.Rect;
  if pObj.Parent = nil then
    Exit(pObj.OnForm.Known);
  var Real:= FHost.PlaceOf(pForm, pObj);
  if not Real.Known or not OriginOf(pObj, pOrigin) then
    Exit(pObj.OnForm.Known);
  pBox:= Real.Rect;
  if Real.Why <> '' then
    pBox.Height:= Min(pBox.Height, USUAL_HEIGHT);
  pBox.Offset(pOrigin);
  Result:= True;
end;

function TProject.PictureOf(const pForm: TVisualForm; const pPlan: TRealignPlan): TRealignPicture;
begin
  Result:= nil;
  var Changed:= TDictionary<string, Boolean>.Create;
  var Pages:= DrawnPages(pForm, pPlan);
  try
    for var Change in pPlan.Changes do
      Changed.AddOrSetValue(Change.Key, True);
    for var Obj in pForm.Objects do
    begin
      var Shape:= Default(TRealignShape);
      var Origin: TPoint;
      if not IsDrawn(Obj, Pages) or not DrawnBox(pForm, Obj, Shape.Box, Origin) then
        Continue;
      Shape.Key:= Obj.Key;
      Shape.Look:= LookOf(Obj);
      Shape.Changed:= Changed.ContainsKey(Obj.Key);
      if Obj.Parent <> nil then
      begin
        var Place:= FRun.PlaceOf(pForm, Obj);
        if Place.Known then
        begin
          Shape.Text:= Place.Text;
          Shape.TextBox:= Place.Box;
          Shape.TextBox.Offset(Origin);
          Shape.Font:= Place.Font.Font;
        end;
      end;
      Result:= Result + [Shape];
    end;
  finally
    Pages.Free;
    Changed.Free;
  end;
end;

function TProject.IsAsked(const pPath: string): Boolean;
begin
  Result:= FOnly = '';
  for var Name in FOnly.Split([';']) do
    Result:= Result or MatchText(Name.Trim, [pPath, ExtractFileName(pPath), ChangeFileExt(ExtractFileName(pPath), '')]) or SameText(ExpandFileName(Name.Trim), pPath);
end;

{ Makes a number of the form itself larger. The plan can have changed it already. False = it is not written in this file. }
function EnlargeForm(const pForm: TVisualForm; const pProp: string; pPixels: Integer; var pPlan: TRealignPlan): Boolean;
begin
  if pPixels = 0 then
    Exit(True);
  for var I:= 0 to High(pPlan.Changes) do
    if (pPlan.Changes[I].Key = '') and SameText(pPlan.Changes[I].Prop, pProp) then
    begin
      Inc(pPlan.Changes[I].NewValue, pPixels);
      Exit(True);
    end;
  var Prop: TVisualProp;
  var Change: TRealignChange;
  Result:= pForm.Root.Find(pProp, Prop) and SameText(Prop.Path, pForm.Path) and TryStrToInt(Prop.Text, Change.OldValue);
  if not Result then
    Exit;
  Change.Key:= '';
  Change.Prop:= Prop.Name;
  Change.Item:= 0;
  Change.Line:= Prop.Line;
  Change.NewValue:= Change.OldValue + pPixels;
  pPlan.Changes:= [Change] + pPlan.Changes;
end;

{ The window gets the pixels its frame took. No control moves: tried on 111 real forms, this cures 180 of 181 findings; moving the buttons is possible for
  144 of them, the others stand behind something else. Greater outer numbers also survive when an old Delphi stores the form again, ClientWidth does not. }
procedure TProject.PlanWindow(const pForm: TVisualForm; const pLost: TPoint; const pButtons: TArray<TVisualFinding>; var pPlan: TRealignPlan);
const
  LIMITS: array[TRealignAxis] of string = ('Constraints.MaxWidth', 'Constraints.MaxHeight');
begin
  if pButtons = nil then
    Exit;
  var Refusal:= FHost.FormObstacle(pForm);
  if Refusal.Reason = rrCodeSetsPlace then
    Refusal:= TRealignRefusal.None; { such code finds the room again that it was written for }
  for var Limit in LIMITS do
    if not Refusal.Refused and (StrToIntDef(pForm.Root.Text(Limit), 0) > 0) then
      Refusal:= TRealignRefusal.Make(rrFormTooSmall, 'the form sets ' + Limit);
  if not Refusal.Refused then
  begin
    var Whole:= pPlan;
    Whole.Changes:= Copy(pPlan.Changes);
    if EnlargeForm(pForm, 'Height', pLost.Y, Whole) and EnlargeForm(pForm, 'Width', pLost.X, Whole) then
      pPlan:= Whole
    else
      Refusal:= TRealignRefusal.Make(rrNotInThisFile, 'the size of the form is not written in this file');
  end;
  for var Button in pButtons do
  begin
    var Item:= Default(TRealignItem);
    Item.Rule:= Button.Rule;
    Item.Key:= Button.Key;
    Item.Line:= Button.Line;
    Item.Text:= Button.Text.TrimRight(['.']);
    Item.Refusal:= Refusal;
    if not Refusal.Refused then
      Item.Moves:= [rmForm];
    pPlan.Items:= pPlan.Items + [Item];
  end;
end;

{ What dfm-scaled-at-load finds at this form, and where its file gets Scaled = False. An heir takes the value of its ancestor, so an ancestor that is
  multiplied comes first. }
function TProject.PlanScaled(const pForm: TVisualForm; out pItem: TRealignItem; out pScaled: TRealignScaled): Boolean;
begin
  pItem:= Default(TRealignItem);
  pScaled:= Default(TRealignScaled);
  var Found: TArray<TVisualFinding>:= nil;
  var Above:= '';
  if FRun.Loading <> nil then
    WhileChanged(pForm, FRun.Loading,
      procedure
      begin
        for var Level in pForm.Load.Levels do
          if Level.Scales and not SameText(Level.Path, pForm.Path) and (Above = '') then
            Above:= ExtractFileName(Level.Path);
        var Look:= TVisualLook.Create;
        try
          FLoad.Look(pForm, Look);
          Found:= Look.Findings.ToArray;
        finally
          Look.Free;
        end;
      end);
  Result:= Found <> nil;
  if not Result then
    Exit;
  pItem.Rule:= RULE_SCALED_AT_LOAD;
  pItem.Line:= Found[0].Line;
  pItem.Text:= Found[0].Text.TrimRight(['.']);
  if Above <> '' then
    pItem.Refusal:= TRealignRefusal.Make(rrNotInThisFile, Format('it is multiplied as %s already: Scaled = False belongs into that file', [Above]))
  else
    pItem.Refusal:= FHost.FormObstacle(pForm);
  if pItem.Refusal.Reason = rrCodeSetsPlace then
    pItem.Refusal:= FReal.ScalesInCode(pForm); { a place that code gives is one of the designer, no multiplied one }
  if pItem.Refusal.Refused then
    Exit;
  for var Name in ['Scaled', 'PixelsPerInch', 'TextHeight'] do
  begin
    var Prop: TVisualProp;
    if not pForm.Root.Find(Name, Prop) or not SameText(Prop.Path, pForm.Path) then
      Continue;
    pScaled.Line:= Prop.Line;
    pScaled.Next:= Prop.Name;
    pItem.Moves:= [rmScaled];
    Exit;
  end;
end;

procedure TProject.PlanForm(const pForm: TVisualForm);
begin
  if (pForm.Root = nil) or not IsAsked(pForm.Path) then
    Exit;
  if Assigned(FIsOurs) and not FIsOurs(pForm.Path) then
    Exit;
  var Item: TRealignFormPlan;
  var Load: TRealignItem;
  var Scaled: TRealignScaled;
  var IsLoad:= PlanScaled(pForm, Load, Scaled);
  { with Scaled = False the numbers of the file are the ones the user sees }
  if Scaled.Line = 0 then
    FReal.LeaveOutWhatLoadingCures(pForm)
  else
    FReal.TakeAll;
  { the picture before needs the findings to choose the pages; without a finding there is no plan at all }
  var Probe:= Default(TRealignPlan);
  for var Need in FHost.Needs(pForm) do
  begin
    var Row:= Default(TRealignItem);
    Row.Key:= Need.Obj.Key;
    Probe.Items:= Probe.Items + [Row];
  end;
  var Lost: TPoint;
  var Buttons:= FWindowButtons.AtBorder(pForm, Lost);
  for var Button in Buttons do
  begin
    var Row:= Default(TRealignItem);
    Row.Key:= Button.Key;
    Probe.Items:= Probe.Items + [Row];
  end;
  if (Probe.Items = nil) and not IsLoad then
    Exit;
  Item.Before:= PictureOf(pForm, Probe);
  Item.Plan:= PlanFormRealign(pForm, FHost, FLimits);
  PlanWindow(pForm, Lost, Buttons, Item.Plan);
  if IsLoad then
  begin
    Item.Plan.Items:= [Load] + Item.Plan.Items;
    Item.Plan.Scaled:= Scaled;
  end;
  Item.After:= PictureOf(pForm, Item.Plan);
  FPlans.Add(Item);
end;

function TProject.Gaps: TArray<TFormGap>;
begin
  Result:= NameFormGaps(FRun.Tree.Gaps,
    function(pPath: string): Boolean
    begin
      Result:= IsAsked(pPath) and (not Assigned(FIsOurs) or FIsOurs(pPath));
    end);
end;

function TProject.Plans: TArray<TRealignFormPlan>;
begin
  FRun.ForEach(PlanForm);
  Result:= FPlans.ToArray;
end;

function PlanProjectRealign(const pCtx: TV151ProjectCtx; const pLimits: TRealignLimits; const pOnly: string; const pIsOurs: TPredicate<string>;
  out pGaps: TArray<TFormGap>): TArray<TRealignFormPlan>;
begin
  var Project:= TProject.Create(pCtx, pLimits, pOnly, pIsOurs);
  try
    Result:= Project.Plans;
    pGaps:= Project.Gaps;
  finally
    Project.Free;
  end;
end;

end.