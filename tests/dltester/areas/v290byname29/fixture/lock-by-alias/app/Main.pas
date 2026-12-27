// criticalsection-not-released: 1
unit Main;

{ TGuard is a lock in Types and a number in the stranger }

interface

uses
  Types;

procedure Work(AGuard: TGuard);

implementation

procedure Work(AGuard: TGuard);
begin
  AGuard.Enter;
  Writeln('work');
end;

end.
