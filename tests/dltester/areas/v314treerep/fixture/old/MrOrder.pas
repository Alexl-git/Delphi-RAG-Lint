unit MrOrder;

interface

uses
  LibA, LibB;

procedure Go;

implementation

procedure Go;
var
  Jar: TJar; // order_type
  Tone: TTone; // alias_type
begin
  Jar.Size:= Spin(1); // order_function
  Tone:= toLow; // alias_value
  if Tone = toHigh then Rest; // rest_name
end;

end.
