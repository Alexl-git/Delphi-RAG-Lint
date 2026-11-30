unit uRlN;
{ run_receiver_text_long.ps1 R6: a typed fluent chain (PROBE fx2\Long2.pas shape). }
interface
type
  TNode = class
    function Next: TNode;
    function Self2: TNode;
    procedure Foo;
  end;
implementation
function TNode.Next: TNode; begin Result:= Self; end;
function TNode.Self2: TNode; begin Result:= Self; end;
procedure TNode.Foo; begin end;
end.
