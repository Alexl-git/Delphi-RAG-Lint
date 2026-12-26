unit uConsoleText;

{ writeln-in-gui-app: the finding that stays. }

interface

uses
  Vcl.Forms;

procedure Tell;

implementation

procedure Tell;
begin
  Writeln(Application.Title); // HIT
end;

end.
