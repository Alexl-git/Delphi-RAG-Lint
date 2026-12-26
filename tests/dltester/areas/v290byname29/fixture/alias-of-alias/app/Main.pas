// type-alias-not-distinct: 1
unit Main;

{ TSystemId is a number in Types and a record in the stranger. }

interface

uses
  Types;

type
  TPlanId = TSystemId;

procedure Show(pPlan: TPlanId);

implementation

procedure Show(pPlan: TPlanId);
begin
  Writeln(pPlan);
end;

end.
