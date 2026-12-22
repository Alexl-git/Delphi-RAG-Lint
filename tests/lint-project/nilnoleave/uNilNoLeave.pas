unit uNilNoLeave;

{ Fixture of nil-test-does-not-leave. A line marked HIT must carry the rule; every other line must not. }

interface

uses
  System.SysUtils;

type
  TFoo = class
  public
    Ok: Boolean;
    procedure Run;
  end;

  THolder = class
  strict private
    FItem: TFoo;
    FOther: TFoo;
    procedure CreateItem;
  public
    procedure FieldHit;
    procedure LazyInit;
    procedure OtherFieldAssignedByCall;
  end;

procedure Log(const pText: string);
procedure Make(var pFoo: TFoo);
procedure LocalHit(X: TFoo);
procedure AssignedHit(X: TFoo);
procedure BlockHit(X: TFoo);
procedure ExitSilent(X: TFoo);
function ExitValueSilent(X: TFoo): Boolean;
procedure RaiseSilent(X: TFoo);
procedure AssignSilent(X: TFoo);
procedure CreateSilent(X: TFoo);
procedure ElseSilent(X: TFoo);
procedure LoopSilent(const pList: TArray<TFoo>);
procedure ArgumentSilent(X: TFoo);
procedure GuardedLaterSilent(X: TFoo);
procedure FreeOnlySilent(X: TFoo);
procedure AbortSilent(X: TFoo);
procedure CompoundSilent(X: TFoo; pFlag: Boolean);
procedure NotNilSilent(X: TFoo);
procedure ReassignedBetweenSilent(X: TFoo);

implementation

procedure TFoo.Run;
begin
  Ok:= True;
end;

procedure Log(const pText: string);
begin
  WriteLn(pText);
end;

procedure Make(var pFoo: TFoo);
begin
  pFoo:= TFoo.Create;
end;

procedure LocalHit(X: TFoo);
begin
  if X = nil then Log('x is nil'); // HIT
  X.Run;
end;

procedure AssignedHit(X: TFoo);
begin
  if not Assigned(X) then // HIT
    Log('x is not assigned');
  X.Run;
end;

procedure BlockHit(X: TFoo);
var
  Y: Integer;
begin
  if X = nil then // HIT
  begin
    Log('a');
    Log('b');
  end;
  Y:= 1;
  if X.Ok then Log(IntToStr(Y));
end;

procedure THolder.CreateItem;
begin
  FItem:= TFoo.Create;
end;

procedure THolder.FieldHit;
begin
  if FOther = nil then Log('no other'); // HIT
  FOther.Run;
end;

procedure THolder.LazyInit;
begin
  if FItem = nil then CreateItem;
  FItem.Run;
end;

procedure THolder.OtherFieldAssignedByCall;
begin
  if FItem = nil then Make(FItem);
  FItem.Run;
end;

procedure ExitSilent(X: TFoo);
begin
  if X = nil then Exit;
  X.Run;
end;

function ExitValueSilent(X: TFoo): Boolean;
begin
  if not Assigned(X) then Exit(False);
  Result:= X.Ok;
end;

procedure RaiseSilent(X: TFoo);
begin
  if X = nil then raise EArgumentNilException.Create('X');
  X.Run;
end;

procedure AssignSilent(X: TFoo);
begin
  if X = nil then X:= Default(TFoo);
  X.Run;
end;

procedure CreateSilent(X: TFoo);
begin
  if X = nil then
  begin
    Log('creating');
    X:= TFoo.Create;
  end;
  X.Run;
end;

procedure ElseSilent(X: TFoo);
begin
  if X = nil then Log('x is nil') else X.Run;
end;

procedure LoopSilent(const pList: TArray<TFoo>);
begin
  for var X: TFoo in pList do
  begin
    if X = nil then Continue;
    X.Run;
  end;
  for var X: TFoo in pList do
  begin
    if X = nil then Break;
    X.Run;
  end;
end;

procedure ArgumentSilent(X: TFoo);
begin
  if X = nil then Make(X);
  X.Run;
end;

procedure GuardedLaterSilent(X: TFoo);
begin
  if X = nil then Log('x is nil');
  if Assigned(X) then X.Run;
end;

procedure FreeOnlySilent(X: TFoo);
begin
  if X = nil then Log('x is nil');
  X.Free;
end;

procedure AbortSilent(X: TFoo);
begin
  if X = nil then Abort;
  X.Run;
end;

procedure CompoundSilent(X: TFoo; pFlag: Boolean);
begin
  if (X = nil) and pFlag then Log('both');
  X.Run;
end;

procedure NotNilSilent(X: TFoo);
begin
  if X <> nil then Log('x is there');
  X.Run;
end;

procedure ReassignedBetweenSilent(X: TFoo);
begin
  if X = nil then Log('x is nil');
  X:= TFoo.Create;
  X.Run;
end;

type
  TPages = class
  public
    ActivePage: TFoo;
    procedure SelectNextPage(pForward: Boolean); virtual; abstract;
  end;

procedure HolderMemberSilent(pPages: TPages);
begin
  if not Assigned(pPages.ActivePage) then
    pPages.SelectNextPage(True);
  pPages.ActivePage.Run;
end;

procedure DottedHit(pPages: TPages);
begin
  if pPages.ActivePage = nil then Log('no page'); // HIT
  pPages.ActivePage.Run;
end;

procedure Refuse(const pText: string);
begin
  raise Exception.Create(pText);
end;

procedure RaiserSilent(X: TFoo);
begin
  if X = nil then
    Refuse('no x');
  X.Run;
end;

type
  TGroup<TKey, TValue> = class
  strict private
    FList: TFoo;
    procedure Start;
  public
    function Next: Boolean;
  end;

function TGroup<TKey, TValue>.Next: Boolean;
begin
  if not Assigned(FList) then
    Start;
  Result:= FList.Ok;
end;

procedure TGroup<TKey, TValue>.Start;
begin
  FList:= TFoo.Create;
end;

procedure ThrowSilent(X: TFoo);
begin
  if X = nil then
    TErrors.ThrowInternalException;
  X.Run;
end;

end.
