unit DLT.V169t169.MiscA;

/// <summary>1.69 TEST169 twin of tests\autotest\run_v168_FP168_MISC_A.ps1 (FP168-MISC-A false-positive rows A..F), check for check.</summary>
/// <remarks>
/// <para>A used-before-assignment (case without else), B mutable-global-variable (lazy singleton), C redundant-cast on a var
/// parameter, D try-except-swallowed, E hides-ancestor-virtual through the library DB, F unused-global cross-project (NOISE-2).</para>
/// <para>Fixtures UUba / UMgv / URc / UTes / UHav are the runner's here-strings, kept under areas\v169t169\fixtures as *.txt. Fixture lines
/// are looked up by their // A1 .. marker, never hard-coded. Every engine call is a spawned engine (DLTESTER_ENGINE_EXE). Category v169t169.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The 28 checks of the runner, one test per check.</summary>
  [TestFixture]
  [Category('v169t169')]
  TDLTV169MiscATest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the scratch projects, runs the engine and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id (the runner's check name).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V169MiscACheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common;

const
  CFixDir = 'tests\dltester\areas\v169t169\fixtures\';
  CCheckIds: array[0..27] of string = (
    'A1. case without else, every arm assigns or leaves: hint naming the case',
    'A2. control: an arm that does not assign keeps the warning',
    'A3. control: a case inside an if does not lie on every path -- warning',
    'A4. control: case with an else assigning -- silent',
    'A7. the arm fills the local through an out argument of its if-condition (uPLANLIST.PAS:2756 shape): hint',
    'A6. control: an enum THIS unit declares, a member missing -- FP168-FLOW''s warning, not this hint',
    'A5. control: a case over INTEGER labels (ItemIndex: -1 is a real value) keeps the warning',
    'B1. interface var written only by its accessor (lazy singleton): hint naming Cache',
    'B2. control: written by two routines -- info, no singleton text',
    'B3. pin: the IDE form variable of a form unit is not reported (1.51.1 R8)',
    'C1. `if X is T then T(X).P:= ..` on a var parameter of type T fires',
    'C2. `T(X).P:= ..` on a var parameter fires',
    'D1. captured local read in an anonymous method after the try (uJobList2 shape): silent',
    'D2. control: captured local never read -- warning',
    'D3. `try pList.Free; except end;` in a finally: hint (best-effort cleanup)',
    'D4. empty handler around if/Free/nil teardown: hint',
    'D5. control: empty handler around real work -- warning',
    'D6. control (ruling R22): a FIELD capture still fires',
    'E1. Loaded without override hides the LIBRARY ancestor''s virtual: warning',
    'E2. control: override -- silent',
    'E3. no library: the library ancestor cannot be read -- silent (refusal pinned)',
    'E4. control: a project ancestor still fires without the library',
    'E5. lint-all agrees: the library hide (E1) and the project hide (E4), not the override (E2)',
    'F1. a const of a unit another (unindexed) project lists is not reported',
    'F2. control: a unit nobody else lists still fires',
    'F3. control: a project under _backup is not scanned (UOwn above still fires)',
    'F5. control: a project whose folder holds an index (named otherwise) is not a scanned peer (UOwn still fires)',
    'F4. one summary note names the withheld checks and the scanned project'
  );

function Has(const pOut, pRe: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pOut, pRe, [roIgnoreCase]);
end;

function LineOf(const pPath, pRe: string): Integer;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], pRe, [roIgnoreCase]) then
      Exit(I + 1);
  raise Exception.CreateFmt('no line matches %s in %s', [pRe, pPath]);  // dl:ok raise-bare-exception@07bb -- REVIEWED 2026-12-12 FIX-INT1: a broken fixture aborts the test; DUnitX reports any exception the same way, nobody catches it
end;

/// <summary>Copies one fixture text into the scratch folder (LF to CRLF as the runner's WriteAscii does).</summary>
procedure PutFix(pFx: TC4Fx; const pName, pTo: string);
begin
  pFx.Put(pTo, TFile.ReadAllText(TDLPaths.Repo(CFixDir + pName + '.txt'), TEncoding.ASCII));
end;

