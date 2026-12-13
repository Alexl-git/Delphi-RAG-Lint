unit uDupB;

{ v169 SONAR-3 fixture: RunA and uDupB.RunB are the same routine with renamed identifiers (a type-2 clone). }

interface

function RunB(const pLimit: Integer): string;

implementation

uses
  System.SysUtils;

function RunB(const pLimit: Integer): string;
var
  Sum, LIndex, LSpan: Integer;
  Buf, LTail: string;
  LFlag: Boolean;
begin
  Sum:= 0;
  Buf:= '';
  LFlag:= False;
  for LIndex:= 1 to pLimit do
  begin
    if (LIndex mod 3 = 0) and not LFlag then
      Sum:= Sum + LIndex * 7
    else if LIndex mod 5 = 0 then
      Sum:= Sum - LIndex div 2
    else
      Sum:= Sum xor (LIndex shl 2);
    Buf:= Buf + Chr(65 + LIndex mod 26);
    if Length(Buf) > 40 then
    begin
      LTail:= Copy(Buf, 11, 8);
      Buf:= LTail + '#' + IntToStr(Sum);
      LFlag:= not LFlag;
    end;
  end;
  LSpan:= 0;
  while LSpan < Sum do
  begin
    Inc(LSpan, 13);
    if LSpan > 1000 then
      Break;
    Buf:= Buf + '.' + IntToStr(LSpan and 255);
  end;
  case Sum mod 4 of
    0: Result:= Buf;
    1: Result:= UpperCase(Buf);
    2: Result:= LowerCase(Buf) + '/' + IntToStr(LSpan);
  else
    Result:= Trim(Buf) + '!' + IntToStr(LIndex);
  end;
  if Result = '' then
    Result:= '<' + IntToStr(Sum) + '>';
end;
end.
