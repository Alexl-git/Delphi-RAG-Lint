unit uNames;

interface

uses
  Classes, SyncObjs, uTwinA, uTwinB;

type
  TBox = class
  public
    GWith: TCriticalSection;
    FInner: TCriticalSection;
    FOuter: TCriticalSection;
    procedure Inward;
    procedure Outward;
  end;

var
  GSpace: TCriticalSection;
  GList: TThreadList;
  GShade, GShadeB: TCriticalSection;
  GWith, GWithB: TCriticalSection;
  GTwinB: TCriticalSection;

procedure Forward;
procedure Backward;

implementation

{ The shape of GlobalFixupReferences and RedirectFixupReferences in System.Classes. }
procedure Forward;
var
  LList: TList;
begin
  GSpace.Enter; // HOLD Space
  try
    LList:= GList.LockList; // WAIT List
    try
      LList.Clear;
    finally
      GList.UnlockList;
    end;
  finally
    GSpace.Leave;
  end;
end;

procedure Backward;
var
  LList: TList;
begin
  LList:= GList.LockList; // HOLD List
  try
    LList.Clear;
    Forward;
    GSpace.Enter; // WAIT Space
    GSpace.Leave;
  finally
    GList.UnlockList;
  end;
end;

{ A unit in front of the name. }
procedure FirstA;
begin
  uTwinA.GOnlyA.Enter;
  GOnlyB.Enter;
  GOnlyB.Leave;
  uTwinA.GOnlyA.Leave;
end;

procedure FirstB;
begin
  GOnlyB.Enter;
  GOnlyA.Enter;
  GOnlyA.Leave;
  GOnlyB.Leave;
end;

{ The local variable hides the unit variable. }
procedure ShadeFirst;
begin
  GShade.Enter;
  GShadeB.Enter;
  GShadeB.Leave;
  GShade.Leave;
end;

procedure ShadeLast;
var
  GShade: TCriticalSection;
begin
  GShade:= TCriticalSection.Create;
  GShadeB.Enter;
  GShade.Enter;
  GShade.Leave;
  GShadeB.Leave;
  GShade.Free;
end;

{ The field of the box, not the unit variable. }
procedure WithFirst;
begin
  GWith.Enter;
  GWithB.Enter;
  GWithB.Leave;
  GWith.Leave;
end;

procedure WithLast(ABox: TBox);
begin
  GWithB.Enter;
  with ABox do
  begin
    GWith.Enter;
    GWith.Leave;
  end;
  GWithB.Leave;
end;

{ Two used units have a GTwin. }
procedure TwinFirst;
begin
  GTwin.Enter;
  GTwinB.Enter;
  GTwinB.Leave;
  GTwin.Leave;
end;

procedure TwinLast;
begin
  GTwinB.Enter;
  GTwin.Enter;
  GTwin.Leave;
  GTwinB.Leave;
end;

procedure TBox.Inward;
begin
  FOuter.Enter;
  Self.FInner.Enter;
  Self.FInner.Leave;
  FOuter.Leave;
end;

procedure TBox.Outward;
begin
  FInner.Enter;
  FOuter.Enter;
  FOuter.Leave;
  FInner.Leave;
end;

end.