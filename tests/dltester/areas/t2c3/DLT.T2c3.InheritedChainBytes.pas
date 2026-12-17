unit DLT.T2c3.InheritedChainBytes;

/// <summary>`convert-apply` on an inheritance chain (root, mid, mid2, leaf) plus a frame and its
/// host: every unit converts to the same bytes whether the units come in one batch (root first or
/// reversed) or one process per unit (with or without a reindex between); a descendant that
/// redeclares the ancestor's field is retyped with the To unit in the interface uses; with the
/// ancestor unconverted the inherited blocks are skipped and left byte-unchanged.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_inherited_chain_bytes.ps1: V, 4 x (apply + 9 converted-bytes checks + compile + run),
/// RD x 6 + control, CN x 2, CR x 3 = 61 checks -> 61 tests (one parametrised test per check and chain order). The compile + run checks
/// (1.69.1) build the runner's probe with dcc64 through TT4eDcc and SKIP without RAD Studio.
/// Fixtures areas\t2c3\fixtures\inherited_chain_bytes. Category t2c3.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_inherited_chain_bytes.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@1755 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3InheritedChainBytesTest = class
  strict private
    FWork: string;
    FR: TCARuns;
    FDirs: TDictionary<string, string>;
    FErrors: TDictionary<string, string>;
    FProbe: TDictionary<string, string>;
    FBefore: string;
    function NewCase(const pName: string): string;
    procedure Apply(const pKey, pDir: string; const pUnits: array of string; const pExtra: array of string);
    function Txt(const pCase, pFile: string): string;
    function RunsOk(const pCase: string; out pWhy: string): Boolean;
    procedure Drop(const pCase, pFile, pFrom, pTo: string);
    procedure CompileRun(const pCase, pProbe: string);
    procedure AssertCompiled(const pTag, pCase: string);
    function ProbeOut(const pCase: string): string;
  public
    /// <summary>Stages every case folder, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>Batch root-first / reversed --apply exits 0.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    procedure BatchApplyExit0(const pTag, pCase: string);
    /// <summary>One process per unit: every run exits 0 (RS no reindex, RI with reindex).</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure PerUnitApplyExit0(const pTag, pCase: string);
    /// <summary>No From type, From property or old unit is left in any unit.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_NothingOldLeft(const pTag, pCase: string);
    /// <summary>Leaf: inherited Q1 retyped, keyword kept, override converted.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_LeafQ1Retyped(const pTag, pCase: string);
    /// <summary>Leaf: order-only [1] kept on the retype.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_LeafOrderKept(const pTag, pCase: string);
    /// <summary>Leaf: own instance is an object block.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_LeafOwnObject(const pTag, pCase: string);
    /// <summary>Leaf: a property the block does not stream stays inherited.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_LeafNoSizeWritten(const pTag, pCase: string);
    /// <summary>Host: inline frame child retyped, keyword kept.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_HostInlineRetyped(const pTag, pCase: string);
    /// <summary>Root: To unit in the INTERFACE uses, implementation uses untouched.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_RootUses(const pTag, pCase: string);
    /// <summary>Leaf: To unit in the INTERFACE uses, once.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_LeafUses(const pTag, pCase: string);
    /// <summary>Leaf: code sites rewritten.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_LeafCodeSites(const pTag, pCase: string);
    /// <summary>The converted chain compiles with dcc64.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_Compiles(const pTag, pCase: string);
    /// <summary>Run time: Delphi streams every written .dfm; the leaf overrides the root, the root's Size is inherited.</summary>
    /// <param name="pTag">Case tag.</param>
    /// <param name="pCase">Case key.</param>
    [Test]
    [TestCase('RF', 'RF,rf')]
    [TestCase('RV', 'RV,rv')]
    [TestCase('RS', 'RS,rs')]
    [TestCase('RI', 'RI,ri')]
    procedure Chain_Streams(const pTag, pCase: string);
    /// <summary>RD: redeclared field: --apply exits 0.</summary>
    [Test] procedure RD_ApplyExit0;
    /// <summary>RD: the root class's redeclared field is retyped.</summary>
    [Test] procedure RD_FieldRetyped;
    /// <summary>RD control: another class's same-named field is left alone.</summary>
    [Test] procedure RD_OtherClassUntouched;
    /// <summary>RD: the To unit is in the INTERFACE uses.</summary>
    [Test] procedure RD_InterfaceUses;
    /// <summary>RD: the .dfm block is retyped, keyword kept.</summary>
    [Test] procedure RD_DfmRetyped;
    /// <summary>RD: it compiles with dcc64 and streams: f1=44.</summary>
    [Test] procedure RD_CompilesAndStreams;
    /// <summary>RD control: a descendant with no redeclaration gets no field edit.</summary>
    [Test] procedure RD_PlainNoFieldEdit;
    /// <summary>CN control: ancestor unconverted: Q1 skipped, state unconverted.</summary>
    [Test] procedure CN_Q1Skipped;
    /// <summary>CN control: --apply keeps the inherited blocks byte-unchanged.</summary>
    [Test] procedure CN_ApplyUnchanged;
    /// <summary>CR control: root alone --apply exits 0.</summary>
    [Test] procedure CR_RootApplyExit0;
    /// <summary>CR control: the unconverted leaf compiles under the converted root.</summary>
    [Test] procedure CR_LeafCompiles;
    /// <summary>CR control: ... and dies at load: Delphi reads the From property on the converted component.</summary>
    [Test] procedure CR_LeafDiesAtLoad;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  SET_NAME = 'inherited_chain_bytes';
  CRLF = #13#10;
  NO_DCC = 'SKIP: RAD Studio is not installed, the converted chain cannot be compiled';

