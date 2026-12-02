unit DIUse;

{ Fixture v164 D1: the resolve sites. UseServices is reached from the program
  body; DeadResolve and DeepDeadResolve are not (the ORM3 uPLANLIST
  TPlanFactory shape), so their unregistered resolves stay silent. TFactory
  resolves its own generic parameter: a wildcard, never a finding. }

interface

uses
  DIIntf;

procedure UseServices;

type
  TFactory<I: IInterface> = class
    class function Make: I;
    class function MakeGen: IGen<I>;
  end;

implementation

procedure UseServices;
var
  X: IInterface;
  B: Boolean;
begin
  X := GlobalContainer.Resolve<IAlpha>;
  B := GlobalContainer.TryResolve<IOrphan>(X);
  X := GlobalContainer.Resolve<IByInstance>;
  X := GlobalContainer.Resolve<ISelfSvc>;
  X := GlobalContainer.Resolve<IGen<TAlphaThing>>;
  X := GlobalContainer.Resolve<DIIntf.IAlpha>;
  X := GlobalContainer.Resolve<IOrphan>; // FIRE di-resolve-unregistered
  X := GlobalContainer.Resolve<IGen<TBetaThing>>; // FIRE di-resolve-unregistered
  X := TFactory<IAlpha>.Make;
  X := TFactory<IAlpha>.MakeGen;
end;

class function TFactory<I>.Make: I;
begin
  Result := GlobalContainer.Resolve<I>;
end;

class function TFactory<I>.MakeGen: IGen<I>;
begin
  Result := GlobalContainer.Resolve<IGen<I>>;
end;

procedure DeadResolve;
var
  X: IInterface;
begin
  X := GlobalContainer.Resolve<IOrphanDead>;
end;

procedure DeepDeadResolve;
var
  X: IInterface;
begin
  X := GlobalContainer.Resolve<IOrphanDeep>;
end;

procedure DeadCaller;
begin
  DeepDeadResolve;
end;

end.
