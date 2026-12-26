// fresh-instance-as-argument: 1
unit Main;

{ TNames is a class of Types; the stranger has an interface of that name. }

interface

uses
  Types;

procedure Print(pNames: TNames);
procedure Run;

implementation

procedure Print(pNames: TNames);
begin
  Writeln(pNames.Count);
end;

procedure Run;
begin
  Print(TNames.Create);
end;

end.
