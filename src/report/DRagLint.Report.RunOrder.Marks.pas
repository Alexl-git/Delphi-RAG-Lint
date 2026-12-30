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
  System.SysUtils, System.Generics.Collections, DRagLint.Report.RunOrder.Code, DRagLint.Report.RunOrder.Hooks;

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
    function SystemStep(const pPart: string): Integer;
    procedure NoteFreed(pUnit: TRunUnit);
    procedure CheckUse(pStep: Integer; pUnit: TRunUnit);
    procedure MarkUsesAfterFinal;
    procedure MarkHooks(pUnit: TRunUnit);
    procedure MarkThreads(pUnit: TRunUnit; const pCode: TRunCode; const pFile: string; const pClasses: TArray<string>);
  public
    constructor Create(pUnits: TRunUnits; const pEnd: TArray<TRunStep>);
    destructor Destroy; override;
    function Run: TArray<TRunStep>;
  end;

const
  THREAD_STARTS: array [0..3] of string = ('CreateAnonymousThread', 'BeginThread', 'CreateThread', '_beginthreadex');
  WAIT_NAMES: array [0..3] of string = ('WaitFor', 'WaitForSingleObject', 'WaitForMultipleObjects', 'WaitForAll');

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

procedure TRiskMarker.CheckUse(pStep: Integer; pUnit: TRunUnit);
var
  Used, Line: Integer;
  Target: TRunUnit;
  Routine: TCodeRoutine;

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
  begin
    if (Action.Kind <> caCall) or not FUnits.FindRoutine(pUnit, Action.Target, Target, Routine) then Continue;
    if not Assigned(Target) then Continue;
    for var Freed: TFreedVariable in FFreed do
      if (Freed.Owner = Target) and Target.Code.Mentions(Routine.Body, Freed.Name, Line) and not TLateRunJudge.Guarded(Target.Code, Routine.Body, Freed.Name) then
        Add(pStep, rmUsedAfterFinal, True, Format('calls %s, which uses %s (%s(%d)); the finalization of %s has freed it before (line %d)',
          [Action.Target, Freed.Name, Target.FileName, Line, Target.Name, Freed.Line]), pUnit.FileName, Action.Line);
  end;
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

procedure TRiskMarker.MarkThreads(pUnit: TRunUnit; const pCode: TRunCode; const pFile: string; const pClasses: TArray<string>);
var
  Step: Integer;
  Used: string;

  function UseText(pUse: TLateUse; const pUsed: string): string;
  begin
    case pUse of
      luFreed: Result:= 'its Execute uses ' + pUsed;
      luNothing: Result:= 'its Execute, looked at one level deep, uses no unit variable that a finalization frees';
    else
      Result:= 'what its Execute uses is not known';
    end;
  end;

  function Waits: Boolean;
  begin
    for var Name: string in WAIT_NAMES do
      if pCode.Places(Name) <> nil then Exit(True);
    Result:= False;
  end;

  function IsFreed(const pVariable: string): Boolean;
  begin
    for var Action: TCodeAction in pCode.Actions(pCode.WholeFile) do
      if (Action.Kind = caFree) and SameText(Action.Target, pVariable) then Exit(True);
    Result:= False;
  end;

begin
  if Waits then Exit;
  Step:= SystemStep('ExitProcess stops');
  for var Name: string in THREAD_STARTS do
    for var At: Integer in pCode.Places(Name) do
      if pCode.IsWord(At + 1, '(') and not pCode.IsWord(At - 1, 'function') then
        Add(Step, rmThread, False, Format('thread started with %s; this unit never waits for it; what the thread uses is not looked at', [Name]), pFile, pCode.LineAt(At));
  for var Name: string in pClasses do
    for var At: Integer in pCode.Places(Name) do
    begin
      if not pCode.IsWord(At + 1, '.') or not pCode.IsWord(At + 2, 'Create') or pCode.IsWord(At - 1, 'constructor') then Continue;
      if pCode.IsWord(At - 1, ':=') and IsFreed(pCode.Word(At - 2)) then Continue; { TThread.Destroy waits }
      var Use: TLateUse:= FJudge.UseOf(pUnit, Name + '.Execute', Used);
      Add(Step, rmThread, Use = luFreed, Format('thread %s is created; this unit neither waits for it nor frees it; %s', [Name, UseText(Use, Used)]), pFile, pCode.LineAt(At));
    end;
end;

function TRiskMarker.Run: TArray<TRunStep>;
var
  Classes: TArray<string>;
begin
  MarkUsesAfterFinal;
  Classes:= FUnits.ProgramCode.ThreadClasses.ToArray;
  for var Unit_: TRunUnit in FUnits.Order do
    if Unit_.IsOwn and Assigned(Unit_.Code) then Classes:= Classes + Unit_.Code.ThreadClasses.ToArray;
  for var Unit_: TRunUnit in FUnits.Order do
  begin
    if not Assigned(Unit_.Code) or TLateRunJudge.IsDelphiSource(Unit_.FileName) then Continue;
    MarkHooks(Unit_);
    if Unit_.IsOwn then MarkThreads(Unit_, Unit_.Code, Unit_.FileName, Classes);
  end;
  MarkHooks(nil);
  MarkThreads(nil, FUnits.ProgramCode, FUnits.ProgramFile, Classes);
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
