unit uPicture;

interface

uses
  System.Classes, Vcl.Graphics;

procedure LoadInto(pTarget: TPersistent; const pFile: string);
procedure LoadLines(pTarget: TStrings; const pFile: string);

implementation

procedure LoadInto(pTarget: TPersistent; const pFile: string);
begin
  if pTarget is TPicture then
    TPicture(pTarget).LoadFromFile(pFile);
end;

procedure LoadLines(pTarget: TStrings; const pFile: string);
begin
  pTarget.LoadFromFile(pFile); // HIT
end;

end.
