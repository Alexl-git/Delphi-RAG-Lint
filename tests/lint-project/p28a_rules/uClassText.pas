unit uClassText;

interface

uses
  System.Classes;

type
  TNode = class(TPersistent)
    function Kind: Integer;
  end;
function ByName(const ClassName: string; pItem: TObject): Integer;

implementation

function TNode.Kind: Integer;
begin
  Result := 0;
  if ClassName = 'TNode' then // HIT
    Result := 1;
end;

function ByName(const ClassName: string; pItem: TObject): Integer;
begin
  Result := 0;
  if ClassName = 'TNode' then
    Result := 1;
  if pItem.ClassName = '' then
    Result := 2;
  if pItem.ClassName = 'TNode' then // HIT
    Result := 3;
end;

end.
