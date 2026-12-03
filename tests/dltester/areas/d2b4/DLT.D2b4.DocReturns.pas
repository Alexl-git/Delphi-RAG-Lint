unit DLT.D2b4.DocReturns;

/// <summary>document mines observed return values into the returns tag, honours docs.max_return_cases (local over global), stays idempotent (run_doc_returns.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_returns.ps1 (17 checks -> 17 tests). Scenario D copies the engine exe with its tree-sitter dlls beside a global drag-lint.json and runs that copy. Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Observed-returns mining and cap manifests (twin of run_doc_returns.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocReturnsTest = class
  strict private
    FA: TD4Fx;
    FB: TD4Fx;
    FC: TD4Fx;
    FD: TD4Fx;
    FTagsA: TArray<string>;
    FTagsB: TArray<string>;
    FTagsD: TArray<string>;
    FR2: string;
    FSame: Boolean;
    function Tags(const pText: string): TArray<string>;
    function First(const pTags: TArray<string>): string;
  public
    /// <summary>Runs scenarios A, B, C and D.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A: exactly one returns tag in the file.</summary>
    [Test] procedure AOneTag;
    /// <summary>A: Grab returns carries Observed:, no TODO.</summary>
    [Test] procedure AObserved;
    /// <summary>A: lists False.</summary>
    [Test] procedure AListsFalse;
    /// <summary>A: lists escaped rlines.</summary>
    [Test] procedure AEscaped;
    /// <summary>A: no raw unescaped angle brackets.</summary>
    [Test] procedure ANoRawAngles;
    /// <summary>B cap=1: exactly one returns tag.</summary>
    [Test] procedure BOneTag;
    /// <summary>B cap=1: Observed: present.</summary>
    [Test] procedure BObserved;
    /// <summary>B cap=1: keeps first case.</summary>
    [Test] procedure BKeepsFirst;
    /// <summary>B cap=1: drops second case.</summary>
    [Test] procedure BDropsSecond;
    /// <summary>B cap=1 returns DIFFERS from uncapped A.</summary>
    [Test] procedure BDiffersFromA;
    /// <summary>C run2: action=unchanged.</summary>
    [Test] procedure CRun2Unchanged;
    /// <summary>C run2: edits=0.</summary>
    [Test] procedure CRun2NoEdits;
    /// <summary>C apply is idempotent (byte-identical).</summary>
    [Test] procedure CIdempotent;
    /// <summary>D both-exist: exactly one returns tag.</summary>
    [Test] procedure DOneTag;
    /// <summary>D both-exist: local cap=1 keeps first case.</summary>
    [Test] procedure DKeepsFirst;
    /// <summary>D both-exist: local cap=1 drops second case.</summary>
    [Test] procedure DDropsSecond;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  RUN_TIMEOUT_MS = 120000;  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: process timeout in ms

function Fixture: TArray<string>;
begin
  Result:= ['unit uRet;', 'interface', 'function Grab(const AWidth: Integer): Boolean;', 'procedure DoNothing;',
    'implementation', 'function Grab(const AWidth: Integer): Boolean;', 'var rlines: Integer;', 'begin',
    '  Result := False;', '  rlines := AWidth;', '  Result := rlines <> 0;', 'end;', 'procedure DoNothing; begin end;',
    'end.'];
end;

function TDLD2b4DocReturnsTest.Tags(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, '<returns>.*?</returns>') do
    Result:= Result + [M.Value];
end;

function TDLD2b4DocReturnsTest.First(const pTags: TArray<string>): string;
begin
  Result:= (if Length(pTags) > 0 then pTags[0] else '');
end;

