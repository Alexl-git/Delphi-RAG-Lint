unit WUnknown;
{ Not part of TProg: the unit NotThere is in no index, so TFar may have any member, GetObj and cmdBoth included. }
interface
uses NotThere;
type
  TCmd = (cmdBoth, cmdOnly);
  TObj = class
    cmdBoth: Integer;
  end;
function GetObj: TObj;
procedure Go(const pFar: TFar);
implementation
function GetObj: TObj; begin Result:= TObj.Create; end;
procedure Go(const pFar: TFar);
begin
  with pFar, GetObj do Writeln(Ord(cmdBoth));
  with pFar do with GetObj do Writeln(Ord(cmdBoth));
  with pFar, GetObj do Writeln(Ord(cmdOnly));
  with GetObj do Writeln(Ord(cmdBoth));
  Writeln(Ord(cmdBoth));
end;
end.
