unit uEmptyAbove;

{ missing-inherited-ctor: the constructor above does nothing, or there is none (PREC28-B). }

interface

type
  TFilter<T> = class abstract(TInterfacedObject, IFilter<T>, TTest<T>)
  end;
  TNameFilter<T> = class(TFilter<T>)
  private
    FName: string;
  public
    constructor Create(const AName: string);
  end;
  TKernel = class
  private
    FWidth: Integer;
  public
    constructor Create; virtual;
  end;
  TWideKernel = class(TKernel)
  private
    FScale: Integer;
  public
    constructor Create; override;
  end;
  TWidestKernel = class(TWideKernel)
  private
    FBias: Integer;
  public
    constructor Create; override;
  end;

implementation

constructor TNameFilter<T>.Create(const AName: string);
begin
  FName := AName;
end;

constructor TKernel.Create; // nothing to set up yet
begin // see TWideKernel
end;

constructor TWideKernel.Create;
begin
  FScale := 3;
end;

constructor TWidestKernel.Create; // HIT
begin
  FBias := 1;
end;

end.
