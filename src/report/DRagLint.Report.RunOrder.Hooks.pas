unit DRagLint.Report.RunOrder.Hooks;

{ drag-lint 2.14 -- lane STARTEND314: `run-order`: what the units free at the end, whether a routine that can still run then uses it,
  and whether a hook that a unit sets is taken back anywhere in the program. }

interface

uses
  System.Generics.Collections, DRagLint.Report.RunOrder, DRagLint.Report.RunOrder.Code, DRagLint.Report.RunOrder.Units;

type
  /// <summary>What is known about a routine that can run after the finalizations.</summary>
  TLateUse = (luUnknown, luNothing, luFreed);

  /// <summary>Judges what can still run while and after the units are finalized.</summary>
  /// <remarks>Reads the units only. Everything is looked for one level deep and in unit variables: a class variable, a local variable that
  /// points to the same object, and a deeper call are not seen.</remarks>
  TLateRunJudge = class
  strict private
  type
    TGone = record
      Owner: TRunUnit;
      Name: string;
      Line: Integer;
      ByCompiler: Boolean;
    end;
    TSiteKind = (skSet, skReset, skOther);
    { hrCleared: somebody sets it to nil, whoever set it; hrTakenBack: this very hook is taken back }
    THookRemoval = (hrNone, hrCleared, hrTakenBack);
  var
    FUnits: TRunUnits;
    FGone: TList<TGone>;
    procedure AddFreed(pOwner: TRunUnit; const pRange: TCodeRange);
    procedure CollectGone(const pEnd: TArray<TRunStep>);
    function CodeOf(pUnit: TRunUnit): TRunCode;
    function BodyUse(pUnit: TRunUnit; const pBody: TCodeRange; out pText: string): Boolean;
    class function ArgumentsOf(const pCode: TRunCode; pAt: Integer): TArray<string>; static;
    class function NamesOne(const pWords, pWanted: TArray<string>): Boolean; static;
    class function CallWith(const pCode: TRunCode; const pRoutine: string; const pWords: TArray<string>): Integer; static;
    function IsRoutine(pUnit: TRunUnit; const pName: string): Boolean;
    function RoutinesOf(pUnit: TRunUnit; pHook, pAt: Integer): TArray<string>;
    class function SitesOf(const pCode: TRunCode; pHook: Integer): TArray<Integer>; static;
    function SiteKind(pUnit: TRunUnit; pHook, pAt: Integer): TSiteKind;
    function SavedIn(const pCode: TRunCode; pHook: Integer): TArray<string>;
    function RemovalAt(pOther, pSetter: TRunUnit; pHook, pSite, pAt: Integer; const pSaved: TArray<string>): THookRemoval;
    function TakesBack(pOther, pSetter: TRunUnit; pHook, pSite: Integer; const pSaved: TArray<string>; out pLine: Integer): THookRemoval;
    function RemovalOf(pUnit: TRunUnit; pHook, pSite: Integer; out pPlace: string): THookRemoval;
  public
    /// <param name="pUnits">The units of the program; must live longer than this object.</param>
    /// <param name="pEnd">The steps of the end: they name the variables that the compiler releases.</param>
    constructor Create(pUnits: TRunUnits; const pEnd: TArray<TRunStep>);
    destructor Destroy; override;
    /// <summary>What a routine and the routines it calls use that a finalization frees.</summary>
    /// <param name="pUnit">The unit that names the routine; nil = the program file.</param>
    /// <param name="pRoutine">The routine as named there.</param>
    /// <param name="pText">For luFreed: the variable, where it is used and where it is freed.</param>
    /// <returns>luUnknown when no source has the routine.</returns>
    function UseOf(pUnit: TRunUnit; const pRoutine: string; out pText: string): TLateUse;
    /// <summary>The hooks a unit sets and that need a word.</summary>
    /// <param name="pUnit">The unit; nil = the program file.</param>
    /// <returns>A warning when the hooked routine uses something that is freed and nothing takes the hook back. A note when it uses nothing
    /// of the kind, when that is not known, or when another unit takes the hook back or clears it at a moment the scan does not know.
    /// Nothing for a hook that its own unit takes back, or that another unit takes back and that is harmless.</returns>
    function HooksOf(pUnit: TRunUnit): TArray<TRunMark>;
    /// <summary>True for a source file that comes with Delphi.</summary>
    /// <param name="pFile">Full path.</param>
    /// <returns>True below the folder of RAD Studio.</returns>
    class function IsDelphiSource(const pFile: string): Boolean; static;
    /// <summary>True when the program asks for the variable first.</summary>
    /// <param name="pCode">The unit of the stretch.</param>
    /// <param name="pRange">The stretch.</param>
    /// <param name="pName">The variable.</param>
    /// <returns>True for Assigned(X), X = nil and X &lt;&gt; nil in the stretch.</returns>
    class function Guarded(const pCode: TRunCode; const pRange: TCodeRange; const pName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils, System.StrUtils;

type
  THookForm = (hfVariable, hfCall, hfSwitch, hfRecord);

  THookPair = record
    SetBy: string;
    RemovedBy: string; { '' = the same call or variable takes it back }
    Form: THookForm;
  end;

const
  HOOKS: array [0..11] of THookPair = (
    (SetBy: 'SetWindowsHookEx'; RemovedBy: 'UnhookWindowsHookEx'; Form: hfCall),
    (SetBy: 'SetWinEventHook'; RemovedBy: 'UnhookWinEvent'; Form: hfCall),
    (SetBy: 'AddVectoredExceptionHandler'; RemovedBy: 'RemoveVectoredExceptionHandler'; Form: hfCall),
    (SetBy: 'AddVectoredContinueHandler'; RemovedBy: 'RemoveVectoredContinueHandler'; Form: hfCall),
    (SetBy: 'SetUnhandledExceptionFilter'; RemovedBy: ''; Form: hfCall),
    (SetBy: 'SetConsoleCtrlHandler'; RemovedBy: ''; Form: hfSwitch), { the second argument says add or remove }
    (SetBy: 'SetMemoryManager'; RemovedBy: ''; Form: hfRecord),
    (SetBy: 'ExceptProc'; RemovedBy: ''; Form: hfVariable),
    (SetBy: 'ErrorProc'; RemovedBy: ''; Form: hfVariable),
    (SetBy: 'ExceptObjProc'; RemovedBy: ''; Form: hfVariable),
    (SetBy: 'RaiseExceptObjProc'; RemovedBy: ''; Form: hfVariable),
    (SetBy: 'AssertErrorProc'; RemovedBy: ''; Form: hfVariable));
  FIELD_VALUE = 4; { Manager . GetMem := Name }

constructor TLateRunJudge.Create(pUnits: TRunUnits; const pEnd: TArray<TRunStep>);
begin
  inherited Create;
  FUnits:= pUnits;
  FGone:= TList<TGone>.Create;
  CollectGone(pEnd);
end;

destructor TLateRunJudge.Destroy;
begin
  FGone.Free;
  inherited Destroy;
end;

function TLateRunJudge.CodeOf(pUnit: TRunUnit): TRunCode;
begin
  Result:= if Assigned(pUnit) then pUnit.Code else FUnits.ProgramCode;
end;

{ The unit variables that a stretch of their own unit frees or sets to nil. }
procedure TLateRunJudge.AddFreed(pOwner: TRunUnit; const pRange: TCodeRange);
var
  Gone: TGone;
begin
  for var Action: TCodeAction in pOwner.Code.Actions(pRange) do
  begin
    if not (Action.Kind in [caFree, caClear]) then Continue;
    for var Variable: TCodeVariable in pOwner.Code.Variables do
    begin
      if not SameText(Variable.Name, Action.Target) then Continue;
      Gone.Owner:= pOwner;
      Gone.Name:= Variable.Name;
      Gone.Line:= Action.Line;
      Gone.ByCompiler:= False;
      FGone.Add(Gone);
      Break;
    end;
  end;
end;

procedure TLateRunJudge.CollectGone(const pEnd: TArray<TRunStep>);
var
  Target: TRunUnit;
  Routine: TCodeRoutine;
  Gone: TGone;
begin
  for var Unit_: TRunUnit in FUnits.Order do
  begin
    if not Assigned(Unit_.Code) or not Unit_.Code.Final.Exists then Continue;
    AddFreed(Unit_, Unit_.Code.Final);
    for var Action: TCodeAction in Unit_.Code.Actions(Unit_.Code.Final) do
    begin
      if (Action.Kind <> caCall) or not FUnits.FindRoutine(Unit_, Action.Target, Target, Routine) then Continue;
      if Assigned(Target) then AddFreed(Target, Routine.Body);
    end;
  end;
  for var Step: TRunStep in pEnd do
  begin
    if Step.Kind <> rkGlobals then Continue;
    Gone.Owner:= FUnits.Find(Step.UnitName);
    if not Assigned(Gone.Owner) then Continue;
    Gone.Line:= Step.Line;
    Gone.ByCompiler:= True;
    for var Part: string in Step.Subject.Split([', ']) do
    begin
      var Colon: Integer:= Part.IndexOf(': I'); { an array that is released is empty, an interface is nil }
      if Colon < 0 then Continue;
      Gone.Name:= Part.Substring(0, Colon);
      FGone.Add(Gone);
    end;
  end;
end;

class function TLateRunJudge.IsDelphiSource(const pFile: string): Boolean;
begin
  Result:= pFile.ToLower.Contains('\embarcadero\studio\');
end;

class function TLateRunJudge.Guarded(const pCode: TRunCode; const pRange: TCodeRange; const pName: string): Boolean;
const
  BEHIND_NOT_EQUAL = 3; { X, <, > }
begin
  for var At: Integer in pCode.Places(pName) do
  begin
    if (At < pRange.From) or (At >= pRange.UpTo) then Continue;
    if pCode.IsWord(At - 1, '(') and pCode.IsWord(At - 2, 'Assigned') then Exit(True);
    if pCode.IsWord(At + 1, '<') and pCode.IsWord(At + BEHIND_NOT_EQUAL, 'nil') then Exit(True);
    if pCode.IsWord(At + 1, '=') and pCode.IsWord(At + 2, 'nil') then Exit(True);
  end;
  Result:= False;
end;

{ What one body uses. A variable counts when the unit of the body can see it. }
function TLateRunJudge.BodyUse(pUnit: TRunUnit; const pBody: TCodeRange; out pText: string): Boolean;
var
  Line: Integer;

  function Sees(pOwner: TRunUnit; const pName: string): Boolean;
  begin
    if pOwner = pUnit then Exit(True);
    for var Variable: TCodeVariable in CodeOf(pUnit).Variables do
      if SameText(Variable.Name, pName) then Exit(False);
    if not Assigned(pUnit) then Exit(True);
    for var Key: string in pUnit.UsedKeys do
      if SameText(Key, pOwner.Name) then Exit(True);
    Result:= False;
  end;

begin
  pText:= '';
  var Code: TRunCode:= CodeOf(pUnit);
  for var Gone: TGone in FGone do
  begin
    if not Code.Mentions(pBody, Gone.Name, Line) then Continue;
    if not Sees(Gone.Owner, Gone.Name) or Guarded(Code, pBody, Gone.Name) then Continue;
    pText:= Format('%s (%s(%d)), which %s at the end of %s (%s(%d))', [Gone.Name, if Assigned(pUnit) then pUnit.FileName else FUnits.ProgramFile, Line,
      if Gone.ByCompiler then 'the compiler releases' else 'is freed', Gone.Owner.Name, Gone.Owner.FileName, Gone.Line]);
    Exit(True);
  end;
  Result:= False;
end;

function TLateRunJudge.UseOf(pUnit: TRunUnit; const pRoutine: string; out pText: string): TLateUse;
var
  Owner, Deeper: TRunUnit;
  Routine, Called: TCodeRoutine;
begin
  pText:= '';
  if not FUnits.FindRoutine(pUnit, pRoutine, Owner, Routine) then Exit(luUnknown);
  if BodyUse(Owner, Routine.Body, pText) then Exit(luFreed);
  for var Action: TCodeAction in CodeOf(Owner).Actions(Routine.Body) do
  begin
    if (Action.Kind <> caCall) or not FUnits.FindRoutine(Owner, Action.Target, Deeper, Called) then Continue;
    if BodyUse(Deeper, Called.Body, pText) then Exit(luFreed);
  end;
  Result:= luNothing;
end;

{ ---- hooks ---- }

function TLateRunJudge.IsRoutine(pUnit: TRunUnit; const pName: string): Boolean;
var
  Owner: TRunUnit;
  Routine: TCodeRoutine;
begin
  Result:= (pName <> '') and FUnits.FindRoutine(pUnit, pName, Owner, Routine);
end;

{ The words between the brackets behind a name, without the commas between them. }
class function TLateRunJudge.ArgumentsOf(const pCode: TRunCode; pAt: Integer): TArray<string>;
const
  MOST_WORDS = 60;
var
  Depth: Integer;
begin
  Result:= nil;
  Depth:= 0;
  for var I: Integer:= pAt + 1 to pAt + MOST_WORDS do
  begin
    if pCode.IsWord(I, '(') then Inc(Depth)
    else if pCode.IsWord(I, ')') then Dec(Depth)
    else if not pCode.IsWord(I, ',') then Result:= Result + [pCode.Word(I)];
    if Depth <= 0 then Break;
  end;
end;

{ Where the hook is set or taken back by the same means. }
class function TLateRunJudge.SitesOf(const pCode: TRunCode; pHook: Integer): TArray<Integer>;
begin
  Result:= nil;
  var Behind: string:= if HOOKS[pHook].Form = hfVariable then ':=' else '(';
  for var At: Integer in pCode.Places(HOOKS[pHook].SetBy) do
  begin
    if pCode.IsWord(At - 1, 'function') or pCode.IsWord(At - 1, 'procedure') then Continue;
    if pCode.IsWord(At + 1, Behind) then Result:= Result + [At];
  end;
end;

{ The routines that a site hooks in, as far as the source names them. }
function TLateRunJudge.RoutinesOf(pUnit: TRunUnit; pHook, pAt: Integer): TArray<string>;
var
  Names: TArray<string>;
begin
  Result:= nil;
  var Code: TRunCode:= CodeOf(pUnit);
  case HOOKS[pHook].Form of
    hfVariable:
      Names:= [Code.Word(if Code.IsWord(pAt + 2, '@') then pAt + 2 + 1 else pAt + 2)];
    hfRecord:
      for var Argument: string in ArgumentsOf(Code, pAt) do
        for var At: Integer in Code.Places(Argument) do
          if Code.IsWord(At + 1, '.') and Code.IsWord(At + 2 + 1, ':=') then
            Names:= Names + [Code.Word(if Code.IsWord(At + FIELD_VALUE, '@') then At + FIELD_VALUE + 1 else At + FIELD_VALUE)];
  else
    Names:= ArgumentsOf(Code, pAt);
  end;
  for var Name: string in Names do
    if IsRoutine(pUnit, Name) and not MatchText(Name, Result) then Result:= Result + [Name];
end;

function TLateRunJudge.SiteKind(pUnit: TRunUnit; pHook, pAt: Integer): TSiteKind;
begin
  var Code: TRunCode:= CodeOf(pUnit);
  if HOOKS[pHook].Form = hfSwitch then
    Exit(if MatchText('False', ArgumentsOf(Code, pAt)) then skReset else skSet);
  if (HOOKS[pHook].Form = hfVariable) and Code.IsWord(pAt + 2, 'nil') then Exit(skReset);
  if (HOOKS[pHook].Form = hfCall) and (HOOKS[pHook].RemovedBy = '') and MatchText('nil', ArgumentsOf(Code, pAt)) then Exit(skReset);
  Result:= if (RoutinesOf(pUnit, pHook, pAt) <> nil) or (HOOKS[pHook].RemovedBy <> '') then skSet else skOther;
end;

{ The variables that hold what must be put back: Old := ExceptProc, Old := SetWindowsHookEx(..), GetMemoryManager(Old). }
function TLateRunJudge.SavedIn(const pCode: TRunCode; pHook: Integer): TArray<string>;
begin
  Result:= nil;
  for var At: Integer in pCode.Places(HOOKS[pHook].SetBy) do
    if pCode.IsWord(At - 1, ':=') then Result:= Result + [pCode.Word(At - 2)];
  if HOOKS[pHook].Form = hfRecord then
    for var At: Integer in pCode.Places('GetMemoryManager') do Result:= Result + ArgumentsOf(pCode, At);
end;

class function TLateRunJudge.NamesOne(const pWords, pWanted: TArray<string>): Boolean;
begin
  for var Word: string in pWords do
    if MatchText(Word, pWanted) then Exit(True);
  Result:= False;
end;

{ The line of the first call of a routine that names one of the words, 0 = none. }
class function TLateRunJudge.CallWith(const pCode: TRunCode; const pRoutine: string; const pWords: TArray<string>): Integer;
begin
  for var At: Integer in pCode.Places(pRoutine) do
    if pCode.IsWord(At + 1, '(') and NamesOne(ArgumentsOf(pCode, At), pWords) then Exit(pCode.LineAt(At));
  Result:= 0;
end;

{ What another unit does to the hook by the means that set it. An old value that the other unit has kept for itself does not count: it
  puts back what was there before its own hook. }
function TLateRunJudge.RemovalAt(pOther, pSetter: TRunUnit; pHook, pSite, pAt: Integer; const pSaved: TArray<string>): THookRemoval;
begin
  var Code: TRunCode:= CodeOf(pOther);
  var Words: TArray<string>:= ArgumentsOf(Code, pAt);
  if HOOKS[pHook].Form = hfVariable then Words:= [Code.Word(pAt + 2)];
  var IsReset: Boolean:= SiteKind(pOther, pHook, pAt) = skReset;
  if IsReset and (HOOKS[pHook].Form <> hfSwitch) then Exit(hrCleared);
  var Wanted: TArray<string>:= if IsReset then RoutinesOf(pSetter, pHook, pSite) else pSaved;
  Result:= if NamesOne(Words, Wanted) then hrTakenBack else hrNone;
end;

function TLateRunJudge.TakesBack(pOther, pSetter: TRunUnit; pHook, pSite: Integer; const pSaved: TArray<string>; out pLine: Integer): THookRemoval;
begin
  var Code: TRunCode:= CodeOf(pOther);
  var Setter: TRunCode:= CodeOf(pSetter);
  Result:= hrNone;
  pLine:= 0;
  if HOOKS[pHook].RemovedBy <> '' then
    pLine:= CallWith(Code, HOOKS[pHook].RemovedBy, pSaved)
  else if (HOOKS[pHook].Form = hfSwitch) and not MatchText('True', ArgumentsOf(Setter, pSite)) and (Setter.RoutineAt(pSite) <> '') then
    pLine:= CallWith(Code, Setter.RoutineAt(pSite), ['False']); { a routine that hands its own parameter on: Install(False) somewhere }
  if pLine > 0 then Exit(hrTakenBack);
  if HOOKS[pHook].RemovedBy <> '' then Exit;
  for var At: Integer in SitesOf(Code, pHook) do
  begin
    var Found: THookRemoval:= RemovalAt(pOther, pSetter, pHook, pSite, At, pSaved);
    if Found <= Result then Continue;
    Result:= Found;
    pLine:= Code.LineAt(At);
  end;
end;
function TLateRunJudge.RemovalOf(pUnit: TRunUnit; pHook, pSite: Integer; out pPlace: string): THookRemoval;
var
  Line: Integer;
  Saved: TArray<string>;

  { Asks one other unit; the place of a real removal replaces that of a mere clearing. }
  procedure Ask(pOther: TRunUnit; const pFile: string);
  begin
    var Found: THookRemoval:= TakesBack(pOther, pUnit, pHook, pSite, Saved, Line);
    if Found <= Result then Exit;
    Result:= Found;
    pPlace:= Format('%s(%d)', [pFile, Line]);
  end;

begin
  Result:= hrNone;
  pPlace:= '';
  var Code: TRunCode:= CodeOf(pUnit);
  Saved:= SavedIn(Code, pHook);
  { in the unit itself every other way counts, whatever it names }
  if (HOOKS[pHook].RemovedBy <> '') and (Code.Places(HOOKS[pHook].RemovedBy) <> nil) then Exit(hrTakenBack);
  for var At: Integer in SitesOf(Code, pHook) do
    if (At <> pSite) and (SiteKind(pUnit, pHook, At) <> skSet) then Exit(hrTakenBack);
  if TakesBack(pUnit, pUnit, pHook, pSite, Saved, Line) <> hrNone then Exit(hrTakenBack);
  if Assigned(pUnit) then Ask(nil, FUnits.ProgramFile);
  for var Other: TRunUnit in FUnits.Order do
  begin
    if (Other = pUnit) or not Assigned(Other.Code) then Continue;
    if IsDelphiSource(Other.FileName) then Continue; { System.SysUtils clears its own hooks, long after the unit that set this one }
    if Result = hrTakenBack then Break;
    Ask(Other, Other.FileName);
  end;
end;

function TLateRunJudge.HooksOf(pUnit: TRunUnit): TArray<TRunMark>;
var
  Mark: TRunMark;
  Place, Text, Used: string;
begin
  Result:= nil;
  var Code: TRunCode:= CodeOf(pUnit);
  for var Hook: Integer:= Low(HOOKS) to High(HOOKS) do
  begin
    var Site: Integer:= -1;
    for var At: Integer in SitesOf(Code, Hook) do
    begin
      var Kind: TSiteKind:= SiteKind(pUnit, Hook, At);
      if Kind = skReset then Continue;
      if (HOOKS[Hook].Form = hfVariable) and (Kind = skOther) then Continue; { a saved value is put back }
      Site:= At;
      Break;
    end;
    if Site < 0 then Continue;
    var Use: TLateUse:= luUnknown;
    var Routines: TArray<string>:= RoutinesOf(pUnit, Hook, Site);
    for var Routine: string in Routines do
    begin
      Use:= UseOf(pUnit, Routine, Used);
      if Use <> luFreed then Continue;
      Text:= Format('its routine %s uses %s', [Routine, Used]);
      Break;
    end;
    var Removal: THookRemoval:= RemovalOf(pUnit, Hook, Site, Place);
    if (Removal = hrTakenBack) and ((Use <> luFreed) or (Place = '')) then Continue;
    if Use = luNothing then Text:= Format('no unit variable that a finalization frees is used in %s, looked at one level deep', [string.Join(', ', Routines)])
    else if Use = luUnknown then Text:= 'what the hooked routine uses is not known';
    Mark.Kind:= rmHook;
    Mark.IsWarning:= (Use = luFreed) and (Removal = hrNone);
    var Fate: string;
    case Removal of
      hrTakenBack: Fate:= 'it is taken back at ' + Place + ', and whether that is early enough is not known';
      hrCleared: Fate:= 'this unit never takes it back; it is cleared at ' + Place + ', and when that runs is not known';
    else
      Fate:= 'no unit outside Delphi''s own takes it back';
    end;
    Mark.Text:= Format('%s is set here; %s; %s', [HOOKS[Hook].SetBy, Fate, Text]);
    Mark.FileName:= if Assigned(pUnit) then pUnit.FileName else FUnits.ProgramFile;
    Mark.Line:= Code.LineAt(Site);
    Result:= Result + [Mark];
  end;
end;

end.
