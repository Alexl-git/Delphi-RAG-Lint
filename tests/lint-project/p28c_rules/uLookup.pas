unit uLookup;

interface

uses
  System.Generics.Collections;

type
  TLookup = class
  private
    FItems: TDictionary<string, Integer>;
    function GetItem(const pKey: string): Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function Twice(const pKey: string): Integer;
    property Items[const pKey: string]: Integer read GetItem;
  end;

implementation

constructor TLookup.Create;
begin
  inherited Create;
  FItems := TDictionary<string, Integer>.Create;
end;

destructor TLookup.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TLookup.GetItem(const pKey: string): Integer;
begin
  Result := FItems[pKey];
end;

function TLookup.Twice(const pKey: string): Integer;
begin
  Result := FItems[pKey] * 2; // HIT
end;

end.
