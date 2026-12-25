unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils, Helper1;

type
  TOwn = class
    Name: string;
  end;

  TOwnHelper = class helper for TOwn
    procedure Free;
  end;

  TDerived = class(TBase)
  end;

  TDeeper = class(TDerived)
  end;

procedure TOwnHelper.Free;
begin
  Writeln('own helper, nil: ', Self = nil);
  inherited Free;
end;

procedure KeepClassWithoutAHelper(A: TPlain);
begin
  if Assigned(A) then A.Free;
end;

procedure FixFreeAndNil(A: TDerived);
begin
  if A <> nil then FreeAndNil(A);
  Writeln('set: ', A <> nil);
end;

procedure KeepHelperInThisUnit(A: TOwn);
begin
  if Assigned(A) then A.Free;
end;

procedure KeepHelperOfAUsedUnit(A: TBase);
begin
  if A <> nil then A.Free;
end;

procedure KeepHelperOfTheAncestor(A: TDerived);
begin
  if Assigned(A) then A.Free;
end;

procedure KeepHelperTwoLevelsUp(A: TDeeper);
begin
  if Assigned(A) then
  begin
    A.Free;
  end;
end;

procedure KeepRecordHelperOfAnArray(A: TNumbers);
begin
  if A <> nil then A.Free;
end;

procedure Run;
begin
  KeepClassWithoutAHelper(nil);
  KeepClassWithoutAHelper(TPlain.Create);
  FixFreeAndNil(nil);
  FixFreeAndNil(TDerived.Create);
  KeepHelperInThisUnit(nil);
  KeepHelperInThisUnit(TOwn.Create);
  KeepHelperOfAUsedUnit(nil);
  KeepHelperOfAUsedUnit(TBase.Create);
  KeepHelperOfTheAncestor(nil);
  KeepHelperOfTheAncestor(TDerived.Create);
  KeepHelperTwoLevelsUp(nil);
  KeepHelperTwoLevelsUp(TDeeper.Create);
  KeepRecordHelperOfAnArray(nil);
  KeepRecordHelperOfAnArray([1, 2]);
end;

end.