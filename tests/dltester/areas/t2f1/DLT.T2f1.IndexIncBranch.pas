unit DLT.T2f1.IndexIncBranch;

/// <summary>A PROJECT DB indexes the {$I}/{$INCLUDE} files the build ACTUALLY includes, branch-aware under the build's define profile
/// (platform built-ins + .dproj DCC_Define), each parsed in its includer's define context: per-platform selection (Win32 gets A.INC,
/// Win64 gets C.INC, a UNIX define gets B.INC), an inactive include never indexed, defines propagating from an include and from the
/// host, nested includes, the project search path, a program-file include, a fragment parsed under the HOST's defines, .inc positions
/// being .inc lines, include-only edit / delete re-parsing the includer, a DCC_Define change flipping the fingerprint and picking up
/// Pro.inc, `--no-preprocess` keeping the old all-branch discovery, and the closure self-test per profile.</summary>
/// <remarks>Twin of tests\autotest\run_index_inc_branch.ps1 (29 checks -> 29 tests, same expectations; fixture tests\fixtures\inc_branch is
/// copied to a scratch folder). The runs happen once, in order, in the fixture set-up (the runner mutates the fixture). Category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_inc_branch.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexIncBranchTest = class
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
    procedure F1IncBranchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2f1.Common;

type
  /// <summary>The scratch copy of the fixture plus the per-run helpers of the runner.</summary>
  TIncFx = class
  strict private
    FFx: TC4Fx;
    FFixture: string;
    FProj: string;
  public
    constructor Create(pFx: TC4Fx);
    function Run(const pArgs: array of string): string;
    function Index(const pDb, pPlat: string; const pExtra: array of string): string;
    function Col0(const pDb, pQuery: string): TArray<string>;
    function IncLeaves(const pDb: string): TArray<string>;
    function Leaves(const pText: string): TArray<string>;
    procedure SetDefines(const pDefs: string);
    procedure WriteSrc(const pRel, pText: string);
    function Fp(const pDb: string): string;
    property Fixture: string read FFixture;
    property Proj: string read FProj;
  end;

constructor TIncFx.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  pFx.CopyFixture('tests\fixtures\inc_branch', 'inc_branch');
  FFixture:= pFx.P('inc_branch');
  FProj:= TPath.Combine(FFixture, 'app\IncBranch.dproj');
end;

function TIncFx.Run(const pArgs: array of string): string;
begin
  Result:= FFx.Run(pArgs).Out;
end;

