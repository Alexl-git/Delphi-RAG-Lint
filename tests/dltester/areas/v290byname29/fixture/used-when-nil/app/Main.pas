// nil-then-used: 1
unit Main;

{ INote is an interface in Types and a record in the stranger }

interface

uses
  Types;

procedure Clear(const ANote: INote);

implementation

procedure Clear(const ANote: INote);
begin
  if ANote = nil then ANote.Show;
end;

end.
