unit uQ;

interface

type
  THost = class
  public
    procedure Feed(X: Integer);
  end;

  TObj = class
  private
    FActive: Boolean;
    function GetActive: Boolean;
  public
    property Active: Boolean read GetActive;
    property Raw: Boolean read FActive;
  end;

procedure Go;

implementation

procedure THost.Feed(X: Integer);
begin
end;

function TObj.GetActive: Boolean;
begin
  Result:= FActive;
end;

procedure Go;
var
  H: THost;
  O: TObj;
  B: Boolean;
begin
  H := THost.Create;
  O := TObj.Create;
  H.Feed(1);
  if O.Active then H.Feed(2);
  H.Feed(3); H.Feed(4);
  B := O.Raw;
end;

end.
