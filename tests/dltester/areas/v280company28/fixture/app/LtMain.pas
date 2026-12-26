unit LtMain;

{ Exception and EOSError of the library }

interface

uses
  System.SysUtils;

type
  TShow = class
  private
    FException: Exception;
  public
    procedure Show;
    function Code(E: Exception): Cardinal;
  end;

implementation

procedure TShow.Show;
begin
  if FException is Exception then FException.Free;
end;

function TShow.Code(E: Exception): Cardinal;
begin
  Result:= EOSError(E).ErrorCode;
end;

end.
