unit uCoApp;

interface

uses
  uCoLib;

type
  TWidget = class(TCoBase, ICoThing)
  public
    procedure Ping;
    procedure Paint(N: Integer);
    procedure Grow(N, M: Integer);
  end;

  TPlain = class(TCoBase)
  public
    procedure Grow(N, M: Integer);
  end;

function RunCo: Integer;

implementation

procedure TWidget.Ping;
begin
end;

procedure TWidget.Paint(N: Integer);
begin
  Grow(N, N);
end;

procedure TWidget.Grow(N, M: Integer);
begin
end;

procedure TPlain.Grow(N, M: Integer);
begin
end;

function RunCo: Integer;
begin
  var W: ICoThing:= TWidget.Create;
  W.Ping;
  Result:= 0;
end;

end.