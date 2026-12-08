unit suppressed_only_fixture;
interface
implementation

// Trips only 'empty-argument-list' (OFF-by-default; kept OFF in DEFAULTS167, boolean-flag-parameter went ON).
// Deliberately minimal so no other default-ON rule fires -- proves exit-code-from-survivors:
// a bare run with only suppressed findings must print "0 finding(s)" AND
// exit 0 (see v0.81 review Minor).
procedure Helper;
begin
  Writeln('a');
end;

procedure DoIt;
begin
  Helper();
end;

end.
