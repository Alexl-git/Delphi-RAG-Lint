unit uEvt;
interface
uses System.SysUtils, System.Classes;
type
  TJob = class
  private
    FOnDone: TNotifyEvent;
  public
    constructor Create(AOnDone: TNotifyEvent = nil);
    procedure Done;
  end;
  TFeed = class
  private
    FHasData: Boolean;
    FOnData: TNotifyEvent;
  public
    procedure Push;
    property OnData: TNotifyEvent read FOnData write FOnData;
  end;
  TTick = class
  private
    FOnTick: TNotifyEvent;
    procedure DefaultTick(Sender: TObject);
  public
    constructor Create;
    procedure Tick;
    property OnTick: TNotifyEvent read FOnTick write FOnTick;
  end;
  TWatch = class
  private
    FOnStop: TNotifyEvent;
    FOnStep: TNotifyEvent;
    FOnNext: TNotifyEvent;
    FOldChange: TNotifyEvent;
    FOnScroll: TNotifyEvent;
    procedure HandleStop(Sender: TObject);
    function HasScrollHandler: Boolean;
  public
    constructor Create(AOnStep, AOnNext: TNotifyEvent; AText: TStringList);
    procedure Run;
    property OnScroll: TNotifyEvent read FOnScroll write FOnScroll;
  end;
implementation
constructor TWatch.Create(AOnStep, AOnNext: TNotifyEvent; AText: TStringList);
begin
  inherited Create;
  if not Assigned(AOnStep) then
    raise EArgumentNilException.Create('AOnStep');
  FOnStep := AOnStep;
  FOnStop := HandleStop;
  FOnNext := AOnNext;
  FOldChange := AText.OnChange;
end;
procedure TWatch.HandleStop(Sender: TObject);
begin
end;
function TWatch.HasScrollHandler: Boolean;
begin
  Result := Assigned(FOnScroll);
end;
procedure TWatch.Run;
begin
  FOnStep(Self); // OK event-call-without-assigned
  FOnStop(Self); // OK event-call-without-assigned
  FOnNext(Self); // OK event-call-without-assigned
  FOldChange(Self); // HIT event-call-without-assigned
  if HasScrollHandler then
    FOnScroll(Self); // OK event-call-without-assigned
end;
constructor TJob.Create(AOnDone: TNotifyEvent);
begin
  inherited Create;
  FOnDone := AOnDone;
end;
procedure TJob.Done;
begin
  FOnDone(Self); // HIT event-call-without-assigned
end;
procedure TFeed.Push;
begin
  if FHasData then
    FOnData(Self); // HIT event-call-without-assigned
end;
constructor TTick.Create;
begin
  inherited Create;
  FOnTick := DefaultTick;
end;
procedure TTick.DefaultTick(Sender: TObject);
begin
end;
procedure TTick.Tick;
begin
  FOnTick(Self); // HIT event-call-without-assigned
end;
end.