unit CaseElseFx;

interface

function CaseNoElse(AKind: Integer): Integer;
function CaseWithElse(AKind: Integer): Integer;
function RealReadBeforeAssign: Integer;
function RealReadBesideCase(AKind: Integer): Integer;

implementation

function CaseNoElse(AKind: Integer): Integer;
var
  R: Integer;
begin
  case AKind of
    1: R := 10;
    2: R := 20;
  end;
  Result := R; { CASEREAD }
end;

function CaseWithElse(AKind: Integer): Integer;
var
  R: Integer;
begin
  case AKind of
    1: R := 10;
  else
    R := 0;
  end;
  Result := R; { ELSEREAD }
end;

function RealReadBeforeAssign: Integer;
var
  R: Integer;
begin
  Result := R; { REALREAD }
end;

function RealReadBesideCase(AKind: Integer): Integer;
var
  R, S: Integer;
begin
  case AKind of
    1: R := 10;
    2: R := 20;
  end;
  Result := R + S; { BESIDEREAD }
end;

end.