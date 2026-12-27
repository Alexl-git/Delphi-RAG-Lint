unit uKeepB;

{ The harmless shapes behind the exemptions: each must stay silent. }

interface

uses
  System.Classes, System.SyncObjs, System.Generics.Collections;

type
  TOuterB = class
  type
    TMark = record
      X: Integer;
      constructor Create(AX: Integer);
    end;
  private
    FMark: TMark;
    FFar: TOuterB.TMark;
  public
    constructor Create;
  end;
  TLease = class
  private
    FLock: TCriticalSection;
  public
    constructor Create(ALock: TCriticalSection);
    destructor Destroy; override;
  end;
  TKeeper = class
  private
    FLease: TLease;
  public
    procedure Take(ALock: TCriticalSection);
    function Lend(ALock: TCriticalSection): TLease;
    procedure SetUpdating(AList: TStrings; AOn: Boolean);
  end;

procedure Renew;
procedure LastAdd;

implementation

procedure Work; begin end;

constructor TOuterB.TMark.Create(AX: Integer); begin X := AX; end;

constructor TOuterB.Create;
begin
  inherited Create;
  FMark := TMark.Create(1); // OK field-created-not-freed
  FFar := TOuterB.TMark.Create(2); // OK field-created-not-freed
end;

constructor TLease.Create(ALock: TCriticalSection); begin inherited Create; FLock := ALock; end;
destructor TLease.Destroy; begin FLock.Leave; inherited; end;

procedure TKeeper.Take(ALock: TCriticalSection);
begin
  ALock.Enter; // OK begin-end-pair-not-in-finally
  FLease := TLease.Create(ALock);
end;

function TKeeper.Lend(ALock: TCriticalSection): TLease;
begin
  ALock.Enter; // OK begin-end-pair-not-in-finally
  Exit(TLease.Create(ALock));
end;

procedure TKeeper.SetUpdating(AList: TStrings; AOn: Boolean);
begin
  if AOn then
  begin
    AList.BeginUpdate; // OK begin-end-pair-not-in-finally
  end
  else
    AList.EndUpdate;
end;

procedure Renew;
var
  L: TObjectList<TObject>;
  Obj: TObject;
  I: Integer;
begin
  L := TObjectList<TObject>.Create(True);
  try
    for I := 0 to 9 do
    begin
      Obj := TObject.Create;
      if I > 4 then
        L.Add(Obj)
      else
        Obj.Free; // OK free-of-owned-item
    end;
  finally
    L.Free;
  end;
end;

procedure LastAdd;
var
  L: TObjectList<TObject>;
  Obj: TObject;
begin
  L := TObjectList<TObject>.Create(True);
  try
    Obj := TObject.Create;
    try
      Work;
      TMonitor.Enter(L);
      try
        L.Add(Obj); { nothing behind it can fail }
      finally
        TMonitor.Exit(L);
      end;
    except
      Obj.Free; // OK free-of-owned-item
      raise;
    end;
  finally
    L.Free;
  end;
end;

end.
