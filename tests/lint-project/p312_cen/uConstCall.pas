unit uConstCall;

interface

procedure ShowuConstCall;

implementation

uses
  uK;  // OK uses-global-census

procedure ShowuConstCall;
begin
  DoItOfK;
  Writeln(K_ONE);
end;

end.
