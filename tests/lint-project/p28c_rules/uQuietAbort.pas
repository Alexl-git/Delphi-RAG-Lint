unit uQuietAbort;

interface

uses
  System.SysUtils;

procedure Run(pStep: TProc);

implementation

procedure Run(pStep: TProc);
begin
  try
    pStep();
  except
    on EAbort do;
    on E: EConvertError do ; // HIT
  end;
end;

end.
