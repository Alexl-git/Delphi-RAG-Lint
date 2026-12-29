unit uConstHelper;

interface

procedure ShowuConstHelper;

implementation

uses
  uK;  // OK uses-global-census

procedure ShowuConstHelper;
var
  Name: string;
begin
  Name := 'a';
  Writeln(K_ONE, Name.TwiceOfK);
end;

end.
