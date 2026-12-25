unit Fixture;

{ The units named Fix.. must be rewritten by a plain --fix, those named Keep.. never: each unit named Run.. prints when it starts
  and ends, so the output shows the order. }

interface

procedure Run;

implementation

uses
  RunGlobal7, FixPlainUnit,
  KeepDeepStartsLater,
  FixCovered,
  KeepCoveredTooLate,
  KeepClassConstructor,
  KeepGlobalReleased,
  KeepCondition,
  KeepCycle,
  KeepSameNameInTwoUnits;

procedure Run;
begin
  Fill;
  ShowFixPlainUnit;
  ShowKeepDeepStartsLater;
  ShowFixCovered;
  ShowKeepCoveredTooLate;
  ShowKeepClassConstructor;
  ShowKeepGlobalReleased;
  ShowKeepCondition;
  ShowKeepCycle;
  ShowKeepSameNameInTwoUnits;
end;

end.
