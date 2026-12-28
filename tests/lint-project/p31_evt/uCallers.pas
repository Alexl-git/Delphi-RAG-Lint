unit uCallers;

{ event-call-without-assigned: a private method that every caller guards needs no test of its own. }

interface

uses
  System.Classes;

type
  TFileEvent = procedure(const AName: string) of object;

  TFinder = class(TThread)
  private
    FOnEnter: TFileEvent;
    FOnFound: TFileEvent;
    FOnLeave: TFileEvent;
    FOnError: TFileEvent;
    FCurrent: string;
    procedure DoEnter;
    procedure DoFound;
    procedure DoLeave;
    procedure DoError;
  public
    procedure Execute; override;
    property OnEnter: TFileEvent read FOnEnter write FOnEnter;
    property OnFound: TFileEvent read FOnFound write FOnFound;
    property OnLeave: TFileEvent read FOnLeave write FOnLeave;
    property OnError: TFileEvent read FOnError write FOnError;
  end;

implementation

procedure TFinder.DoEnter;
begin
  FOnEnter(FCurrent); // OK event-call-without-assigned
end;

procedure TFinder.DoFound;
begin
  FOnFound(FCurrent); // HIT event-call-without-assigned
end;

procedure TFinder.DoLeave;
begin
  FOnLeave(FCurrent); // HIT event-call-without-assigned
end;

procedure TFinder.DoError;
begin
  FOnError(FCurrent); // HIT event-call-without-assigned
end;

procedure TFinder.Execute;
begin
  if Assigned(FOnEnter) then
    DoEnter;
  if Assigned(FOnEnter) and (FCurrent <> '') then
    Synchronize(DoEnter);
  if Assigned(FOnFound) then
    DoFound;
  DoFound;
  if Assigned(FOnEnter) then
    DoLeave;
  if not Assigned(FOnError) then
    DoError;
end;

end.