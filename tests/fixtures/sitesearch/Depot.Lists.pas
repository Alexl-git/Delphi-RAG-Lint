/// <summary>Lists of crates.</summary>
unit Depot.Lists;

interface

type
  /// <summary>A list that knows its crates.</summary>
  TCrateList = class
  public
    /// <summary>Loads every crate.</summary>
    procedure Load; overload;
    /// <summary>Loads one crate.</summary>
    procedure Load(pIndex: Integer); overload;
    /// <summary>Loads what is missing.</summary>
    procedure LoadMissing;
  end;

  /// <summary>A crate.</summary>
  TCrate = class
  public
    /// <summary>What it weighs.</summary>
    function Weight: Integer;
  end;

implementation

procedure TCrateList.Load;
begin
end;

procedure TCrateList.Load(pIndex: Integer);
begin
end;

procedure TCrateList.LoadMissing;
begin
end;

function TCrate.Weight: Integer;
begin
  Result:= 0;
end;

end.
