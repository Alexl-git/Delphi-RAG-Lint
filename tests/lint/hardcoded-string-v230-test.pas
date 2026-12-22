unit HardcodedStringV230Test;

{ v230 HARDSTR23: a DUnitX fixture unit carries test diagnostics, even beside a UI unit. }

interface

procedure Work(AName: string);

implementation

uses
  DUnitX.TestFramework, Vcl.Forms;

procedure Work(AName: string);
begin
  Writer.WriteLn('Total number of files processed');
  ShowMessage('Please choose a folder first');
end;

end.