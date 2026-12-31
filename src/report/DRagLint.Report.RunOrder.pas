unit DRagLint.Report.RunOrder;

{ drag-lint 2.14 -- lane STARTEND314: `run-order`: what a program runs before Application.Run and after it returns, step by step
  in the order of the run. The unit order is DRagLint.Core.UnitOrder over the uses clauses of the chosen build; the order inside
  a unit and the steps around the units follow System._InitExe, InitUnits, _Halt0 and FinalizeUnits of Delphi 13. Both were
  checked against programs that log themselves (tests\fixtures\run-order), Win32 and Win64. }

interface

uses
  System.SysUtils, System.Generics.Collections, DRagLint.Report.RunOrder.Code, DRagLint.Report.RunOrder.Units;

type
  /// <summary>What a step is.</summary>
  TRunStepKind = (rkSystem, rkClassInit, rkInit, rkMain, rkRun, rkExitProc, rkFinal, rkGlobals, rkClassFinal);

  /// <summary>The kinds of risk a step can carry.</summary>
  TRunMarkKind = (rmThread, rmUsedAfterFinal, rmHook);

  /// <summary>One risk at one place.</summary>
  TRunMark = record
    Kind: TRunMarkKind;
    /// <summary>True: the source shows that something is used after it was freed. False: a note, no harm is shown.</summary>
    IsWarning: Boolean;
    Text: string;
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Why the content of a called routine is not listed.</summary>
  TRunStop = (
    /// <summary>It is listed, or it is no call.</summary>
    rsFollowed,
    /// <summary>It lies deeper than the depth asked for.</summary>
    rsTooDeep,
    /// <summary>The same step has listed it already, or the routine calls itself.</summary>
    rsListedBefore,
    /// <summary>It is called by a routine of Delphi's own sources.</summary>
    rsInsideDelphi,
    /// <summary>No body was found: a method called through an object, a routine of Windows, a unit without source.</summary>
    rsNotFound);

  /// <summary>One action of a step, with what the called routine does itself.</summary>
  TRunAction = record
    Action: TCodeAction;
    /// <summary>The file Action.Line belongs to.</summary>
    FileName: string;
    /// <summary>The routine that is called, when its source was found; '' otherwise.</summary>
    CalledFile: string;
    CalledLine: Integer;
    /// <summary>What it does, down to the depth asked for. The lines belong to CalledFile.</summary>
    Inner: TArray<TRunAction>;
    /// <summary>For a call: why Inner is empty although the routine may do something.</summary>
    Stop: TRunStop;
    /// <summary>How many more actions the routine has than Inner lists.</summary>
    LeftOut: Integer;
  end;

  /// <summary>What was not followed on one side of the report.</summary>
  TRunNotFollowed = record
    /// <summary>Calls per reason; rsFollowed is not counted.</summary>
    Calls: array [TRunStop] of Integer;
    /// <summary>The routines below the depth, each once, in the order of the run.</summary>
    TooDeep: TArray<string>;
    /// <summary>Actions that long routines have more than are listed.</summary>
    LeftOut: Integer;
  end;

  /// <summary>One step of the start or the end of the program.</summary>
  TRunStep = record
    Kind: TRunStepKind;
    /// <summary>What runs, for a reader.</summary>
    Title: string;
    /// <summary>The unit; '' for a step of Windows or the RTL.</summary>
    UnitName: string;
    /// <summary>The class of a class constructor or destructor, or the exit procedure.</summary>
    Subject: string;
    /// <summary>'' when there is no source.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>True for a unit of the project itself.</summary>
    IsOwn: Boolean;
    /// <summary>False when the place is known and the content is not.</summary>
    ContentKnown: Boolean;
    /// <summary>False when the step may be missing in the run or stand at another place; Note says why.</summary>
    Certain: Boolean;
    Note: string;
    Actions: TArray<TRunAction>;
    Marks: TArray<TRunMark>;
  end;

  /// <summary>The whole answer.</summary>
  TRunOrderReport = record
    ProgramFile: string;
    Platform_: string;
    Config: string;
    Defines: TArray<string>;
    /// <summary>True when the main block calls Application.Run.</summary>
    HasRun: Boolean;
    /// <summary>All units, first initialized first.</summary>
    UnitNames: TArray<string>;
    /// <summary>Units of UnitNames without source.</summary>
    WithoutSource: TArray<string>;
    /// <summary>From the start of the process to Application.Run, or to the end of the main block without it.</summary>
    StartSteps: TArray<TRunStep>;
    /// <summary>From the return of Application.Run, or the end of the main block, to the end of the process.</summary>
    EndSteps: TArray<TRunStep>;
    /// <summary>How many calls deep the steps were followed.</summary>
    Depth: Integer;
    StartNotFollowed: TRunNotFollowed;
    EndNotFollowed: TRunNotFollowed;
    /// <summary>What the answer does not cover.</summary>
    Limits: TArray<string>;
  end;

