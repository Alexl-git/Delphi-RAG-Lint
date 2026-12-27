unit uFields;

interface

uses System.SyncObjs, System.Classes;
type
  TMatch = class
    Score: Integer;
  end;
  TNode = class
  end;
  TOuter = class
  type
    TNode = record X: Integer; end;
  end;
  TRes = class
    procedure Release;
  end;
  TGame = class
  private
    FMatch: TMatch;
    FNode: TNode;
    FSem: TRes;
  public
    constructor Create;
    procedure Done;
  end;
implementation
procedure TRes.Release; begin end;
constructor TGame.Create;
begin
  inherited Create;
  FMatch := TMatch.Create;
  FNode := TNode.Create; // HIT field-created-not-freed
  FSem := TRes.Create;
end;
procedure TGame.Done;
begin
  FSem.Release;
end;

end.
