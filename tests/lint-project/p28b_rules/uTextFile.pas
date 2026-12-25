unit uTextFile;

interface

uses
  System.Classes;

type
  TMapFile = class
  private
    FLines: TStringList;
  public
    procedure LoadFromFile(const pName: string);
    procedure Reload(const pName: string);
  end;

implementation

procedure TMapFile.LoadFromFile(const pName: string);
begin
  FLines.LoadFromFile(pName); // HIT
end;

procedure TMapFile.Reload(const pName: string);
begin
  LoadFromFile(pName);
end;

end.
