unit DLT.T2c4.TargetFreshness;

/// <summary>`convert-apply` target freshness guard: a unit whose .dfm or .pas was edited after indexing is reported stale
/// (dry run warns, `--apply` is refused with files byte-identical); an unedited unit is fresh and converts; an edited TYPE
/// unit still fails the freshness check without naming the form.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_target_freshness.ps1 (12 checks -> 12 tests, same expectations; each
/// fixture gets its own folder and --db under one scratch folder). The runs happen once, in order, in the fixture set-up.
/// Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_target_freshness.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4TargetFreshnessTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    function NewFixture(const pSub: string): string;
    function Run(const pDir: string; const pExtra: array of string): TC4Res;
    function Hashes(const pDir: string): string;
    procedure Edit(const pPath, pOld, pNew: string);
    procedure CheckStaleTarget(const pTag, pDir, pStale: string);
  public
    /// <summary>Builds every fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TargetFreshnessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2a1;

const
  LIB_SRC = 'unit LibAB;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TSrcA = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10#10'  TDstB = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  FRM_PAS = 'unit Frm;'#10#10'interface'#10#10'uses'#10'  Classes, Forms, LibAB;'#10#10'type'#10'  TFrm = class(TForm)'#10'    btn1: TSrcA;'#10'  end;'#10#10 +
    'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
  FRM_DFM = 'object Frm: TFrm'#10'  object btn1: TSrcA'#10'    Caption = ''Hi'''#10'  end'#10'end'#10;
  RULES = '#convert LibAB.TSrcA -> LibAB.TDstB, LibAB'#10'#link Caption <- Caption'#10;
  EDITED = 'implementation'#13#10#13#10'// edited after indexing'#13#10;

function TDLT2c4TargetFreshnessTest.NewFixture(const pSub: string): string;  // dl:ok duplicate-code@bd06 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  Result:= FFx.P(pSub);
  FFx.Put(pSub + '\LibAB.pas', LIB_SRC);
  FFx.Put(pSub + '\Frm.pas', FRM_PAS);
  FFx.Put(pSub + '\Frm.dfm', FRM_DFM);
  FFx.Put(pSub + '\b.rules', RULES);
  var R: TC4Res:= FFx.Index(Result, TPath.Combine(Result, 'fx.sqlite'));
  FRec.Add('V' + pSub, (R.Code = 0) and TFile.Exists(TPath.Combine(Result, 'fx.sqlite')), R.Out);
end;

function TDLT2c4TargetFreshnessTest.Run(const pDir: string; const pExtra: array of string): TC4Res;
begin
  Result:= FFx.Apply(TPath.Combine(pDir, 'Frm.pas'), TPath.Combine(pDir, 'b.rules'), pExtra, TPath.Combine(pDir, 'fx.sqlite'));
end;

function TDLT2c4TargetFreshnessTest.Hashes(const pDir: string): string;
begin
  Result:= TT2a1.HashOf(TPath.Combine(pDir, 'Frm.pas')) + TT2a1.HashOf(TPath.Combine(pDir, 'Frm.dfm'));
end;

procedure TDLT2c4TargetFreshnessTest.Edit(const pPath, pOld, pNew: string);
begin
  var T: string:= TFile.ReadAllText(pPath);
  FRec.Add('Edit ' + TPath.GetFileName(pPath) + ' anchor', T.Contains(pOld), pOld);
  TFile.WriteAllText(pPath, T.Replace(pOld, pNew), TEncoding.ASCII);
end;

