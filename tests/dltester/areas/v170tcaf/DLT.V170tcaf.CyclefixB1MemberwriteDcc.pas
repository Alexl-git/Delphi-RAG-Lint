unit DLT.V170tcaf.CyclefixB1MemberwriteDcc;

/// <summary>Twin of run_cyclefix_b1_memberwrite_dcc.ps1 (recipe B1): an R2 cut whose consumer WRITES a member of the class (tests\fixtures\cyclefix\memberwrite: a property with a `write` accessor, and the same writing a public FIELD), followed by tools\follow-cycle-plan.ps1, compiles and the program prints byte for byte what the untouched build printed. Positive controls: an emptied setter body still builds but the stdout DIFFERS; the class cast put back does NOT compile.</summary>
/// <remarks>All 25 checks of the runner (H1, H0, 2 trees x 9, pc1a/b, pc2a/b, H2). Trees live in a TC4Fx scratch folder; every msbuild runs through TT4e6.GatedBat (one TT4eDcc slot) with the runner's exact msbuild line; index / `cycles` spawn the HERMETIC engine (DLT.T3s1.Common TT3.HermeticExe: no drag-lint.json beside it) with the platform library READ IN PLACE (never copied); the follower is the repo's own tools\follow-cycle-plan.ps1 in a spawned pwsh. rsvars.bat or the platform library missing -> the runner's SKIP text for every id. Category v170tcaf.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b1_memberwrite_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('v170tcaf')]
  TDLV170tcafCyclefixB1MemberwriteDccTest = class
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
    procedure T1CyclefixB1MemberwriteDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T3s1.Common,
  DLT.T4e6.Common;

type
  /// <summary>An edit of the copy in a folder (the runner's scriptblock): True when every replacement changed the text.</summary>
  TB1Edit = reference to function(const pDir: string): Boolean;

  /// <summary>Result of one tree: the followed folder and the untouched program's stdout.</summary>
  TB1Tree = record
    Dir: string;
    Out0: string;
  end;

  /// <summary>The Test-Tree / New-Tree / Invoke-Build / Invoke-Program / Invoke-Cycles script of the runner, recording into a TC4Rec.</summary>
  /// <remarks>Borrows the recorder and the scratch fixture (the caller owns both). Not thread-safe.</remarks>
  TB1Demo = class
  strict private
    FRec: TC4Rec;
    FFx: TT4e6Fx;
    class function NewTree(const pDir, pMember: string; const pEdit: TB1Edit): Boolean;
    function Cycles(const pDproj, pTag: string; const pExtra: array of string; out pFile: string; out pExit: Integer): string;
  public
    /// <summary>Remembers the recorder and the scratch fixture.</summary>
    /// <param name="pRec">Recorder (not owned).</param>
    /// <param name="pFx">Scratch fixture (not owned).</param>
    constructor Create(pRec: TC4Rec; pFx: TT4e6Fx);
    /// <summary>Invoke-Build: msbuild Win64 Debug of a .dproj under the dcc gate.</summary>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <param name="pErrors">The unique `error E` / `fatal F` lines joined with ' | '.</param>
    /// <returns>True when BUILD_EXITCODE=0 and no error line.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    function Build(const pDproj: string; out pErrors: string): Boolean;
    /// <summary>Invoke-Program: stdout of the built MemberWrite.exe.</summary>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <returns>The stdout, or '&lt;no exe&gt;'.</returns>
    class function ProgramOut(const pDproj: string): string;
    /// <summary>Test-Tree: base + edit copies, build, program, plan, follow, leaf property, cycle gone, build, same stdout (9 checks).</summary>
    /// <param name="pTag">Tree tag.</param>
    /// <param name="pMember">The member the program prints after the write.</param>
    /// <param name="pEdit">Variant edit (nil = as shipped).</param>
    /// <returns>The followed folder and the untouched stdout.</returns>
    function TestTree(const pTag, pMember: string; const pEdit: TB1Edit): TB1Tree;
  end;

const
  FIXTURE = 'tests\fixtures\cyclefix\memberwrite';
  LIB_SRC = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@8d70 -- REVIEWED 2026-12-18 TESTCONVAF: the runner's -LibraryDb default
  ERR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';
  NO_EXE = '<no exe>';
  WRITE_LINE = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#13#10;
  MB = 1024 * 1024;
  BIG_BYTES = 100 * MB;
  H1 = 'H1 the engine runs without a drag-lint.json beside it (hermetic)';
  H0 = 'H0 control: Get-BigFiles sees a 2 MB file at a 1 MB threshold';
  H2 = 'H2 no library copy: the work dir holds no file over 100 MB';

