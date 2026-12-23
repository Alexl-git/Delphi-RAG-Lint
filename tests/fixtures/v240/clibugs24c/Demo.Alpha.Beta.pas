unit Demo.Alpha.Beta;

interface

uses
  System.SysUtils, Zork.Quux.Unit1;

type
  TDemoThing = class
  public
    procedure Run;
  end;

implementation

procedure TDemoThing.Run;
begin
  Zzzundeclaredname.Go;
end;

end.