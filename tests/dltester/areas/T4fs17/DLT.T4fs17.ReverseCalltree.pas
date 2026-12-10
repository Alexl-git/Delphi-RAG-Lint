unit DLT.T4fs17.ReverseCalltree;

/// <summary>Twin of run_reverse_calltree.ps1: the N-deep REVERSE call tree (who calls X, who calls them) with call sites and cycle markers, across the json / dot / mermaid / text renderers: the tree climbs C <- B <- A (upward), every non-root node carries an existing absolute file and a line equal to the :N suffix of its site, --depth 1 truncates (A absent under B, summary.truncated), a P <-> Q cycle terminates with a cycle==true node, dot / mermaid / indented text render, and two --json runs are byte-identical.</summary>
/// <remarks>Twin of run_reverse_calltree.ps1. 25 checks as the runner (1:1; the per-node file / line checks are one pair per non-root node, in the runner's walk order: chainb.TB.B then chaina.TA.A). The four fixture units are the runner's (one method per class, called through a typed local across units: the resolver's reliable path) written to a scratch folder and indexed into a scratch DB; every reverse-calltree call is spawned against the private engine and only stdout is read (the runner does not merge stderr). Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_reverse_calltree.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17ReverseCalltreeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17ReverseCalltreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs1.Common,
  DLT.T4f.Common;

const
  IdIndex = 'index exits 0';
  IdCExit = 'reverse-calltree --qname C exits 0';
  IdCParse = 'reverse-calltree --json parses as JSON';
  IdRootC = 'root qname ends with C';
  IdHasB = 'root.callers contains B (C is called by B)';
  IdSite = 'B site matches <unit>:<line> with numeric line';
  IdHasA = 'B.callers contains A (B is called by A) -- UPWARD direction';
  IdBFile = 'chainb.TB.B has an existing absolute ''file''';
  IdBLine = 'chainb.TB.B ''line'' matches the :N suffix of its site';
  IdAFile = 'chaina.TA.A has an existing absolute ''file''';
  IdALine = 'chaina.TA.A ''line'' matches the :N suffix of its site';
  IdD1Parse = 'reverse-calltree --depth 1 --json parses as JSON';
  IdD1HasB = 'depth 1: root.callers still contains B';
  IdD1NoA = 'depth 1: A is ABSENT under B (truncated before B''s own callers)';
  IdD1Trunc = 'depth 1: summary.truncated == true';
  IdPExit = 'reverse-calltree --qname P exits 0 (no hang/crash on cycle)';
  IdPParse = 'reverse-calltree --qname P --json parses as JSON';
  IdCycle = 'cycle: some node has cycle==true';
  IdDot = 'dot output contains digraph';
  IdMermaid = 'mermaid output contains graph';
  IdTextC = 'text output contains C';
  IdTextOrder = 'text output contains B after C (upward order)';
  IdTextIndent = 'text output is indented (contains a leading-space line)';
  IdDeterm = 'two --json runs are byte-identical';
  ChainC = 'unit chainc;'#10#10'interface'#10#10'type'#10'  TC = class'#10'    procedure C;'#10'  end;'#10#10'implementation'#10#10'procedure TC.C;'#10'begin'#10'end;'#10#10'end.'#10;
  ChainB = 'unit chainb;'#10#10'interface'#10#10'uses'#10'  chainc;'#10#10'type'#10'  TB = class'#10'    procedure B;'#10'  end;'#10#10'implementation'#10#10'procedure TB.B;'#10'var'#10'  V: TC;'#10 +
    'begin'#10'  V := TC.Create;'#10'  try'#10'    V.C;'#10'  finally'#10'    V.Free;'#10'  end;'#10'end;'#10#10'end.'#10;
  ChainA = 'unit chaina;'#10#10'interface'#10#10'uses'#10'  chainb;'#10#10'type'#10'  TA = class'#10'    procedure A;'#10'  end;'#10#10'implementation'#10#10'procedure TA.A;'#10'var'#10'  V: TB;'#10 +
    'begin'#10'  V := TB.Create;'#10'  try'#10'    V.B;'#10'  finally'#10'    V.Free;'#10'  end;'#10'end;'#10#10'end.'#10;
  Cyc = 'unit cyc;'#10#10'interface'#10#10'type'#10'  TCyc = class'#10'    procedure P;'#10'    procedure Q;'#10'  end;'#10#10'implementation'#10#10'procedure TCyc.Q;'#10'begin'#10'  P;'#10'end;'#10#10 +
    'procedure TCyc.P;'#10'begin'#10'  Q;'#10'end;'#10#10'end.'#10;

