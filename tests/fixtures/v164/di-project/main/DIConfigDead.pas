unit DIConfigDead;

{ Fixture v164 D1: a second container configuration nothing calls (the ORM3
  SERVER uDIContainerConfig shape). Its registrations repeat live ones, which
  must report as unreachable, never as duplicates. }

interface

procedure RegisterDead;
procedure RegisterDeadOuter;

implementation

uses
  DIIntf, DIImpls;

procedure RegisterDead; // FIRE di-registration-unreachable
begin
  GlobalContainer.RegisterType<TDupImpl>.Implements<IDup1>;
  GlobalContainer.RegisterType<TAlphaImpl>.Implements<IAlpha>;
end;

procedure RegisterDeadInner; // FIRE di-registration-unreachable
begin
  GlobalContainer.RegisterType<TGammaImpl>.Implements<IGamma>('deep');
end;

procedure RegisterDeadOuter;
begin
  RegisterDeadInner;
end;

end.
