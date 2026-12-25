unit uRtSpec;

{ Fixture of speculative-generality (2.7 tail). HIT lines only. }

interface

uses
  System.SysUtils;

type
  EFamily = class(Exception); // HIT
  EFamilyMember = class(EFamily);
  ECaught = class(Exception);
  ECaughtMember = class(ECaught);
  ERaised = class(Exception);
  ERaisedMember = class(ERaised);
  TPlainBase = class // HIT
  end;
  TPlainHeir = class(TPlainBase)
  end;
  IHandle = interface
  end;
  THandle1 = class(TInterfacedObject,
    IHandle)
  end;
  IUnheld = interface // HIT
  end;
  TUnheld = class(TInterfacedObject,
    IUnheld)
  end;
  INoCount = interface // HIT
  end;
  TNoCount = class(TInterfacedPersistentLike, INoCount)
  end;
  IApart = interface // HIT
  end;
  IDeep = interface // HIT
  end;
  TDeepBase = class(TInterfacedPersistentLike, IDeep)
  end;
  TDeepA = class(TDeepBase)
  end;
  TDeepB = class(TDeepBase)
  end;
  IDeepHeld = interface
  end;
  TDeepHeldBase = class(TInterfacedPersistentLike, IDeepHeld)
  end;
  TDeepHeldA = class(TDeepHeldBase)
  end;
  TDeepHeldB = class(TDeepHeldBase)
  end;

function NewHandle: IHandle;
function NewNoCount: INoCount;
function NewApart: IApart;
procedure TakeDeep(const pDeep: IDeepHeld);

implementation

uses
  uRtSpecApart;

function NewHandle: IHandle;
begin
  Result:= THandle1.Create;
end;

function NewNoCount: INoCount;
begin
  Result:= nil;
end;

function NewApart: IApart;
begin
  Result:= TApart.Create;
end;

procedure TakeDeep(const pDeep: IDeepHeld);
begin
  try
    if pDeep = nil then raise ERaised.Create('none');
  except
    on E: ECaught do Exit;
  end;
end;

end.
