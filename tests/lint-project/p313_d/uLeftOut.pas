unit uLeftOut;

interface

procedure ShowsInTheOtherBuild;
procedure ShowsInNoBuild;

implementation

{ the code this build leaves out reads the value; a comment stands before it on a line of its own }
procedure ShowsInTheOtherBuild;
var
  Seen: Integer; // OK write-only-local
begin
  Seen:= 1;
  {$IFDEF NEVER_DEFINED_HERE}
  // the console build prints it
  Writeln(Seen);
  {$ENDIF}
end;

procedure ShowsInNoBuild;
var
  Kept: Integer; // HIT write-only-local
begin
  Kept:= 1;
  {$IFDEF NEVER_DEFINED_HERE}
  // Kept is no longer printed
  Writeln;
  {$ENDIF}
end;

end.