procedure TDLT2c4TargetFreshnessTest.CheckStaleTarget(const pTag, pDir, pStale: string);
begin
  var Pat: string:= 'index is stale for ' + TRegEx.Escape(pStale) + '\b.* -- reindex';
  var R: TC4Res:= Run(pDir, ['--format', 'json']);
  var Hit: Integer:= 0;
  for var S: string in C4Strs(R.J, 'freshness.reasons') do
    if C4Rx(S, Pat) then
      Inc(Hit);
  FRec.Add(pTag + '1', (R.J <> nil) and (TT2a1.PathStr(R.J, 'freshness.fresh') = 'false') and (Hit = 1) and (TT2a1.PathStr(R.J, 'refused') = 'false'), R.Out);
  R:= Run(pDir, []);
  FRec.Add(pTag + '2', C4Rx(R.Out, '(?m)^WARNING: freshness guard failed') and C4Rx(R.Out, Pat), R.Out);
  var H: string:= Hashes(pDir);
  R:= Run(pDir, ['--apply', '--no-backup', '--format', 'json']);
  FRec.Add(pTag + '3', (R.Code = 1) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'false') and (TT2a1.PathStr(R.J, 'refused') = 'true') and
    C4Rx(TT2a1.PathStr(R.J, 'reason'), Pat), R.Out);
  R:= Run(pDir, ['--apply', '--no-backup']);
  var Ref: Integer:= 0;
  for var L: string in R.Out.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, '^REFUSED: .*' + Pat) then
      Inc(Ref);
  FRec.Add(pTag + '4', (R.Code = 1) and (Ref = 1), R.Out);
  FRec.Add(pTag + '5', Hashes(pDir) = H);
end;

procedure TDLT2c4TargetFreshnessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2c4targetfresh');
  // ---- D: the unit's .dfm edited in place (same line count)
  var D: string:= NewFixture('d');
  Edit(TPath.Combine(D, 'Frm.dfm'), 'Caption = ''Hi''', 'Caption = ''Ho''');
  CheckStaleTarget('D', D, TPath.Combine(D, 'Frm.dfm'));
  // ---- P: the unit's .pas edited
  D:= NewFixture('p');
  Edit(TPath.Combine(D, 'Frm.pas'), 'implementation'#13#10, EDITED);
  CheckStaleTarget('P', D, TPath.Combine(D, 'Frm.pas'));
  // ---- F: positive control -- unedited unit is fresh and converts
  D:= NewFixture('f');
  var R: TC4Res:= Run(D, ['--format', 'json']);
  FRec.Add('F1', (R.J <> nil) and (TT2a1.PathStr(R.J, 'freshness.fresh') = 'true') and (C4Len(R.J, 'freshness.reasons') = 0), R.Out);
  R:= Run(D, ['--apply', '--no-backup', '--format', 'json']);
  FRec.Add('F2', (R.Code = 0) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'true') and (TT2a1.PathStr(R.J, 'refused') = 'false') and (C4Len(R.J, 'converted') = 1), R.Out);
  FRec.Add('F3', C4Rx(TFile.ReadAllText(TPath.Combine(D, 'Frm.dfm')), 'TDstB'));
  // ---- T: positive control -- the type check still catches an edited type unit
  D:= NewFixture('t');
  Edit(TPath.Combine(D, 'LibAB.pas'), 'implementation'#13#10, EDITED);
  R:= Run(D, ['--format', 'json']);
  var NLib, NFrm: Integer;
  NLib:= 0;
  NFrm:= 0;
  for var S: string in C4Strs(R.J, 'freshness.reasons') do
  begin
    if C4Rx(S, 'LibAB\.pas') then
      Inc(NLib);
    if C4Rx(S, 'Frm\.(pas|dfm)') then
      Inc(NFrm);
  end;
  FRec.Add('T1', (R.J <> nil) and (TT2a1.PathStr(R.J, 'freshness.fresh') = 'false') and (NLib >= 1) and (NFrm = 0), R.Out);
  var H: string:= Hashes(D);
  R:= Run(D, ['--apply', '--no-backup', '--format', 'json']);
  FRec.Add('T2', (R.Code = 1) and (R.J <> nil) and C4Rx(TT2a1.PathStr(R.J, 'error'), 'freshness guard failed') and (Hashes(D) = H), R.Out);
end;

procedure TDLT2c4TargetFreshnessTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLT2c4TargetFreshnessTest.TargetFreshnessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TargetFreshnessCheck', ['Vd', 'D1', 'D2', 'D3', 'D4', 'D5', 'Vp', 'P1', 'P2', 'P3', 'P4', 'P5', 'Vf', 'F1', 'F2', 'F3', 'Vt', 'T1', 'T2']);
  TDUnitX.RegisterTestFixture(TDLT2c4TargetFreshnessTest);

end.