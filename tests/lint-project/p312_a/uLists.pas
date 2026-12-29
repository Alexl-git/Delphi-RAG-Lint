unit uLists;

interface

uses
  System.Classes;

type
  TItems = class
  private
    FFreed: TStringList;
    FNames: TStringList;
    FLost: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const AName: string);
  end;

implementation

constructor TItems.Create;
begin
  inherited Create;
  FFreed := TStringList.Create;
  FNames := TStringList.Create;
  FLost := TStringList.Create;
end;

destructor TItems.Destroy;
begin
  for var I := 0 to FFreed.Count - 1 do
    TPersistent(FFreed.Objects[I]).Free;
  FFreed.Free;
  FNames.Free;
  FLost.Free;
  inherited Destroy;
end;

procedure TItems.Add(const AName: string);
begin
  var Item := TPersistent.Create;
  FFreed.AddObject(AName, Item); // OK stringlist-objects-leak
  FNames.AddObject(AName + '2', Item); // OK stringlist-objects-leak
  FFreed.AddObject(AName, TPersistent.Create); // OK stringlist-objects-leak
  FLost.AddObject(AName, TPersistent.Create); // HIT stringlist-objects-leak
end;

end.
