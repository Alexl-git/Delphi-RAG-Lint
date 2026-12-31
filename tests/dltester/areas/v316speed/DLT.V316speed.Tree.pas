unit DLT.V316speed.Tree;

/// <summary>The table of named nodes that TTSNode.NamedChild reads once a tree was walked: same answers as the native call, made
/// late, and never for more trees than two at a time.</summary>
/// <remarks>New contract, no PowerShell twin. Category v316speed.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The table against the native calls.</summary>
  [TestFixture]
  [Category('v316speed')]
  TDLTV316speedTreeTest = class
  public
    /// <summary>A tree that is walked once has no table; the second walk makes it.</summary>
    [Test] procedure SecondWalkMakesTheTable;
    /// <summary>Every named child of every node of real units, one past the end and -1 included, with the table in use.</summary>
    [Test] procedure SameNodeAsNative;
    /// <summary>AddNamedOfType finds the nodes a recursive walk finds, in its order: from the root, from each routine, without a table
    /// and with one, for a type that is not there, and for a null node.</summary>
    [Test] procedure NodesOfATypeAsInAWalk;
    /// <summary>A source with syntax errors and a node of an unnamed parent answer as before.</summary>
    [Test] procedure BrokenSource;
    /// <summary>The third tree takes the table of the first; the first still answers, and gets one again.</summary>
    [Test] procedure ThirdTreeTakesTheTable;
    /// <summary>Another thread reads the tree natively while its owner has a table.</summary>
    [Test] procedure OtherThreadHasNoTable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  TreeSitter,
  TreeSitterLib,
  DRagLint.Parser.Delphi13,
  DLT.Paths,
  DLT.V171lintspeed.Parsing;

const
  UNITS: array[0..2] of string = ('src\lint\DRagLint.Lint.Linter.pas', 'src\diagnostics\DRagLint.Diagnostics.AstChecks.pas',
    'src\analysis\DRagLint.Analysis.Cfg.pas');

{ One walk through all named nodes. }
function Walk(const pNode: TTSNode): Integer;
begin
  Result:= 1;
  for var I: Integer:= 0 to pNode.NamedChildCount - 1 do Inc(Result, Walk(pNode.NamedChild(I)));
end;

function Same(const pA, pB: TTSNode): Boolean;
begin
  Result:= CompareMem(@pA, @pB, SizeOf(TTSNode));
end;

{ How many answers of NamedChild differ from the native call, for all nodes, the unnamed ones included. }
function Wrong(const pNode: TTSNode): Integer;
begin
  Result:= 0;
  for var I: Integer:= -1 to pNode.NamedChildCount + 1 do
  begin
    var Kid: TTSNode:= pNode.NamedChild(I);
    if not Same(Kid, ts_node_named_child(pNode, I)) then Inc(Result)
    else if not Kid.IsNull and ((Kid.NodeType <> string(AnsiString(ts_node_type(Kid)))) or (Kid.NamedChildCount <> Integer(ts_node_named_child_count(Kid)))) then Inc(Result);
  end;
  for var I: Integer:= 0 to pNode.ChildCount - 1 do Inc(Result, Wrong(ts_node_child(pNode, I)));
end;

{ A parsed text; the caller frees it. }
function Parsed(const pSource: TBytes): TTSTree;
begin
  var Parser: TTSParser:= TTSParser.Create;
  try
    Parser.Language:= tree_sitter_delphi13;
    Result:= ParseUtf8(Parser, pSource);
  finally
    Parser.Free;
  end;
end;

function SampleTree(pIndex: Integer): TTSTree;
begin
  Result:= Parsed(TFile.ReadAllBytes(TDLPaths.Repo(UNITS[pIndex])));
end;

{ Walks pTree until it has a table. }
procedure WalkTwice(pTree: TTSTree);
begin
  Walk(pTree.RootNode);
  Walk(pTree.RootNode);
  Walk(pTree.RootNode);
end;

procedure TDLTV316speedTreeTest.SecondWalkMakesTheTable;
begin
  var Tree: TTSTree:= SampleTree(0);
  try
    var Nodes: Integer:= Walk(Tree.RootNode);
    Assert.AreEqual(0, NodeTableSize(Tree), 'one walk makes no table');
    WalkTwice(Tree);
    Assert.AreEqual(Nodes, NodeTableSize(Tree), 'the table holds every named node');
    Assert.IsTrue(Nodes > 10000, 'positive control: a unit of some size');
  finally
    Tree.Free;
  end;
end;

procedure TDLTV316speedTreeTest.SameNodeAsNative;
begin
  for var U: Integer:= 0 to High(UNITS) do
  begin
    var Tree: TTSTree:= SampleTree(U);
    try
      WalkTwice(Tree);
      Assert.IsTrue(NodeTableSize(Tree) > 0, 'positive control: the table is in use');
      Assert.AreEqual(0, Wrong(Tree.RootNode), UNITS[U]);
    finally
      Tree.Free;
    end;
  end;
end;

{ What the rules did before 2.16. }
procedure WalkForType(const pNode: TTSNode; const pType: string; pInto: TList<TTSNode>);
begin
  if pNode.IsNull then Exit;
  if string(AnsiString(ts_node_type(pNode))) = pType then pInto.Add(pNode);
  for var I: Integer:= 0 to Integer(ts_node_named_child_count(pNode)) - 1 do WalkForType(ts_node_named_child(pNode, I), pType, pInto);