/// <summary>Reads the program and works out both ends of its run.</summary>
/// <param name="pOptions">The build that is meant.</param>
/// <returns>The report. Read-only: writes no file and opens no index.</returns>
/// <exception cref="EFileNotFoundException">There is no program file.</exception>
/// <exception cref="EArgumentException">The file is a package or a library.</exception>
function BuildRunOrder(const pOptions: TRunOrderOptions): TRunOrderReport;

implementation

uses
  System.StrUtils, DRagLint.Report.RunOrder.Marks;

const
  BEHIND_AT_SIGN = 3; { ExitProc := @Name }
  MAX_INNER = 12;

type
  { Works out one report. }
  TRunOrderBuilder = class
  strict private
    FUnits: TRunUnits;
    FReport: TRunOrderReport;
    FStart: TList<TRunStep>;
    FEnd: TList<TRunStep>;
    FBeforeRun: TCodeRange;
    FAfterRun: TCodeRange;
    FRunLine: Integer;
    FListed: TDictionary<string, Boolean>; { the bodies the present step has listed }
    function ActionsOf(pUnit: TRunUnit; const pRange: TCodeRange; const pCaller: string; pLevel: Integer): TArray<TRunAction>;
    procedure Follow(pUnit: TRunUnit; const pCaller: string; pLevel: Integer; var pAction: TRunAction);
    class procedure Count(const pActions: TArray<TRunAction>; var pNotFollowed: TRunNotFollowed);
    class function NotFollowedIn(const pSteps: TArray<TRunStep>): TRunNotFollowed;
    function NewStep(pKind: TRunStepKind; const pTitle: string; pUnit: TRunUnit; const pRange: TCodeRange; const pCaller: string = ''): TRunStep;
    class function SystemStep(const pTitle, pNote: string): TRunStep;
    procedure SplitMain;
    procedure AddClassSteps(pUnit: TRunUnit; pFinal: Boolean; pTo: TList<TRunStep>);
    procedure AddUnitStart(pUnit: TRunUnit);
    procedure AddUnitEnd(pUnit: TRunUnit; const pCode: TRunCode);
    procedure AddGlobals(pUnit: TRunUnit; const pCode: TRunCode);
    procedure AddExitProcs;
    procedure AddStart;
    procedure AddEnd;
    function ClassIsNamed(pUnit: TRunUnit; const pClassName: string): Boolean;
    function ExitProcPlace(pUnit: TRunUnit; pAt: Integer): Integer;
  public
    constructor Create(const pOptions: TRunOrderOptions);
    destructor Destroy; override;
    function Build: TRunOrderReport;
  end;

constructor TRunOrderBuilder.Create(const pOptions: TRunOrderOptions);
begin
  inherited Create;
  FStart:= TList<TRunStep>.Create;
  FEnd:= TList<TRunStep>.Create;
  FListed:= TDictionary<string, Boolean>.Create;
  FUnits:= TRunUnits.Create(pOptions);
end;

destructor TRunOrderBuilder.Destroy;
begin
  FUnits.Free;
  FListed.Free;
  FEnd.Free;
  FStart.Free;
  inherited Destroy;
end;

{ What one call of a stretch does, as far as it is followed. }
procedure TRunOrderBuilder.Follow(pUnit: TRunUnit; const pCaller: string; pLevel: Integer; var pAction: TRunAction);
var
  Target: TRunUnit;
  Routine: TCodeRoutine;
