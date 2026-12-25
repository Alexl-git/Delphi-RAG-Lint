unit uNilUsed;

{ nil-then-used: a line marked HIT uses a reference that is nil on every path; every other line must stay silent. }

interface

type
  TPart = class
  public
    Size: Integer;
    procedure Run;
    procedure Safe;
    class function Kind: Integer;
    procedure Virt; virtual;
  end;

  TPartHelper = class helper for TPart
    procedure Extra;
  end;

  IGo = interface
    procedure Go;
  end;

  TNote = procedure(pValue: Integer);
  PNum = ^Integer;

  THost = class
  private
    FPart: TPart;
    function GetLazy: TPart;
    procedure Fill;
  public
    procedure Work;
    property Lazy: TPart read GetLazy;
  end;

procedure FreeAndNil(var pObj);
procedure Fill(var pValue: Integer);
begin
  if @pValue <> nil then pValue:= 1;
end;

procedure Make(out pPart: TPart);
procedure Locals(pFlag: Boolean);
procedure Tests(pPart: TPart);
procedure Loops(pPart: TPart; pCount: Integer);
procedure Tries;
procedure Kinds;
procedure Shared;

implementation

var
  GValue: Integer;

procedure FreeAndNil(var pObj);
begin
  TObject(pObj):= nil;
end;

procedure Fill(var pValue: Integer);
begin
  if @pValue <> nil then pValue:= 1;
end;

procedure Make(out pPart: TPart);
begin
  pPart:= TPart.Create;
end;

procedure TPart.Run;
begin
  Size:= 1;
end;

procedure TPart.Safe;
begin
  if Self = nil then Exit;
  Size:= 2;
end;

class function TPart.Kind: Integer;
begin
  Result:= 1;
end;

procedure TPart.Virt;
begin
  Size:= 3;
end;

procedure TPartHelper.Extra;
begin
  GValue:= 1;
end;

function THost.GetLazy: TPart;
begin
  if FPart = nil then FPart:= TPart.Create;
  Result:= FPart;
end;

procedure THost.Fill;
begin
  FPart:= TPart.Create;
end;

procedure THost.Work;
begin
  FPart:= nil;
  FPart.Run; // HIT
  FPart:= nil;
  Fill;
  FPart.Run;
  Self.FPart:= nil;
  FPart.Run; // HIT
  if FPart = nil then Fill;
  FPart.Run;
  if Lazy = nil then Lazy.Run;
end;

procedure Locals(pFlag: Boolean);
var
  L: TPart;
begin
  L:= nil;
  L.Run; // HIT
  L:= nil;
  L.Size:= 4; // HIT
  L:= nil;
  L.Virt; // HIT
  L:= nil;
  L.Free;
  L.Safe;
  L.Extra;
  GValue:= L.Kind;
  Make(L);
  L.Run;
  L:= nil;
  if pFlag then L:= TPart.Create;
  L.Run;
  FreeAndNil(L);
  L.Run; // HIT
  L:= nil;
  case GValue of
    1: L:= TPart.Create;
    2: Exit;
  else
    L:= TPart.Create;
  end;
  L.Run;
  L:= nil;
  if pFlag then Exit;
  L.Run; // HIT
  L:= nil;
  if L is TPart then L.Run;
  if L <> nil then L.Run;
  if L <> nil then L:= TPart.Create;
  L.Run; // HIT
end;

procedure Tests(pPart: TPart);
begin
  if pPart = nil then pPart.Run; // HIT
  if not Assigned(pPart) then
    pPart.Run // HIT
  else
    pPart.Run;
  if pPart <> nil then
    pPart.Run
  else
    pPart.Run; // HIT
  if (pPart <> nil) or (pPart.Size = 1) then GValue:= 1; // HIT
  if (pPart = nil) or (pPart.Size = 1) then GValue:= 2;
  if (pPart <> nil) and (pPart.Size = 1) then GValue:= 3;
  if (pPart = nil) and (GValue = 1) then GValue:= pPart.Size; // HIT
  if pPart = nil then
  begin
    pPart:= TPart.Create;
    pPart.Run;
  end;
  if pPart = nil then Exit;
  pPart.Run;
  if (pPart = nil) or (GValue = 1) then pPart.Run;
  GValue:= if pPart = nil then 0 else pPart.Size;
end;

procedure Loops(pPart: TPart; pCount: Integer);
var
  L: TPart;
begin
  while pPart <> nil do Make(pPart);
  pPart.Run; // HIT
  while pPart <> nil do
    if GValue = 1 then Break
    else Make(pPart);
  pPart.Run;
  L:= nil;
  for var I: Integer:= 0 to pCount do
  begin
    if I > 0 then L.Run;
    L:= TPart.Create;
  end;
  L:= nil;
  repeat
    Make(L);
    if GValue = 2 then Continue;
  until L <> nil;
  L.Run;
end;

procedure Tries;
var
  L: TPart;
begin
  L:= nil;
  try
    L:= TPart.Create;
    L.Run;
  finally
    L.Run;
  end;
  L:= nil;
  try
    Make(L);
  except
    L.Run;
  end;
  L:= nil;
  try
    GValue:= 1;
  finally
    L.Run; // HIT
  end;
end;

procedure Kinds;
var
  G: IGo;
  N: TNote;
  P: PNum;
begin
  G:= nil;
  G.Go; // HIT
  N:= nil;
  N(1); // HIT
  P:= nil;
  P^:= 1; // HIT
  P:= nil;
  GValue:= SizeOf(P^);
  Fill(P^);
  P:= nil;
  GValue:= P^ + 1; // HIT
  P:= nil;
  TPart(P^).Run; // HIT
end;

{ a loop without a body stopped the whole check of the unit }
procedure EmptyLoops;
var
  L: TPart;
begin
  repeat until GValue > 1;
  L:= nil;
  L.Run; // HIT
end;

procedure Shared;
var
  L: TPart;

  procedure Inner;
  begin
    L:= TPart.Create;
  end;

begin
  L:= nil;
  Inner;
  L.Run;
end;

end.
