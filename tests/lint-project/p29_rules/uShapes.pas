unit uShapes;

interface

uses
  System.SysUtils, System.Classes, System.Variants, System.Win.Registry, Winapi.Windows, Vcl.Graphics, IdHTTP, System.Net.HttpClient;

type
  IWhen<T> = interface;

  IChain<T> = interface
    function Start: IWhen<T>;
  end;

  IWhen<T> = interface
    procedure Done;
  end;

  TNever = class; // HIT unneeded-forward-declaration

  TNever = class
  end;

  TBlock = class
  private
    FCount: Integer;
    FNext: Integer;
  public
    constructor Create(ACount: Integer);
    function Take: Integer;
    function Left: Integer;
  end;

  TDrink = class
  private
    FInner: TDrink;
  public
    constructor Create(AInner: TDrink);
    destructor Destroy; override;
  end;

  TPairs = class
  public
    procedure Insert(AIndex: Integer; const AName, AText: string);
    procedure Add(const AName, AText: string);
  end;

implementation

const
  NULL = #0;

constructor TBlock.Create(ACount: Integer);
begin
  FCount:= ACount + FNext;
  FNext:= FCount;
end;

function TBlock.Take: Integer;
begin
  Inc(FNext);
  Result:= FNext;
end;

function TBlock.Left: Integer;
begin
  Result:= FCount - FNext;
end;

constructor TDrink.Create(AInner: TDrink);
begin
  FInner:= AInner;
end;

destructor TDrink.Destroy;
begin
  FInner.Free;
  inherited;
end;

procedure TPairs.Insert(AIndex: Integer; const AName, AText: string);
begin
end;

procedure TPairs.Add(const AName, AText: string);
begin
  Insert(0, AName, AText);
end;

procedure Formats;
begin
  Writeln(Format('%:2f seconds', [1.5]));
  Writeln(Format('%$.16X is %s', [1, 'one'])); // HIT format-specifier-invalid
  Writeln(Format('%d of %d', [1])); // HIT format-argument-count
end;

procedure Pairs(const ABlock: TBlock; const ATwo: TArray<TBlock>);
begin
  Use([TBlock.Create(1), TBlock.Create(2)]);
  Use(ABlock.Take, ABlock.Left); // HIT evaluation-order-dependence
end;

procedure Decorated;
var
  Cup, Late: TDrink;
begin
  Cup:= TDrink.Create(nil);
  try
    Cup:= TDrink.Create(Cup);
    Cup:= TDrink.Create(Cup);
  finally
    Cup.Free;
  end;
  try
    Late:= TDrink.Create(nil); // HIT create-inside-try
    Late.ToString;
  finally
    Late.Free;
  end;
end;

procedure Ends(P: PChar; const AValue: Variant);
begin
  while not (P^ = NULL) do Inc(P);
  if AValue = Null then Exit; // HIT null-compare
end;

function InStart(const AName: string): Boolean;
var
  Reg: TRegistry;
begin
  Reg:= TRegistry.Create(KEY_QUERY_VALUE);
  try
    Reg.RootKey:= HKEY_LOCAL_MACHINE;
    Result:= Reg.OpenKey('Software\Run', True) and Reg.ValueExists(AName);
  finally
    Reg.Free;
  end;
end;

procedure IntoStart(const AName: string);
var
  Reg: TRegistry;
begin
  Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey:= HKEY_LOCAL_MACHINE;
    if Reg.OpenKey('Software\Run', True) then // HIT registry-hklm-write
      Reg.WriteString(AName, '1');
  finally
    Reg.Free;
  end;
end;

procedure Fetch;
begin
  var Http: THTTPClient:= THTTPClient.Create;
  Http.Get('x');
  Http.Free;
  var Indy: TIdHTTP:= TIdHTTP.Create(nil); // HIT network-client-without-timeout
  Indy.Get('x');
  Indy.Free;
end;

procedure Drain(const ABusy: Boolean);
begin
  while (not ABusy) and ExecuteNext do;
  while (InternalGetNext <> 0) and not ABusy do;
  while ABusy do; // HIT empty-loop-body
end;

function IsRead(ANext: TFunc<Char>; const A, B: Char): Boolean;
begin
  Result:= (ANext = 'R') and (ANext = 'E') and (ANext = 'E');
  Result:= Result or ((A = B) and (B = 'x') and (A = B)); // HIT duplicate-logical-operand
end;

function Lighter(AColor: TColor; Amount: Double): TColor;
begin
  Result:= AColor + Round(Amount);
end;

function Darker(const RGB: TTriple; Amount: Double): TTriple;
begin
  Result:= Mix(RGB, 1 - Amount);
end;

procedure Pay(Amount: Double); // HIT money-as-float
begin
end;

end.