begin
  if not FUnits.FindCalled(pUnit, pCaller, pAction.Action.Target, Target, Routine) then
  begin
    pAction.Stop:= rsNotFound;
    Exit;
  end;
  pAction.CalledFile:= if Assigned(Target) then Target.FileName else FUnits.ProgramFile;
  pAction.CalledLine:= Routine.Body.Line;
  if pLevel >= FUnits.Options.Depth then pAction.Stop:= rsTooDeep
  else if (pLevel > 0) and Assigned(pUnit) and IsDelphiSource(pUnit.FileName) then pAction.Stop:= rsInsideDelphi
  { the calls of the step itself are always listed, what lies deeper only once }
  else if not FListed.TryAdd(BodyKey(Target, Routine.Body), True) and (pLevel > 0) then pAction.Stop:= rsListedBefore;
  if pAction.Stop <> rsFollowed then Exit;
  pAction.Inner:= ActionsOf(Target, Routine.Body, Routine.Name, pLevel + 1);
  pAction.LeftOut:= Length(pAction.Inner) - MAX_INNER;
  if pAction.LeftOut > 0 then SetLength(pAction.Inner, MAX_INNER) else pAction.LeftOut:= 0;
end;

function TRunOrderBuilder.ActionsOf(pUnit: TRunUnit; const pRange: TCodeRange; const pCaller: string; pLevel: Integer): TArray<TRunAction>;
var
  Code: TRunCode;
  Actions: TArray<TCodeAction>;
begin
  Code:= if Assigned(pUnit) then pUnit.Code else FUnits.ProgramCode;
  if not Assigned(Code) then Exit(nil);
  Actions:= Code.Actions(pRange);
  SetLength(Result, Length(Actions));
  for var I: Integer:= 0 to High(Actions) do
  begin
    Result[I]:= Default(TRunAction);
    Result[I].Action:= Actions[I];
    Result[I].FileName:= if Assigned(pUnit) then pUnit.FileName else FUnits.ProgramFile;
    { what a long routine does behind the last action that is listed is not followed either }
    if (Actions[I].Kind = caCall) and ((pLevel = 0) or (I < MAX_INNER)) then Follow(pUnit, pCaller, pLevel, Result[I]);
  end;
end;

class procedure TRunOrderBuilder.Count(const pActions: TArray<TRunAction>; var pNotFollowed: TRunNotFollowed);
begin
  for var Action: TRunAction in pActions do
  begin
    if Action.Action.Kind = caCall then Inc(pNotFollowed.Calls[Action.Stop]);
    Inc(pNotFollowed.LeftOut, Action.LeftOut);
    if (Action.Stop = rsTooDeep) and not MatchText(Action.Action.Target, pNotFollowed.TooDeep) then
      pNotFollowed.TooDeep:= pNotFollowed.TooDeep + [Action.Action.Target];
    Count(Action.Inner, pNotFollowed);
  end;
end;

class function TRunOrderBuilder.NotFollowedIn(const pSteps: TArray<TRunStep>): TRunNotFollowed;
begin
  Result:= Default(TRunNotFollowed);
  for var Step: TRunStep in pSteps do Count(Step.Actions, Result);
end;
function TRunOrderBuilder.NewStep(pKind: TRunStepKind; const pTitle: string; pUnit: TRunUnit; const pRange: TCodeRange; const pCaller: string): TRunStep;
begin
  Result:= Default(TRunStep);
  Result.Kind:= pKind;
  Result.Title:= pTitle;
  Result.ContentKnown:= True;
  Result.Certain:= True;
  Result.Line:= pRange.Line;
  if Assigned(pUnit) then
  begin
    Result.UnitName:= pUnit.Name;
    Result.FileName:= pUnit.FileName;
    Result.IsOwn:= pUnit.IsOwn;
  end
  else
  begin
    Result.UnitName:= ChangeFileExt(ExtractFileName(FUnits.ProgramFile), '');
    Result.FileName:= FUnits.ProgramFile;
    Result.IsOwn:= True;
  end;
  FListed.Clear;
  Result.Actions:= ActionsOf(pUnit, pRange, pCaller, 0);
end;

