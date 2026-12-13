unit uDupA;

{ v169 SONAR-3 fixture: RunA and uDupB.RunB are the same routine with renamed identifiers (a type-2 clone). }

interface

function RunA(const ACount: Integer): string;

implementation

uses
  System.SysUtils;

function RunA(const ACount: Integer): string;
var
  LTotal, LIndex, LSpan: Integer;
  LText, LTail: string;
  LFlag: Boolean;
begin
  LTotal:= 0;
  LText:= '';
  LFlag:= False;
  for LIndex:= 1 to ACount do
  begin
    if (LIndex mod 3 = 0) and not LFlag then
      LTotal:= LTotal + LIndex * 7
    else if LIndex mod 5 = 0 then
      LTotal:= LTotal - LIndex div 2
    else
      LTotal:= LTotal xor (LIndex shl 2);
    LText:= LText + Chr(65 + LIndex mod 26);
    if Length(LText) > 40 then
    begin
      LTail:= Copy(LText, 11, 8);
      LText:= LTail + '#' + IntToStr(LTotal);
      LFlag:= not LFlag;
    end;
  end;
  LSpan:= 0;
  while LSpan < LTotal do
  begin
    Inc(LSpan, 13);
    if LSpan > 1000 then
      Break;
    LText:= LText + '.' + IntToStr(LSpan and 255);
  end;
  case LTotal mod 4 of
    0: Result:= LText;
    1: Result:= UpperCase(LText);
    2: Result:= LowerCase(LText) + '/' + IntToStr(LSpan);
  else
    Result:= Trim(LText) + '!' + IntToStr(LIndex);
  end;
  if Result = '' then
    Result:= '<' + IntToStr(LTotal) + '>';
end;
end.
