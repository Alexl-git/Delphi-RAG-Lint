unit uX1Use;

interface

procedure X1Run;

implementation

uses
  uX1Log;

procedure X1Run;
begin
  X1Log.Info('a');
  X1Log.Category('c').Info('b');
  X1Only.Info('d');
  X1Need.Info('e');
  X1Log('plain');
end;

end.
