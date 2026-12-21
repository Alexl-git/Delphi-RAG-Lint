unit XTNum;

interface

type
  TXTCount = type Integer;

function XStr(Value: Integer): string; overload;
function XStr(Value: Int64): string; overload;
function XMax(const A, B: Integer): Integer; overload;
function XMax(const A, B: Int64): Int64; overload;
function XMax(const A, B: Double): Double; overload;
function XMax(const A, B: Extended): Extended; overload;
function XRet(const A: Integer): Integer; overload;
function XRet(const A: Int64): Int64; overload;
function XRet(const A: Cardinal): Cardinal; overload;
function XRet(const A: string): string; overload;
function XRet(const A: Boolean): Boolean; overload;
function XRet(const A: Variant): Variant; overload;
procedure XByte(B: Byte); overload;
procedure XByte(S: ShortInt); overload;
procedure XAlias(A: Integer); overload;
procedure XAlias(A: TXTCount); overload;

implementation

function XStr(Value: Integer): string;
begin
  Result:= '';
end;

function XStr(Value: Int64): string;
begin
  Result:= '';
end;

function XMax(const A, B: Integer): Integer;
begin
  Result:= A;
end;

function XMax(const A, B: Int64): Int64;
begin
  Result:= A;
end;

function XMax(const A, B: Double): Double;
begin
  Result:= A;
end;

function XMax(const A, B: Extended): Extended;
begin
  Result:= A;
end;

function XRet(const A: Integer): Integer;
begin
  Result:= A;
end;

function XRet(const A: Int64): Int64;
begin
  Result:= A;
end;

function XRet(const A: Cardinal): Cardinal;
begin
  Result:= A;
end;

function XRet(const A: string): string;
begin
  Result:= A;
end;

function XRet(const A: Boolean): Boolean;
begin
  Result:= A;
end;

function XRet(const A: Variant): Variant;
begin
  Result:= A;
end;

procedure XByte(B: Byte);
begin
end;

procedure XByte(S: ShortInt);
begin
end;

procedure XAlias(A: Integer);
begin
end;

procedure XAlias(A: TXTCount);
begin
end;

end.