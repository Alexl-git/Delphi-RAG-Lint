unit BLib;

{ An ancestor of another unit: what it keeps private is not there for a descendant. }

interface

type
  TBase = class
  private
    function Priv: string;
    function Both: string;
  strict private
    function Strict: string;
  protected
    function Prot: string;
  public
    function Publ: string;
    function Mixed(A: Integer): string;
  end;

  TMiddle = class(TBase)
  private
    function Publ: string;
    function Prot: string;
  end;

function UsesAll: string;

implementation

function TBase.Priv: string;
begin
  Result:= 'BLib.TBase.Priv';
end;

function TBase.Both: string;
begin
  Result:= 'BLib.TBase.Both';
end;

function TBase.Strict: string;
begin
  Result:= 'BLib.TBase.Strict';
end;

function TBase.Prot: string;
begin
  Result:= 'BLib.TBase.Prot';
end;

function TBase.Publ: string;
begin
  Result:= 'BLib.TBase.Publ';
end;

function TBase.Mixed(A: Integer): string;
begin
  Result:= 'BLib.TBase.Mixed';
end;

function TMiddle.Publ: string;
begin
  Result:= 'BLib.TMiddle.Publ';
end;

function TMiddle.Prot: string;
begin
  Result:= 'BLib.TMiddle.Prot';
end;

function UsesAll: string;
var
  A: TBase;
  B: TMiddle;
begin
  A:= TBase.Create;
  B:= TMiddle.Create;
  Result:= A.Priv + A.Both + B.Publ + B.Prot;
  A.Free;
  B.Free;
end;

end.