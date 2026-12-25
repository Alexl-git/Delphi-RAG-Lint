unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

Procedure One(I: Integer);
Begin
  If I > 0 Then Writeln('If Then') Else Writeln('Else');
End;

procedure Run;
begin
  One(0);
  One(MaxInt);
end;

end.