function SetText(const pPath, pText: string): string;
begin
  TFile.WriteAllText(pPath, TRegEx.Replace(pText, '\r?\n', #13#10), TEncoding.ASCII);
  Result:= pPath;
end;

function EditFile(const pDir, pFile, pOld, pNew: string): Boolean;
begin
  var P: string:= TPath.Combine(pDir, pFile);
  var T: string:= TFile.ReadAllText(P);
  var N: string:= T.Replace(TRegEx.Replace(pOld, '\r?\n', #13#10), TRegEx.Replace(pNew, '\r?\n', #13#10));
  SetText(P, N);
  Result:= N <> T;
end;

function BigFiles(const pDir: string; pBytes: Int64): string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    if TFile.GetSize(F) > pBytes then
      Result:= Result + (if Result = '' then '' else ', ') + F;
end;

function TreeIds(const pTag: string): TArray<string>;
begin
  Result:= [pTag + ' 0a the variant edits applied', pTag + ' 0b the untouched copy builds',
    pTag + ' 0c the untouched program prints the member after the write',
    pTag + ' 1 planned (exit 0) by member hand-over with a setter, no refusal', pTag + ' 2 the follower applies cycle 1 (exit 0)',
    pTag + ' 3 the leaf carries a read/write property for ' + (if pTag = 'property' then 'LastGage' else 'Count'),
    pTag + ' 4 the cycle is gone after a re-index', pTag + ' 5 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)',
    pTag + ' 6 its stdout is byte-identical to the untouched build''s'];
end;

function Ids: TArray<string>;
begin
  Result:= [H1, H0] + TreeIds('property') + TreeIds('field') + ['pc1a the setter body was emptied',
    'pc1b it builds, and its stdout DIFFERS (the comparison sees a setter that does not write)', 'pc2a the cast line was changed back',
    'pc2b it does NOT compile (the build check has teeth)', H2];
end;

{ TB1Demo }

constructor TB1Demo.Create(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
end;

class function TB1Demo.NewTree(const pDir, pMember: string; const pEdit: TB1Edit): Boolean;  // dl:ok method-order -- REVIEWED 2026-12-18 TESTCONVAF: the twin keeps the runner script order so twin and runner read side by side
begin
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do  // dl:ok taint-path-traversal@5465 -- REVIEWED 2026-12-18 TESTCONVAF: test-only read of a repo fixture; the path is TDLPaths.Repo (the DLTESTER_REPO checkout root), the shape of every twin of this area
    if MatchText(TPath.GetExtension(F), ['.pas', '.dpr', '.dproj']) then
      TFile.Copy(F, TPath.Combine(pDir, TPath.GetFileName(F)), True);
  Result:= EditFile(pDir, 'MemberWrite.dpr', '        Writeln(''[gageport] '', GPort.Log[I]);'#13#10,
    '        Writeln(''[gageport] '', GPort.Log[I]);'#13#10 + '      Writeln(''[gageport] ' + pMember + ' after the run: '', GPort.' + pMember + ');'#13#10);
  if Assigned(pEdit) then
    Result:= pEdit(pDir) and Result;
end;

function TB1Demo.Build(const pDproj: string; out pErrors: string): Boolean;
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

class function TB1Demo.ProgramOut(const pDproj: string): string;
begin
  var Exe: string:= TPath.Combine(TPath.GetDirectoryName(pDproj), 'Win64\Debug\MemberWrite.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function TB1Demo.Cycles(const pDproj, pTag: string; const pExtra: array of string; out pFile: string; out pExit: Integer): string;
begin
  var Db: string:= FFx.P(pTag + '.sqlite');
  TDLProcess.Run(TT3.HermeticExe, ['index', '--project', pDproj, '--db', Db], FFx.Work);
  var A: TArray<string>:= ['cycles', '--db', Db, '--library-db', LIB_SRC];
  for var E: string in pExtra do
    A:= A + [E];
  var R: TDLProcResult:= TDLProcess.Run(TT3.HermeticExe, A, FFx.Work);
  pExit:= R.ExitCode;
  Result:= R.StdOut;
  pFile:= FFx.P('cycles-' + pTag + '.out');
  TFile.WriteAllBytes(pFile, TEncoding.UTF8.GetBytes(Result));
end;

function TB1Demo.TestTree(const pTag, pMember: string; const pEdit: TB1Edit): TB1Tree;
begin
  var Tid: TArray<string>:= TreeIds(pTag);
  var Base: string:= FFx.P(pTag + '-base');
  var Work: string:= FFx.P(pTag + '-edit');
  var OkB: Boolean:= NewTree(Base, pMember, pEdit);
  var OkW: Boolean:= NewTree(Work, pMember, pEdit);
  FRec.Add(Tid[0], OkB and OkW);
  var Errs: string;
  var B0: Boolean:= Build(TPath.Combine(Base, 'MemberWrite.dproj'), Errs);
  FRec.Add(Tid[1], B0, Errs);
  var Out0: string:= ProgramOut(TPath.Combine(Base, 'MemberWrite.dproj'));
  FRec.Add(Tid[2], (Out0 <> NO_EXE) and TRegEx.IsMatch(Out0, '(?m)^\[gageport\] ' + pMember + ' after the run: ', [roIgnoreCase]));
  var Dproj: string:= TPath.Combine(Work, 'MemberWrite.dproj');

  var PlanFile: string;
  var PlanExit: Integer;
  var Plan: string:= Cycles(Dproj, pTag + '-plan', ['--plan'], PlanFile, PlanExit);
  FRec.Add(Tid[3], (PlanExit = 0) and not C4Rx(Plan, 'refused: ') and Plan.Contains('procedure Set' + pMember + '(const pValue: '), 'exit=' + PlanExit.ToString);
  var Fo: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\follow-cycle-plan.ps1'),
    '-PlanFile', PlanFile, '-Cycle', '1', '-Root', Work], FFx.Work);
  FRec.Add(Tid[4], Fo.ExitCode = 0, TRegEx.Replace(Fo.Both.Trim, '\r?\n', ' | '));
  var LeafP: string:= TPath.Combine(Work, 'DemoGagePort.Untangle.pas');
  var Leaf: string:= (if TFile.Exists(LeafP) then TFile.ReadAllText(LeafP) else '');
  FRec.Add(Tid[5], C4Rx(Leaf, 'property ' + pMember + '\s*:\s*Integer read Get' + pMember + ' write Set' + pMember + ';'));
  var AfterFile: string;
  var AfterExit: Integer;
  var After: string:= Cycles(Dproj, pTag + '-after', [], AfterFile, AfterExit);
  FRec.Add(Tid[6], C4Rx(After, 'No circular unit dependencies found\.'), TRegEx.Replace(After.Trim, '\r?\n', ' | '));
  var B1: Boolean:= Build(Dproj, Errs);
  FRec.Add(Tid[7], B1, Errs);
  var Out1: string:= ProgramOut(Dproj);
  FRec.Add(Tid[8], (Out0 <> NO_EXE) and (Out1 = Out0));
  Result.Dir:= Work;
  Result.Out0:= Out0;
end;

procedure TDLV170tcafCyclefixB1MemberwriteDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  if not TFile.Exists(LIB_SRC) then
  begin
    FSkip:= 'SKIP: no platform library DB at ' + LIB_SRC;
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('v170tcafb1');
  try
    var Demo: TB1Demo:= TB1Demo.Create(FRec, Fx);
    try
      FRec.Add(H1, not TFile.Exists(TPath.Combine(TPath.GetDirectoryName(TT3.HermeticExe), 'drag-lint.json')), TT3.HermeticExe);
      var Ctl: string:= Fx.P('ctl');
      TDirectory.CreateDirectory(Ctl);
      var Two: TBytes;
      SetLength(Two, 2 * MB);
      TFile.WriteAllBytes(TPath.Combine(Ctl, 'big.bin'), Two);
      FRec.Add(H0, BigFiles(Ctl, MB) <> '');
      TFile.Delete(TPath.Combine(Ctl, 'big.bin'));

      var Prop: TB1Tree:= Demo.TestTree('property', 'LastGage', nil);
      Demo.TestTree('field', 'Count',
        function(const pDir: string): Boolean
        begin
          var A: Boolean:= EditFile(pDir, 'DemoGagePort.pas', '    FLastGage: Integer;'#13#10'  public'#13#10,
            '    FLastGage: Integer;'#13#10'  public'#13#10'    /// <summary>A public field the UI connection writes.</summary>'#13#10'    Count: Integer;'#13#10);
          var B: Boolean:= EditFile(pDir, 'DemoUIConnect.pas', WRITE_LINE, '    Count := 3;'#13#10);
          Result:= A and B;
        end);

      var GpP: string:= TPath.Combine(Prop.Dir, 'DemoGagePort.pas');
      var Gp0: string:= TFile.ReadAllText(GpP);
      FRec.Add('pc1a the setter body was emptied', EditFile(Prop.Dir, 'DemoGagePort.pas', 'begin'#13#10'  LastGage := pValue;'#13#10'end;', 'begin'#13#10'end;'));
      var Errs: string;
      var Bp: Boolean:= Demo.Build(TPath.Combine(Prop.Dir, 'MemberWrite.dproj'), Errs);
      var Op: string:= Demo.ProgramOut(TPath.Combine(Prop.Dir, 'MemberWrite.dproj'));
      FRec.Add('pc1b it builds, and its stdout DIFFERS (the comparison sees a setter that does not write)', Bp and (Op <> NO_EXE) and (Op <> Prop.Out0), Errs);
      SetText(GpP, Gp0);

      FRec.Add('pc2a the cast line was changed back', EditFile(Prop.Dir, 'DemoUIConnect.pas', 'with TComponent(Sender) as IDemoGagePortSurface do',
        'with Sender as TDemoGagePort do'));
      var Bc: Boolean:= Demo.Build(TPath.Combine(Prop.Dir, 'MemberWrite.dproj'), Errs);
      FRec.Add('pc2b it does NOT compile (the build check has teeth)', not Bc, Errs);
      FRec.Add(H2, BigFiles(Fx.Work, BIG_BYTES) = '', BigFiles(Fx.Work, BIG_BYTES));
    finally
      Demo.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV170tcafCyclefixB1MemberwriteDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170tcafCyclefixB1MemberwriteDccTest.T1CyclefixB1MemberwriteDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclefixB1MemberwriteDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLV170tcafCyclefixB1MemberwriteDccTest);

end.