/// <summary>Writes a program file listing the given units, as the runner's Prog does.</summary>
procedure Prog(pFx: TC4Fx; const pDir, pName: string; const pUnits: array of string);
begin
  var U: string:= '';
  for var N: string in pUnits do
    U:= U + (if U = '' then '' else ',' + #10) + '  ' + N + ' in ''' + N + '.pas''';
  pFx.Put(pDir + '\' + pName + '.dpr', 'program ' + pName + ';'#10#10'uses'#10 + U + ';'#10#10'begin'#10'end.'#10);
end;

function Run(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= TT3.Go(pFx, pArgs).Both;
end;

/// <summary>Indexes one scratch project into pDb.</summary>
procedure IndexProj(pFx: TC4Fx; const pDpr, pDb: string);
begin
  Run(pFx, ['index', '--project', pFx.P(pDpr), '--db', pFx.P(pDb)]);
end;

/// <summary>Output of lint-all with --output: the console text plus the report file text.</summary>
function LintAllOut(pFx: TC4Fx; const pArgs: array of string; const pOutFile: string): string;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--output', pFx.P(pOutFile)];
  Result:= Run(pFx, A);
  Result:= Result + #10 + (if TFile.Exists(pFx.P(pOutFile)) then TFile.ReadAllText(pFx.P(pOutFile)) else '');
end;

procedure TDLTV169MiscATest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169t169');
  try
    { the names stand in the interface part (2.18) }
    Fx.Put('drag-lint-lint.json', '{"params":{"unused-global":{"sections":"all"}}}');
    // ---- A used-before-assignment
    PutFix(Fx, 'UUba', 'uba\UUba.pas');
    Fx.Put('uba\UUbaTypes.pas', 'unit UUbaTypes;'#10#10'interface'#10#10'type'#10'  TSpec = (spUpper, spLower, spDouble);'#10#10'implementation'#10#10'end.'#10);
    Prog(Fx, 'uba', 'Uba', ['UUbaTypes', 'UUba']);
    IndexProj(Fx, 'uba\Uba.dpr', 'out\uba.sqlite');
    var UbaPas: string:= Fx.P('uba\UUba.pas');
    var A: string:= Run(Fx, ['lint', UbaPas, '--db', Fx.P('out\uba.sqlite'), '--library-db', 'none', '--rule', 'used-before-assignment']);
    FRec.Add(CCheckIds[0], Has(A, 'UUba\.pas:' + LineOf(UbaPas, '// A1').ToString + ':\d+\s+\[hint\] used-before-assignment: .*only when the case at line \d+ matches none of it'), A);
    FRec.Add(CCheckIds[1], Has(A, 'UUba\.pas:' + LineOf(UbaPas, '// A2').ToString + ':\d+\s+\[warning\] used-before-assignment'), A);
    FRec.Add(CCheckIds[2], Has(A, 'UUba\.pas:' + LineOf(UbaPas, '// A3').ToString + ':\d+\s+\[warning\] used-before-assignment'), A);
    FRec.Add(CCheckIds[3], not Has(A, 'UUba\.pas:' + LineOf(UbaPas, '// A4').ToString + ':'), A);
    FRec.Add(CCheckIds[4], Has(A, 'UUba\.pas:' + LineOf(UbaPas, '// A7').ToString + ':\d+\s+\[hint\] used-before-assignment'), A);
    FRec.Add(CCheckIds[5], Has(A, 'UUba\.pas:' + LineOf(UbaPas, '// A6').ToString + ':\d+\s+\[warning\] used-before-assignment'), A);
    FRec.Add(CCheckIds[6], Has(A, 'UUba\.pas:' + LineOf(UbaPas, '// A5').ToString + ':\d+\s+\[warning\] used-before-assignment'), A);
    // ---- B mutable-global-variable
    PutFix(Fx, 'UMgv', 'mgv\UMgv.pas');
    Fx.Put('mgv\UFrm.pas', 'unit UFrm;'#10#10'interface'#10#10'uses Vcl.Forms;'#10#10'type'#10'  TfrmMain = class(TForm)'#10'  end;'#10#10'var'#10'  frmMain: TfrmMain; // B3'#10#10'implementation'#10#10'{ *.dfm}'#10#10'end.'#10);
    Fx.Put('mgv\UFrm.dfm', 'object frmMain: TfrmMain'#10'  Left = 0'#10'  Top = 0'#10'end'#10);
    Fx.Put('mgv\Mgv.dpr', 'program Mgv;'#10#10'uses'#10'  UMgv in ''UMgv.pas'','#10'  UFrm in ''UFrm.pas'';'#10#10'begin'#10'  Cache;'#10'  SetShared(1);'#10'  ResetShared;'#10'  frmMain:= nil;'#10'end.'#10);
    IndexProj(Fx, 'mgv\Mgv.dpr', 'out\mgv.sqlite');
    var MgvPas: string:= Fx.P('mgv\UMgv.pas');
    var B: string:= Run(Fx, ['lint', MgvPas, '--db', Fx.P('out\mgv.sqlite'), '--library-db', 'none', '--rule', 'mutable-global-variable']);
    var Lb2: string:= LineOf(MgvPas, '// B2').ToString;
    FRec.Add(CCheckIds[7], Has(B, 'UMgv\.pas:' + LineOf(MgvPas, '// B1').ToString + ':\d+\s+\[hint\] mutable-global-variable: .*Only (\w+\.)?Cache writes it'), B);
    FRec.Add(CCheckIds[8], Has(B, 'UMgv\.pas:' + Lb2 + ':\d+\s+\[info\] mutable-global-variable') and not Has(B, 'UMgv\.pas:' + Lb2 + ':.*Only '), B);
    var B3: string:= Run(Fx, ['lint', Fx.P('mgv\UFrm.pas'), '--db', Fx.P('out\mgv.sqlite'), '--library-db', 'none', '--rule', 'mutable-global-variable']);
    FRec.Add(CCheckIds[9], not Has(B3, 'UFrm\.pas:\d+:\d+\s+\[\w+\] mutable-global-variable'), B3);
    // ---- C redundant-cast on a var parameter
    PutFix(Fx, 'URc', 'rc\URc.pas');
    Prog(Fx, 'rc', 'Rc', ['URc']);
    IndexProj(Fx, 'rc\Rc.dpr', 'out\rc.sqlite');
    var RcPas: string:= Fx.P('rc\URc.pas');
    var C: string:= Run(Fx, ['lint', RcPas, '--db', Fx.P('out\rc.sqlite'), '--library-db', 'none', '--rule', 'redundant-cast']);
    FRec.Add(CCheckIds[10], Has(C, 'URc\.pas:' + LineOf(RcPas, '// C1').ToString + ':\d+\s+\[hint\] redundant-cast'), C);
    FRec.Add(CCheckIds[11], Has(C, 'URc\.pas:' + LineOf(RcPas, '// C2').ToString + ':\d+\s+\[hint\] redundant-cast'), C);
    // ---- D try-except-swallowed
    PutFix(Fx, 'UTes', 'tes\UTes.pas');
    Prog(Fx, 'tes', 'Tes', ['UTes']);
    IndexProj(Fx, 'tes\Tes.dpr', 'out\tes.sqlite');
    var TesPas: string:= Fx.P('tes\UTes.pas');
    var D: string:= Run(Fx, ['lint', TesPas, '--db', Fx.P('out\tes.sqlite'), '--library-db', 'none', '--rule', 'try-except-swallowed']);
    var Ld: array[1..6] of Integer;
    for var K: Integer:= 1 to 6 do  // dl:ok magic-literal@fd34 -- REVIEWED 2026-12-12 FIX-INT1: the fixture's six planted // D1..D6 sites, the bound of Ld above
      Ld[K]:= LineOf(TesPas, '// D' + K.ToString + '\b');
    Inc(Ld[4]);
    Inc(Ld[5]);
    FRec.Add(CCheckIds[12], not Has(D, 'UTes\.pas:' + Ld[1].ToString + ':'), D);
    FRec.Add(CCheckIds[13], Has(D, 'UTes\.pas:' + Ld[2].ToString + ':\d+\s+\[warning\] try-except-swallowed'), D);
    FRec.Add(CCheckIds[14], Has(D, 'UTes\.pas:' + Ld[3].ToString + ':\d+\s+\[hint\] try-except-swallowed: .*best-effort cleanup'), D);
    FRec.Add(CCheckIds[15], Has(D, 'UTes\.pas:' + Ld[4].ToString + ':\d+\s+\[hint\] try-except-swallowed'), D);
    FRec.Add(CCheckIds[16], Has(D, 'UTes\.pas:' + Ld[5].ToString + ':\d+\s+\[warning\] try-except-swallowed'), D);
    FRec.Add(CCheckIds[17], Has(D, 'UTes\.pas:' + Ld[6].ToString + ':\d+\s+\[warning\] try-except-swallowed'), D);
    // ---- E hides-ancestor-virtual through the library
    Fx.Put('lib\LibComp.pas', 'unit LibComp;'#10#10'interface'#10#10'type'#10'  TLibComp = class'#10'  protected'#10'    procedure Loaded; virtual;'#10'  end;'#10#10'implementation'#10#10'procedure TLibComp.Loaded;'#10'begin'#10'end;'#10#10'end.'#10);
    Fx.Put('lib\LibPkg.dpr', 'program LibPkg;'#10#10'uses'#10'  LibComp in ''LibComp.pas'';'#10#10'begin'#10'end.'#10);
    PutFix(Fx, 'UHav', 'hav\UHav.pas');
    Prog(Fx, 'hav', 'Hav', ['UHav']);
    IndexProj(Fx, 'lib\LibPkg.dpr', 'out\lib.sqlite');
    IndexProj(Fx, 'hav\Hav.dpr', 'out\hav.sqlite');
    var HavPas: string:= Fx.P('hav\UHav.pas');
    var L1: string:= LineOf(HavPas, '// E1').ToString;
    var L2: string:= LineOf(HavPas, '// E2').ToString;
    var L4: string:= LineOf(HavPas, '// E4').ToString;
    var E: string:= Run(Fx, ['lint', HavPas, '--db', Fx.P('out\hav.sqlite'), '--library-db', Fx.P('out\lib.sqlite'), '--rule', 'hides-ancestor-virtual']);
    FRec.Add(CCheckIds[18], Has(E, 'UHav\.pas:' + L1 + ':\d+\s+\[warning\] hides-ancestor-virtual'), E);
    FRec.Add(CCheckIds[19], not Has(E, 'UHav\.pas:' + L2 + ':'), E);
    var E3: string:= Run(Fx, ['lint', HavPas, '--db', Fx.P('out\hav.sqlite'), '--library-db', 'none', '--rule', 'hides-ancestor-virtual']);
    FRec.Add(CCheckIds[20], not Has(E3, 'UHav\.pas:' + L1 + ':'), E3);
    FRec.Add(CCheckIds[21], Has(E3, 'UHav\.pas:' + L4 + ':\d+\s+\[warning\] hides-ancestor-virtual'), E3);
    var E5: string:= LintAllOut(Fx, ['lint-all', '--db', Fx.P('out\hav.sqlite'), '--library-db', Fx.P('out\lib.sqlite'), '--rule', 'hides-ancestor-virtual'], 'out\e5.txt');
    FRec.Add(CCheckIds[22], Has(E5, 'UHav\.pas:' + L1 + ':') and Has(E5, 'UHav\.pas:' + L4 + ':') and not Has(E5, 'UHav\.pas:' + L2 + ':'), E5);
    // ---- F unused-global, cross-project (NOISE-2)
    TDirectory.CreateDirectory(Fx.P('repo\.git'));
    Fx.Put('repo\app\UShared.pas', 'unit UShared;'#10#10'interface'#10#10'const'#10'  CToolOnly = 7; // F1'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('repo\app\UOwn.pas', 'unit UOwn;'#10#10'interface'#10#10'const'#10'  COwnUnused = 8; // F2'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('repo\app\App.dpr', 'program App;'#10#10'uses'#10'  UShared in ''UShared.pas'','#10'  UOwn in ''UOwn.pas'';'#10#10'begin'#10'end.'#10);
    Fx.Put('repo\tools\Tool.dpr', 'program Tool;'#10#10'uses'#10'  UShared in ''..\app\UShared.pas'';'#10#10'begin'#10'  Writeln(CToolOnly);'#10'end.'#10);
    Fx.Put('repo\lib2\Lib2.dpr', 'program Lib2;'#10#10'uses'#10'  UOwn in ''..\app\UOwn.pas'';'#10#10'begin'#10'end.'#10);
    Fx.Put('repo\lib2\_D-RAG\other.sqlite', 'x');
    Fx.Put('repo\_backup\Old.dpr', 'program Old;'#10#10'uses'#10'  UOwn in ''..\app\UOwn.pas'';'#10#10'begin'#10'end.'#10);
    TDirectory.CreateDirectory(Fx.P('repo\app\_D-RAG'));
    IndexProj(Fx, 'repo\app\App.dpr', 'repo\app\_D-RAG\App.sqlite');
    var Fa: string:= LintAllOut(Fx, ['lint-all', '--db', Fx.P('repo\app\_D-RAG\App.sqlite'), '--library-db', 'none', '--rule', 'unused-global'], 'out\f.txt');
    FRec.Add(CCheckIds[23], not Has(Fa, 'UShared\.pas:\d+:\d+\s+\[\w+\] unused-global'), Fa);
    FRec.Add(CCheckIds[24], Has(Fa, 'UOwn\.pas:\d+:\d+\s+\[\w+\] unused-global'), Fa);
    FRec.Add(CCheckIds[25], Has(Fa, 'UOwn\.pas:\d+:\d+\s+\[\w+\] unused-global'), Fa);
    FRec.Add(CCheckIds[26], Has(Fa, 'UOwn\.pas:\d+:\d+\s+\[\w+\] unused-global'), Fa);
    FRec.Add(CCheckIds[27], Has(Fa, 'cross-project: \d+ check\(s\) on units that 1 other project\(s\) with no index list .*Tool'), Fa);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV169MiscATest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169MiscATest.T1V169MiscACheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids in the order SetupFixture records them.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var S: string in CCheckIds do
    Result:= Result + [S];
end;

initialization
  TC4Registry.Add('T1V169MiscACheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV169MiscATest);

end.