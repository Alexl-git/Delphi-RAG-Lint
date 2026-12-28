unit UseQual;

interface

uses
  Base, Lib.Plain;

procedure Run(var AValue: Integer);
procedure Shadow(Base: TLibPanel);

implementation

procedure Run(var AValue: Integer);
begin
  AValue:= Base.TLibRect(AValue).Left;
  AValue:= Lib.Base.TLibRect(AValue).Left;
  Base.TLibList.Create;
  Lib.Base.TLibList.Create.Add(1);
  Lib.Plain.Quiet;
end;

procedure Shadow(Base: TLibPanel);
begin
  Base.Paint;
end;

end.
