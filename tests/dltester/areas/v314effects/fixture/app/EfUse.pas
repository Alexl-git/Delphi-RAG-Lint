unit EfUse;

interface

type
  TCount = class
  private
    FNo: Integer;
    FKept: Integer;
    function GetKept: Integer;
  public
    function NextNo: Integer;
    function Plain: Integer;
    property Tick: Integer read NextNo;
    property Value: Integer read FNo;
    property Kept: Integer read GetKept;
  end;

  TAllStep = class
  public
    function Step: Boolean; virtual; abstract;
  end;
  TAllA = class(TAllStep)
  private
    FA: Integer;
  public
    function Step: Boolean; override;
  end;
  TAllB = class(TAllStep)
  private
    FB: Integer;
  public
    function Step: Boolean; override;
  end;

  TMixStep = class
  public
    function Move: Boolean; virtual; abstract;
  end;
  TMixA = class(TMixStep)
  private
    FA: Integer;
  public
    function Move: Boolean; override;
  end;
  TMixB = class(TMixStep)
  public
    function Move: Boolean; override;
  end;

  IRunner = interface
    ['{5B4B5B0A-3F54-4B6B-8A55-0E0F1B0C7D11}']
    function Run: Boolean;
  end;
  TRunner = class(TInterfacedObject, IRunner)
  private
    FRuns: Integer;
  public
    function Run: Boolean;
  end;

  THolder = class
  private
    FCount: TCount;
    FStep: TAllStep;
  public
    constructor Create;
    destructor Destroy; override;
    function HasNext: Boolean;  // query_object
    function HasValue: Boolean;  // query_plain
    function HasStep: Boolean;  // query_virtual
  end;

  TGate = class
  private
    FState: Integer;
  public
    procedure BeginRead; virtual;
    procedure EndRead; virtual;
  end;

  TShelf = class
  private
    FGate: TGate;
    FNo: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function HasBook: Boolean;  // query_lock
    function HasOpen: Boolean;  // query_lock_open
  end;

  TKeeper = class
  private
    FNo: Integer;
  public
    constructor Create; virtual;
  end;

function ChainTick(C: TCount): Integer;
function ChainPlain(C: TCount): Integer;
function ChainKept(C: TCount): Integer;
function ChainMix(M: TMixStep): Integer;
function TwiceTick(C: TCount): Boolean;
function TwiceValue(C: TCount): Boolean;
function RangeTick(C: TCount): Boolean;
function RangeValue(C: TCount): Boolean;
procedure Circuit(Ok: Boolean; S: TAllStep; M: TMixStep; R: IRunner; H: THolder);
procedure Checks(S: TAllStep; M: TMixStep; H: THolder);
function DropTick(A, B: Integer): Integer;
function DropBare(A, B: Integer): Integer;
function DropValue(A, B: Integer): Integer;
function DropPlain(A, B: Integer): Integer;
function DropMix(A: Integer; B: Boolean): Integer;
function DropLocal(A, B: Integer): Integer;
function SwapTick(A, B: Integer): Integer;
function SwapConst(A, B: Integer): Integer;
function SwapValue(A, B: Integer): Integer;
procedure CallAll(C: TCount; M: TMixStep; N: Integer);

implementation

function TCount.NextNo: Integer;
begin
  Inc(FNo);
  Result:= FNo;
end;

function TCount.Plain: Integer;
begin
  Result:= FNo;
end;

function TCount.GetKept: Integer;
begin
  if FKept = 0 then
    FKept:= 7;
  Result:= FKept;
end;

function TAllA.Step: Boolean;
begin
  FA:= FA + 1;
  Result:= FA > 3;
end;

function TAllB.Step: Boolean;
begin
  FB:= FB + 2;
  Result:= FB > 3;
end;

function TMixA.Move: Boolean;
begin
  FA:= FA + 1;
  Result:= FA > 3;
end;

function TMixB.Move: Boolean;
begin
  Result:= True;
end;

function TRunner.Run: Boolean;
begin
  FRuns:= FRuns + 1;
  Result:= FRuns > 3;
end;

constructor THolder.Create;
begin
  inherited Create;
  FCount:= TCount.Create;
end;

destructor THolder.Destroy;
begin
  FCount.Free;
  inherited Destroy;
end;

function THolder.HasNext: Boolean;
begin
  Result:= FCount.NextNo > 3;
end;

function THolder.HasValue: Boolean;
begin
  Result:= FCount.Plain > 3;
end;

function THolder.HasStep: Boolean;
begin
  Result:= FStep.Step;
end;

procedure TGate.BeginRead;
begin
  FState:= FState + 1;
