unit DRagLint.Report.RunOrder.Marks;

{ drag-lint 2.14 -- lane STARTEND314: the risk marks of run-order. A mark is a place to look at, not a finding: it is drawn from
  names in the source, without types. }

interface

uses
  DRagLint.Report.RunOrder, DRagLint.Report.RunOrder.Units;

/// <summary>Adds the marks to the steps: a variable used after the unit that frees it was finalized, a thread nobody waits for, a
/// hook that is set and never removed.</summary>
/// <param name="pUnits">The units of the program.</param>
/// <param name="pEnd">The steps of the end, in the order of the run.</param>
/// <remarks>Units of the project are looked at for threads; hooks are looked for in every unit that is not Delphi's own.</remarks>
procedure MarkRisks(pUnits: TRunUnits; var pEnd: TArray<TRunStep>);

implementation

uses
  System.SysUtils, System.Generics.Collections, DRagLint.Report.RunOrder.Code, DRagLint.Report.RunOrder.Hooks, DRagLint.Report.RunOrder.Threads;

type
  TFreedVariable = record
    Owner: TRunUnit;
    Name: string;
    Line: Integer;
  end;

  { Marks one report. }
  TRiskMarker = class
  strict private
    FUnits: TRunUnits;
    FEnd: TArray<TRunStep>;
    FFreed: TList<TFreedVariable>;
    FJudge: TLateRunJudge;
    procedure Add(pStep: Integer; pKind: TRunMarkKind; pIsWarning: Boolean; const pText, pFile: string; pLine: Integer);
    function StepOfUnit(pUnit: TRunUnit): Integer;
    function PoolStep(pUnit: TRunUnit): Integer;
    function SystemStep(const pPart: string): Integer;
    procedure NoteFreed(pUnit: TRunUnit);
    procedure CheckBody(pStep: Integer; const pFile: string; const pCall: TCodeAction; pReached: TRunUnit; const pBody: TCodeRange);
    procedure CheckCall(pStep: Integer; pUnit: TRunUnit; const pCall: TCodeAction);
    procedure CheckUse(pStep: Integer; pUnit: TRunUnit);
    procedure MarkUsesAfterFinal;
    procedure MarkHooks(pUnit: TRunUnit);
    procedure MarkThreads;
  public
    constructor Create(pUnits: TRunUnits; const pEnd: TArray<TRunStep>);
    destructor Destroy; override;
    function Run: TArray<TRunStep>;
  end;

constructor TRiskMarker.Create(pUnits: TRunUnits; const pEnd: TArray<TRunStep>);
begin
  inherited Create;
  FUnits:= pUnits;
  FEnd:= pEnd;
  FFreed:= TList<TFreedVariable>.Create;
  FJudge:= TLateRunJudge.Create(pUnits, pEnd);
end;

destructor TRiskMarker.Destroy;
begin
  FJudge.Free;
  FFreed.Free;
  inherited Destroy;
end;

procedure TRiskMarker.Add(pStep: Integer; pKind: TRunMarkKind; pIsWarning: Boolean; const pText, pFile: string; pLine: Integer);
var
  Mark: TRunMark;
begin
  if pStep < 0 then Exit;
  Mark.Kind:= pKind;
  Mark.IsWarning:= pIsWarning;
  Mark.Text:= pText;
  Mark.FileName:= pFile;
  Mark.Line:= pLine;
  FEnd[pStep].Marks:= FEnd[pStep].Marks + [Mark];
end;

function TRiskMarker.SystemStep(const pPart: string): Integer;
begin
  for var I: Integer:= 0 to High(FEnd) do
    if (FEnd[I].Kind = rkSystem) and FEnd[I].Title.Contains(pPart) then Exit(I);
  Result:= -1;
end;

{ The last step of a unit; the step in which the units are finalized when it has none. }
function TRiskMarker.StepOfUnit(pUnit: TRunUnit): Integer;
begin
  if Assigned(pUnit) then
    for var I: Integer:= High(FEnd) downto 0 do
      if (FEnd[I].Kind in [rkFinal, rkGlobals, rkClassFinal]) and SameText(FEnd[I].UnitName, pUnit.Name) then Exit(I);
  Result:= SystemStep('FinalizeUnits');
end;

function TRiskMarker.PoolStep(pUnit: TRunUnit): Integer;
begin
  for var I: Integer:= 0 to High(FEnd) do
    if (FEnd[I].Kind = rkClassFinal) and SameText(FEnd[I].Subject, 'TThreadPool') then Exit(I);
  Result:= StepOfUnit(pUnit);
end;

procedure TRiskMarker.NoteFreed(pUnit: TRunUnit);
var
  Freed: TFreedVariable;
begin
  for var Action: TCodeAction in pUnit.Code.Actions(pUnit.Code.Final) do
  begin
    if not (Action.Kind in [caFree, caClear]) then Continue;
    for var Variable: TCodeVariable in pUnit.Code.Variables do
      if SameText(Variable.Name, Action.Target) then
      begin
        Freed.Owner:= pUnit;
        Freed.Name:= Variable.Name;
        Freed.Line:= Action.Line;
        FFreed.Add(Freed);
        Break;
      end;
  end;
end;

{ One body that a call of a finalization reaches. }
procedure TRiskMarker.CheckBody(pStep: Integer; const pFile: string; const pCall: TCodeAction; pReached: TRunUnit; const pBody: TCodeRange);
var
  Line: Integer;
