unit uOwnWrite;

{ writeln-in-gui-app: Write is a method of the stream class of this unit (PREC28-B). }

interface

uses
  System.Classes, Vcl.Forms;

type
  TCounter = class(TStream)
  public
    function Write(const ABuffer; ACount: Longint): Longint; override;
    procedure Fill;
  end;

implementation

function TCounter.Write(const ABuffer; ACount: Longint): Longint;
begin
  Result:= ACount;
end;

procedure TCounter.Fill;
var
  Size: Integer;
begin
  Size:= 4;
  if Write(Size, SizeOf(Size)) <> SizeOf(Size) then Application.Terminate;
end;

end.
