unit UClaimIntf;

interface

type
  IClaimGeneric<T> = interface // HIT generic-interface-with-guid guid-on-generic-interface
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7A01}']
    function Value: T;
  end;

  IClaimPair<K, V> = interface(IInterface) // HIT generic-interface-with-guid guid-on-generic-interface
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7A02}']
    function Key: K;
  end;

  IClaimLimited<T: class> = interface // HIT generic-interface-with-guid guid-on-generic-interface
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7A03}']
    function Item: T;
  end;

  IClaimGenericPlain<T> = interface // OK generic-interface-with-guid
    function Value: T;
  end;

  IClaimNoGuid = interface // HIT interface-no-guid interface-without-guid
    procedure Run;
  end;

  IClaimNoGuidBase = interface(IInterface) // HIT interface-no-guid interface-without-guid
    procedure Run;
  end;

  IClaimNoGuidEmpty = interface(IClaimNoGuid) // HIT interface-no-guid interface-without-guid
  end;

  IClaimRun = interface // OK interface-no-guid
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7A04}']
    procedure Run;
  end;

  IClaimFirst = interface
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7A05}']
    procedure Run;
  end;

  IClaimSecond = interface
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7A05}'] // HIT same-guid-twice duplicate-interface-guid
    procedure Stop;
  end;

  IClaimLower = interface
    ['{0d5b6b0a-3c0f-4e4c-9b0a-9d0a6e1b7a05}'] // HIT same-guid-twice duplicate-interface-guid
    procedure Pause;
  end;

  IClaimAlone = interface
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7A06}'] // OK same-guid-twice
    procedure Pause;
  end;

  TClaimRunner = class(TInterfacedObject, IClaimRun)
  public
    Count: Integer;
    procedure Run;
  end;

  TClaimPlain = class(TObject, IInterface)
  protected
    function QueryInterface(const IID: TGUID; out Obj): HResult; stdcall;
    function _AddRef: Integer; stdcall;
    function _Release: Integer; stdcall;
  end;

  TClaimPlainRunner = class(TClaimPlain, IClaimRun)
  public
    procedure Run;
  end;

procedure MixedReferences;

implementation

{ TClaimRunner }

procedure TClaimRunner.Run;
begin
  Inc(Count);
end;

{ TClaimPlain }

function TClaimPlain.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if GetInterface(IID, Obj) then
    Result := S_OK
  else
    Result := E_NOINTERFACE;
end;

function TClaimPlain._AddRef: Integer;
begin
  Result := -1;
end;

function TClaimPlain._Release: Integer;
begin
  Result := -1;
end;

{ TClaimPlainRunner }

procedure TClaimPlainRunner.Run;
begin
end;

procedure TakesRun(const pRun: IClaimRun);
begin
  pRun.Run;
end;

procedure MixedReferences;
var
  Obj: TClaimRunner;
  Second: TClaimRunner;
  Third: TClaimRunner;
  Run: IClaimRun;
  Other: IClaimRun;
  Clean: IClaimRun;
begin
  Obj := TClaimRunner.Create;
  Run := Obj; // SILENT interface-and-object interface-object-mixing
  Run.Run;
  Obj.Run;

  Second := TClaimRunner.Create;
  TakesRun(Second); // HITX interface-and-object class-passed-as-interface
  Second.Run;

  Third := TClaimRunner.Create;
  Other := Third;
  Other := nil;
  Third.Free; // HIT interface-and-object interface-object-mixing

  Clean := TClaimRunner.Create; // OK interface-and-object
  Clean.Run;
end;

end.
