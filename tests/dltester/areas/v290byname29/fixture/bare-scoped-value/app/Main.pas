// enum-bare-read-scoped: 1
unit Main;

{ Ready is a scoped value in Types and a method in the stranger }

interface

uses
  Types;

procedure Show(APhase: TPhase);

implementation

procedure Show(APhase: TPhase);
begin
  if APhase = Ready then Writeln('ready');
end;

end.
