unit CsLib;

interface

type
  TBoolCall = function: Boolean of object;

  TLibDialog = class
  private
    FName: string;
    FOnAsk: TBoolCall;
  public
    constructor Create;
    function Execute: Boolean;
    function Find(AIndex: Integer): Boolean;
    procedure Clear;
    class procedure Keep<T>(const AValue: T);
    property Name: string read FName;
    property OnAsk: TBoolCall read FOnAsk write FOnAsk;
  end;

function LibTicks: Integer;

implementation

constructor TLibDialog.Create;
begin
  FName:= 'x';
end;

function TLibDialog.Execute: Boolean;
begin
  Result:= FName <> '';
end;

function TLibDialog.Find(AIndex: Integer): Boolean;
begin
  Result:= AIndex > 0;
end;

class procedure TLibDialog.Keep<T>(const AValue: T);
begin
end;

procedure TLibDialog.Clear;
begin
  FName:= '';
end;

function LibTicks: Integer;
begin
  Result:= 1;
end;

end.
