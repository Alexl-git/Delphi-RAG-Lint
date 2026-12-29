unit uSetup;

interface

uses
  Spring.Container;

procedure RegisterQuick(const AContainer: TContainer);
procedure RegisterSlow(const AContainer: TContainer);

implementation

uses
  uTypes;

procedure RegisterQuick(const AContainer: TContainer);
begin
  AContainer.RegisterType<TClock>.Implements<IClock>;
end;

procedure RegisterSlow(const AContainer: TContainer);
begin
  AContainer.RegisterType<TSlowClock>.Implements<IClock>; // HIT di-duplicate-registration
end;

end.
