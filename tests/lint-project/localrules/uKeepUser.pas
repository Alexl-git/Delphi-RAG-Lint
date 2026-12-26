unit uKeepUser;

interface

procedure UseKeep;

implementation

uses
  uKeep;

procedure UseKeep;
begin
  Writeln(UsedOutside + KindAll + Quick); // HelperOnly is only named in this comment
  Writeln('OnlyHere');
  {$IFDEF NEVER_DEFINED}
  Writeln(InInactiveCode);
  {$ENDIF}
end;

end.
