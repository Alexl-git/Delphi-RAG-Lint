unit DLT.T3s6.ForwardCalltree;

/// <summary>Twin of run_forward_calltree.ps1: `reverse-calltree --direction callees` (the N-deep FORWARD call tree, what X calls and what those call) emits the SAME reverse-calltree/1 JSON schema as the upward callers tree. Fixture forward.pas: TRoot.Drive calls StepA and StepB, StepB also calls StepA. Drive's callee nodes (qname, file, line), the second level (StepB -> StepA), and the back-compat case: the SAME qname without --direction still returns reverse-calltree/1 with an EMPTY root.callers (nothing calls Drive), proving the default did not flip to callees.</summary>
/// <remarks>15 runner checks -> 15 tests, 1:1. The fixture unit is written into a scratch folder as the runner does (7-bit ASCII, CRLF). Every engine call is a SPAWNED engine; the runner reads stdout only. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forward_calltree.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6ForwardCalltreeTest = class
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
    procedure T1ForwardCalltreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

const
  ForwardBody =
    'unit Forward;'#10#10'interface'#10#10'type'#10'  TRoot = class'#10'    procedure Drive;'#10'    procedure StepA;'#10'    procedure StepB;'#10'  end;'#10#10 +
    'implementation'#10#10'procedure TRoot.StepA;'#10'begin'#10'end;'#10#10'procedure TRoot.StepB;'#10'begin'#10'  StepA;'#10'end;'#10#10 +
    'procedure TRoot.Drive;'#10'begin'#10'  StepA;'#10'  StepB;'#10'end;'#10#10'end.'#10;

/// <summary>The qnames of the callers/callees array of a tree node, comma separated.</summary>
function QNames(const pNodes: TArray<TJSONObject>): string;
begin
  Result:= '';
  for var N: TJSONObject in pNodes do
    Result:= Result + (if Result = '' then '' else ', ') + C4Str(N, 'qname');
end;

/// <summary>The first node whose qname is pName or ends in "." + pName; nil when absent.</summary>
function FindNode(const pNodes: TArray<TJSONObject>; const pName: string): TJSONObject;
begin
  Result:= nil;
  for var N: TJSONObject in pNodes do
  begin
    var Q: string:= C4Str(N, 'qname');
    if (Result = nil) and (Q.EndsWith('.' + pName, True) or SameText(Q, pName)) then
      Result:= N;
  end;
end;

/// <summary>The tree object of a reverse-calltree --json answer (the first element of an array answer); nil when the text is not JSON. The parsed value is returned through pOwner for freeing.</summary>
function ParseTree(const pText: string; out pOwner: TJSONValue): TJSONValue;
begin
  pOwner:= TJSONObject.ParseJSONValue(pText);
  Result:= pOwner;
  if (pOwner is TJSONArray) and (TJSONArray(pOwner).Count > 0) then
    Result:= TJSONArray(pOwner).Items[0];
end;

