unit System.SysUtils;

interface

type
  TEncoding = class(TObject)
  public
    class function UTF8: TEncoding;
    function GetString(ACount: Integer): string;
    {$IFOPT Q+}
    procedure Check;
    {$ENDIF}
  end;

  TStringHelper = record helper for string
    function Trim: string;
    function Split(const AMark: string): TArray<string>;
    function Codes: TArray<Integer>;
  end;

implementation

class function TEncoding.UTF8: TEncoding;
begin
  Result:= nil;
end;

function TEncoding.GetString(ACount: Integer): string;
begin
  Result:= '';
end;

{$IFOPT Q+}
procedure TEncoding.Check;
begin
end;
{$ENDIF}

function TStringHelper.Trim: string;
begin
  Result:= Self;
end;

function TStringHelper.Split(const AMark: string): TArray<string>;
begin
  Result:= nil;
end;

function TStringHelper.Codes: TArray<Integer>;
begin
  Result:= nil;
end;

end.