/// <summary>Unwraps an array-wrapped answer to its first element, as the runner does; the value stays owned by the parsed tree.</summary>
function Unwrap(pTree: TJSONValue): TJSONValue;
begin
  Result:= pTree;
  if (pTree is TJSONArray) and (TJSONArray(pTree).Count > 0) then
    Result:= TJSONArray(pTree).Items[0];
end;

function QnameIs(pNode: TJSONValue; const pName: string): Boolean;
begin
  var Q: string:= TT4s1.Str(pNode, 'qname');
  Result:= TRegEx.IsMatch(Q, '\.' + pName + '$', [roIgnoreCase]) or SameText(Q, pName);
end;

function FindCaller(pNode: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  for var K: TJSONValue in TT4s1.Arr(pNode, 'callers') do
    if QnameIs(K, pName) then
      Exit(K);
end;

function CallerNames(pNode: TJSONValue): string;
begin
  var L: TArray<string>:= nil;
  for var K: TJSONValue in TT4s1.Arr(pNode, 'callers') do
    L:= L + [TT4s1.Str(K, 'qname')];
  Result:= 'callers=' + string.Join(', ', L);
end;

function FindCycleNode(pNode: TJSONValue): TJSONValue;
begin
  Result:= nil;
  if pNode = nil then
    Exit;
  if SameText(TT4s1.Str(pNode, 'cycle'), 'true') then
    Exit(pNode);
  for var K: TJSONValue in TT4s1.Arr(pNode, 'callers') do
  begin
    Result:= FindCycleNode(K);
    if Result <> nil then
      Exit;
  end;
end;

/// <summary>The runner's Assert-NodeFileLine: every non-root node carries an existing absolute file and a line equal to the :N suffix of its site; recursion in the runner's order (a node's two checks, then its callers).</summary>
procedure WalkNodes(pRec: TC4Rec; pNode: TJSONValue);
begin
  for var Kid: TJSONValue in TT4s1.Arr(pNode, 'callers') do
  begin
    var Name: string:= TT4s1.Str(Kid, 'qname');
    var Site: string:= TT4s1.Str(Kid, 'site');
    var ExpectedLine: Integer:= StrToIntDef(TRegEx.Replace(Site, '^.*:', ''), 0);
    var FileName: string:= TT4s1.Str(Kid, 'file');
    pRec.Add(Name + ' has an existing absolute ''file''', (FileName <> '') and TFile.Exists(FileName) and TPath.IsPathRooted(FileName), 'file=' + FileName);
    pRec.Add(Name + ' ''line'' matches the :N suffix of its site', StrToIntDef(TT4s1.Str(Kid, 'line'), -1) = ExpectedLine,
      'line=' + TT4s1.Str(Kid, 'line') + ' site=' + Site + ' expected=' + IntToStr(ExpectedLine));
    WalkNodes(pRec, Kid);
  end;
end;

procedure TDLT4fs17ReverseCalltreeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-revcalltree');
  try
    Fx.Put('fixture\chainc.pas', ChainC);
    Fx.Put('fixture\chainb.pas', ChainB);
    Fx.Put('fixture\chaina.pas', ChainA);
    Fx.Put('fixture\cyc.pas', Cyc);
    var Db: string:= TT4fDb.Guard(Fx.P('rct.sqlite'));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(IdIndex, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode) + '; ' + Ix.Both);

    // --- reverse-calltree --qname C --json (default depth)
    var R1: TDLProcResult:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'C', '--db', Db, '--json']);
    var Json1: string:= R1.StdOut.Trim;
    FRec.Add(IdCExit, R1.ExitCode = 0, 'exit=' + IntToStr(R1.ExitCode));
    var Tree: TJSONValue:= TJSONObject.ParseJSONValue(Json1);
    try
      FRec.Add(IdCParse, Tree <> nil, 'raw=' + Json1);
      if Tree <> nil then
      begin
        var Root: TJSONValue:= Unwrap(Tree).FindValue('root');
        var Q: string:= TT4s1.Str(Root, 'qname');
        FRec.Add(IdRootC, TRegEx.IsMatch(Q, '\.C$', [roIgnoreCase]) or SameText(Q, 'C'), 'qname=' + Q);
        var BNode: TJSONValue:= FindCaller(Root, 'B');
        FRec.Add(IdHasB, BNode <> nil, CallerNames(Root));
        if BNode <> nil then
        begin
          FRec.Add(IdSite, TRegEx.IsMatch(TT4s1.Str(BNode, 'site'), '^[^:]+:\d+$', [roIgnoreCase]), 'site=' + TT4s1.Str(BNode, 'site'));
          FRec.Add(IdHasA, FindCaller(BNode, 'A') <> nil, CallerNames(BNode));
        end;
        WalkNodes(FRec, Root);
      end;
    finally
      Tree.Free;
    end;

    // --- --depth 1 (truncation)
    var R2: TDLProcResult:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'C', '--db', Db, '--depth', '1', '--json']);
    var Raw2: string:= R2.StdOut.Trim;
    var Tree2: TJSONValue:= TJSONObject.ParseJSONValue(Raw2);
    try
      FRec.Add(IdD1Parse, Tree2 <> nil, 'raw=' + Raw2);
      if Tree2 <> nil then
      begin
        var Root1: TJSONValue:= Unwrap(Tree2).FindValue('root');
        var B1: TJSONValue:= FindCaller(Root1, 'B');
        FRec.Add(IdD1HasB, B1 <> nil, CallerNames(Root1));
        if B1 <> nil then
          FRec.Add(IdD1NoA, Length(TT4s1.Arr(B1, 'callers')) = 0, CallerNames(B1));
        var Summary: TJSONValue:= Unwrap(Tree2).FindValue('summary');
        FRec.Add(IdD1Trunc, SameText(TT4s1.Str(Summary, 'truncated'), 'true'), 'summary=' + (if Summary = nil then '' else Summary.ToJSON));
      end;
    finally
      Tree2.Free;
    end;

    // --- cycle P <-> Q
    var R3: TDLProcResult:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'P', '--db', Db, '--json']);  // dl:ok duplicate-code@e4f1 -- REVIEWED 2026-12-09 DTEST4F: one block per runner arm, kept parallel to the runner so each Check maps 1:1
    var Raw3: string:= R3.StdOut.Trim;
    FRec.Add(IdPExit, R3.ExitCode = 0, 'exit=' + IntToStr(R3.ExitCode));
    var Tree3: TJSONValue:= TJSONObject.ParseJSONValue(Raw3);
    try
      FRec.Add(IdPParse, Tree3 <> nil, 'raw=' + Raw3);
      if Tree3 <> nil then
        FRec.Add(IdCycle, FindCycleNode(Unwrap(Tree3).FindValue('root')) <> nil, 'tree=' + Raw3);
    finally
      Tree3.Free;
    end;

    // --- renderers
    var Dot: string:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'C', '--db', Db, '--format', 'dot']).StdOut;
    FRec.Add(IdDot, Dot.ToLower.Contains('digraph'), 'out=' + Dot);
    var Mermaid: string:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'C', '--db', Db, '--format', 'mermaid']).StdOut;
    FRec.Add(IdMermaid, Mermaid.ToLower.Contains('graph'), 'out=' + Mermaid);
    var Text: string:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'C', '--db', Db]).StdOut;
    var CIdx: Integer:= Pos('C', Text) - 1;
    var BIdx: Integer:= Pos('B', Text) - 1;
    FRec.Add(IdTextC, CIdx >= 0, 'out=' + Text);
    FRec.Add(IdTextOrder, BIdx > CIdx, 'cIdx=' + IntToStr(CIdx) + ' bIdx=' + IntToStr(BIdx) + ' out=' + Text);
    FRec.Add(IdTextIndent, TRegEx.IsMatch(Text, '^\s+\S', [roMultiLine]), 'out=' + Text);

    // --- determinism
    var Json2: string:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'C', '--db', Db, '--json']).StdOut.Trim;
    FRec.Add(IdDeterm, Json1 = Json2, 'len1=' + IntToStr(Json1.Length) + ' len2=' + IntToStr(Json2.Length));
  finally
    Fx.Free;
  end;
end;
procedure TDLT4fs17ReverseCalltreeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17ReverseCalltreeTest.T1S17ReverseCalltreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17ReverseCalltreeCheck', [IdIndex, IdCExit, IdCParse, IdRootC, IdHasB, IdSite, IdHasA, IdBFile, IdBLine, IdAFile, IdALine, IdD1Parse, IdD1HasB, IdD1NoA, IdD1Trunc,
    IdPExit, IdPParse, IdCycle, IdDot, IdMermaid, IdTextC, IdTextOrder, IdTextIndent, IdDeterm]);
  TDUnitX.RegisterTestFixture(TDLT4fs17ReverseCalltreeTest);

end.
