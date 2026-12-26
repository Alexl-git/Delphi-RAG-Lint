unit uEmptyHandler;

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
    on E: EAbort do // the user pressed Cancel
      ;
    on E: EConvertError do // dl:ok other-rule -- reviewed, no reason // HIT
      ;
    on E: ERangeError do // SWB // HIT
      ;
    on E: EInOutError do ; // HIT
    on E: EDivByZero do // the caller shows a dash for it // HIT
      ;
  end;
end;

end.
