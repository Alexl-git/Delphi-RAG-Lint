unit uFilled;

interface

type
  TNotify = procedure of object;

  { the getter of Invoke makes the list on the first read }
  TSignal = record
  private
    FCalls: TNotify;
    function GetInvoke: TNotify;
  public
    Plain: Integer;
    property Invoke: TNotify read GetInvoke;
    property Count: Integer read Plain;
  end;

  TShared = record
  private
    FText: string;
  public
    class operator Implicit(var A: TShared): string;
  end;

  TCopied = record
  private
    FText: string;
  public
    class operator Implicit(const A: TCopied): string;
  end;

  TGate = record
    Level: Integer;
    procedure Enter;
  end;

  TBox = record
    Left, Top: Integer;
  end;

  TSafeBox = record
    Left, Top: Integer;
  end;

  ICallback = interface
  end;

  TCall<T, U> = class
  public
    class function Make(const A: T; const B: U): ICallback;
  end;

  TPair<T> = class
  public
    First: T; // HIT read-never-assigned
  end;

  TInner = class
  private
    FSize: Integer;
  public
    class function Make(ASize: Integer): TInner;
  end;

  TInner<T> = class(TInner)
  private
    FSize: Integer;
    FLost: Integer; // HIT read-never-assigned
  public
    function Size: Integer;
  end;

  TFilled = class
  private
    FSignal: TSignal;
    FCounted: TSignal; // HIT read-never-assigned
    FShared: TShared;
    FCopied: TCopied; // HIT read-never-assigned
    FEvent: Event<TNotify>;
    FPair: TPair<Integer>; // HIT read-never-assigned
    FLock: packed record
      Before: Byte;
      Gate: TGate;
    end;
    FFlat: packed record // HIT read-never-assigned
      Before: Byte;
      Gate: TGate;
    end;
    FBox: TBox;
    FOther: TBox; // HIT read-never-assigned
    FWidth: Integer;
    FHeight: Integer; // HIT read-never-assigned
    FToken: Int64;
    FFirst: Int64; // HIT read-never-assigned
    FStore: IInterface;
    FNoStore: IInterface; // HIT read-never-assigned
  public
    procedure Run;
    function AsText: string;
  end;

  TContainer = class
  public
    function InjectField(const AName: string): TContainer;
  end;

procedure Register(AContainer: TContainer);

implementation

function GetCharWidth(ADC: THandle; AFirst, ALast: Cardinal; const AWidths): LongBool; stdcall; external 'gdi32.dll' name 'GetCharWidthW';
function SetWidths(ADC: THandle; const AWidths): LongBool; stdcall; external 'gdi32.dll' name 'SetWidths';

procedure Watch(const AFirst: Int64; const ACall: ICallback; out AToken: Int64);
begin
  AToken:= AFirst;
end;

procedure Show(const A: array of const);
begin
end;

function TSignal.GetInvoke: TNotify;
begin
  Result:= FCalls;
end;

class operator TShared.Implicit(var A: TShared): string;
begin
  A.FText:= 'made';
  Result:= A.FText;
end;

class operator TCopied.Implicit(const A: TCopied): string;
begin
  Result:= A.FText;
end;

procedure TGate.Enter;
begin
  Inc(Level);
end;

class function TCall<T, U>.Make(const A: T; const B: U): ICallback;
begin
  Result:= nil;
end;

class function TInner.Make(ASize: Integer): TInner;
begin
  Result:= TInner.Create;
  Result.FSize:= ASize;
end;

function TInner<T>.Size: Integer;
begin
  Result:= FSize + FLost;
end;

procedure TFilled.Run;
begin
  FSignal.Invoke();
  FEvent.Invoke();
  FLock.Gate.Enter;
  Show([FCounted.Count, FFlat.Before, FPair.First]);
  with TSafeBox(FBox) do Top:= 1;
  Show([FBox.Top, FOther.Top]);
  GetCharWidth(0, 1, 2, FWidth);
  SetWidths(0, FHeight);
  Watch(FFirst, TCall<Integer, Integer>.Make(1, 2), FToken);
  Show([FWidth, FHeight, FToken, FStore, FNoStore]);
end;

function TFilled.AsText: string;
begin
  Result:= FShared;
  Result:= FCopied;
end;

function TContainer.InjectField(const AName: string): TContainer;
begin
  Result:= Self;
end;

procedure Register(AContainer: TContainer);
begin
  AContainer.InjectField('FStore');
end;

end.
