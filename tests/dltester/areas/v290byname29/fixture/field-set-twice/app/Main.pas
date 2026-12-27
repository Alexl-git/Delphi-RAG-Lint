// overwrite-before-read: 1
unit Main;

{ gauge is a field of TBox; the stranger has a routine gauge }

interface

uses
  Types;

procedure Show(ABox: TBox);

implementation

procedure Show(ABox: TBox);
begin
  ABox.gauge:= 1;
  ABox.gauge:= 2;
end;

end.
