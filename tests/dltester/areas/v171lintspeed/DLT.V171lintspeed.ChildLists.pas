unit DLT.V171lintspeed.ChildLists;

/// <summary>TTSNode.Child / NamedChild answer wide nodes from a list kept per node, and Parent from kept
/// answers: the same node as the native call, a null node past the end, and never one of an earlier tree.</summary>
/// <remarks>New contract, no PowerShell twin. Category v171lintspeed.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The kept child lists against the native calls.</summary>
  [TestFixture]
  [Category('v171lintspeed')]
  TDLTV171lintspeedChildListsTest = class
  public
    /// <summary>Every child of every node of a real unit, by both calls.</summary>
    [Test] procedure SameNodeAsNative;
    /// <summary>Trees parsed and freed in turn, so addresses are reused: each answers from itself.</summary>
    [Test] procedure FreedTreeIsForgotten;
    /// <summary>Threads that parse, walk and free their own trees while all of them also read one shared tree:
    /// every answer is the native one.</summary>
    [Test] procedure ThreadsDoNotShareLists;
    /// <summary>Walking a node of many children costs about the same per child as walking one of few.</summary>
    [Test] procedure WideNodeIsLinear;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.Threading,
  TreeSitter,
  TreeSitterLib,
  DRagLint.Parser.Delphi13,
  DLT.Paths,
  DLT.V171lintspeed.Parsing;

const
  SAMPLE_UNIT = 'src\lint\DRagLint.Lint.Linter.pas';

{ Same node in every field, start position included. }
function Same(const A, B: TTSNode): Boolean;
begin
  Result:= CompareMem(@A, @B, SizeOf(TTSNode));
end;

{ Compares every child of pNode and below; counts the children asked for. }
procedure CompareAll(const pNode: TTSNode; var pAsked: Integer);
begin
  for var I: Integer:= 0 to pNode.ChildCount do { one past the end on purpose }
  begin
    Assert.IsTrue(Same(pNode.Child(I), ts_node_child(pNode, I)), Format('child %d of %s at %d', [I, pNode.NodeType, pNode.StartByte]));
    Inc(pAsked);
  end;
  for var I: Integer:= 0 to pNode.NamedChildCount do
    Assert.IsTrue(Same(pNode.NamedChild(I), ts_node_named_child(pNode, I)), Format('named child %d of %s at %d', [I, pNode.NodeType, pNode.StartByte]));
  for var Again: Integer:= 1 to 2 do { the second answer is the kept one }
    Assert.IsTrue(Same(pNode.Parent, ts_node_parent(pNode)), Format('parent of %s at %d', [pNode.NodeType, pNode.StartByte]));
  for var I: Integer:= 0 to pNode.ChildCount - 1 do CompareAll(ts_node_child(pNode, I), pAsked);
end;

