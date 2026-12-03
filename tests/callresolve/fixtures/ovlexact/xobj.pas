unit xobj;

interface

uses
  System.Classes, xstreams;

type
  TMyInt = type Integer;

  TXObj = class
  private
    fAREA  : string;
    fID    : Int64;
    fCount : Integer;
    fOn    : Boolean;
    fTiny  : Byte;
    fRate  : Double;
    fWhen  : TDateTime;
    fShort : ShortString;
    fMine  : TMyInt;
  public
    function WStr(AStream: TXStream): Boolean;
    function WI64(AStream: TXStream): Boolean;
    function WInt(AStream: TXStream): Boolean;
    function WBool(AStream: TXStream): Boolean;
    function WByte(AStream: TXStream): Boolean;
    function WDbl(AStream: TXStream): Boolean;
    function WDate(AStream: TXStream): Boolean;
    function WLocal(AStream: TXStream): Boolean;
    function WParam(AStream: TXStream; const ANum: Integer): Boolean;
    function RStr(AStream: TXStream): Boolean;
    function RI64(AStream: TXStream): Boolean;
    function NegShort(AStream: TXStream): Boolean;
    function NegAlias(AStream: TXStream): Boolean;
    function NegExpr(AStream: TXStream): Boolean;
  end;

implementation

function TXObj.WStr(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fAREA);
end;

function TXObj.WI64(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fID);
end;

function TXObj.WInt(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fCount);
end;

function TXObj.WBool(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fOn);
end;

function TXObj.WByte(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fTiny);
end;

function TXObj.WDbl(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fRate);
end;

function TXObj.WDate(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fWhen);
end;

function TXObj.WLocal(AStream: TXStream): Boolean;
var
  LName: string;
begin
  LName := 'x';
  Result := AStream.WriteB(LName);
end;

function TXObj.WParam(AStream: TXStream; const ANum: Integer): Boolean;
begin
  Result := AStream.WriteB(ANum);
end;

function TXObj.RStr(AStream: TXStream): Boolean;
begin
  Result := AStream.read(fAREA);
end;

function TXObj.RI64(AStream: TXStream): Boolean;
begin
  Result := AStream.read(fID);
end;

function TXObj.NegShort(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fShort);
end;

function TXObj.NegAlias(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fMine);
end;

function TXObj.NegExpr(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fCount + 1);
end;

end.
