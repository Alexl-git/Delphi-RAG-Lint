unit AcmeUnused;

{ Fixture: in the library index but used by no unit of the closure. Its call of ParseUnsafe must not make
  ParseUnsafe reachable -- unless a positive control puts this unit into the closure. }

interface

procedure Vulnerable;

implementation

uses
  AcmeParse;

procedure Vulnerable;
begin
  ParseUnsafe('');
end;

end.
