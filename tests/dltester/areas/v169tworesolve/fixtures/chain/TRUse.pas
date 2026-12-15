unit TRUse;

{ Fixture lane v169 EXT-TWORESOLVE. A line tagged `RES <I> <J> ...` holds exactly those container
  Resolve / TryResolve sites, in source order, and must carry exactly one di-resolve ref for each.
  An untagged line carries none. A line tagged `FIRE <I> ...` must get one di-resolve-unregistered
  finding per named interface (ITrX and ITrY are registered nowhere). }

interface

type
  ITrA = interface
    procedure Run;
    function Ready: Boolean;
    procedure Take(const AItem: IInterface);
  end;

  ITrB = interface
    procedure Run;
    function Ready: Boolean;
  end;

  ITrX = interface
    procedure Run;
  end;

  ITrY = interface
    procedure Run;
  end;

  TTrA = class(TInterfacedObject, ITrA)
  end;

  TTrB = class(TInterfacedObject, ITrB)
  end;

procedure RegisterAll;
procedure UseAll;
procedure Take(const AItem: IInterface);

implementation

procedure RegisterAll;
begin
  GlobalContainer.RegisterType<TTrA>.Implements<ITrA>;
  GlobalContainer.RegisterType<TTrB>.Implements<ITrB>;
end;

procedure Take(const AItem: IInterface);
begin
end;

procedure UseAll;
var
  A: ITrA;
  B: ITrB;
begin
  A := GlobalContainer.Resolve<ITrA>; // single assigned: RES ITrA
  GlobalContainer.Resolve<ITrA>.Run; // single statement: RES ITrA
  if GlobalContainer.Resolve<ITrA>.Ready then // single condition: RES ITrA
    Take(A);
  GlobalContainer.Resolve<ITrA>('main').Run; // single named: RES ITrA
  GlobalContainer.Resolve<ITrA>.Scope.Resolve<ITrB>.Run; // two in a statement: RES ITrA ITrB
  B := GlobalContainer.Resolve<ITrA>.Scope.Resolve<ITrB>; // two assigned: RES ITrA ITrB
  if GlobalContainer.Resolve<ITrA>.Scope.Resolve<ITrB>.Ready then // two in a condition: RES ITrA ITrB
    Take(B);
  Take(GlobalContainer.Resolve<ITrA>.Scope.Resolve<ITrB>); // two in an argument: RES ITrA ITrB
  B := GlobalContainer.Resolve<ITrA>('main').Scope.Resolve<ITrB>('side'); // two named: RES ITrA ITrB
  GlobalContainer.Resolve<ITrA>.Scope.Resolve<ITrB>.Scope.Resolve<ITrA>.Run; // three in a statement: RES ITrA ITrB ITrA
  if GlobalContainer.Resolve<ITrA>.Scope.Resolve<ITrB>.Scope.Resolve<ITrA>.Ready then // three in a condition: RES ITrA ITrB ITrA
    Take(A);
  GlobalContainer.Resolve<ITrA>.Take(GlobalContainer.Resolve<ITrB>); // nested in the argument of a Resolve chain: RES ITrA ITrB
  A := Wrap(GlobalContainer.Resolve<ITrA>(GlobalContainer.Resolve<ITrB>.Ready)); // nested in a Resolve argument: RES ITrA ITrB
  GlobalContainer.Resolve<ITrA>.Scope.TryResolve<ITrB>(B); // mixed in a statement: RES ITrA ITrB
  if GlobalContainer.Resolve<ITrA>.Scope.TryResolve<ITrB>(B) then // mixed in a condition: RES ITrA ITrB
    Take(B);
  GlobalContainer.Resolve<ITrX>.Scope.Resolve<ITrY>.Run; // unregistered statement: RES ITrX ITrY FIRE ITrX ITrY
  if GlobalContainer.Resolve<ITrX>.Scope.Resolve<ITrY> <> nil then // unregistered condition: RES ITrX ITrY FIRE ITrX ITrY
    Take(A);
  GlobalContainer.Resolve<ITrX>.Scope.Resolve<ITrB>.Run; // inner unregistered: RES ITrX ITrB FIRE ITrX
end;

end.
