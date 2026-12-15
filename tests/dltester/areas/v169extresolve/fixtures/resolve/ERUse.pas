unit ERUse;

{ Fixture lane v169 EXT-RESOLVE-EXPR. Every line tagged RES:<I> holds exactly ONE container
  Resolve<I> / TryResolve<I> site and must carry exactly one di-resolve ref named I. Untagged
  lines carry none. The first two are the forms the extractor recorded before 1.69 (controls).
  IErB is registered nowhere: di-resolve-unregistered fires on its two Resolve sites (FIRE),
  never on the TryResolve. }

interface

type
  IErA = interface
    function Ready: Boolean;
    procedure Run;
  end;

  IErB = interface
    function GetValue: Integer;
    procedure SetValue(const AValue: Integer);
    property Value: Integer read GetValue write SetValue;
  end;

  TErAImpl = class(TInterfacedObject, IErA)
    function Ready: Boolean;
    procedure Run;
  end;

procedure RegisterAll;
procedure UseAll;
procedure Take(const A: IErA);
function Wrap(const B: IErB): IErB;

implementation

function TErAImpl.Ready: Boolean;
begin
  Result := True;
end;

procedure TErAImpl.Run;
begin
end;

procedure RegisterAll;
begin
  GlobalContainer.RegisterType<TErAImpl>.Implements<IErA>;
end;

procedure Take(const A: IErA);
begin
end;

function Wrap(const B: IErB): IErB;
begin
  Result := B;
end;

procedure UseAll;
var
  X: IErA;
  B: IErB;
begin
  X := GlobalContainer.Resolve<IErA>; // RES:IErA assigned
  GlobalContainer.Resolve<IErA>.Run; // RES:IErA statement chain
  if GlobalContainer.Resolve<IErA> <> nil then // RES:IErA if-condition
    Take(X);
  Take(GlobalContainer.Resolve<IErA>); // RES:IErA argument
  if GlobalContainer.Resolve<IErA>.Ready then // RES:IErA member access in a condition
    Take(X);
  if GlobalContainer.TryResolve<IErB>(B) then // RES:IErB TryResolve in a condition
    Take(X);
  var Y := GlobalContainer.Resolve<IErA>; // RES:IErA inline var
  GlobalContainer.Resolve<IErB>.Value := 1; // FIRE di-resolve-unregistered RES:IErB assignment target
  B := Wrap(GlobalContainer.Resolve<IErB>); // FIRE di-resolve-unregistered RES:IErB argument inside an assignment
  while not GlobalContainer.Resolve<IErA>.Ready do // RES:IErA while-condition
    Y.Run;
  Take(Y);
end;

end.