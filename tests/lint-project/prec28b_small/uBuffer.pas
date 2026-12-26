unit uBuffer;

{ writeln-in-gui-app: Write(X, SizeOf(X)) under a with is the method of a stream (PREC28-B). }

interface

uses
  System.Classes, Vcl.Forms;

procedure Save(AStream: TStream; ACount: Integer);

implementation

procedure Save(AStream: TStream; ACount: Integer);
begin
  with AStream do
    Write(ACount, SizeOf(ACount));
  Write(Application.Title, ACount); // HIT
end;

end.
