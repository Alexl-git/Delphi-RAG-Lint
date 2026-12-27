// maybe-object-leak: 0
unit Main;

{ no unit in sight declares TGauge: its owner may free it; TGauge of the stranger is no component }

interface

uses
  System.Classes, Gauges, Types;

procedure Run(AOwner: TComponent);

implementation

procedure Run(AOwner: TComponent);
var
  Part: TGauge;
begin
  Part:= TGauge.Create(AOwner);
  Part.Tag:= One;
end;

end.
