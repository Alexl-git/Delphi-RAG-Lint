unit UseModes;
interface
uses
  Modes;
procedure Run;
implementation
procedure Run;
var
  R: TRec;
  I: Integer;
begin
  R.Mode:= moTwo;
  R.Opts:= [opB];
  I:= Ord(ckTwo);
end;
end.
