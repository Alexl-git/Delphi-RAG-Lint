unit uSpecifiers;

interface

uses
  System.SysUtils;

procedure Shows(pCount: Integer; const pName: string; pRate: Double);

implementation

procedure Shows(pCount: Integer; const pName: string; pRate: Double);
var
  Total: Int64;
begin
  Total := pCount;
  Writeln(Format('%d of %d for %s at %.2f', [pCount, Total, pName, pRate]));
  Writeln(Format('%d and %.1f', [12, 1.5]));
  Writeln(Format('%s rows', [pCount])); // HIT
  Writeln(Format('%d names', [pName])); // HIT
  Writeln(Format('%.2f in all', [Total])); // HIT
  Writeln(Format('%s rows', [12])); // HIT
end;

end.
