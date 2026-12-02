unit DiLocator;

{ B6 di-service-locator (OFF by default). No registration in this unit: it is not a composition root. }

interface

type
  TOrderViewModel = class
    procedure Load;
    procedure Save;
  end;

implementation

procedure TOrderViewModel.Load;
var
  LRepo: IOrderRepo;
begin
  LRepo := GlobalContainer.Resolve<IOrderRepo>;  // FIRE di-service-locator
  LRepo.Load;
end;

procedure TOrderViewModel.Save;
begin
  GlobalContainer.TryResolve<IOrderRepo>.Save;  // FIRE di-service-locator
end;

end.
