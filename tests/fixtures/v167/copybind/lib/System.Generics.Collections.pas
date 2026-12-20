unit System.Generics.Collections;

{ COPYBIND-167 fixture (1.67): a library-like generic container unit named like the RTL one, whose
  active code depends on a project define (PROJ_G), so COND-SEL copies it into ProjG's index. The
  shapes mirror the RTL unit: TList<T> / TObjectList<T> with a default Items[Index]: T, and
  TDictionary<TKey, TValue> with a default Items[Key]: TValue. Read by DLTester DLT.T4bs6.Copybind. }

interface

type
  TList<T> = class
  private
    FItems: array of T;
    function GetItem(Index: Integer): T;
    procedure SetItem(Index: Integer; const Value: T);
    function GetCount: Integer;
  public
    constructor Create;
    function Add(const Value: T): Integer;
{$IFDEF PROJ_G}
    procedure GOnly;
{$ENDIF}
    property Items[Index: Integer]: T read GetItem write SetItem; default;
    property Count: Integer read GetCount;
  end;

  TObjectList<T: class> = class(TList<T>)
  end;

  { the RTL's non-generic static helper class of the same name as System's TArray<T> }
  TArray = class
  public
    class procedure Sort;
  end;

  TDictionary<TKey, TValue> = class
  private
    function GetItem(const Key: TKey): TValue;
    procedure SetItem(const Key: TKey; const Value: TValue);
  public
    property Items[const Key: TKey]: TValue read GetItem write SetItem; default;
  end;

implementation

function TList<T>.GetItem(Index: Integer): T;
begin
  Result:= FItems[Index];
end;

procedure TList<T>.SetItem(Index: Integer; const Value: T);
begin
  FItems[Index]:= Value;
end;

constructor TList<T>.Create;
begin
  inherited Create;
end;

function TList<T>.GetCount: Integer;
begin
  Result:= Length(FItems);
end;

function TList<T>.Add(const Value: T): Integer;
begin
  Result:= Length(FItems);
  SetLength(FItems, Result + 1);
  FItems[Result]:= Value;
end;

{$IFDEF PROJ_G}
procedure TList<T>.GOnly;
begin
end;
{$ENDIF}

class procedure TArray.Sort;
begin
end;

function TDictionary<TKey, TValue>.GetItem(const Key: TKey): TValue;
begin
  Result:= Default(TValue);
end;

procedure TDictionary<TKey, TValue>.SetItem(const Key: TKey; const Value: TValue);
begin
end;

end.
