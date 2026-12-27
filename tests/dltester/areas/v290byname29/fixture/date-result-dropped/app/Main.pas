// rtl-result-discarded: 1
unit Main;

{ IncDay of Types returns the date; that of the stranger changes it }

interface

uses
  Types;

procedure Show(ADay: TDateTime);

implementation

procedure Show(ADay: TDateTime);
begin
  Types.IncDay(ADay, 1);
  Writeln(ADay);
end;

end.
