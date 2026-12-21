unit XTNum;

interface

type
  TXTCount = type Integer;
  TBytes = array of Byte;
  TDateTime = type Double;
  TXTResp = record
    Code: Integer;
  end;
  TXTBox = class
  end;
  TXTVal = record
    Code: Integer;
    class operator Implicit(A: Integer): TXTVal;
  end;
  TXTStream = class
    function Read(var Buffer; Count: Longint): Longint; overload;
    function Read(var Buffer; Count: NativeInt): NativeInt; overload;
    function Read(var Buffer: TBytes; Count: Longint): Longint; overload;
    function Read(var Buffer: TBytes; Count: NativeInt): NativeInt; overload;
  end;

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
function XLog(const A: Integer): Integer; overload;
function XLog(const A: Int64): Int64; overload;
function XLog(const A: Pointer): Pointer; overload;
function XLog(const A: TXTBox): TXTBox; overload;
function XLog(const A: TXTResp): TXTResp; overload;
function XLog(const A: TDateTime): TDateTime; overload;
function XLog(const A: string): string; overload;
procedure XImp(const A: Int64); overload;
procedure XImp(const A: TXTVal); overload;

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

class operator TXTVal.Implicit(A: Integer): TXTVal;
begin
  Result.Code:= A;
end;

function TXTStream.Read(var Buffer; Count: Longint): Longint;
begin
  Result:= Count;
end;

function TXTStream.Read(var Buffer; Count: NativeInt): NativeInt;
begin
  Result:= Count;
end;

function TXTStream.Read(var Buffer: TBytes; Count: Longint): Longint;
begin
  Result:= Count;
end;

function TXTStream.Read(var Buffer: TBytes; Count: NativeInt): NativeInt;
begin
  Result:= Count;
end;

function XLog(const A: Integer): Integer;
begin
  Result:= A;
end;

function XLog(const A: Int64): Int64;
begin
  Result:= A;
end;

function XLog(const A: Pointer): Pointer;
begin
  Result:= A;
end;

function XLog(const A: TXTBox): TXTBox;
begin
  Result:= A;
end;

function XLog(const A: TXTResp): TXTResp;
begin
  Result:= A;
end;

function XLog(const A: TDateTime): TDateTime;
begin
  Result:= A;
end;

function XLog(const A: string): string;
begin
  Result:= A;
end;

procedure XImp(const A: Int64);
begin
end;

procedure XImp(const A: TXTVal);
begin
end;

end.