function TIncFx.Index(const pDb, pPlat: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['index', '--project', FProj, '--db', pDb, '--platform', pPlat, '--library-db', 'none'];
  for var E: string in pExtra do
    Args:= Args + [E];
  Result:= Run(Args);
end;

function TIncFx.Col0(const pDb, pQuery: string): TArray<string>;
begin
  Result:= TT2f.Col0(FFx, pDb, pQuery);
end;

function TIncFx.IncLeaves(const pDb: string): TArray<string>;
begin
  Result:= nil;
  for var P: string in Col0(pDb, 'SELECT path FROM files WHERE path LIKE ''%.inc''') do
    Result:= Result + [ExtractFileName(P)];
end;

function TIncFx.Leaves(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Split([#10]) do
    Result:= Result + [ExtractFileName(L.Trim)];
end;

procedure TIncFx.SetDefines(const pDefs: string);
begin
  var T: string:= TFile.ReadAllText(FProj);
  var B: Integer:= T.IndexOf('<DCC_Define>BASEMARK');
  var E: Integer:= (if B >= 0 then T.IndexOf('</DCC_Define>', B) else -1);
  if (B >= 0) and (E > B) then
    T:= T.Substring(0, B) + '<DCC_Define>BASEMARK' + pDefs + ';$(DCC_Define)' + T.Substring(E);
  TFile.WriteAllText(FProj, T, TEncoding.ASCII);
end;

procedure TIncFx.WriteSrc(const pRel, pText: string);
begin
  TFile.WriteAllText(TPath.Combine(FFixture, pRel), pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

function TIncFx.Fp(const pDb: string): string;
begin
  Result:= string.Join('', Col0(pDb, 'SELECT value FROM schema_meta WHERE key = ''indexer_fingerprint'''));
end;

procedure TDLT2f1IndexIncBranchTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1incbranch');
  var X: TIncFx:= TIncFx.Create(Fx);
  try
    var L32: TArray<string>:= X.Leaves(X.Run(['selftest', 'closure', '--project', X.Proj, '--platform', 'win32']));
    FRec.Add('CL1', TT2f.Has(L32, 'A.INC'), string.Join(',', L32));
    FRec.Add('CL2', not (TT2f.Has(L32, 'C.INC') or TT2f.Has(L32, 'B.INC') or TT2f.Has(L32, 'Dead.inc') or TT2f.Has(L32, 'Pro.inc')), string.Join(',', L32));
    FRec.Add('CL3', TT2f.Has(L32, 'Inner.inc') and TT2f.Has(L32, 'DprInc.inc'), string.Join(',', L32));
    FRec.Add('CL4', TT2f.Has(L32, 'LocalFeat.inc'), string.Join(',', L32));
    var LRaw: TArray<string>:= X.Leaves(X.Run(['selftest', 'closure', '--project', X.Proj, '--platform', 'win32', '--no-preprocess']));
    FRec.Add('CL5', TT2f.Has(LRaw, 'A.INC') and TT2f.Has(LRaw, 'B.INC') and TT2f.Has(LRaw, 'C.INC') and TT2f.Has(LRaw, 'Dead.inc'), string.Join(',', LRaw));
    var Db32: string:= Fx.P('w32.sqlite');
    X.Index(Db32, 'win32', []);
    var Inc: TArray<string>:= X.IncLeaves(Db32);
    var IncS: string:= string.Join(',', Inc);
    FRec.Add('W1', TT2f.Has(Inc, 'A.INC'), IncS);
    FRec.Add('W2', not (TT2f.Has(Inc, 'C.INC') or TT2f.Has(Inc, 'B.INC')), IncS);
    var Tags: TArray<string>:= X.Col0(Db32, 'SELECT f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.name = ''PlatformTag''');
    FRec.Add('W3', (Length(Tags) = 1) and SameText(ExtractFileName(Tags[0]), 'A.INC'), Format('n=%d', [Length(Tags)]));
    FRec.Add('W4', not TT2f.Has(Inc, 'Dead.inc'), IncS);
    FRec.Add('W5', (not TT2f.Has(Inc, 'Pro.inc')) and TFile.Exists(TPath.Combine(X.Fixture, 'addon\Pro.inc')), IncS);
    FRec.Add('W6', TT2f.Has(Inc, 'Defs.inc') and TT2f.Has(Inc, 'LocalFeat.inc'), IncS);
    FRec.Add('W7', TT2f.Has(Inc, 'SpFound.inc'), IncS);
    FRec.Add('W8', TT2f.Has(Inc, 'Outer.inc') and TT2f.Has(Inc, 'Inner.inc'), IncS);
    FRec.Add('W9', TT2f.Has(Inc, 'DprInc.inc'), IncS);
    var InnerLine: TArray<string>:= X.Col0(Db32, 'SELECT s.start_line FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.name = ''InnerConst'' AND f.path LIKE ''%Inner.inc''');
    FRec.Add('W10', (Length(InnerLine) = 1) and (InnerLine[0] = '3'), 'got=' + string.Join(',', InnerLine));
    var FragRefs: TArray<string>:= X.Col0(Db32, 'SELECT r.name_text FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%Frag.inc''');
    FRec.Add('W11', TT2f.Has(FragRefs, 'HostFeatOnCall'), 'refs=' + string.Join(',', FragRefs));
    FRec.Add('W12', not TT2f.Has(FragRefs, 'HostFeatOffCall'), 'refs=' + string.Join(',', FragRefs));
    var OnLine: TArray<string>:= X.Col0(Db32, 'SELECT r.start_line FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%Frag.inc'' AND r.name_text = ''HostFeatOnCall''');
    FRec.Add('W13', (Length(OnLine) >= 1) and (OnLine[0] = '5'), 'got=' + string.Join(',', OnLine));
    var Db64: string:= Fx.P('w64.sqlite');
    X.Index(Db64, 'win64', []);
    var Inc64: TArray<string>:= X.IncLeaves(Db64);
    FRec.Add('X1', TT2f.Has(Inc64, 'C.INC') and not (TT2f.Has(Inc64, 'A.INC') or TT2f.Has(Inc64, 'B.INC')), 'rows=' + string.Join(',', Inc64));
    var Tags64: TArray<string>:= X.Col0(Db64, 'SELECT f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.name = ''PlatformTag''');
    FRec.Add('X2', (Length(Tags64) = 1) and SameText(ExtractFileName(Tags64[0]), 'C.INC'), Format('n=%d', [Length(Tags64)]));
    TT2f.Settle;
    var Noop: string:= X.Index(Db32, 'win32', []);
    FRec.Add('N1', C4Rx(Noop, 'Done\. Files: (\d+),.*skipped \1 up-to-date'), TT2f.Lines(Noop, '^Done'));
    X.WriteSrc('app\A.INC', '// Win32 build only.'#10'const'#10'  PlatformTag = ''A'';'#10'  OnlyInA = 1;'#10'  OnlyInA2 = 5;'#10);
    TT2f.Settle;
    var Ed: string:= X.Index(Db32, 'win32', []);
    FRec.Add('E1', C4Rx(Ed, 'UMain\.pas -> \d+ symbols'), Ed);
    FRec.Add('E2', Length(X.Col0(Db32, 'SELECT s.name FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.name = ''OnlyInA2'' AND f.path LIKE ''%A.INC''')) = 1, 'OnlyInA2 not indexed');
    TFile.Delete(TPath.Combine(X.Fixture, 'app\LocalFeat.inc'));
    TT2f.Settle;
    var Del: string:= X.Index(Db32, 'win32', []);
    FRec.Add('D1', C4Rx(Del, 'UMain\.pas -> \d+ symbols'), Del);
    FRec.Add('D2', not TT2f.Has(X.IncLeaves(Db32), 'LocalFeat.inc'), 'LocalFeat.inc row still there');
    var Fp0: string:= X.Fp(Db32);
    X.SetDefines(';PRO_FEATURES');
    X.Index(Db32, 'win32', []);
    var Fp1: string:= X.Fp(Db32);
    FRec.Add('P1', (Fp0 <> '') and (Fp0 <> Fp1), Fp0 + ' -> ' + Fp1);
    FRec.Add('P2', TT2f.Has(X.IncLeaves(Db32), 'Pro.inc'), 'Pro.inc not indexed');
    X.SetDefines(';UNIX');
    var DbU: string:= Fx.P('unix.sqlite');
    X.Index(DbU, 'win32', []);
    var IncU: TArray<string>:= X.IncLeaves(DbU);
    FRec.Add('U1', TT2f.Has(IncU, 'B.INC'), 'rows=' + string.Join(',', IncU));
    X.SetDefines('');
    var DbR: string:= Fx.P('raw.sqlite');
    X.Index(DbR, 'win32', ['--no-preprocess']);
    var IncR: TArray<string>:= X.IncLeaves(DbR);
    FRec.Add('R1', TT2f.Has(IncR, 'A.INC') and TT2f.Has(IncR, 'B.INC') and TT2f.Has(IncR, 'C.INC') and TT2f.Has(IncR, 'Dead.inc'), 'rows=' + string.Join(',', IncR));
  finally
    X.Free;
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexIncBranchTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexIncBranchTest.F1IncBranchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1IncBranchCheck', ['CL1', 'CL2', 'CL3', 'CL4', 'CL5', 'W1', 'W2', 'W3', 'W4', 'W5', 'W6', 'W7', 'W8', 'W9', 'W10', 'W11', 'W12', 'W13',
    'X1', 'X2', 'N1', 'E1', 'E2', 'D1', 'D2', 'P1', 'P2', 'U1', 'R1']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexIncBranchTest);

end.
