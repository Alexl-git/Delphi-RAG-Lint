unit Eur;

{ FP170 K4 fixture: the project unit that redeclares names. TVerInfo repeats the library type of LibWin;
  TOwnOnly exists nowhere else; THidden is declared in the IMPLEMENTATION section, so no other unit can see it. }

interface

type
  TVerInfo = record
    dwBuild: Cardinal;
  end;

  TOwnOnly = record
    dwOwn: Cardinal;
  end;

function Build: Cardinal;

implementation

type
  THidden = record
    dwSecret: Cardinal;
  end;

function Build: Cardinal;
var
  H: THidden;
begin
  H.dwSecret:= 1;
  Result:= H.dwSecret;
end;

end.