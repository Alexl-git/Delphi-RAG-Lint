// exhaustive-enum-case: 1
unit Main;

{ TState has three values in Types and two in the stranger }

interface

uses
  Types;

procedure Show(AState: TState);

implementation

procedure Show(AState: TState);
begin
  case AState of
    stNew: Writeln('new');
    stOpen: Writeln('open');
  end;
end;

end.
