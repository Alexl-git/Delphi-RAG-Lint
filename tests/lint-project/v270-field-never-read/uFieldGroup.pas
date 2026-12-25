unit uFieldGroup;

{ field-written-never-read: five classes with the same dead field are ONE finding, on the first. }

interface

type
  TGen1 = class
  private
    FTableName: string;            // HIT
    FPair: Integer;                // HIT
  public
    constructor Create;
  end;

  TGen2 = class
  private
    FTableName: string;
    FPair: Integer;                // HIT
  public
    constructor Create;
  end;

  TGen3 = class
  private
    FTableName: string;
    FPair: Integer;
  public
    constructor Create;
    function Pair: Integer;
  end;

  TGen4 = class
  private
    FTableName: string;
    FPair: Integer;
  public
    constructor Create;
    function Pair: Integer;
  end;

  TGen5 = class
  private
    FTableName: string;
    FPair: Integer;
  public
    constructor Create;
    function Pair: Integer;
  end;

implementation

constructor TGen1.Create;
begin
  FTableName:= 'T1';
  FPair:= 1;
end;

constructor TGen2.Create;
begin
  FTableName:= 'T2';
  FPair:= 2;
end;

constructor TGen3.Create;
begin
  FTableName:= 'T3';
  FPair:= 3;
end;

function TGen3.Pair: Integer;
begin
  Result:= FPair;
end;

constructor TGen4.Create;
begin
  FTableName:= 'T4';
  FPair:= 4;
end;

function TGen4.Pair: Integer;
begin
  Result:= FPair;
end;

constructor TGen5.Create;
begin
  FTableName:= 'T5';
  FPair:= 5;
end;

function TGen5.Pair: Integer;
begin
  Result:= FPair;
end;

end.