procedure TDLD2b4DocReturnsTest.SetupFixture;
begin
  var Ec: Integer;
  FA:= TD4.Stage('retA', 'uRet', Fixture, 'a');
  TD4.Doc(FA, ['--qname', 'uRet.Grab', '--apply', '--no-backup'], Ec);
  TD4.Reindex(FA);
  TD4.Doc(FA, ['--qname', 'uRet.DoNothing', '--apply', '--no-backup'], Ec);
  FTagsA:= Tags(TD1.Get(FA.Pas));

  FB:= TD4.NewFx('retB');
  FB.Dir:= FB.Work + '\b';
  TDirectory.CreateDirectory(FB.Dir);
  FB.Pas:= FB.Dir + '\uRet.pas';
  TD4.AddUnit(FB, 'uRet', Fixture);
  TD1.Put(FB.Dir + '\.drag-lint.json', '{ "docs": { "max_return_cases": 1 } }' + #10);
  TD4.Reindex(FB);
  TD4.Doc(FB, ['--qname', 'uRet.Grab', '--apply', '--no-backup'], Ec);
  FTagsB:= Tags(TD1.Get(FB.Pas));

  FC:= TD4.Stage('retC', 'uRet', Fixture, 'c');
  TD4.Doc(FC, ['--qname', 'uRet.Grab', '--apply', '--no-backup'], Ec);
  var Bytes1: string:= TD1.Md5(FC.Pas);
  TD4.Reindex(FC);
  FR2:= TD4.Doc(FC, ['--qname', 'uRet.Grab', '--apply', '--no-backup', '--json'], Ec);
  FSame:= Bytes1 = TD1.Md5(FC.Pas);

  FD:= TD4.NewFx('retD');
  var GlobalDir: string:= FD.Work + '\globaldir';
  FD.Dir:= GlobalDir + '\proj';
  TDirectory.CreateDirectory(FD.Dir);
  var Exe: string:= TDLPaths.EngineExe;
  var ExeDir: string:= TPath.GetDirectoryName(Exe);
  for var Dll: string in ['tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll'] do
    if TFile.Exists(TPath.Combine(ExeDir, Dll)) then
      TFile.Copy(TPath.Combine(ExeDir, Dll), TPath.Combine(GlobalDir, Dll), True);
  var ExeCopy: string:= GlobalDir + '\drag-lint.exe';
  TFile.Copy(Exe, ExeCopy, True);
  TD1.Put(GlobalDir + '\drag-lint.json', '{ "docs": { "max_return_cases": 20 } }' + #10);
  TD1.Put(FD.Dir + '\.drag-lint.json', '{ "docs": { "max_return_cases": 1 } }' + #10);
  FD.Pas:= FD.Dir + '\uRet.pas';
  FD.Db:= FD.Dir + '\d.sqlite';
  TD4.AddUnit(FD, 'uRet', Fixture);
  TDLProcess.Run(ExeCopy, ['index', FD.Dir, '--db', FD.Db], FD.Dir, RUN_TIMEOUT_MS);
  TDLProcess.Run(ExeCopy, ['document', '--qname', 'uRet.Grab', '--db', FD.Db, '--apply', '--no-backup'], FD.Dir, RUN_TIMEOUT_MS);
  FTagsD:= Tags(TD1.Get(FD.Pas));
end;

procedure TDLD2b4DocReturnsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FA.Work);
  TDLWorkDir.Drop(FB.Work);
  TDLWorkDir.Drop(FC.Work);
  TDLWorkDir.Drop(FD.Work);
end;

procedure TDLD2b4DocReturnsTest.AOneTag;
begin
  Assert.AreEqual(1, Integer(Length(FTagsA)), 'returns tag count');
end;

procedure TDLD2b4DocReturnsTest.AObserved;
begin
  Assert.IsTrue(TD1.M(First(FTagsA), '^<returns><!-- drag-lint:auto -->(?:[^<]*-- )?Observed:'), First(FTagsA));
end;

procedure TDLD2b4DocReturnsTest.AListsFalse;
begin
  Assert.IsTrue(TD1.M(First(FTagsA), 'Observed: False'), First(FTagsA));
end;

procedure TDLD2b4DocReturnsTest.AEscaped;
begin
  Assert.IsTrue(TD1.M(First(FTagsA), 'rlines &lt;&gt; 0'), First(FTagsA));
end;

procedure TDLD2b4DocReturnsTest.ANoRawAngles;
begin
  Assert.IsFalse(TD1.M(First(FTagsA), 'rlines <> 0'), First(FTagsA));
end;

procedure TDLD2b4DocReturnsTest.BOneTag;
begin
  Assert.AreEqual(1, Integer(Length(FTagsB)), 'returns tag count');
end;

procedure TDLD2b4DocReturnsTest.BObserved;
begin
  Assert.IsTrue(TD1.M(First(FTagsB), 'Observed:'), First(FTagsB));
end;

procedure TDLD2b4DocReturnsTest.BKeepsFirst;
begin
  Assert.IsTrue(TD1.M(First(FTagsB), 'Observed: False'), First(FTagsB));
end;

procedure TDLD2b4DocReturnsTest.BDropsSecond;
begin
  Assert.IsFalse(TD1.M(First(FTagsB), 'rlines'), First(FTagsB));
end;

procedure TDLD2b4DocReturnsTest.BDiffersFromA;
begin
  Assert.AreNotEqual(First(FTagsA), First(FTagsB), 'cap=1 tag equals the uncapped one');
end;

procedure TDLD2b4DocReturnsTest.CRun2Unchanged;
begin
  Assert.AreEqual('unchanged', TD1.JField(FR2, 'action'), FR2);
end;

procedure TDLD2b4DocReturnsTest.CRun2NoEdits;
begin
  Assert.AreEqual('0', TD1.JField(FR2, 'edits'), FR2);
end;

procedure TDLD2b4DocReturnsTest.CIdempotent;
begin
  Assert.IsTrue(FSame, 'bytes differ after run 2');
end;

procedure TDLD2b4DocReturnsTest.DOneTag;
begin
  Assert.AreEqual(1, Integer(Length(FTagsD)), 'returns tag count');
end;

procedure TDLD2b4DocReturnsTest.DKeepsFirst;
begin
  Assert.IsTrue(TD1.M(First(FTagsD), 'Observed: False'), First(FTagsD));
end;

procedure TDLD2b4DocReturnsTest.DDropsSecond;
begin
  Assert.IsTrue((Length(FTagsD) > 0) and not TD1.M(First(FTagsD), 'rlines'), First(FTagsD));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocReturnsTest);

end.