{ A unit with pCount constants in one section: one node with pCount named children. }
function WideUnit(pCount: Integer; const pPrefix: string): TBytes;
begin
  var S: TStringBuilder:= TStringBuilder.Create;
  try
    S.Append('unit W;'#10'interface'#10'const'#10);
    for var I: Integer:= 1 to pCount do S.Append(Format('  %s%d = %d;'#10, [pPrefix, I, I]));
    S.Append('implementation'#10'end.'#10);
    Result:= TEncoding.ASCII.GetBytes(S.ToString);
  finally
    S.Free;
  end;
end;

{ The node with the most named children. }
function Widest(const pNode: TTSNode): TTSNode;
begin
  Result:= pNode;
  for var I: Integer:= 0 to pNode.NamedChildCount - 1 do
  begin
    var Below: TTSNode:= Widest(pNode.NamedChild(I));
    if Below.NamedChildCount > Result.NamedChildCount then Result:= Below;
  end;
end;

procedure TDLTV171lintspeedChildListsTest.SameNodeAsNative;
begin
  var Parser: TTSParser:= TTSParser.Create;
  var Tree: TTSTree:= nil;
  try
    Parser.Language:= tree_sitter_delphi13;
    Tree:= ParseUtf8(Parser, TFile.ReadAllBytes(TDLPaths.Repo(SAMPLE_UNIT)));
    var Asked: Integer:= 0;
    CompareAll(Tree.RootNode, Asked);
    Assert.IsTrue(Asked > 10000, 'positive control: nodes compared');
    Assert.IsTrue(Widest(Tree.RootNode).NamedChildCount > 50, 'positive control: the unit has a wide node');
  finally
    Tree.Free;
    Parser.Free;
  end;
end;

procedure TDLTV171lintspeedChildListsTest.FreedTreeIsForgotten;
const
  KIDS = 40;
begin
  var Parser: TTSParser:= TTSParser.Create;
  try
    Parser.Language:= tree_sitter_delphi13;
    for var Round: Integer:= 1 to 50 do
    begin
      var Source: TBytes:= WideUnit(KIDS + Round mod 3, 'C' + StringOfChar('x', Round mod 5));
      var Tree: TTSTree:= ParseUtf8(Parser, Source);
      try
        var N: TTSNode:= Widest(Tree.RootNode);
        Assert.IsTrue(N.NamedChildCount >= KIDS, 'positive control: the constants are one node''s children');
        for var I: Integer:= 0 to N.NamedChildCount do
          begin
            Assert.IsTrue(Same(N.NamedChild(I), ts_node_named_child(N, I)), Format('round %d, child %d', [Round, I]));
            if I < N.NamedChildCount then Assert.IsTrue(Same(N.NamedChild(I).Parent, N), Format('round %d, parent of child %d', [Round, I]));
          end;
      finally
        Tree.Free;
      end;
    end;
  finally
    Parser.Free;
  end;
end;

procedure TDLTV171lintspeedChildListsTest.ThreadsDoNotShareLists;
const
  WORKERS = 8;
  ROUNDS  = 60;
  KIDS    = 60;
begin
  var Parser: TTSParser:= TTSParser.Create;
  var Shared: TTSTree:= nil;
  var Wrong : Integer:= 0;
  var Walked: Integer:= 0;
  try
    Parser.Language:= tree_sitter_delphi13;
    Shared:= ParseUtf8(Parser, WideUnit(KIDS, 'S'));
    var Common: TTSNode:= Widest(Shared.RootNode); { this thread owns the shared tree's lists }
    TParallel.For(1, WORKERS,
      procedure(Worker: Integer)
      begin
        var Own: TTSParser:= TTSParser.Create;
        try
          Own.Language:= tree_sitter_delphi13;
          for var Round: Integer:= 1 to ROUNDS do
          begin
            var Tree: TTSTree:= ParseUtf8(Own, WideUnit(KIDS + (Worker + Round) mod 7, 'W'));
            try
              var N: TTSNode:= Widest(Tree.RootNode);
              for var I: Integer:= 0 to N.NamedChildCount do
              begin
                if not Same(N.NamedChild(I), ts_node_named_child(N, I)) then AtomicIncrement(Wrong);
                if not Same(Common.NamedChild(I), ts_node_named_child(Common, I)) then AtomicIncrement(Wrong);
                if (I < N.NamedChildCount) and not Same(N.NamedChild(I).Parent, ts_node_parent(N.NamedChild(I))) then AtomicIncrement(Wrong);
              end;
              AtomicIncrement(Walked);
            finally
              Tree.Free;
            end;
          end;
        finally
          Own.Free;
        end;
      end);
  finally
    Shared.Free;
    Parser.Free;
  end;
  Assert.AreEqual(WORKERS * ROUNDS, Walked, 'positive control: trees walked');
  Assert.AreEqual(0, Wrong, 'answers that differ from the native call');
end;

{ Milliseconds to read every named child of a section of pCount constants, best of three. }
function WalkMs(pCount: Integer): Double;
begin
  Result:= MaxInt;
  for var Attempt: Integer:= 1 to 3 do
  begin
    var Parser: TTSParser:= TTSParser.Create;
    var Tree: TTSTree:= nil;
    try
      Parser.Language:= tree_sitter_delphi13;
      Tree:= ParseUtf8(Parser, WideUnit(pCount, 'C'));
      var N: TTSNode:= Widest(Tree.RootNode);
      var Watch: TStopwatch:= TStopwatch.StartNew;
      var Bytes: Int64:= 0;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do Inc(Bytes, N.NamedChild(I).EndByte);
      if (Bytes > 0) and (Watch.Elapsed.TotalMilliseconds < Result) then Result:= Watch.Elapsed.TotalMilliseconds;
    finally
      Tree.Free;
      Parser.Free;
    end;
  end;
end;

procedure TDLTV171lintspeedChildListsTest.WideNodeIsLinear;
const
  FEW = 2000;
  TIMES = 10;
  { linear = 10x; the native walk is 100x. Between the two with room for a busy machine }
  MAX_RATIO = 40;
begin
  var Small: Double:= WalkMs(FEW);
  var Large: Double:= WalkMs(FEW * TIMES);
  Assert.IsTrue(Large < Small * MAX_RATIO, Format('%d children %.2f ms, %d children %.2f ms', [FEW, Small, FEW * TIMES, Large]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV171lintspeedChildListsTest);

end.