class function TRunOrderBuilder.SystemStep(const pTitle, pNote: string): TRunStep;
begin
  Result:= Default(TRunStep);
  Result.Kind:= rkSystem;
  Result.Title:= pTitle;
  Result.Note:= pNote;
  Result.ContentKnown:= True;
  Result.Certain:= True;
end;

procedure TRunOrderBuilder.SplitMain;
begin
  var Code: TRunCode:= FUnits.ProgramCode;
  FBeforeRun:= Code.Main;
  FAfterRun:= Default(TCodeRange);
  for var At: Integer in Code.Places('Run') do
    if (At > Code.Main.From) and (At < Code.Main.UpTo) and Code.IsWord(At - 1, '.') and Code.IsWord(At - 2, 'Application') then
    begin
      FReport.HasRun:= True;
      FRunLine:= Code.LineAt(At);
      FBeforeRun.UpTo:= At - 2;
      FAfterRun.From:= At + 1;
      FAfterRun.UpTo:= Code.Main.UpTo;
      FAfterRun.Line:= FRunLine;
      Exit;
    end;
end;

{ The linker drops a class nothing refers to, and its class constructor with it. }
function TRunOrderBuilder.ClassIsNamed(pUnit: TRunUnit; const pClassName: string): Boolean;

  { its declaration, or the heading of one of its methods }
  function IsOwnHeading(const pCode: TRunCode; pAt: Integer): Boolean;
  const
    BEFORE: array [0..4] of string = ('constructor', 'destructor', 'procedure', 'function', 'operator');
  begin
    if pCode.IsWord(pAt + 1, '=') then Exit(True);
    for var Name: string in BEFORE do
      if pCode.IsWord(pAt - 1, Name) then Exit(True);
    Result:= False;
  end;

  function Named(const pCode: TRunCode): Boolean;
  begin
    if not Assigned(pCode) then Exit(False);
    for var At: Integer in pCode.Places(pClassName) do
      if not IsOwnHeading(pCode, At) and not pCode.RoutineAt(At).StartsWith(pClassName + '.', True) then Exit(True);
    Result:= False;
  end;

begin
  if Named(pUnit.Code) or Named(FUnits.ProgramCode) then Exit(True);
  for var Other: TRunUnit in FUnits.Order do
    if Other.IsOwn and (Other <> pUnit) and Named(Other.Code) then Exit(True);
  Result:= False;
end;

procedure TRunOrderBuilder.AddClassSteps(pUnit: TRunUnit; pFinal: Boolean; pTo: TList<TRunStep>);
var
  Found: TList<TRunStep>;
  Step: TRunStep;
begin
  Found:= TList<TRunStep>.Create;
  try
    for var Routine: TCodeRoutine in pUnit.Code.Routines do
    begin
      if not (if pFinal then Routine.IsClassFinal else Routine.IsClassInit) then Continue;
      Step:= NewStep(if pFinal then rkClassFinal else rkClassInit, if pFinal then 'class destructor' else 'class constructor', pUnit, Routine.Body, Routine.Name);
      Step.Subject:= Routine.Name.Substring(0, Routine.Name.LastIndexOf('.'));
      if not pUnit.IsOwn then
      begin
        Step.Certain:= False;
        Step.Note:= 'runs only when the program uses the class: the linker drops the others';
      end
      else if not ClassIsNamed(pUnit, Step.Subject) then
      begin
        Step.Certain:= False;
        Step.Note:= 'the project does not name this class anywhere else: the linker drops it, and then this does not run';
      end;
      if pFinal then Found.Insert(0, Step) else Found.Add(Step);
    end;
    pTo.AddRange(Found);
  finally
    Found.Free;
  end;
end;

procedure TRunOrderBuilder.AddUnitStart(pUnit: TRunUnit);
var
  Step: TRunStep;
begin
  if not Assigned(pUnit.Code) then
  begin
    Step:= NewStep(rkInit, 'initialization, if it has one', pUnit, Default(TCodeRange));
    Step.ContentKnown:= False;
    Step.Certain:= False;
    Step.Note:= 'no source: order known, content not known';
    FStart.Add(Step);
    Exit;
  end;
  AddClassSteps(pUnit, False, FStart);
  if pUnit.Code.Init.Exists then FStart.Add(NewStep(rkInit, 'initialization', pUnit, pUnit.Code.Init));
