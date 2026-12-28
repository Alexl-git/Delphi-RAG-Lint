unit uEvents;

interface

uses
  System.Classes;

type
  TCountEvent = procedure(Sender: TObject; ACount: Integer) of object;

  TWorker = class
  private
    FOnStart: TNotifyEvent;
    FOnStop: TNotifyEvent;
    FOnCount: TCountEvent;
    FOnPass: TNotifyEvent;
    FOnOther: TNotifyEvent;
    FOnBranch: TNotifyEvent;
    FOnRead: TNotifyEvent;
    FOnPassed: TNotifyEvent;
    FInner: TWorker;
    procedure SetOnStop(const AValue: TNotifyEvent);
    procedure SetOnPassed(const AValue: TNotifyEvent);
  public
    procedure Run;
    property OnStart: TNotifyEvent read FOnStart write FOnStart; // HIT
    property OnStop: TNotifyEvent read FOnStop write SetOnStop; // HIT
    property OnCount: TCountEvent read FOnCount write FOnCount;
    { given to a call }
    property OnPass: TNotifyEvent read FOnPass write FOnPass;
    { only a branch that is not compiled calls it }
    property OnBranch: TNotifyEvent read FOnBranch write FOnBranch;
    { another routine reads the property }
    property OnRead: TNotifyEvent read FOnRead write FOnRead;
    { the setter hands the handler on }
    property OnPassed: TNotifyEvent read FOnPassed write SetOnPassed;
    { no event by its name }
    property Other: TNotifyEvent read FOnOther write FOnOther;
  end;

procedure Connect(AWorker: TWorker; AHandler: TNotifyEvent);
procedure Fire(AWorker: TWorker; AEvent: TNotifyEvent);

implementation

procedure Fire(AWorker: TWorker; AEvent: TNotifyEvent);
begin
  if Assigned(AEvent) then
    AEvent(AWorker);
end;

procedure TWorker.Run;
begin
  if Assigned(FOnCount) then
    FOnCount(Self, 1);
  Fire(Self, FOnPass);
  {$IFDEF NEVER_DEFINED}
  if Assigned(FOnBranch) then
    FOnBranch(Self);
  {$ENDIF}
end;

procedure TWorker.SetOnStop(const AValue: TNotifyEvent);
begin
  if @FOnStop <> @AValue then
    FOnStop := AValue;
end;

procedure TWorker.SetOnPassed(const AValue: TNotifyEvent);
begin
  FOnPassed := AValue;
  FInner.OnCount := nil;
  FInner.OnPass := AValue;
end;

procedure Connect(AWorker: TWorker; AHandler: TNotifyEvent);
begin
  AWorker.OnStart := AHandler;
  Fire(AWorker, AWorker.OnRead);
end;

end.
