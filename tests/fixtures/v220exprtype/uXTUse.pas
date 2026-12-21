unit uXTUse;

interface

procedure XTRun;

implementation

uses
  XTNum;

type
  TXTRec = class
    FCount: Integer;
    FBig: Int64;
    function Next: Integer;
  end;

function TXTRec.Next: Integer;
begin
  Result:= FCount;
end;

procedure XTRun;
var
  I: Integer;
  J: Int64;
  B: Byte;
  C: Cardinal;
  D: Double;
  R: TXTRec;
  S: string;
begin
  S:= XStr(5);
  S:= XStr(5000000000);
  S:= XStr(I + 1);
  S:= XStr(J * 2);
  S:= XStr(B);
  S:= XStr(Int64(I));
  S:= XStr(R.FCount - 1);
  S:= XStr((I + 2) * 3);
  S:= XStr(Length(S));
  S:= XStr(C);
  I:= XMax(I, 3);
  J:= XMax(J, I);
  I:= XRet(I + 1);
  S:= XStr(I);
  S:= XStr(J);
  D:= XMax(D, 1.5);
  I:= XRet(B);
  XByte(5);
  S:= XStr(I shl 2);
  S:= XStr(I + C);
  XAlias(I + 1);
  S:= XStr(R.FBig div 2);
  S:= XStr(-7);
end;

function XTCount: Integer;
begin
  Result:= 3;
  XLog(Result);
end;

procedure XTRead(St: TXTStream);
var
  W: Cardinal;
  N: NativeInt;
  K: Integer;
begin
  St.Read(W, 4);
  St.Read(W, SizeOf(W));
  XImp(K + 1);
  XStr(N);
  XLog(K * 2);
end;

function XTFlag: Boolean;
begin
  Result:= True;
  XRet(Result);
end;

end.
