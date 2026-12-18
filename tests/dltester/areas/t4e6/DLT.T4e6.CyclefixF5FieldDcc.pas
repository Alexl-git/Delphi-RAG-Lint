unit DLT.T4e6.CyclefixF5FieldDcc;

/// <summary>Twin of run_cyclefix_f5_field_dcc.ps1: the F5 base-class plan for a container-shaped FIELD
/// (FOrders: TArray&lt;TOrder&gt; -&gt; TArray&lt;TOrderBase&gt;) of docs\examples\circular-uses-demo, followed by
/// tools\follow-cycle-plan.ps1, compiles and the program prints byte-for-byte what the untouched build printed. Also holds
/// TT4e6F5Demo, the per-tree script shared with the run_cyclefix_b4_dcc.ps1 twin.</summary>
/// <remarks>FIXDCC: each tree is written into a TT4e6Fx scratch folder; every msbuild runs through TT4e6.GatedBat (one TT4eDcc
/// slot) with the runner's exact msbuild line; index / `cycles` run in-process on scratch DBs; the follower is the repo's own
/// tools\follow-cycle-plan.ps1 in a spawned pwsh (the tool under test). The program's stdout is compared as decoded text, not
/// base64 bytes. rsvars.bat missing -> the runner's SKIP text for every id.
/// Trees demo + memberread (7 checks each) + positive control (2): 16 checks -> 16 tests. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e6.Common;

type
  /// <summary>An edit of one demo unit's text (the runners' scriptblocks).</summary>
  TT4e6F5Edit = reference to function(const pText: string): string;

  /// <summary>Check 3 of a tree: a test over the followed Customers.pas text.</summary>
  TT4e6F5Pred = reference to function(const pText: string): Boolean;

  /// <summary>The Test-Tree / New-Tree / Invoke-Build / Invoke-Program / Invoke-Cycles script of run_cyclefix_f5_field_dcc.ps1
  /// and run_cyclefix_b4_dcc.ps1, recording into a TC4Rec.</summary>
  /// <remarks>Borrows the recorder and the scratch fixture (the caller owns both). Not thread-safe.</remarks>
  TT4e6F5Demo = class
  strict private
    FRec: TC4Rec;
    FFx: TT4e6Fx;
    procedure NewTree(const pDir: string; const pEdit, pOrdersEdit: TT4e6F5Edit);
    function ProgramOut(const pDproj: string): string;
    function Cycles(const pDproj, pTag: string; const pExtra: array of string; out pFile: string; out pExit: Integer): string;
  public
    /// <summary>Remembers the recorder and the scratch fixture.</summary>
    /// <param name="pRec">Recorder (not owned).</param>
    /// <param name="pFx">Scratch fixture (not owned); trees go into subfolders of it.</param>
    constructor Create(pRec: TC4Rec; pFx: TT4e6Fx);
    /// <summary>The 7 check ids of one tree, in the runner's order.</summary>
    /// <param name="pTag">Tree tag.</param>
    /// <param name="pCheck3">Name of check 3 (differs per runner).</param>
    /// <returns>The ids.</returns>
    class function TreeIds(const pTag, pCheck3: string): TArray<string>;
    /// <summary>Invoke-Build: msbuild Win64 Debug of a .dproj under the dcc gate.</summary>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <param name="pErrors">The unique `error E` / `fatal F` lines joined with ' | '.</param>
    /// <returns>True when BUILD_EXITCODE=0 and no error line.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    function Build(const pDproj: string; out pErrors: string): Boolean;
    /// <summary>Test-Tree: base + edit copies, build, plan, follow, cycle gone, build, same stdout (7 checks).</summary>
    /// <param name="pTag">Tree tag.</param>
    /// <param name="pCheck3">Name of check 3.</param>
    /// <param name="pCheck3Ok">Check 3 over the followed Customers.pas.</param>
    /// <param name="pEdit">Customers.pas edit (nil = as shipped).</param>
    /// <param name="pOrdersEdit">Orders.pas edit (nil = as shipped).</param>
    /// <returns>The followed tree's folder.</returns>
    function TestTree(const pTag, pCheck3: string; const pCheck3Ok: TT4e6F5Pred; const pEdit, pOrdersEdit: TT4e6F5Edit): string;
    /// <summary>Set-Text of the runners: CRLF line ends, ASCII.</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pText">Text.</param>
    class procedure SetText(const pPath, pText: string);
  end;

  /// <summary>run_cyclefix_f5_field_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixF5FieldDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixF5FieldDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc;