/// <summary>The runner's probe program: the converted names.</summary>
function ProbeNew: string;
begin
  Result:= string.Join(CRLF, ['program ChProbe;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  System.SysUtils, ChLeaf, ChHost;', '', 'var', '  L: TChLeaf;', '  H: TChHost;',
    'begin', '  try', '    L:= TChLeaf.Create(nil);', '    H:= TChHost.Create(nil);',
    '    Writeln(''leaf='', L.Q1.Statement, '' size='', L.Q1.Size, '' f1='', L.F1.DataLen, '' f2='', L.F2.DataLen, '' own='', L.Q2.Statement, '' mid='', L.Qm.Statement);',
    '    Writeln(''read='', L.Read);', '    Writeln(''hosted='', H.Fr.Qf.Statement);', '    Writeln(''PROBE_OK'');', '  except', '    on E: Exception do',
    '      Writeln(''PROBE_DIED '', E.ClassName, '': '', E.Message);', '  end;', 'end.', '']);
end;

/// <summary>The root-only control's probe: the root's instances by their new names, the unconverted leaf's own by the old ones.</summary>
function ProbeRootOnly: string;
begin
  Result:= ProbeNew.Replace('L.Q2.Statement', 'L.Q2.SqlText').Replace('L.Qm.Statement', 'L.Qm.SqlText').Replace('H.Fr.Qf.Statement', 'H.Fr.Qf.SqlText');
end;

/// <summary>The redeclared-field probe.</summary>
function ProbeShadow: string;
begin
  Result:= string.Join(CRLF, ['program ChProbe;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  System.SysUtils, ChShadow;', '', 'var', '  S: TChShadow;', 'begin', '  try',
    '    S:= TChShadow.Create(nil);', '    Writeln(''f1='', S.F1.DataLen);', '  except',
    '    on E: Exception do Writeln(''PROBE_DIED '', E.ClassName, '': '', E.Message);', '  end;', 'end.', '']);
end;

function UsesOf(const pPas, pSection: string): TArray<string>;begin
  Result:= nil;
  var I: Integer:= pPas.IndexOf(CRLF + pSection + CRLF);
  if I < 0 then
    Exit;
  var Rest: string:= pPas.Substring(I + Length(pSection) + 4);  // dl:ok magic-literal@60d8 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  if pSection = 'interface' then
  begin
    var E: Integer:= Rest.IndexOf(CRLF + 'implementation' + CRLF);
    if E >= 0 then
      Rest:= Rest.Substring(0, E);
  end;
  var M: TMatch:= TRegEx.Match(Rest, '^\s*uses\s+([^;]*);');
  if not M.Success then
    Exit;
  for var S: string in M.Groups[1].Value.Split([',']) do
    Result:= Result + [S.Trim];
