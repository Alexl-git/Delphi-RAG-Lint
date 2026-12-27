unit Vcl.Dialogs;

{ A small stand-in for the VCL unit: the test needs the name only. }

interface

procedure ShowMessage(const AText: string);

implementation

procedure ShowMessage(const AText: string);
begin
  Writeln(AText);
end;

end.