end;

procedure TGate.EndRead;
begin
  FState:= FState - 1;
end;

constructor TShelf.Create;
begin
  inherited Create;
  FGate:= TGate.Create;
end;

destructor TShelf.Destroy;
begin
  FGate.Free;
  inherited Destroy;
end;

function TShelf.HasBook: Boolean;
begin
  FGate.BeginRead;
  try
    Result:= FNo > 0;
  finally
    FGate.EndRead;
  end;
end;

function TShelf.HasOpen: Boolean;
begin
  FGate.BeginRead;
  Result:= FNo > 0;
end;

var
  GKeeper: TKeeper;
  GMade: Integer;

constructor TKeeper.Create;
begin
  inherited Create;
  GMade:= GMade + 1;
  FNo:= GMade;
end;

function Keeper: TKeeper;
begin
  Assert(GMade < 2);
  if GKeeper = nil then
    GKeeper:= TKeeper.Create;
  Result:= GKeeper;
end;

function ChainTick(C: TCount): Integer;
begin
  Result:= 0;
  if C.Tick = 1 then
    Result:= 1
  else if C.Tick = 1 then  // chain_getter
    Result:= 2;
end;

function ChainPlain(C: TCount): Integer;
begin
  Result:= 0;
  if C.Value = 1 then
    Result:= 1
  else if C.Value = 1 then  // chain_field
    Result:= 2;
end;

function ChainKept(C: TCount): Integer;
begin
  Result:= 0;
  if C.Kept = 1 then
    Result:= 1
  else if C.Kept = 1 then  // chain_cache
    Result:= 2;
end;

function ChainMix(M: TMixStep): Integer;
begin
  Result:= 0;
  if M.Move then
    Result:= 1
  else if M.Move then  // chain_virtual
    Result:= 2;
end;

function TwiceTick(C: TCount): Boolean;
begin
  Result:= (C.Tick = 1) and (C.Tick = 1);  // twice_getter
end;

function TwiceValue(C: TCount): Boolean;
begin
  Result:= (C.Value = 1) and (C.Value = 1);  // twice_field
end;

function RangeTick(C: TCount): Boolean;
begin
  Result:= (C.Tick >= 1) and (C.Tick <= 5);  // range_getter
end;

function RangeValue(C: TCount): Boolean;
begin
  Result:= (C.Value >= 1) and (C.Value <= 5);  // range_field
end;

procedure Circuit(Ok: Boolean; S: TAllStep; M: TMixStep; R: IRunner; H: THolder);
begin
  if Ok and S.Step then Writeln('a');  // circuit_all
  if Ok and M.Move then Writeln('b');  // circuit_some
  if Ok and R.Run then Writeln('c');  // circuit_interface
  if Ok and H.HasNext then Writeln('d');  // circuit_object
  if Ok and H.HasStep then Writeln('f');  // circuit_object_virtual
  if Ok and H.HasValue then Writeln('e');  // circuit_plain
end;

procedure Checks(S: TAllStep; M: TMixStep; H: THolder);
begin
  Assert(S.Step);  // assert_all
  Assert(M.Move);  // assert_some
  Assert(H.HasNext);  // assert_object
  Assert(H.HasValue);  // assert_plain
  Assert(Keeper <> nil);  // assert_first_use
end;

function DropTick(A, B: Integer): Integer;
begin
  Result:= A;
end;

function DropBare(A, B: Integer): Integer;
begin
  Result:= A;
end;

function DropValue(A, B: Integer): Integer;
begin
  Result:= A;
end;

function DropPlain(A, B: Integer): Integer;
begin
  Result:= A;
end;

function DropMix(A: Integer; B: Boolean): Integer;
begin
  Result:= A;
end;

function DropLocal(A, B: Integer): Integer;
begin
  Result:= A;
end;

function SwapTick(A, B: Integer): Integer;
begin
  Result:= A - B;
end;

function SwapConst(A, B: Integer): Integer;
begin
  Result:= A - B;
end;

function SwapValue(A, B: Integer): Integer;
begin
  Result:= A - B;
end;

procedure CallAll(C: TCount; M: TMixStep; N: Integer);
begin
  Writeln(DropTick(1, C.Tick));
  Writeln(DropBare(1, C.NextNo));
  Writeln(DropValue(1, C.Value));
  Writeln(DropPlain(1, C.Plain));
  Writeln(DropMix(1, M.Move));
  Writeln(DropLocal(1, N));
  Writeln(SwapTick(C.Tick, C.Value));
  Writeln(SwapConst(C.Tick, 5));
  Writeln(SwapValue(C.Value, N));
end;

end.
