unit System.SysUtils;
interface
type
  TStringBuilder = class
  public
    constructor Create;
    function Append(const AValue: string): TStringBuilder; overload;
    function Append(const AValue: Integer): TStringBuilder; overload;
    function Append(const AValue: TObject): TStringBuilder; overload;
    function Clear: TStringBuilder;
  end;
implementation
constructor TStringBuilder.Create;
begin
end;
function TStringBuilder.Append(const AValue: string): TStringBuilder;
begin
  Result:= Self;
end;
function TStringBuilder.Append(const AValue: Integer): TStringBuilder;
begin
  Result:= Self;
end;
function TStringBuilder.Append(const AValue: TObject): TStringBuilder;
begin
  Result:= Self;
end;
function TStringBuilder.Clear: TStringBuilder;
begin
  Result:= Self;
end;
end.
