unit uEvents;

interface

uses
  System.Classes;

type
  TWatcher = class
  private
    FOnChange: TNotifyEvent;
    FOnDone: TNotifyEvent;
    procedure HandleDone(Sender: TObject);
  public
    constructor Create;
    procedure Run;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

constructor TWatcher.Create;
begin
  inherited Create;
  FOnDone := HandleDone;
end;

procedure TWatcher.HandleDone(Sender: TObject);
begin
  if Sender = nil then
    Exit;
end;

procedure TWatcher.Run;
begin
  FOnChange(Self); // HIT
  FOnDone(Self);
end;

end.
