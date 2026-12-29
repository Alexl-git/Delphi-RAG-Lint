unit uHelp;
interface
const
  STEP = 5;
procedure Say(AValue: Integer);
procedure Spare;
procedure Quiet(AValue: Integer);
procedure Lost;
procedure Gone;
procedure Asked;
procedure Unused;
implementation
procedure Say(AValue: Integer);
begin
  Writeln('say ', AValue);
end;
procedure Spare;
begin
  Writeln('spare');
end;
procedure Quiet(AValue: Integer);
begin
  Writeln('quiet ', AValue);
end;
procedure Lost;
begin
  Writeln('lost');
end;
procedure Gone;
begin
  Writeln('gone');
end;
procedure Asked;
begin
  Writeln('asked');
end;
procedure Unused;
begin
  Writeln('unused');
end;
end.