end;

{ How many nodes of the type stand at or below pNode; fails when the two ways differ. }
function BothWays(const pNode: TTSNode; const pType: string): Integer;
begin
  var Walked: TList<TTSNode>:= TList<TTSNode>.Create;
  var Asked: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    WalkForType(pNode, pType, Walked);
    pNode.AddNamedOfType(pType, Asked);
    Assert.AreEqual(Walked.Count, Asked.Count, pType);
    for var I: Integer:= 0 to Walked.Count - 1 do
      if not Same(Walked[I], Asked[I]) then Assert.Fail(Format('%s %d of %d', [pType, I, Walked.Count]));
    Result:= Walked.Count;
  finally
    Asked.Free;
    Walked.Free;
  end;
end;

procedure TDLTV316speedTreeTest.NodesOfATypeAsInAWalk;
const
  TYPES: array[0..5] of string = ('defProc', 'exprCall', 'identifier', 'if', 'kEnd' { the last node of a routine }, 'noSuchType');
begin
  var Tree: TTSTree:= SampleTree(1);
  var Routines: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    BothWays(Tree.RootNode, 'defProc');
    Assert.AreEqual(0, NodeTableSize(Tree), 'positive control: the first question comes before the table');
    WalkTwice(Tree);
    Assert.IsTrue(NodeTableSize(Tree) > 0, 'positive control: the table is in use');
    for var Kind: string in TYPES do Assert.AreEqual(Kind <> 'noSuchType', BothWays(Tree.RootNode, Kind) > 0, Kind);
    Tree.RootNode.AddNamedOfType('defProc', Routines);
    Assert.IsTrue(Routines.Count > 50, 'positive control: routines');
    for var Routine: TTSNode in Routines do
      for var Kind: string in TYPES do BothWays(Routine, Kind);
    BothWays(Default(TTSNode), 'defProc');
  finally
    Routines.Free;
    Tree.Free;
  end;
end;

procedure TDLTV316speedTreeTest.BrokenSource;
begin
  var Tree: TTSTree:= Parsed(TEncoding.ASCII.GetBytes(
    'unit B;'#10'interface'#10'type T = class(TObject procedure X( ; end'#10'implementation'#10'procedure T.X;'#10'begin if a then ) else ; x:= ;'#10'end.'#10));
  try
    for var I: Integer:= 1 to 20 do Walk(Tree.RootNode);
    Assert.IsTrue(Tree.RootNode.HasError, 'positive control: the source is broken');
    Assert.IsTrue(NodeTableSize(Tree) > 0, 'positive control: the table is in use');
    Assert.AreEqual(0, Wrong(Tree.RootNode));
  finally
    Tree.Free;
  end;
end;

procedure TDLTV316speedTreeTest.ThirdTreeTakesTheTable;
begin
  var First: TTSTree:= SampleTree(0);
  var Second: TTSTree:= SampleTree(2);
  var Third: TTSTree:= SampleTree(1);
  try
    WalkTwice(First);
    WalkTwice(Second);
    Assert.IsTrue((NodeTableSize(First) > 0) and (NodeTableSize(Second) > 0), 'two trees have a table');
    WalkTwice(Third);
    Assert.AreEqual(0, NodeTableSize(First), 'the oldest table is gone');
    Assert.IsTrue((NodeTableSize(Second) > 0) and (NodeTableSize(Third) > 0), 'the other two have theirs');
    Assert.AreEqual(0, Wrong(First.RootNode), 'the first tree answers without a table, and with the new one');
    FreeAndNil(Third); { its place is remembered, its tree is gone }
    WalkTwice(Second);
    WalkTwice(First);
    Assert.IsTrue(NodeTableSize(First) > 0, 'the first tree has a table again');
    Assert.AreEqual(0, Wrong(First.RootNode));
  finally
    Third.Free;
    Second.Free;
    First.Free;
  end;
end;

procedure TDLTV316speedTreeTest.OtherThreadHasNoTable;
begin
  var Tree: TTSTree:= SampleTree(2);
  try
    WalkTwice(Tree);
    var Size : Integer:= -1;
    var Faults: Integer:= -1;
    var Said: string:= '';
    var Other: TThread:= TThread.CreateAnonymousThread(
      procedure
      begin
        try
          WalkTwice(Tree);
          Size  := NodeTableSize(Tree);
          Faults:= Wrong(Tree.RootNode);
        except // dl:ok try-except-swallowed@4f9f -- the test fails with this text after WaitFor
          on E: Exception do Said:= E.Message;
        end;
      end);
    Other.FreeOnTerminate:= False;
    try
      Other.Start;
      Other.WaitFor;
    finally
      Other.Free;
    end;
    Assert.AreEqual('', Said, 'no exception in the thread');
    Assert.AreEqual(0, Size, 'the other thread sees no table');
    Assert.AreEqual(0, Faults);
    Assert.IsTrue(NodeTableSize(Tree) > 0, 'the owner keeps its table');
  finally
    Tree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316speedTreeTest);

end.
