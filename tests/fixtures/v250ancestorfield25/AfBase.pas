unit AfBase;

interface

type
  TAfBase = class
  protected
    type
      TAfRec = record
        Name: string;
        Size: Integer;
      end;
  protected
    FTag: string;
    function Lookup(const AKey: string; out AHit: TAfRec): Boolean;
    function Find(const ACand: TAfRec; const AName: string; out AHit: TAfRec): Boolean; overload;
    function Find(const ACand: TAfRec; const AName: string; out AHit: TAfRec; out AStore: Integer): Boolean; overload;
  end;

implementation

function TAfBase.Lookup(const AKey: string; out AHit: TAfRec): Boolean;
begin
  AHit.Name:= AKey;
  AHit.Size:= Length(AKey);
  Result:= AKey <> '';
end;

function TAfBase.Find(const ACand: TAfRec; const AName: string; out AHit: TAfRec): Boolean;
begin
  AHit:= ACand;
  Result:= AName <> '';
end;

function TAfBase.Find(const ACand: TAfRec; const AName: string; out AHit: TAfRec; out AStore: Integer): Boolean;
begin
  AHit:= ACand;
  AStore:= 0;
  Result:= AName <> '';
end;

end.