end;

{ What the compiler adds behind the finalization section: the unit's strings, arrays and interfaces are released. Only those
  whose release can run code are listed. }
procedure TRunOrderBuilder.AddGlobals(pUnit: TRunUnit; const pCode: TRunCode);
var
  Step: TRunStep;
  Names: TArray<string>;
  Range: TCodeRange;
begin
  Names:= nil;
  Range:= Default(TCodeRange);
  for var Variable: TCodeVariable in pCode.Variables do
  begin
    var First: string:= Variable.TypeText.Split([' '])[0];
    var IsInterface: Boolean:= (Length(First) > 2) and (First[1] = 'I') and CharInSet(First[2], ['A'..'Z']) and not SameText(First, 'Integer');
    if not IsInterface and not First.StartsWith('TArray') and not SameText(First, 'Variant') and not SameText(First, 'OleVariant')
      and not SameText(First, 'array') and not SameText(First, 'TFunc') and not SameText(First, 'TProc') then Continue;
    if SameText(First, 'array') and not Variable.TypeText.StartsWith('array of I') then Continue;
    Names:= Names + [Variable.Name + ': ' + (if First.StartsWith('array', True) then Variable.TypeText else First)];
    if Range.Line = 0 then Range.Line:= Variable.Line;
  end;
  if Names = nil then Exit;
  Step:= NewStep(rkGlobals, 'release of the unit variables', pUnit, Default(TCodeRange));
  Step.Line:= Range.Line;
  Step.Subject:= string.Join(', ', Names);
  Step.Note:= 'by the compiler, without a line in the source; an interface that loses its last reference runs a destructor here';
  FEnd.Add(Step);
end;

procedure TRunOrderBuilder.AddUnitEnd(pUnit: TRunUnit; const pCode: TRunCode);
var
  Step: TRunStep;
begin
  if not Assigned(pCode) then
  begin
    Step:= NewStep(rkFinal, 'finalization, if it has one', pUnit, Default(TCodeRange));
    Step.ContentKnown:= False;
    Step.Certain:= False;
    Step.Note:= 'no source: order known, content not known';
    FEnd.Add(Step);
    Exit;
  end;
  if pCode.Final.Exists then FEnd.Add(NewStep(rkFinal, 'finalization', pUnit, pCode.Final));
  AddGlobals(pUnit, pCode);
  if Assigned(pUnit) then AddClassSteps(pUnit, True, FEnd);
end;

{ When an exit procedure is registered: a number that grows with time, 0 = at an unknown moment. }
function TRunOrderBuilder.ExitProcPlace(pUnit: TRunUnit; pAt: Integer): Integer;
const
  MAIN_BASE = 1_000_000;
begin
  Result:= 0;
  if Assigned(pUnit) then
  begin
    if pUnit.Code.Init.Exists and (pAt >= pUnit.Code.Init.From) and (pAt < pUnit.Code.Init.UpTo) then Result:= pUnit.Place;
    if SameText(pUnit.Name, 'Vcl.Forms') and FReport.HasRun and SameText(pUnit.Code.RoutineAt(pAt), 'TApplication.Run') then
      Result:= MAIN_BASE + FBeforeRun.UpTo;
  end
  else if (pAt >= FUnits.ProgramCode.Main.From) and (pAt < FUnits.ProgramCode.Main.UpTo) then
    Result:= MAIN_BASE + pAt;
end;

procedure TRunOrderBuilder.AddExitProcs;
type
  TFound = record
    Place: Integer;
    Step: TRunStep;
  end;
