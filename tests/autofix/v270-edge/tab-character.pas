unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Run;
begin
	Writeln('a	b');
  Writeln('x');	// note
end;

end.
