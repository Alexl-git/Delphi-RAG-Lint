unit DRagLint.Parser.TreeErrors;

/// <summary>The syntax errors of a tree-sitter tree, at any depth (2.6 KNOWN26). Shared by the Delphi and the DFM parser.</summary>

interface

uses
  TreeSitter
  
  ;

/// <summary>The ERROR and MISSING nodes below a node, in source order.</summary>
/// <param name="ARoot">The tree's root; a null node has no errors.</param>
/// <param name="AMaxErrors">The search ends after this many.</param>
/// <returns>At most AMaxErrors nodes. The nodes inside an ERROR node are not listed: they are noise.</returns>
/// <remarks>No depth limit: the two parsers each stopped 30 tree nodes down, and 20 nested ifs are deeper, so such a file
/// was counted as clean (parse-errors=0). Only subtrees with HasError are entered. An explicit stack, not recursion: the
/// tree of a very long expression is as deep as it is long.</remarks>
function CollectErrorNodes(const ARoot: TTSNode; AMaxErrors: Integer): TArray<TTSNode>;

implementation

uses
  System.Generics.Collections;

function CollectErrorNodes(const ARoot: TTSNode; AMaxErrors: Integer): TArray<TTSNode>;
begin
  Result:= nil;
  if ARoot.IsNull then Exit;
  var Pending: TStack<TTSNode>:= TStack<TTSNode>.Create;
  try
    Pending.Push(ARoot);
    while (Pending.Count > 0) and (Length(Result) < AMaxErrors) do
    begin
      var Node: TTSNode:= Pending.Pop;
      if Node.IsError or Node.IsMissing then Result:= Result + [Node]
      else if Node.HasError then
        for var K: Integer:= Integer(Node.ChildCount) - 1 downto 0 do { the first child is popped first }
          Pending.Push(Node.Child(K));
    end;
  finally
    Pending.Free;
  end;
end;

end.