var
  Known: TList<TFound>;
  Unknown: TList<TRunStep>;

  procedure Look(pUnit: TRunUnit; const pCode: TRunCode; const pWord: string);
  var
    One: TFound;
    Range: TCodeRange;
    Target: TRunUnit;
    Routine: TCodeRoutine;
    Name: string;
  begin
    for var At: Integer in pCode.Places(pWord) do
    begin
      if SameText(pWord, 'AddExitProc') then
      begin
        if not pCode.IsWord(At + 1, '(') then Continue;
      end
      else if not pCode.IsWord(At + 1, ':=') then Continue;
      if pCode.IsWord(At - 1, 'procedure') then Continue;
      Name:= pCode.Word(At + 2);
      if Name = '@' then Name:= pCode.Word(At + BEHIND_AT_SIGN);
      if SameText(Name, 'nil') then Continue;
      Range:= Default(TCodeRange);
      if FUnits.FindRoutine(pUnit, Name, Target, Routine) then Range:= Routine.Body else Target:= pUnit;
      One.Step:= NewStep(rkExitProc, 'exit procedure', Target, Range);
      One.Step.Subject:= Name;
      if Range.Line = 0 then
      begin
        One.Step.ContentKnown:= False;
        One.Step.Line:= pCode.LineAt(At);
      end;
      One.Place:= ExitProcPlace(pUnit, At);
      One.Step.Note:= Format('registered by %s in %s(%d)', [pWord, if Assigned(pUnit) then pUnit.FileName else FUnits.ProgramFile, pCode.LineAt(At)]);
      if One.Place > 0 then
      begin
        var Index: Integer:= 0;
        while (Index < Known.Count) and (Known[Index].Place > One.Place) do Inc(Index);
        Known.Insert(Index, One);
      end
      else
      begin
        One.Step.Certain:= False;
        One.Step.Note:= One.Step.Note + '; inside a routine, so whether and when is not known: it runs before all that were registered earlier';
        Unknown.Add(One.Step);
      end;
    end;
  end;

begin
  Known:= TList<TFound>.Create;
  Unknown:= TList<TRunStep>.Create;
  try
    for var Unit_: TRunUnit in FUnits.Order do
    begin
      { they are the mechanism itself }
      if not Assigned(Unit_.Code) or SameText(Unit_.Name, 'System') or SameText(Unit_.Name, 'System.SysUtils') then Continue;
      Look(Unit_, Unit_.Code, 'AddExitProc');
      Look(Unit_, Unit_.Code, 'ExitProc');
    end;
    Look(nil, FUnits.ProgramCode, 'AddExitProc');
    Look(nil, FUnits.ProgramCode, 'ExitProc');
    for var Found: TFound in Known do FEnd.Add(Found.Step);
    FEnd.AddRange(Unknown);
  finally
    Unknown.Free;
    Known.Free;
  end;
end;

procedure TRunOrderBuilder.AddStart;
begin
  FStart.Add(SystemStep('Windows loads the program and the DLLs it imports',
    'the start code of those DLLs runs first; DLLs with delayed loading come at their first call'));
  FStart.Add(SystemStep('System._InitExe registers the module and calls System.InitUnits', 'an exception in an initialization finalizes the units that ' +
    'were initialized so far, last one first'));
  for var Unit_: TRunUnit in FUnits.Order do AddUnitStart(Unit_);
  FStart.Add(NewStep(rkMain, if FReport.HasRun then 'main block up to Application.Run' else 'main block', nil, FBeforeRun));
  if not FReport.HasRun then Exit;
  var Step: TRunStep:= SystemStep('Application.Run', 'the message loop; it returns when the main form is closed or Application.Terminate was called');
  Step.Kind:= rkRun;
  Step.UnitName:= ChangeFileExt(ExtractFileName(FUnits.ProgramFile), '');
  Step.FileName:= FUnits.ProgramFile;
  Step.Line:= FRunLine;
  Step.IsOwn:= True;
  FStart.Add(Step);
end;

