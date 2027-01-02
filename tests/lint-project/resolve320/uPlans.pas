unit uPlans;

{ 2.20, di-resolve-unregistered: a call of an unknown object does not lead to the method with the same name,
  and a static class method does not implement the interface method with its name. }

interface

uses
  Spring.Container;

type
  IPlanService = interface
    ['{7E0C2B53-6C0E-4E0D-9C1B-0C7C7F4B0A11}']
    procedure Run;
  end;

  IPriceService = interface
    ['{7E0C2B53-6C0E-4E0D-9C1B-0C7C7F4B0A13}']
    procedure Run;
  end;

  IKeeper = interface
    ['{7E0C2B53-6C0E-4E0D-9C1B-0C7C7F4B0A14}']
    procedure Keep(pContainer: TContainer);
    procedure LoadFrom(pContainer: TContainer);
  end;

  TKeeper = class(TInterfacedObject)
  public
    procedure Keep(pContainer: TContainer);
  end;

  TPriceForm = class(TForm)
    procedure PriceClick(Sender: TObject);
  end;

  TPlans = class
  public
    class procedure Inject(pContainer: TContainer); static;
    class procedure CreateNew(pContainer: TContainer); static;
    class procedure LoadFrom(pContainer: TContainer); static;
    class procedure Open(pContainer: TContainer); static;
    class procedure OpenNow(pContainer: TContainer); static;
  end;

implementation

{$R *.dfm}

class procedure TPlans.Inject(pContainer: TContainer);
begin
  pContainer.Resolve<IPlanService>.Run;
end;

class procedure TPlans.CreateNew(pContainer: TContainer);
begin
  Inject(pContainer);
end;

class procedure TPlans.LoadFrom(pContainer: TContainer);
begin
  Inject(pContainer);
end;

class procedure TPlans.Open(pContainer: TContainer);
begin
  OpenNow(pContainer);
end;

class procedure TPlans.OpenNow(pContainer: TContainer);
begin
  pContainer.Resolve<IPriceService>.Run; // HIT di-resolve-unregistered
end;

procedure TKeeper.Keep(pContainer: TContainer);
begin
  pContainer.Resolve<IPriceService>.Run; // HIT di-resolve-unregistered
end;

procedure TPriceForm.PriceClick(Sender: TObject);
begin
  GlobalContainer.Resolve<IPriceService>.Run; // HIT di-resolve-unregistered
end;

end.
