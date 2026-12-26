unit JLib;

interface

type
  TA = class
    function Who: string;
  end;

  TPair = record
    InPair: TA;
  end;

var
  Early: TA;

type
  TLibHelper = class helper for TA
    function Who: string;
  end;

  THold = class
    InHold: TA;
    function Give: TA;
    property LProp: TA read InHold;
  end;

  TKid = class(TA)
  end;

var
  Late: TA;
  LateKid: TKid;

function Make: TA;

implementation

function TA.Who: string;
begin
  Result:= 'JLib.TA.Who';
end;

function TLibHelper.Who: string;
begin
  Result:= 'JLib.TLibHelper.Who';
end;

function THold.Give: TA;
begin
  Result:= TA.Create;
end;

function Make: TA;
begin
  Result:= TA.Create;
end;

end.