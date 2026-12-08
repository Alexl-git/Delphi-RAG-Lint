unit FileExistsToctou;

interface

procedure Bad(const F, G: string; SL: TStringList);
procedure BadBlock(const F: string; SL: TStringList);
procedure Good(const F: string; SL: TStringList);
procedure NearMiss(const F, G: string; SL: TStringList);

implementation

uses
  System.SysUtils, System.Classes;

procedure Bad(const F, G: string; SL: TStringList);
begin
  if FileExists(F) then SL.LoadFromFile(F);
end;

procedure BadBlock(const F: string; SL: TStringList);
begin
  if FileExists(F) then
  begin
    SL.LoadFromFile(F);
  end;
end;

procedure Good(const F: string; SL: TStringList);
begin
  try
    SL.LoadFromFile(F);
  except
    on EFOpenError do
      SL.Clear;
  end;
end;

procedure NearMiss(const F, G: string; SL: TStringList);
begin
  if FileExists(F) then DeleteFile(F);
  if FileExists(F) then SL.LoadFromFile(G);
  if not FileExists(F) then SL.LoadFromFile(F);
end;

end.
