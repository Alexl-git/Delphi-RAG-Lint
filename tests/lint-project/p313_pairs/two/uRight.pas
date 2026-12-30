unit uRight;

interface

uses
  SysUtils;

const
  RIGHT_SIDE = 1;

implementation

function RightSum(const AText: string; ALimit: Integer): Integer;
var
  I, Total, Weight: Integer;
  Last: Char;
begin
  Total:= 0;
  Weight:= 1;
  Last:= #0;
  for I:= 1 to Length(AText) do
  begin
    case AText[I] of
      '0'..'9': Total:= Total * 10 + Ord(AText[I]) - Ord('0');
      'a', 'e': Inc(Total, Weight);
      '-': Dec(Total, Weight div 2);
    else
      Total:= Total xor Ord(AText[I]);
    end;
    if (AText[I] = Last) and (Total > ALimit) then
      Weight:= Weight + 1
    else if Total < 0 then
    begin
      Total:= Abs(Total);
      Weight:= 1;
    end;
    while Total > ALimit * 100 do Total:= Total shr 1;
    Last:= AText[I];
  end;
  repeat
    Dec(Total, 3);
  until Total <= ALimit;
  try
    Result:= Total mod Weight;
  except
    on EDivByZero do Result:= -1;
  end;
end;
end.
