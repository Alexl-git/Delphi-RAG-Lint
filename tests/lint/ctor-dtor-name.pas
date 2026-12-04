unit CtorDtorName;

interface

type
  TCtor = class
  public
    constructor Make;  // HIT
    destructor Kill; override;  // HIT
    constructor CreateFromFile(const AName: string);  // MISS
    constructor CreateFmt(const AFmt: string);  // MISS
    destructor Destroy; override;  // MISS
  end;

  TBare = class
    constructor Spawn;  // HIT
    destructor Release;  // HIT
  end;

  TOld = object
    constructor Init;  // MISS
    destructor Done;  // MISS
  end;

implementation

constructor TCtor.Make;  // MISS
begin
end;

destructor TCtor.Kill;  // MISS
begin
end;

constructor TCtor.CreateFromFile(const AName: string);
begin
end;

constructor TCtor.CreateFmt(const AFmt: string);
begin
end;

destructor TCtor.Destroy;
begin
  inherited;
end;

constructor TBare.Spawn;
begin
end;

destructor TBare.Release;
begin
end;

constructor TOld.Init;
begin
end;

destructor TOld.Done;
begin
end;

end.