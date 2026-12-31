unit uDict;

{ 2.16: dictionary-get-without-check and fields of one name in several classes of the unit. }

interface

uses
  System.Generics.Collections, uTable;

type
  { FRows is a dictionary here .. }
  TAges = class
  strict private
    FRows: TDictionary<string, Integer>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(const pName: string);
    function Age(const pName: string): Integer;
  end;

  { .. and a table here, declared in uTable .. }
  TNames = class(TTable)
  public
    function Text(const pName: string): string;
  end;

  { .. and a table of its own here. }
  TTitles = class
  strict private
    FRows: TTable;
  public
    function Text(const pName: string): string;
  end;

  { The key is put in by this class itself: no finding. }
  TSelfFilled = class
  strict private
    FKnown: TDictionary<string, Integer>;
  public
    constructor Create;
    destructor Destroy; override;
    function Length(const pName: string): Integer;
  end;

  { The same names, but nobody puts the key in here. }
  TNeverFilled = class
  strict private
    FKnown: TDictionary<string, Integer>;
  public
    constructor Create;
    destructor Destroy; override;
    function Length(const pName: string): Integer;
  end;

implementation

constructor TAges.Create;
begin
  inherited Create;
  FRows := TDictionary<string, Integer>.Create;
end;

destructor TAges.Destroy;
begin
  FRows.Free;
  inherited Destroy;
end;

procedure TAges.Put(const pName: string);
begin
  FRows.AddOrSetValue(pName, 1);
end;

function TAges.Age(const pName: string): Integer;
begin
  Result := 2 * FRows[pName]; // HIT dictionary-get-without-check
end;

function TNames.Text(const pName: string): string;
begin
  Result := '[' + FRows[pName] + ']';
end;

function TTitles.Text(const pName: string): string;
begin
  Result := '[' + FRows[pName] + ']';
end;

constructor TSelfFilled.Create;
begin
  inherited Create;
  FKnown := TDictionary<string, Integer>.Create;
end;

destructor TSelfFilled.Destroy;
begin
  FKnown.Free;
  inherited Destroy;
end;

function TSelfFilled.Length(const pName: string): Integer;
begin
  if not FKnown.ContainsKey(pName) then FKnown.Add(pName, 1);
  Result := 2 * FKnown[pName];
end;

constructor TNeverFilled.Create;
begin
  inherited Create;
  FKnown := TDictionary<string, Integer>.Create;
end;

destructor TNeverFilled.Destroy;
begin
  FKnown.Free;
  inherited Destroy;
end;

function TNeverFilled.Length(const pName: string): Integer;
begin
  Result := 2 * FKnown[pName]; // HIT dictionary-get-without-check
end;

end.
