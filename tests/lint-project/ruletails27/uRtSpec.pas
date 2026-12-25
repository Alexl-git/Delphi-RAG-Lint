unit uRtSpec;

{ Fixture of speculative-generality (2.7 tail). HIT lines only. }

interface

uses
  System.SysUtils;

type
  EFamily = class(Exception);
  EFamilyMember = class(EFamily);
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
  IDeep = interface
  end;
  TDeepBase = class(TInterfacedPersistentLike, IDeep)
  end;
  TDeepA = class(TDeepBase)
  end;
  TDeepB = class(TDeepBase)
  end;

function NewHandle: IHandle;
function NewNoCount: INoCount;
function NewApart: IApart;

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

end.
