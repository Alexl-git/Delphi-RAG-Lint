unit uWork;

interface

uses
  Winapi.Windows, Vcl.Forms;

type
  TWorker = class
  private
    FLevel: Integer;
    procedure SetLevel(AValue: Integer);
  public
    constructor Create;
    procedure Start;
    procedure Rest;
    procedure Skipped;
    procedure SeeMessage(var Msg: TMsg; var Handled: Boolean);
    property Level: Integer read FLevel write SetLevel;
  end;

procedure StartWork;

implementation

procedure StartWork;
begin
end;

constructor TWorker.Create;
begin
  FLevel:= 1;
  Application.OnMessage:= SeeMessage;
end;

procedure TWorker.SetLevel(AValue: Integer);
begin
  FLevel:= AValue;
end;

procedure TWorker.Start;
begin
end;

procedure TWorker.Rest;
begin
end;

procedure TWorker.Skipped;
begin
end;

procedure TWorker.SeeMessage(var Msg: TMsg; var Handled: Boolean);
begin
end;

end.
