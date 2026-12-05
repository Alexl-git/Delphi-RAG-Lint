unit DiLocatorExempt;

{ FP-F4 (1.67): di-service-locator exemptions. No registration in this unit, so every Resolve here used to report.
  Silent: a factory that is handed the container as a parameter, the unit's lazy global accessor (a unit-level variable
  filled from the container), and the start-up handlers ServiceCreate / ServiceStart of a TService host.
  FIRE: a lazy FIELD fallback, a method of a non-service class that happens to be named ServiceStart, a field filled
  from GlobalContainer, and a Resolve on a LOCAL variable that holds the container. }

interface

uses
  Vcl.SvcMgr, Spring.Container;

type
  TPlanFactory = class
    class function NewPlan(AContainer: TContainer): IPlan; static;
    class function NewObject(const AContainer: TContainer): IPlan; static;
  end;

  THostService = class(TService)
    procedure ServiceCreate(Sender: TObject);
    procedure ServiceStart(Sender: TService; var Started: Boolean);
    procedure LogActivity(const AText: string);
  private
    FLogger: ILogger;
  end;

  TNotAService = class
    procedure ServiceStart;
  end;

  TViewModel = class
  private
    FStations: IStations;
    procedure Load;
  end;

function Logger: ILogger;

implementation

var
  GLogger: ILogger = nil;

class function TPlanFactory.NewPlan(AContainer: TContainer): IPlan;
begin
  Result := AContainer.Resolve<IPlan>;
end;

class function TPlanFactory.NewObject(const AContainer: TContainer): IPlan;
begin
  Result := AContainer.Resolve<IPlan>;
  if Assigned(Result) then Result.Service := AContainer.Resolve<IService>;
end;

function Logger: ILogger;
begin
  if GLogger = nil then GLogger := GlobalContainer.Resolve<ILogger>;
  Result := GLogger;
end;

procedure THostService.ServiceCreate(Sender: TObject);
begin
  FLogger := GlobalContainer.Resolve<ILogger>;
end;

procedure THostService.ServiceStart(Sender: TService; var Started: Boolean);
begin
  var LLog: ILogger := GlobalContainer.Resolve<ILogger>;
  LLog.Info('started');
  Started := True;
end;

procedure THostService.LogActivity(const AText: string);
begin
  if FLogger = nil then FLogger := GlobalContainer.Resolve<ILogger>;  // FIRE di-service-locator
  FLogger.Info(AText);
end;

procedure TNotAService.ServiceStart;
begin
  GlobalContainer.Resolve<ILogger>.Info('start');  // FIRE di-service-locator
end;

procedure TViewModel.Load;
var
  LContainer: TContainer;
begin
  FStations := GlobalContainer.Resolve<IStations>;  // FIRE di-service-locator
  LContainer := GlobalContainer;
  LContainer.Resolve<IStations>.Refresh;  // FIRE di-service-locator
end;

end.