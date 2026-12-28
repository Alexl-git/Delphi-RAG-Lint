unit DLT.V290Assert.Parents;

/// <summary>The kept answers of TTSNode.Parent die with their tree: many trees are parsed, asked and freed in one process, as
/// the language server does, so that the addresses of nodes and trees are used again.</summary>
/// <remarks>No PowerShell twin. Category v290assert.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Parents of many trees after each other, in this process.</summary>
  [TestFixture]
  [Category('v290assert')]
  TDLV290AssertParentsTest = class
  public
    /// <summary>Every parent in every tree is the one of the native call, and the memory does not grow with the number of trees.</summary>
    [Test] procedure ManyTrees_NoStaleParent_NoGrowingMemory;
    /// <summary>One file is linted, changed and linted again: the finding stands at the line of the text as it is now.</summary>
    [Test] procedure LintChangeLint_ReportsTheNewText;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.PsAPI,
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  TreeSitter,
  TreeSitterLib,
  DRagLint.Parser.Delphi13,
  DLT.Engine,
  DLT.WorkDir,
  DLT.V171lintspeed.Parsing;

const
  LF = #10;

{ A routine with an else-if chain of pLinks links behind pLead empty lines. }
function Chain(pLinks, pLead: Integer): string;
begin
  var S: TStringBuilder:= TStringBuilder.Create;
  try
    S.Append('unit Chain;' + LF + 'interface' + LF + 'procedure Go(pA: Integer);' + LF + 'implementation' + LF);
    for var I: Integer:= 1 to pLead do S.Append(LF);
    S.Append('procedure Go(pA: Integer);' + LF + 'begin' + LF + '  if pA = 0 then Writeln(''0'')' + LF);
    for var I: Integer:= 1 to pLinks do S.Append(Format('  else if pA = %d then Writeln(''%d'')', [I, I]) + LF);
    S.Append('  ;' + LF + 'end;' + LF + 'end.' + LF);
    Result:= S.ToString;
  finally
    S.Free;
  end;
end;

function PrivateBytes: NativeUInt;
begin
  var C: TProcessMemoryCounters:= Default(TProcessMemoryCounters);
  C.cb:= SizeOf(C);
  Win32Check(GetProcessMemoryInfo(GetCurrentProcess, @C, SizeOf(C)));
  Result:= C.PagefileUsage;
end;

{ All nodes below pNode, read with the native calls. }
procedure Collect(const pNode: TTSNode; pInto: TList<TTSNode>);
begin
  pInto.Add(pNode);
  for var I: Integer:= 0 to Integer(ts_node_child_count(pNode)) - 1 do Collect(ts_node_child(pNode, I), pInto);
end;

procedure TDLV290AssertParentsTest.ManyTrees_NoStaleParent_NoGrowingMemory;
const
  TREES     = 120;
  SETTLED   = 40;      { from here on the memory manager has what it needs }
  LINKS     = 150;
  MIN_NODES = 2000;
  MAX_GROW  = 8 * 1024 * 1024; { the kept answers of the trees behind SETTLED alone would be more }
var
  Before: NativeUInt;
begin
  Before:= 0;
  var Asked: Int64:= 0;
  var Used : TDictionary<Pointer, Integer>:= TDictionary<Pointer, Integer>.Create; { node address -> last tree }
  var Again: Integer:= 0;
  var Nodes: TList<TTSNode>:= TList<TTSNode>.Create;
  var Parser: TTSParser:= TTSParser.Create;
  try
    Parser.Language:= tree_sitter_delphi13;
    for var Round: Integer:= 1 to TREES do
    begin
      var Tree: TTSTree:= ParseUtf8(Parser, TEncoding.ASCII.GetBytes(Chain(LINKS + Round mod 7, Round mod 5)));
      try
        Nodes.Clear;
        Collect(Tree.RootNode, Nodes);
        Assert.IsTrue(Nodes.Count > MIN_NODES, 'positive control: nodes in one tree ' + Nodes.Count.ToString);
        for var Pass: Integer:= 1 to 4 do { the first passes fill, the later ones read what was kept }
          for var N: TTSNode in Nodes do
          begin
            var Mine  : TTSNode:= N.Parent;
            var Native: TTSNode:= ts_node_parent(N);
            Inc(Asked);
            if not CompareMem(@Mine, @Native, SizeOf(TTSNode)) then
              Assert.Fail(Format('tree %d, pass %d: parent of %s at %d', [Round, Pass, N.NodeType, N.StartByte]));
          end;
        if Round <= SETTLED then
          for var N: TTSNode in Nodes do
          begin
            if Used.ContainsKey(N.id) and (Used[N.id] <> Round) then Inc(Again);
            Used.AddOrSetValue(N.id, Round);
          end;
      finally
        Tree.Free;
      end;
      if Round = SETTLED then Before:= PrivateBytes;
    end;
    Assert.IsTrue(Again > MIN_NODES, 'positive control: addresses used by more than one tree ' + Again.ToString);
    Assert.IsTrue(PrivateBytes < Before + MAX_GROW, Format('%d KB after %d trees, %d KB after %d, %d questions',
      [Before div 1024, SETTLED, PrivateBytes div 1024, TREES, Asked]));
  finally
    Parser.Free;
    Nodes.Free;
    Used.Free;
  end;
end;

procedure TDLV290AssertParentsTest.LintChangeLint_ReportsTheNewText;
const
  ROUNDS = 25;
  LINKS  = 200;
  FIRST  = 7; { the line of the chain without a lead }
begin
  var Folder: string:= TDLWorkDir.New('parents');
  try
    var Source: string:= TPath.Combine(Folder, 'Chain.pas');
    for var Round: Integer:= 1 to ROUNDS do
    begin
      var Lead: Integer:= Round * 5 mod 11;
      TFile.WriteAllText(Source, Chain(LINKS - Round mod 3, Lead), TEncoding.ASCII);
      var Ran: TDLRunResult:= TDLEngine.RunInProc(['lint', Source, '--rule', 'prefer-case', '--no-budget'], Folder);
      var Lines: TArray<string>:= Ran.StdOut.Split(['prefer-case: ']);
      Assert.AreEqual(2, Integer(Length(Lines)), Format('round %d: %s %s', [Round, Ran.StdOut, Ran.StdErr]));
      Assert.Contains(Lines[0], Format(':%d:', [FIRST + Lead]), Format('round %d', [Round]));
    end;
  finally
    TDLWorkDir.Drop(Folder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290AssertParentsTest);

end.