unit uConstEnum;

interface

procedure ShowuConstEnum;

implementation

uses
  uK;  // OK uses-global-census

procedure ShowuConstEnum;
begin
  Writeln(K_ONE, Ord(ckGreen));
end;

end.