/// <summary>Runs `reverse-calltree --qname Forward.TRoot.Drive` with extra arguments and records the runner's two checks of that run (exit code 0, stdout parses as JSON).</summary>
/// <param name="pRec">The check recorder.</param>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The index DB.</param>
/// <param name="pExitId">Check id of the exit-code check.</param>
/// <param name="pParseId">Check id of the parse check.</param>
/// <param name="pExtra">Extra arguments (direction, depth).</param>
/// <param name="pOwner">The parsed JSON value to free; may be nil.</param>
/// <returns>The tree object (the first element of an array answer); nil when the text is not JSON.</returns>
function RunTree(pRec: TC4Rec; pFx: TC4Fx; const pDb, pExitId, pParseId: string; const pExtra: array of string; out pOwner: TJSONValue): TJSONValue;
begin
  var A: TArray<string>:= ['reverse-calltree', '--qname', 'Forward.TRoot.Drive'];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= TT3.Go(pFx, A + ['--db', pDb, '--json']);
  pRec.Add(pExitId, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  Result:= ParseTree(R.StdOut, pOwner);
  pRec.Add(pParseId, Result <> nil, 'raw=' + R.StdOut);
end;
procedure TDLT3s6ForwardCalltreeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6fwdcalltree');
  try
    Fx.Put('fixture\forward.pas', ForwardBody);
    var Db: string:= Fx.P('forward.sqlite');
    var Ri: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add('index exits 0', Ri.ExitCode = 0, 'exit=' + IntToStr(Ri.ExitCode) + '; ' + Ri.Both);

    var Own1: TJSONValue;
    var Tree: TJSONValue:= RunTree(FRec, Fx, Db, 'reverse-calltree --direction callees exits 0', 'reverse-calltree --direction callees --json parses as JSON', ['--direction', 'callees', '--depth', '3'], Own1);
    try
      if Tree <> nil then
      begin
        FRec.Add('schema is reverse-calltree/1', C4Str(Tree, 'schema') = 'reverse-calltree/1', 'schema=' + C4Str(Tree, 'schema'));
        var Root: TJSONValue:= Tree.FindValue('root');
        FRec.Add('has root', Root <> nil);
        var Callees: TArray<TJSONObject>:= C4Objs(Tree, 'root.callers');
        FRec.Add('root has >=1 callee node', Length(Callees) >= 1, 'callers=' + QNames(Callees));
        if Length(Callees) >= 1 then
        begin
          FRec.Add('callee node has non-empty qname', C4Str(Callees[0], 'qname') <> '', 'qname=' + C4Str(Callees[0], 'qname'));
          FRec.Add('callee node has non-empty file (navigable)', C4Str(Callees[0], 'file') <> '', 'file=' + C4Str(Callees[0], 'file'));
          FRec.Add('callee node has line >= 1', C4Int(Callees[0], 'line') >= 1, 'line=' + IntToStr(C4Int(Callees[0], 'line')));
        end;
        // StepB itself calls StepA: the DOWNWARD walk descends a second level.
        var BNode: TJSONObject:= FindNode(Callees, 'StepB');
        FRec.Add('Drive callees include StepB', BNode <> nil, 'callers=' + QNames(Callees));
        if BNode <> nil then
        begin
          var BCallees: TArray<TJSONObject>:= C4Objs(BNode, 'callers');
          FRec.Add('StepB callees include StepA (2nd-level downward)', FindNode(BCallees, 'StepA') <> nil, 'callers=' + QNames(BCallees));
        end;
      end;
    finally
      Own1.Free;
    end;

    // Back-compat: default direction (no --direction flag) still reverse-calltree/1
    var Own2: TJSONValue;
    var DefTree: TJSONValue:= RunTree(FRec, Fx, Db, 'default direction exits 0', 'default direction --json parses as JSON', ['--depth', '2'], Own2);
    try
      if DefTree <> nil then
      begin
        FRec.Add('default (callers) still reverse-calltree/1', C4Str(DefTree, 'schema') = 'reverse-calltree/1', 'schema=' + C4Str(DefTree, 'schema'));
        // nothing in the fixture calls Drive: the UPWARD tree from Drive has ZERO callers (the default did NOT flip to callees)
        var DefCallers: TArray<TJSONObject>:= C4Objs(DefTree, 'root.callers');
        FRec.Add('default direction root.callers is EMPTY (proves default stayed callers, not callees)', Length(DefCallers) = 0, 'callers=' + QNames(DefCallers));
      end;
    finally
      Own2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6ForwardCalltreeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6ForwardCalltreeTest.T1ForwardCalltreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: reverse-calltree --direction callees exits 0
  //REG: reverse-calltree --direction callees --json parses as JSON
  //REG: default direction exits 0
  //REG: default direction --json parses as JSON
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ForwardCalltreeCheck', [
    'index exits 0', 'schema is reverse-calltree/1', 'has root', 'root has >=1 callee node', 'callee node has non-empty qname',
    'callee node has non-empty file (navigable)', 'callee node has line >= 1', 'Drive callees include StepB',
    'StepB callees include StepA (2nd-level downward)', 'default (callers) still reverse-calltree/1',
    'default direction root.callers is EMPTY (proves default stayed callers, not callees)', 'reverse-calltree --direction callees exits 0',
    'reverse-calltree --direction callees --json parses as JSON', 'default direction exits 0', 'default direction --json parses as JSON']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6ForwardCalltreeTest);

end.
