unit Twins;

interface

type
  TSync<T> = class
  public
    procedure Signal(const AName: T);
  end;

  TSync = TSync<string>;

  TTree<T> = class
  public
    procedure Add(const AKey: T);
  end;

  TTree<K, V> = class
  public
    procedure Add(const AKey: K; const AValue: V);
  end;

procedure Run(ASync: TSync; AOne: TTree<Integer>; ATwo: TTree<Integer, TArray<string>>);

implementation

procedure TSync<T>.Signal(const AName: T);
begin
end;

procedure TTree<T>.Add(const AKey: T);
begin
end;

procedure TTree<K, V>.Add(const AKey: K; const AValue: V);
begin
end;

procedure Run(ASync: TSync; AOne: TTree<Integer>; ATwo: TTree<Integer, TArray<string>>);
begin
  ASync.Signal('x');
  AOne.Add(1);
  ATwo.Add(1, nil);
end;

end.