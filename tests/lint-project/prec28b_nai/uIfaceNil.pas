unit uIfaceNil;

{ not-assigned-interface: a nil test, an equal condition and `as` (PREC28-B). }

interface

type
  INode = interface
    ['{4F7C7C0E-8C41-4E53-8D34-2B1F2B2A7C01}']
    function Next: INode;
    procedure Go;
  end;
  IWait = interface
    ['{4F7C7C0E-8C41-4E53-8D34-2B1F2B2A7C02}']
    procedure Start;
    procedure Stop;
  end;
  TWalker = class
  private
    FSilent: Boolean;
    function First(AKind: Integer): INode;
    procedure MakeWait(out AWait: IWait);
  public
    procedure Walk(AKind: Integer);
    procedure Repair(AKind: Integer);
    procedure Run(ASilent: Boolean);
    procedure Copy(AKind: Integer; out ATarget: IWait);
    procedure Unguarded(AKind: Integer);
    procedure TestedTooLate(AKind: Integer);
  end;

implementation

function TWalker.First(AKind: Integer): INode;
begin
  Result:= nil;
end;

procedure TWalker.MakeWait(out AWait: IWait);
begin
  AWait:= nil;
end;

procedure TWalker.Walk(AKind: Integer);
var
  N: INode;
begin
  if AKind = 1 then N:= First(AKind);
  while N <> nil do
  begin
    N.Go;
    N:= N.Next;
  end;
end;

procedure TWalker.Repair(AKind: Integer);
var
  N: INode;
begin
  if AKind = 1 then N:= First(AKind);
  if N = nil then N:= First(0);
  N.Go;
end;

procedure TWalker.Run(ASilent: Boolean);
var
  W: IWait;
begin
  FSilent:= ASilent;
  if not FSilent then
  begin
    MakeWait(W);
    W.Start;
  end;
  try
    Walk(1);
  finally
    if not FSilent then W.Stop;
  end;
end;

procedure TWalker.Copy(AKind: Integer; out ATarget: IWait);
var
  N: INode;
begin
  if AKind = 1 then N:= First(AKind);
  ATarget:= N as IWait;
end;

procedure TWalker.Unguarded(AKind: Integer);
var
  N: INode;
begin
  if AKind = 1 then N:= First(AKind);
  N.Go; // HIT
end;

procedure TWalker.TestedTooLate(AKind: Integer);
var
  N: INode;
begin
  if AKind = 1 then N:= First(AKind);
  if N <> nil then Walk(AKind);
  N.Go; // HIT
end;

end.