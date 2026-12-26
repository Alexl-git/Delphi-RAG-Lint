unit LibFiles;

interface

type
  TAct = class
  end;

  TFile = class
    class function Exists(const AName: string): Boolean;
  end;

implementation

class function TFile.Exists(const AName: string): Boolean;
begin
  Result:= AName <> '';
end;

end.