end;

function InList(const pItems: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if S = pName then
      Exit(True);
end;

function NewFixtureNames: TArray<string>;
begin
  Result:= ['ChLibOld.pas', 'ChLibNew.pas', 'ChHelper.pas', 'ChRoot.pas', 'ChRoot.dfm', 'ChMid.pas', 'ChMid.dfm', 'ChMid2.pas', 'ChMid2.dfm',
    'ChLeaf.pas', 'ChLeaf.dfm', 'ChFrame.pas', 'ChFrame.dfm', 'ChHost.pas', 'ChHost.dfm', 'ChShadow.pas', 'ChShadow.dfm', 'chain.rules'];
end;

function TDLT2c3InheritedChainBytesTest.NewCase(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(Result);
  TCA.Put(Result, SET_NAME, NewFixtureNames);
  FR.Run('index.' + pName, ['index', Result, '--db', TPath.Combine(Result, 'fx.sqlite')], Result);
  FDirs.Add(pName, Result);
end;

procedure TDLT2c3InheritedChainBytesTest.Apply(const pKey, pDir: string; const pUnits: array of string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply'];
  for var U: string in pUnits do
    Args:= Args + ['--unit', TPath.Combine(pDir, U)];
  Args:= Args + ['--rules', TPath.Combine(pDir, 'chain.rules'), '--db', TPath.Combine(pDir, 'fx.sqlite')];
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, pDir);
end;

function TDLT2c3InheritedChainBytesTest.Txt(const pCase, pFile: string): string;
begin
  Result:= TCA.Text(TPath.Combine(FDirs[pCase], pFile));  // dl:ok dictionary-get-without-check@e8e7 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

function TDLT2c3InheritedChainBytesTest.RunsOk(const pCase: string; out pWhy: string): Boolean;
begin
  Result:= True;
  pWhy:= '';
  for var U: string in ['ChRoot.pas', 'ChMid.pas', 'ChMid2.pas', 'ChLeaf.pas', 'ChFrame.pas', 'ChHost.pas'] do
    if FR.Code(pCase + '.' + U) <> 0 then
    begin
      Result:= False;
      pWhy:= pWhy + U + ' exit ' + FR.Code(pCase + '.' + U).ToString + ': ' + FR.Out(pCase + '.' + U) + #10;
    end;
end;

procedure TDLT2c3InheritedChainBytesTest.Drop(const pCase, pFile, pFrom, pTo: string);
begin
  TFile.WriteAllText(TPath.Combine(FDirs[pCase], pFile), Txt(pCase, pFile).Replace(pFrom, pTo), TEncoding.ASCII);  // dl:ok dictionary-get-without-check@f505 -- REVIEWED 2026-12-16 TESTCONV6: key was recorded in SetupFixture; a missing key is a test bug and must raise
end;

procedure TDLT2c3InheritedChainBytesTest.CompileRun(const pCase, pProbe: string);
begin
  if not TT4eDcc.Available then
    Exit;
  var Dir: string:= FDirs[pCase];  // dl:ok dictionary-get-without-check@ac0b -- REVIEWED 2026-12-16 TESTCONV6: key was recorded in SetupFixture; a missing key is a test bug and must raise
  TFile.WriteAllText(TPath.Combine(Dir, 'ChProbe.dpr'), pProbe, TEncoding.ASCII);
  var B: TDLProcResult:= TT4eDcc.Dcc64(Dir, 'ChProbe.dpr', '-NSSystem;Vcl;Winapi;System.Win;Data');
  if not TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], 'Error|Fatal') then
  begin
    FErrors.Add(pCase, B.Both);
    Exit;
  end;
  FErrors.Add(pCase, '');
  FProbe.Add(pCase, TDLProcess.Run(TPath.Combine(Dir, 'bin\ChProbe.exe'), [], Dir).Both.Replace(CRLF, #10).Trim);
end;

procedure TDLT2c3InheritedChainBytesTest.AssertCompiled(const pTag, pCase: string);
begin
  if not TT4eDcc.Available then
    Assert.Pass(NO_DCC);
  var Errors: string;
  Assert.IsTrue(FErrors.TryGetValue(pCase, Errors), pCase + ' was never compiled');
  Assert.AreEqual('', Errors, pTag + ' compile');
end;

function TDLT2c3InheritedChainBytesTest.ProbeOut(const pCase: string): string;
begin
  if not TT4eDcc.Available then
    Assert.Pass(NO_DCC);
  if not FProbe.TryGetValue(pCase, Result) then
    Result:= '<the probe did not run>';
end;

procedure TDLT2c3InheritedChainBytesTest.SetupFixture;begin
  FWork:= TDLWorkDir.New('t2c3-chainbytes');
  FR:= TCARuns.Create;
  FDirs:= TDictionary<string, string>.Create;
  FErrors:= TDictionary<string, string>.Create;
  FProbe:= TDictionary<string, string>.Create;
  var Order: TArray<string>:= ['ChRoot.pas', 'ChMid.pas', 'ChMid2.pas', 'ChLeaf.pas', 'ChFrame.pas', 'ChHost.pas'];
  var Rev: TArray<string>:= ['ChHost.pas', 'ChFrame.pas', 'ChLeaf.pas', 'ChMid2.pas', 'ChMid.pas', 'ChRoot.pas'];
  var D: string:= NewCase('rf');
  Apply('rf', D, Order, ['--apply', '--no-backup']);
  D:= NewCase('rv');
  Apply('rv', D, Rev, ['--apply', '--no-backup']);
  D:= NewCase('rs');
  for var U: string in Order do
    Apply('rs.' + U, D, [U], ['--apply', '--no-backup']);
  D:= NewCase('ri');
  for var U: string in Order do
  begin
    Apply('ri.' + U, D, [U], ['--apply', '--no-backup']);
    FR.Run('reindex.' + U, ['index', D, '--db', TPath.Combine(D, 'fx.sqlite')], D);
  end;
  D:= NewCase('rd');
  Apply('rd', D, ['ChRoot.pas', 'ChShadow.pas'], ['--apply', '--no-backup']);
  D:= NewCase('rdplain');
  Apply('rdplain', D, ['ChRoot.pas', 'ChMid.pas'], ['--apply', '--no-backup']);
  D:= NewCase('cn');
  FBefore:= TCA.Text(TPath.Combine(D, 'ChLeaf.dfm'));
  Apply('cn.json', D, ['ChLeaf.pas'], ['--format', 'json']);
  Apply('cn', D, ['ChLeaf.pas'], ['--apply', '--no-backup']);
  D:= NewCase('cr');
  Apply('cr', D, ['ChRoot.pas'], ['--apply', '--no-backup']);
  for var C: string in ['rf', 'rv', 'rs', 'ri'] do
    CompileRun(C, ProbeNew);
  // the unrelated TChOther keeps the old type, so it goes for the compile (in a copy: the RD checks read the converted unit)
  D:= TPath.Combine(FWork, 'rdc');
  TDirectory.Copy(FDirs['rd'], D);  // dl:ok dictionary-get-without-check@3f5b -- REVIEWED 2026-12-16 TESTCONV6: key was recorded in SetupFixture; a missing key is a test bug and must raise
  FDirs.Add('rdc', D);
  Drop('rdc', 'ChShadow.pas', '  TChOther = class(TObject)' + CRLF + '    F1: TOldF;' + CRLF + '  end;' + CRLF, '');
  CompileRun('rdc', ProbeShadow);
  // the leaf's code is taken out of the way, so the failure is the LOAD, not the compile
  Drop('cr', 'ChLeaf.pas', '  Q1.SqlText:= Q1.SqlText + Stamp;' + CRLF, '');
  Drop('cr', 'ChLeaf.pas', 'Q1.SqlText + ''/'' + Q2.SqlText', 'Q2.SqlText + Stamp');
  CompileRun('cr', ProbeRootOnly);
end;

procedure TDLT2c3InheritedChainBytesTest.TearDownFixture;
begin
  FProbe.Free;
  FErrors.Free;
  FDirs.Free;
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3InheritedChainBytesTest.V_IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(TPath.Combine(FDirs['rf'], 'fx.sqlite')), 'fx.sqlite exists');  // dl:ok dictionary-get-without-check@420b -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

procedure TDLT2c3InheritedChainBytesTest.BatchApplyExit0(const pTag, pCase: string);
begin
  Assert.AreEqual(0, FR.Code(pCase), pTag + ' ' + FR.Out(pCase));
end;

procedure TDLT2c3InheritedChainBytesTest.PerUnitApplyExit0(const pTag, pCase: string);
begin
  var Why: string;
  Assert.IsTrue(RunsOk(pCase, Why), pTag + ' ' + Why);
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_NothingOldLeft(const pTag, pCase: string);
begin
  var Left: string:= '';
  for var U: string in ['ChRoot', 'ChMid', 'ChMid2', 'ChLeaf', 'ChFrame', 'ChHost'] do
    for var E: string in ['.pas', '.dfm'] do
      if TCA.Rx(Txt(pCase, U + E), 'TOld[QF]|ChLibOld|SqlText|FieldLen') then
        Left:= Left + U + E + ', ';
  Assert.AreEqual('', Left, pTag + ' left in');
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_LeafQ1Retyped(const pTag, pCase: string);
begin
  Assert.IsTrue(TCA.Rx(Txt(pCase, 'ChLeaf.dfm'), 'inherited Q1: TNewQ\r\n\s+Statement = ''leaf'''), pTag + ' ' + Txt(pCase, 'ChLeaf.dfm'));
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_LeafOrderKept(const pTag, pCase: string);
begin
  Assert.IsTrue(TCA.Rx(Txt(pCase, 'ChLeaf.dfm'), 'inherited F2: TNewF \[1\]\r\n\s+DataLen = 33'), pTag + ' ' + Txt(pCase, 'ChLeaf.dfm'));
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_LeafOwnObject(const pTag, pCase: string);
begin
  Assert.IsTrue(TCA.Rx(Txt(pCase, 'ChLeaf.dfm'), 'object Q2: TNewQ'), pTag + ' ' + Txt(pCase, 'ChLeaf.dfm'));
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_LeafNoSizeWritten(const pTag, pCase: string);
begin
  Assert.IsFalse(TCA.Rx(Txt(pCase, 'ChLeaf.dfm'), 'inherited Q1: TNewQ\r\n[^\r]*\r\n\s+Size'), pTag + ' ' + Txt(pCase, 'ChLeaf.dfm'));
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_HostInlineRetyped(const pTag, pCase: string);
begin
  var H: string:= Txt(pCase, 'ChHost.dfm');
  Assert.IsTrue(TCA.Rx(H, 'inline Fr: TChFrame') and TCA.Rx(H, 'inherited Qf: TNewQ\r\n\s+Statement = ''hosted'''), pTag + ' ' + H);
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_RootUses(const pTag, pCase: string);
begin
  var P: string:= Txt(pCase, 'ChRoot.pas');
  Assert.IsTrue(InList(UsesOf(P, 'interface'), 'ChLibNew') and (TCA.Join(UsesOf(P, 'implementation'), ',') = 'ChHelper'), pTag + ' ' + P);
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_LeafUses(const pTag, pCase: string);
begin
  var P: string:= Txt(pCase, 'ChLeaf.pas');
  Assert.IsTrue(InList(UsesOf(P, 'interface'), 'ChLibNew') and (TCA.RxCount(P, 'ChLibNew') = 1), pTag + ' ' + P);
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_LeafCodeSites(const pTag, pCase: string);
begin
  Assert.IsTrue(TCA.Rx(Txt(pCase, 'ChLeaf.pas'), 'Q1\.Statement:= Q1\.Statement \+ Stamp;'), pTag + ' ' + Txt(pCase, 'ChLeaf.pas'));
end;

procedure TDLT2c3InheritedChainBytesTest.RD_ApplyExit0;
begin
  Assert.AreEqual(0, FR.Code('rd'), FR.Out('rd'));
end;

procedure TDLT2c3InheritedChainBytesTest.RD_FieldRetyped;
begin
  Assert.IsTrue(TCA.Rx(Txt('rd', 'ChShadow.pas'), 'TChShadow = class\(TChRoot\)\r\n  published\r\n    F1: TNewF;'), Txt('rd', 'ChShadow.pas'));
end;

procedure TDLT2c3InheritedChainBytesTest.RD_OtherClassUntouched;
begin
  Assert.IsTrue(TCA.Rx(Txt('rd', 'ChShadow.pas'), 'TChOther = class\(TObject\)\r\n    F1: TOldF;'), Txt('rd', 'ChShadow.pas'));
end;

procedure TDLT2c3InheritedChainBytesTest.RD_InterfaceUses;
begin
  var P: string:= Txt('rd', 'ChShadow.pas');
  Assert.IsTrue(InList(UsesOf(P, 'interface'), 'ChLibNew') and (TCA.Join(UsesOf(P, 'implementation'), ',') = 'ChHelper'), P);
end;

procedure TDLT2c3InheritedChainBytesTest.RD_DfmRetyped;
begin
  Assert.IsTrue(TCA.Rx(Txt('rd', 'ChShadow.dfm'), 'inherited F1: TNewF\r\n\s+DataLen = 44'), Txt('rd', 'ChShadow.dfm'));
end;

procedure TDLT2c3InheritedChainBytesTest.RD_PlainNoFieldEdit;
begin
  Assert.IsTrue((FR.Code('rdplain') = 0) and not TCA.Rx(FR.Out('rdplain'), 'could not locate field') and
    not TCA.Rx(Txt('rdplain', 'ChMid.pas'), 'ChLibNew'), FR.Out('rdplain'));
end;

procedure TDLT2c3InheritedChainBytesTest.CN_Q1Skipped;
begin
  var Q: TJSONValue:= TCA.Find(FR.J('cn.json'), 'inherited', 'name', 'Q1');
  Assert.IsNotNull(Q, FR.Out('cn.json'));
  Assert.IsTrue((TCA.Str(Q, 'action') = 'skipped') and (TCA.Str(Q, 'ancestor_state') = 'unconverted'), FR.Out('cn.json'));
end;

procedure TDLT2c3InheritedChainBytesTest.CN_ApplyUnchanged;
begin
  var After: string:= Txt('cn', 'ChLeaf.dfm');
  Assert.IsTrue(After.Contains('inherited Q1: TOldQ' + CRLF + '    SqlText = ''leaf''' + CRLF + '  end' + CRLF + '  inherited F2: TOldF [1]'),
    'before:' + #10 + FBefore + #10 + 'after:' + #10 + After);
end;

procedure TDLT2c3InheritedChainBytesTest.CR_RootApplyExit0;
begin
  Assert.AreEqual(0, FR.Code('cr'), FR.Out('cr'));
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_Compiles(const pTag, pCase: string);
begin
  AssertCompiled(pTag, pCase);
end;

procedure TDLT2c3InheritedChainBytesTest.Chain_Streams(const pTag, pCase: string);
begin
  Assert.AreEqual('leaf=leaf size=7 f1=11 f2=33 own=own mid=leafmid'#10'read=leafh/own'#10'hosted=hosted'#10'PROBE_OK', ProbeOut(pCase), pTag);
end;

procedure TDLT2c3InheritedChainBytesTest.RD_CompilesAndStreams;
begin
  AssertCompiled('RD', 'rdc');
  Assert.AreEqual('f1=44', ProbeOut('rdc'));
end;

procedure TDLT2c3InheritedChainBytesTest.CR_LeafCompiles;
begin
  AssertCompiled('CR', 'cr');
end;

procedure TDLT2c3InheritedChainBytesTest.CR_LeafDiesAtLoad;
begin
  Assert.IsTrue(ProbeOut('cr').Contains('PROBE_DIED EReadError'), ProbeOut('cr'));
end;

initialization  TDUnitX.RegisterTestFixture(TDLT2c3InheritedChainBytesTest);

end.
