unit uDictOnly;

{ 2.16: the class with the dictionary and a class that has the field from another unit, no third one: before, the second was reported. }

interface

uses
  System.Generics.Collections, uTable;

type
  TLengths = class
  strict private
    FRows: TDictionary<string, Integer>;
  public
    constructor Create;
    destructor Destroy; override;
    function Length(const pName: string): Integer;
  end;

  TInherited = class(TTable)
  public
    function Text(const pName: string): string;
  end;

implementation

constructor TLengths.Create;
begin
  inherited Create;
  FRows := TDictionary<string, Integer>.Create;
end;

destructor TLengths.Destroy;
begin
  FRows.Free;
  inherited Destroy;
end;

function TLengths.Length(const pName: string): Integer;
begin
  Result := 2 * FRows[pName]; // HIT dictionary-get-without-check
end;

function TInherited.Text(const pName: string): string;
begin
  Result := '[' + FRows[pName] + ']';
end;

end.