const
  DEMO = 'docs\examples\circular-uses-demo';
  R1_DPROJ = 'tests\fixtures\cyclefix\r1extend\R1Extend.dproj';
  R1_GUID = '{5A1C7E94-2B6D-4F03-8C9A-7E3B1D0F2A85}';
  F5_GUID = '{6B2D8FA5-3C7E-4014-9DAB-8F4C2E1A3B96}';
  DPR_TEXT = 'program F5Demo;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10'  Customers in ''Customers.pas'','#13#10 +
    '  Orders in ''Orders.pas'';'#13#10#13#10'var'#13#10'  C: TCustomer;'#13#10'  O: TOrder;'#13#10'begin'#13#10 +
    '  C := TCustomer.Create(''Ada'');'#13#10'  O := TOrder.Create(7, C);'#13#10'  C.AddOrder(O);'#13#10 +
    '  C.AddOrder(TOrder.Create(8, C));'#13#10'  Writeln(C.Name, '' has '', C.OrderCount, '' orders'');'#13#10 +
    '  Writeln(O.Describe);'#13#10'end.';
  ERR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';
  NO_EXE = '<no exe>';
  CHECK3 = 'Customers.pas now holds TArray<TOrderBase>';
  PC0 = 'pc0 the field line was changed back';
  PC1 = 'pc1 it does NOT compile (the build check has teeth)';

{ TT4e6F5Demo }

constructor TT4e6F5Demo.Create(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
end;

class function TT4e6F5Demo.TreeIds(const pTag, pCheck3: string): TArray<string>;
begin
  Result:= [pTag + ' 0 the untouched copy builds', pTag + ' 1 planned (exit 0), no base-class refusal',
    pTag + ' 2 the follower applies cycle 1 (exit 0)', pTag + ' 3 ' + pCheck3, pTag + ' 4 the cycle is gone after a re-index',
    pTag + ' 5 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)',
    pTag + ' 6 its stdout is byte-identical to the untouched build''s'];
end;

class procedure TT4e6F5Demo.SetText(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, TRegEx.Replace(pText, '\r?\n', #13#10), TEncoding.ASCII);
end;

procedure TT4e6F5Demo.NewTree(const pDir: string; const pEdit, pOrdersEdit: TT4e6F5Edit);  // dl:ok method-order@62d7 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(DEMO), '*.pas') do
    TFile.Copy(F, TPath.Combine(pDir, TPath.GetFileName(F)), True);
  if Assigned(pEdit) then
  begin
    var Cu: string:= TPath.Combine(pDir, 'Customers.pas');
    SetText(Cu, pEdit(TFile.ReadAllText(Cu)));
  end;
  if Assigned(pOrdersEdit) then
  begin
    var Ou: string:= TPath.Combine(pDir, 'Orders.pas');
    SetText(Ou, pOrdersEdit(TFile.ReadAllText(Ou)));
  end;
  SetText(TPath.Combine(pDir, 'F5Demo.dpr'), DPR_TEXT);
  var Pj: string:= TFile.ReadAllText(TDLPaths.Repo(R1_DPROJ));
  Pj:= Pj.Replace('R1Extend', 'F5Demo').Replace(R1_GUID, F5_GUID);
  Pj:= TRegEx.Replace(Pj, '(?m)^\s*<DCCReference Include="[^"]+"/>\r?\n', '');
  Pj:= Pj.Replace('</DelphiCompile>', '</DelphiCompile>'#13#10'        <DCCReference Include="Customers.pas"/>'#13#10 +
    '        <DCCReference Include="Orders.pas"/>');
  SetText(TPath.Combine(pDir, 'F5Demo.dproj'), Pj);
end;

function TT4e6F5Demo.Build(const pDproj: string; out pErrors: string): Boolean;  // dl:ok duplicate-code@62fb -- REVIEWED 2026-12-18 TESTCONVAH: DUnitX test twin: the msbuild / program-output helpers mirror the same helpers of the sibling runner twin (the twins keep the runner script shape); a shared helper would hide which runner a failure belongs to
begin
  var Dir: string:= TPath.GetDirectoryName(pDproj);
  var R: TDLProcResult:= TT4e6.GatedBat(FFx.P('bat-' + TPath.GetFileName(Dir)), ['cd /d "' + Dir + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pDproj + '" 2>&1']);
  var Text: string:= R.Both;
  var Errs: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, ERR_RX) do
    begin
      var V: string:= M.Value.Trim;
      if not Errs.Contains(V) then
        Errs.Add(V);
    end;
    pErrors:= string.Join(' | ', Errs.ToArray);
    Result:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
  finally
    Errs.Free;
  end;
end;

function TT4e6F5Demo.ProgramOut(const pDproj: string): string;  // dl:ok method-could-be-static@45a3 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var Exe: string:= TPath.Combine(TPath.GetDirectoryName(pDproj), 'Win64\Debug\F5Demo.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function TT4e6F5Demo.Cycles(const pDproj, pTag: string; const pExtra: array of string; out pFile: string; out pExit: Integer): string;
begin
  var Db: string:= FFx.P(pTag + '.sqlite');
  FFx.IndexProject(pDproj, Db);
  var A: TArray<string>:= ['cycles', '--db', Db, '--library-db', 'none'];
  for var E: string in pExtra do
    A:= A + [E];
  FFx.OutOnly:= True;
  try
    var R: TC4Res:= FFx.Run(A);
    pExit:= R.Code;
    Result:= R.Out;
  finally
    FFx.OutOnly:= False;
  end;
  pFile:= FFx.P('cycles-' + pTag + '.out');
  TFile.WriteAllBytes(pFile, TEncoding.UTF8.GetBytes(Result));
end;

function TT4e6F5Demo.TestTree(const pTag, pCheck3: string; const pCheck3Ok: TT4e6F5Pred;
  const pEdit, pOrdersEdit: TT4e6F5Edit): string;
begin
  var Ids: TArray<string>:= TreeIds(pTag, pCheck3);
  var Base: string:= FFx.P(pTag + '-base');
  Result:= FFx.P(pTag + '-edit');
  NewTree(Base, pEdit, pOrdersEdit);
  NewTree(Result, pEdit, pOrdersEdit);
  var Errs: string;
  var Ok: Boolean:= Build(TPath.Combine(Base, 'F5Demo.dproj'), Errs);
  FRec.Add(Ids[0], Ok, Errs);
  var Out0: string:= ProgramOut(TPath.Combine(Base, 'F5Demo.dproj'));
  var Dproj: string:= TPath.Combine(Result, 'F5Demo.dproj');

  var PlanFile: string;
  var PlanExit: Integer;
  var Plan: string:= Cycles(Dproj, pTag + '-plan', ['--plan'], PlanFile, PlanExit);
  FRec.Add(Ids[1], (PlanExit = 0) and not C4Rx(Plan, 'refused: base-class'), 'exit=' + PlanExit.ToString);

  var Fo: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\follow-cycle-plan.ps1'),
    '-PlanFile', PlanFile, '-Cycle', '1', '-Root', Result], FFx.Work);
  FRec.Add(Ids[2], Fo.ExitCode = 0, TRegEx.Replace(Fo.Both.Trim, '\r?\n', ' | '));
  FRec.Add(Ids[3], pCheck3Ok(TFile.ReadAllText(TPath.Combine(Result, 'Customers.pas'))));
  var AfterFile: string;
  var AfterExit: Integer;
  var After: string:= Cycles(Dproj, pTag + '-after', [], AfterFile, AfterExit);
  FRec.Add(Ids[4], not C4Rx(After, 'customers <-> orders|orders <-> customers'), TRegEx.Replace(After.Trim, '\r?\n', ' | '));
  Ok:= Build(Dproj, Errs);
  FRec.Add(Ids[5], Ok, Errs);
  var Out1: string:= ProgramOut(Dproj);
  FRec.Add(Ids[6], (Out0 <> NO_EXE) and (Out1 = Out0));
