unit UUseKnown;
interface
procedure SetKnown;
implementation
uses UTarget;
procedure SetKnown;
var T: TTarget;
begin
  T := TTarget.Create;
  T.UserPassword := 'x';
  T.Pwd := 'p';
end;
end.