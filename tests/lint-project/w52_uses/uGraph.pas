unit uGraph;

interface

type
  TShade = (shLight, shDark);
  TPlot = class
  end;
  TPlotClass = class of TPlot;

procedure DrawAll;
procedure OpenGate;
function GetFooName: string;

implementation

procedure DrawAll;
begin
end;

procedure OpenGate;
begin
end;

function GetFooName: string;
begin
  Result:= 'x';
end;

end.
