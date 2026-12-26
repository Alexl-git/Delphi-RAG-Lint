unit uDtors;

interface

uses
  Winapi.Messages, uLibBase, uBase, uNowhere;

type
  TPlain = class(TApi)
  public
    destructor Destroy; override;
  end;
  TOwner = class(TWithDtor)
  public
    destructor Destroy; override;
  end;
  TLost = class(TNowhere)
  public
    destructor Destroy; override;
  end;

implementation

destructor TPlain.Destroy;
begin
  Writeln('x');
end;

destructor TOwner.Destroy; // HIT
begin
  Writeln('x');
end;

destructor TLost.Destroy; // HIT
begin
  Writeln('x');
end;

end.