begin
  if not Assigned(pReached) then Exit;
  for var Freed: TFreedVariable in FFreed do
    if (Freed.Owner = pReached) and pReached.Code.Mentions(pBody, Freed.Name, Line) and not TLateRunJudge.Guarded(pReached.Code, pBody, Freed.Name) then
      Add(pStep, rmUsedAfterFinal, True, Format('calls %s, which uses %s (%s(%d)); the finalization of %s has freed it before (line %d)',
        [pCall.Target, Freed.Name, pReached.FileName, Line, pReached.Name, Freed.Line]), pFile, pCall.Line);
end;

procedure TRiskMarker.CheckUse(pStep: Integer; pUnit: TRunUnit);
var
  Used, Line: Integer;

  function HasOwn(const pName: string): Boolean;
  begin
    for var Variable: TCodeVariable in pUnit.Code.Variables do
      if SameText(Variable.Name, pName) then Exit(True);
    Result:= False;
  end;

begin
  if FFreed.Count = 0 then Exit;
  for var Freed: TFreedVariable in FFreed do
  begin
    Used:= -1;
    for var I: Integer:= 0 to High(pUnit.UsedKeys) do
      if SameText(pUnit.UsedKeys[I], Freed.Owner.Name) then Used:= I;
    if (Used < 0) or HasOwn(Freed.Name) then Continue;
    if pUnit.Code.Mentions(pUnit.Code.Final, Freed.Name, Line) and not TLateRunJudge.Guarded(pUnit.Code, pUnit.Code.Final, Freed.Name) then
      Add(pStep, rmUsedAfterFinal, True, Format('uses %s, which the finalization of %s has freed before (%s(%d))',
        [Freed.Name, Freed.Owner.Name, Freed.Owner.FileName, Freed.Line]), pUnit.FileName, Line);
  end;
  for var Action: TCodeAction in pUnit.Code.Actions(pUnit.Code.Final) do
    if Action.Kind = caCall then CheckCall(pStep, pUnit, Action);
end;

{ One call of a finalization, with what it reaches. }
procedure TRiskMarker.CheckCall(pStep: Integer; pUnit: TRunUnit; const pCall: TCodeAction);
var
  Target: TRunUnit;
  Routine: TCodeRoutine;
begin
  if not FUnits.FindRoutine(pUnit, pCall.Target, Target, Routine) then Exit;
  var Call: TCodeAction:= pCall;
  FUnits.Reach(Target, Routine.Body, Routine.Name,
    function(pReached: TRunUnit; const pBody: TCodeRange): Boolean
    begin
      CheckBody(pStep, pUnit.FileName, Call, pReached, pBody);
      Result:= True;
    end);
end;
procedure TRiskMarker.MarkUsesAfterFinal;
begin
  for var I: Integer:= 0 to High(FEnd) do
  begin
    if (FEnd[I].Kind <> rkFinal) or not FEnd[I].ContentKnown then Continue;
    var Unit_: TRunUnit:= FUnits.Find(FEnd[I].UnitName);
    if not Assigned(Unit_) or not Assigned(Unit_.Code) then Continue;
    CheckUse(I, Unit_);
    NoteFreed(Unit_);
  end;
end;

procedure TRiskMarker.MarkHooks(pUnit: TRunUnit);
begin
  var Step: Integer:= StepOfUnit(pUnit);
  for var Mark: TRunMark in FJudge.HooksOf(pUnit) do
    Add(Step, Mark.Kind, Mark.IsWarning, Mark.Text, Mark.FileName, Mark.Line);
end;

procedure TRiskMarker.MarkThreads;
var
  Used: string;

  function UseText(const pThread: TProgramThread; pUse: TLateUse): string;
  begin
    if pThread.ThreadClass = '' then Exit('what the thread uses is not looked at');
    case pUse of
      luFreed: Result:= 'its Execute uses ' + Used;
      luNothing: Result:= Format('its Execute, %s, uses no unit variable that a finalization frees', [FJudge.DepthText]);
    else
      Result:= 'what its Execute uses is not known';
    end;
  end;

begin
  for var Thread: TProgramThread in ProgramThreads(FUnits) do
  begin
    var Use: TLateUse:= if Thread.ThreadClass = '' then luUnknown else FJudge.UseOf(Thread.Unit_, Thread.ThreadClass + '.Execute', Used);
    var Start: string:= if Thread.ThreadClass = '' then 'thread started with ' + Thread.Starter else Format('thread %s is created', [Thread.ThreadClass]);
    var Pool: TRunUnit:= FUnits.Find('System.Threading');
    { the class destructor of TThreadPool waits for the tasks that are still at work }
    if Thread.IsTask and Assigned(Pool) then
      Add(PoolStep(Pool), rmThread, False, Format('task started with %s; %s before this step, where the thread pool waits for it; the units finalized before this step are gone by then',
        [Thread.Starter, Thread.Gap]), Thread.FileName, Thread.Line)
    else
      Add(SystemStep('ExitProcess stops'), rmThread, Use = luFreed, Format('%s; %s; %s', [Start, Thread.Gap, UseText(Thread, Use)]), Thread.FileName, Thread.Line);
  end;
end;
function TRiskMarker.Run: TArray<TRunStep>;
begin
  MarkUsesAfterFinal;
  for var Unit_: TRunUnit in FUnits.Order do
    if Assigned(Unit_.Code) and not IsDelphiSource(Unit_.FileName) then MarkHooks(Unit_);
  MarkHooks(nil);
  MarkThreads;
  Result:= FEnd;
end;
procedure MarkRisks(pUnits: TRunUnits; var pEnd: TArray<TRunStep>);
begin
  var Marker: TRiskMarker:= TRiskMarker.Create(pUnits, pEnd);
  try
    pEnd:= Marker.Run;
  finally
    Marker.Free;
  end;
end;

end.
