unit EfMakeTwin;

interface

type
  TMiddle = class
  private
    FSize: Integer;
  public
    constructor Create;
    property Size: Integer read FSize;
  end;

implementation

uses
  EfMakeLib;

constructor TMiddle.Create;
begin
  inherited Create;
  FSize:= 1;
  AllObjects.Add(Self);
end;

end.
