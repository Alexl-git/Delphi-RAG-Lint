unit AfDesc;

interface

uses
  AfBase;

type
  TAfDesc = class(TAfBase)
  public
    type
      TAfRec = TAfBase.TAfRec;
    function AliasField(const APrefix: string): Boolean;
    function AncestorField(const APrefix: string): Boolean;
    function InheritedOut(const AKey: string): Boolean;
    function QualifiedField(const APrefix: string): Boolean;
    function OverloadOut(const ACand: TAfRec; const AName: string): Boolean;
    function ParamField(const ACand: TAfRec; const APrefix: string): Boolean;
  end;

  TAfOne = class
  protected
    type
      TOneRec = record
        Name: string;
      end;
  protected
    FTag: string;
    function Lookup(const AKey: string; out AHit: TOneRec): Boolean;
  public
    function OwnRecField(const APrefix: string): Boolean;
    function OwnField(const APrefix: string): Boolean;
    function OwnOut(const AKey: string): Boolean;
  end;

implementation

function TAfDesc.AliasField(const APrefix: string): Boolean;
var
  R: TAfRec;
begin
  R.Name:= APrefix + 'x';
  Result:= R.Name = APrefix;
end;

function TAfDesc.AncestorField(const APrefix: string): Boolean;
begin
  Result:= FTag = APrefix;
end;

function TAfDesc.InheritedOut(const AKey: string): Boolean;
var
  Hit: TAfRec;
begin
  Result:= Lookup(AKey, Hit);
end;

function TAfDesc.QualifiedField(const APrefix: string): Boolean;
var
  R: TAfBase.TAfRec;
begin
  R.Name:= APrefix + 'x';
  Result:= R.Name = APrefix;
end;

function TAfDesc.OverloadOut(const ACand: TAfRec; const AName: string): Boolean;
var
  Hit: TAfRec;
begin
  Result:= Find(ACand, AName, Hit);
end;

function TAfDesc.ParamField(const ACand: TAfRec; const APrefix: string): Boolean;
begin
  Result:= ACand.Name = APrefix;
end;

function TAfOne.Lookup(const AKey: string; out AHit: TOneRec): Boolean;
begin
  AHit.Name:= AKey;
  Result:= AKey <> '';
end;

function TAfOne.OwnRecField(const APrefix: string): Boolean;
var
  R: TOneRec;
begin
  R.Name:= APrefix + 'x';
  Result:= R.Name = APrefix;
end;

function TAfOne.OwnField(const APrefix: string): Boolean;
begin
  Result:= FTag = APrefix;
end;

function TAfOne.OwnOut(const AKey: string): Boolean;
var
  Hit: TOneRec;
begin
  Result:= Lookup(AKey, Hit);
end;

end.