end;

{ TDLT4e6CyclefixF5FieldDccTest }

function Ids: TArray<string>;
begin
  Result:= TT4e6F5Demo.TreeIds('demo', CHECK3) + TT4e6F5Demo.TreeIds('memberread', CHECK3) + [PC0, PC1];
end;

function EditMemberRead(const pText: string): string;
begin
  var T: string:= pText.Replace('    function OrderCount: Integer;'#13#10,
    '    function OrderCount: Integer;'#13#10'    function FirstId: Integer;'#13#10);
  Result:= TRegEx.Replace(T, 'end\.\s*$', 'function TCustomer.FirstId: Integer;'#13#10'begin'#13#10 +
    '  Result := FOrders[0].Id;'#13#10'end;'#13#10#13#10'end.'#13#10, [roIgnoreCase]);
end;

function HoldsBaseArray(const pText: string): Boolean;
begin
  Result:= C4Rx(pText, 'FOrders\s*:\s*TArray<TOrderBase>;');
end;

procedure TDLT4e6CyclefixF5FieldDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6f5fielddcc');
  try
    var Demo: TT4e6F5Demo:= TT4e6F5Demo.Create(FRec, Fx);
    try
      var DemoTree: string:= Demo.TestTree('demo', CHECK3, HoldsBaseArray, nil, nil);
      Demo.TestTree('memberread', CHECK3, HoldsBaseArray, EditMemberRead, nil);

      var CuP: string:= TPath.Combine(DemoTree, 'Customers.pas');
      var T: string:= TFile.ReadAllText(CuP);
      var T2: string:= TRegEx.Replace(T, 'TArray<TOrderBase>', 'TArray<TOrder>', [roIgnoreCase]);
      TT4e6F5Demo.SetText(CuP, T2);
      FRec.Add(PC0, T2 <> T);
      var Errs: string;
      var Ok: Boolean:= Demo.Build(TPath.Combine(DemoTree, 'F5Demo.dproj'), Errs);
      FRec.Add(PC1, not Ok, Errs);
    finally
      Demo.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixF5FieldDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixF5FieldDccTest.TT4e6CyclefixF5FieldDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixF5FieldDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixF5FieldDccTest);

end.
