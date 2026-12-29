unit Fixture;

interface

procedure Run;

implementation

type
  IWorker = interface
    procedure Say(const AText: string);
  end;

  TWork = reference to procedure(const ATask: IWorker);

  TBase = class(TObject)
    FCount: Integer;
    procedure AddRef_();
  end;

  TWorker = class(TInterfacedObject, IWorker)
    constructor Create;
    procedure Say(const AText: string);
  end;

  TOther = class(TBase)
    constructor Create;
  end;

  { a class that is a method reference itself }
  TRunner = class(TInterfacedObject, TWork)
    procedure Invoke(const ATask: IWorker);
  end;

  TTaker = class
    procedure Take(AWork: TWork); overload;
  end;

  TTakerToo = class(TTaker)
    procedure Take(const AWorker: IWorker); overload;
    procedure Only(const AWorker: IWorker; ATimes: Integer);
  end;

  TKeep<T> = class
    procedure Put(const AValue: T);
  end;

procedure TBase.AddRef_;
begin
  Inc(FCount);
end;

constructor TWorker.Create;
begin
  inherited Create();
  Write('create ');
end;

procedure TWorker.Say(const AText: string);
begin
  Write(AText, ' ');
end;

constructor TOther.Create;
begin
  inherited Create();
  AddRef_;
end;

procedure TRunner.Invoke(const ATask: IWorker);
begin
  Write('invoke ');
end;

procedure TTaker.Take(AWork: TWork);
begin
  Write('work ');
end;

procedure TTakerToo.Take(const AWorker: IWorker);
begin
  AWorker.Say('taken');
end;

procedure TTakerToo.Only(const AWorker: IWorker; ATimes: Integer);
begin
  AWorker.Say('only');
end;

procedure TKeep<T>.Put(const AValue: T);
begin
  Write('put ');
end;

{ one overload takes a method reference }
procedure Start(AWork: TWork; const AName: string = ''); overload;
begin
  Write('start work ');
end;

procedure Start(const AWorker: IWorker; const AName: string = ''); overload;
begin
  AWorker.Say('start');
end;

{ no overload does }
procedure Show(const AName: string; const AObject: TObject); overload;
begin
  Write(AName, ' ', AObject.ClassName, ' ');
  AObject.Free;
end;

procedure Show(const AName: string; ACount: Integer); overload;
begin
  Write(AName, ' ', ACount, ' ');
end;

function Named(): string;
begin
  Result:= 'named';
end;

function Made: IWorker;
begin
  Result:= TWorker.Create();
end;

function MadeToo: TObject;
begin
  Exit(TOther.Create());
end;

procedure Run;
var
  W: IWorker;
  P: TWork;
  O: TObject;
  T: TTakerToo;
  K: TKeep<IWorker>;
begin
  W:= TWorker.Create();
  O:= (TOther.Create());
  O.Free;
  var A:= TOther.Create();
  A.Free;
  var B: TBase:= TOther.Create();
  B.Free;
  TOther.Create().Free;
  Made.Say('made');
  Made.Say(Named());
  Start(Made());
  MadeToo.Free;
  Show('object', TOther.Create());
  P:= TRunner.Create();
  P(W);
  Start(TWorker.Create(), 'x');
  Start((TWorker.Create()));
  T:= TTakerToo.Create();
  T.Only(TWorker.Create(), 1);
  T.Take(TWorker.Create());
  T.Free;
  K:= TKeep<IWorker>.Create();
  K.Put(TWorker.Create());
  K.Free;
end;

end.
