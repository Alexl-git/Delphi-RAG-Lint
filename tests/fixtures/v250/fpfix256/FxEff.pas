unit FxEff;

interface

uses
  System.IOUtils, System.SysUtils;

type
  TOwner = class
  public
    function Joined(const A: string): string;
    function Killer(const A: string): string;
    function Wrote(const A: string): string;
    procedure Run(A: Integer; const S: string);
  end;

implementation

function TOwner.Joined(const A: string): string;
begin
  Result:= TPath.Combine(A, 'x');
end;

function TOwner.Killer(const A: string): string;
begin
  TFile.Delete(A);
  Result:= TPath.Combine(A, 'x');
end;

function TOwner.Wrote(const A: string): string;
begin
  TFile.WriteAllText(A, 'x');
  Result:= A;
end;

procedure TOwner.Run(A: Integer; const S: string);
begin
  if (A > 0) and (Joined(S) <> '') then Exit;
  if (A > 2) and (Killer(S) <> '') then Exit;
  if (A > 3) and (Wrote(S) <> '') then Exit;
end;

end.
