unit System.SysUtils;
{ A small stand-in for the library: only what the fixtures use. }
interface
type
  TStringBuilder = class
  private
    function GetLength: Integer;
    procedure SetLength(AValue: Integer);
  protected
    FData: string;
    FLength: Integer;
  public
    constructor Create; overload;
    constructor Create(ACapacity: Integer); overload;
    constructor Create(const AValue: string); overload;
    function Append(const AValue: string): TStringBuilder; overload;
    function Append(const AValue: Integer): TStringBuilder; overload;
    function Append(const AValue: Boolean): TStringBuilder; overload;
    function Append(const AValue: TObject): TStringBuilder; overload;
    function AppendLine(const AValue: string): TStringBuilder; overload;
    function AppendLine: TStringBuilder; overload;
    procedure Clear;
    function ToString: string; override;
    property Length: Integer read GetLength write SetLength;
  end;
var
  TrueBoolStrs: array of string;
  FalseBoolStrs: array of string;
function BoolToStr(B: Boolean; UseBoolStrs: Boolean = False): string;
function IntToStr(Value: Integer): string;
procedure FreeAndNil(var Obj: TObject);
implementation
procedure VerifyBoolStrArray;
begin
  if Length(TrueBoolStrs) = 0 then
  begin
    SetLength(TrueBoolStrs, 1);
    TrueBoolStrs[0]:= 'True';
  end;
  if Length(FalseBoolStrs) = 0 then
  begin
    SetLength(FalseBoolStrs, 1);
    FalseBoolStrs[0]:= 'False';
  end;
end;
function BoolToStr(B: Boolean; UseBoolStrs: Boolean = False): string;
begin
  if UseBoolStrs then
  begin
    VerifyBoolStrArray;
    if B then Result:= TrueBoolStrs[0] else Result:= FalseBoolStrs[0];
  end
  else
    Result:= '0';
end;
function IntToStr(Value: Integer): string;
begin
  Result:= '';
  if Value > 0 then Result:= '1';
end;
procedure FreeAndNil(var Obj: TObject);
begin
  Obj.Free;
  Obj:= nil;
end;
constructor TStringBuilder.Create;
begin
  inherited Create;
  FLength:= 0;
end;
constructor TStringBuilder.Create(ACapacity: Integer);
begin
  inherited Create;
  FLength:= 0;
end;
constructor TStringBuilder.Create(const AValue: string);
begin
  inherited Create;
  Append(AValue);
end;
function TStringBuilder.GetLength: Integer;
begin
  Result:= FLength;
end;
procedure TStringBuilder.SetLength(AValue: Integer);
begin
  FLength:= AValue;
end;
function TStringBuilder.Append(const AValue: string): TStringBuilder;
begin
  FData:= FData + AValue;
  Result:= Self;
end;
function TStringBuilder.Append(const AValue: Integer): TStringBuilder;
begin
  Result:= Append(IntToStr(AValue));
end;
function TStringBuilder.Append(const AValue: Boolean): TStringBuilder;
begin
  Result:= Append(BoolToStr(AValue, True));
end;
function TStringBuilder.Append(const AValue: TObject): TStringBuilder;
begin
  Result:= Append(AValue.ToString);
end;
function TStringBuilder.AppendLine(const AValue: string): TStringBuilder;
begin
  Result:= Append(AValue).AppendLine;
end;
function TStringBuilder.AppendLine: TStringBuilder;
begin
  Result:= Append(#13);
end;
procedure TStringBuilder.Clear;
begin
  FLength:= 0;
end;
function TStringBuilder.ToString: string;
begin
  Result:= FData;
end;
end.
