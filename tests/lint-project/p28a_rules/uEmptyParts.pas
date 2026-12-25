unit uEmptyParts;

interface

uses
  System.SysUtils;

procedure Silent(pStep: TProc);
procedure Reported(pStep: TProc);

implementation

procedure Silent(pStep: TProc);
begin
  try
    pStep();
  finally
    // the caller owns the step
  end;
end;

procedure Reported(pStep: TProc);
begin
  try
    pStep();
  finally end; // HIT
end;

end.