procedure TRunOrderBuilder.AddEnd;
begin
  if FReport.HasRun then
    FEnd.Add(NewStep(rkMain, 'main block after Application.Run', nil, FAfterRun))
  else
    FEnd.Add(SystemStep('the main block ends and calls System._Halt0', 'Halt anywhere in the program enters here too'));
  if FReport.HasRun then FEnd.Add(SystemStep('the main block ends and calls System._Halt0', 'Halt anywhere in the program enters here too'));
  AddExitProcs;
  FEnd.Add(SystemStep('System._Halt0 frees the exception objects that are still open', ''));
  FEnd.Add(SystemStep('System.FinalizeUnits runs the units, last initialized first', 'other threads still run now; an exception in a finalization ' +
    'goes on with the next unit and is raised again at the end'));
  AddUnitEnd(nil, FUnits.ProgramCode);
  for var I: Integer:= FUnits.Order.Count - 1 downto 0 do
  begin
    AddUnitEnd(FUnits.Order[I], FUnits.Order[I].Code);
    if SameText(FUnits.Order[I].Name, 'System') then
      FEnd.Add(SystemStep('the built-in memory manager returns its memory (System.FinalizeMemoryManager)',
        'the last statement of the finalization of System; after it no Delphi object, string or array may be touched'));
  end;
  FEnd.Add(SystemStep('System._Halt0 unregisters the module and unloads its resource DLL', ''));
  for var Unit_: TRunUnit in FUnits.Order do
  begin
    if not Assigned(Unit_.Code) or SameText(Unit_.Name, 'System') then Continue;
    for var At: Integer in Unit_.Code.Places('ExitProcessProc') do
      if Unit_.Code.IsWord(At + 1, ':=') and not Unit_.Code.IsWord(At + 2, 'nil') then
      begin
        var Range: TCodeRange:= Default(TCodeRange);
        Range.Line:= Unit_.Code.LineAt(At);
        var Step: TRunStep:= NewStep(rkExitProc, 'ExitProcessProc', Unit_, Default(TCodeRange));
        Step.Line:= Range.Line;
        Step.Subject:= Unit_.Code.Word(At + 2);
        if Step.Subject = '@' then Step.Subject:= Unit_.Code.Word(At + BEHIND_AT_SIGN);
        Step.Certain:= False;
        Step.Note:= 'runs behind the memory manager, when this assignment was reached and is the last one';
        FEnd.Add(Step);
      end;
  end;
  FEnd.Add(SystemStep('Windows ExitProcess stops all other threads where they are', 'a lock one of them holds stays held'));
  FEnd.Add(SystemStep('Windows calls the end code of every loaded DLL and unmaps the program', 'code of the program that a DLL calls now finds ' +
    'its units finalized'));
end;

function TRunOrderBuilder.Build: TRunOrderReport;
begin
  FReport.ProgramFile:= FUnits.ProgramFile;
  FReport.Platform_:= FUnits.Options.Platform_;
  FReport.Config:= FUnits.Options.Config;
  FReport.Defines:= FUnits.Options.Defines;
  for var Unit_: TRunUnit in FUnits.Order do
  begin
    FReport.UnitNames:= FReport.UnitNames + [Unit_.Name];
    if not Assigned(Unit_.Code) then FReport.WithoutSource:= FReport.WithoutSource + [Unit_.Name];
  end;
  SplitMain;
  AddStart;
  AddEnd;
  FReport.StartSteps:= FStart.ToArray;
  FReport.EndSteps:= FEnd.ToArray;
  FReport.Depth:= FUnits.Options.Depth;
  FReport.StartNotFollowed:= NotFollowedIn(FReport.StartSteps);
  FReport.EndNotFollowed:= NotFollowedIn(FReport.EndSteps);
  MarkRisks(FUnits, FReport.EndSteps);
  FReport.Limits:= [
    'A unit without source is listed as "order known, content not known"; the units it uses are not known either.',
    'Runtime packages and DLLs loaded while the program runs are not followed.',
    'Halt inside the program changes the path: the steps after it start at once, from where it was called.',
    'Content is read from the source text; an action behind an IF or in a TRY is listed as if it runs.',
    Format('Warnings and notes look at unit variables, %d calls deep; class variables, objects reached through another object and deeper calls are not seen. No warning is no proof.', [FReport.Depth]),
    'The destructor that a Free runs is not followed.',
    'Uses clauses that come out of an include file are not read.',
    'Class constructors of generic classes run in the unit that creates the type, which is not worked out.'];
  Result:= FReport;
end;

function BuildRunOrder(const pOptions: TRunOrderOptions): TRunOrderReport;
begin
  var Builder: TRunOrderBuilder:= TRunOrderBuilder.Create(pOptions);
  try
    Result:= Builder.Build;
  finally
    Builder.Free;
  end;
end;

end.
