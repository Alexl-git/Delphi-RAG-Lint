unit System.IOUtils;

{ Stand-in for the RTL unit. }

interface

type
  TFile = record
  public
    class function Exists(const APath: string): Boolean; static;
    class function ReadAllText(const APath: string): string; static;
    class procedure AppendAllText(const APath, AText: string); static;
  end;

implementation

class function TFile.Exists(const APath: string): Boolean;
begin
  Result:= False;
end;

class function TFile.ReadAllText(const APath: string): string;
begin
  Result:= '';
end;

class procedure TFile.AppendAllText(const APath, AText: string);
begin
end;

end.
