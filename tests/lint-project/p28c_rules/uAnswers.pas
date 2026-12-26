unit uAnswers;

interface

type
  ICriterion = interface
  end;
  IRange = interface
    function CanEdit: Integer; safecall;
    function IsLocal(pDrive: Integer): Integer; stdcall;
    function CanCopy: Integer; // HIT
  end;
  TProp = class
    function IsNull: ICriterion;
    function IsOpen: string; // HIT
  end;

implementation

function TProp.IsNull: ICriterion;
begin
  Result := nil;
end;

function TProp.IsOpen: string;
begin
  Result := 'yes';
end;

end.
