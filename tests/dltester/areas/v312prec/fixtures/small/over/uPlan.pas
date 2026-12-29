unit uPlan;

interface

uses
  uDates, uMarks;

procedure PlanDate(ADate: TStDate);
procedure PlanChain(ADate: uDates.TChained);
procedure PlanCount(ACount: TDayCount);
procedure PlanTitle(ATitle: TTitle);
procedure PlanCode(ACode: TCode);
procedure PlanMark(AMark: TMark);
procedure PlanLong(AValue: LongInt);

implementation

procedure PlanDate(ADate: TStDate);
begin
  Writeln(ADate);
end;

procedure PlanChain(ADate: uDates.TChained);
begin
  Writeln(ADate);
end;

procedure PlanCount(ACount: TDayCount);
begin
  Writeln(ACount);
end;

procedure PlanTitle(ATitle: TTitle);
begin
  Writeln(ATitle);
end;

procedure PlanCode(ACode: TCode);
begin
  Writeln(ACode);
end;

procedure PlanMark(AMark: TMark);
begin
  Writeln(AMark.ClassName);
end;

procedure PlanLong(AValue: LongInt);
begin
  Writeln(AValue);
end;

end.