unit SiteCore;

{ Fixture of tests\autotest\run_v161_SITE2_depth.ps1: the store every other unit calls. }

interface

type
  /// <summary>The order store.</summary>
  TStore = class
  private
    FCount: Integer;
    function Normalize(const pText: string): string;
  public
    /// <summary>Loads the customers.</summary>
    /// <returns>The number of rows read.</returns>
    function Load: Integer;
    /// <summary>Saves one order.</summary>
    /// <param name="pId">The order id.</param>
    procedure Save(pId: Integer);
  end;

/// <summary>Makes a store.</summary>
/// <returns>A new store; the caller owns it.</returns>
function MakeStore: TStore;

implementation

function TStore.Normalize(const pText: string): string;
begin
  Result:= pText;
end;

function TStore.Load: Integer;
var
  S: string;
begin
  S:= Normalize('SELECT ID, NAME FROM CUSTOMERS WHERE ACTIVE = 1');
  Inc(FCount);
  Result:= Length(S);
end;

procedure TStore.Save(pId: Integer);
var
  S: string;
begin
  S:= 'INSERT INTO ORDERS (ID) VALUES (:ID)';
  Inc(FCount, pId + Length(S));
end;

function MakeStore: TStore;
begin
  Result:= TStore.Create;
end;

end.