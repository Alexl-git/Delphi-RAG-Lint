unit uCatchAll;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms;

procedure Guard(pStep: TProc);

implementation

procedure Guard(pStep: TProc);
begin
  try
    pStep();
  except
    Application.HandleException(nil);
  end;
  try
    pStep();
  except // HIT
    Writeln(0);
  end;
end;

end.
