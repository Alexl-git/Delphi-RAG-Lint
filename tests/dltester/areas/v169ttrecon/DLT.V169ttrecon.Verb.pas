unit DLT.V169ttrecon.Verb;

/// <summary>1.69 TT-RECON-ENG: `repo reconcile` end to end on tests\fixtures\v169\tt-recon (3 forms, 2 grid views over
/// table T, fields A..J; spec SPEC-TT-RECON section 7 rule table R1-R14, contract
/// lanes\v169\TT-RECON-ENG\CONTRACT.md).</summary>
/// <remarks>The fixture repository repo4.txt (schema 4) is restored and migrated to schema 11 once; every writing test
/// works on its own copy. Engine calls go through TDLEngine.Run (inproc, or exe with DLTESTER_ENGINE_MODE=exe).
/// Positive controls: P1 (a fixture with no disagreement reports 0 conflict / 0 tie), R13b (the re-run after apply
/// is agree, so the stale-plan refusal is not a refusal of everything). Category v169ttrecon.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>The reconcile verb on the fixture forms.</summary>
  [TestFixture]
  [Category('v169ttrecon')]
  TDLV169TtReconVerbTest = class
  strict private
    FDir: string;
    FRepo: string;   // the migrated schema-10 repository (read-only for the report tests)
    FRepo4: string;  // the schema-4 restore (never migrated)
    FDfms: string;
    FReport: TJSONObject;
    function Run(const pArgs: array of string): TDLRunResult;
    function CopyRepo(const pName: string): string;
    class function RowOf(pReport: TJSONObject; const pKey: string): TJSONObject; static;
    function Status(pReport: TJSONObject; const pKey: string): string;
    function Preselect(pReport: TJSONObject; const pKey: string): string;
    function ReportJson(const pRepo: string; const pMore: array of string): TJSONObject;
  public
    /// <summary>Copies the fixture, restores and migrates the repository, runs the --json --include-agree report.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the report, drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1: migrate 4 -> 11 creates DL_FIELD_PROVENANCE (repo info lists it) and the report says schema 11.</summary>
    [Test] procedure S1_Schema10;
    /// <summary>R1 A: Alpha x2, Alfa x1 -> conflict, preselect Alpha.</summary>
    [Test] procedure R1_Majority;
    /// <summary>R2 B: Beta / Bee -> tie, no preselect.</summary>
    [Test] procedure R2_Tie;
    /// <summary>R3 + R10 C: C x3 (field name), grid Caption Cee x1 -> conflict, preselect Cee from a grid source.</summary>
    [Test] procedure R3_R10_FieldNameLastGridVotes;
    /// <summary>R4 D (repository empty) -> fill D; I (repository Eye, forms say I) -> drift, no preselect.</summary>
    [Test] procedure R4_FieldNameCaption;
    /// <summary>R5 E: Precision 2 in one of three forms -> fill, silent 2.</summary>
    [Test] procedure R5_Silent;
    /// <summary>R5 --absent-votes: the class default wins the Precision row.</summary>
    [Test] procedure R5b_AbsentVotes;
    /// <summary>R6 F: ReadOnly / Required -> two fill rows.</summary>
    [Test] procedure R6_TwoFills;
    /// <summary>R7 G: Tag 1 / Tag 2 -> formLocal, no preselect, not pickable.</summary>
    [Test] procedure R7_FormLocal;
    /// <summary>R8 H: the two OnGetText handlers normalise to one body -> identical.</summary>
    [Test] procedure R8_IdenticalBodies;
    /// <summary>R9 J: OnGetText bodies differ -> tie, a line diff on the second alternative.</summary>
    [Test] procedure R9_BodyDiff;
    /// <summary>R10 A: the grid column without Caption is no vote (A keeps 3 dataset sources, no grid source).</summary>
    [Test] procedure R10_EmptyCaptionNoVote;
    /// <summary>R11: grid Width / Visible are not listed (no row of A but DISPLAY_LABEL).</summary>
    [Test] procedure R11_GridLocalNotListed;
    /// <summary>R12 H: Size 20 against STRING_SIZE 30 -> schemaDrift; J (30 = 30) agree.</summary>
    [Test] procedure R12_SchemaDrift;
    /// <summary>R13: --apply --select writes the winners, provenance rows and a backup; the re-run is agree; the old
    /// picks file is then stale (exit 2).</summary>
    [Test] procedure R13_ApplyProvenanceStale;
    /// <summary>R13 refusals (exit 2, nothing written): a form-local row, an unknown id, a row the report lacks.</summary>
    [Test] procedure R13b_BadPicks;
    /// <summary>R13c: repo check warns provenance-orphan for a provenance row whose field row is gone (a restore without
    /// T.A), and is silent on the intact repository (positive control).</summary>
    [Test] procedure R13c_CheckProvenanceOrphan;
    /// <summary>R14: read-dfm after reconcile keeps the DFM value that differs from a winner unchecked, with the reason.</summary>
    [Test] procedure R14_ReadDfmRespectsProvenance;
    /// <summary>P1: one form alone has no disagreement: 0 conflict, 0 tie.</summary>
    [Test] procedure P1_NoDisagreement;
    /// <summary>U1: usage exits -- no forms 2, --apply without --select 2, --apply on a schema-4 repository 1.</summary>
    [Test] procedure U1_UsageExits;
    /// <summary>T1: text mode ends with the `# plan <hash>` line of the JSON report.</summary>
    [Test] procedure T1_TextPlanLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v169\tt-recon';
  KEY_A = 'T|A|DISPLAY_LABEL';
  KEY_B = 'T|B|DISPLAY_LABEL';
  KEY_C = 'T|C|DISPLAY_LABEL';
  KEY_D = 'T|D|DISPLAY_LABEL';
  KEY_E = 'T|E|FIELD_PROPS:Precision';
  KEY_G = 'T|G|FIELD_PROPS:Tag';
  KEY_H = 'T|H|ONGETTEXT_BODY';
  KEY_HS = 'T|H|STRING_SIZE';
  KEY_I = 'T|I|DISPLAY_LABEL';
  KEY_J = 'T|J|ONGETTEXT_BODY';

function TDLV169TtReconVerbTest.Run(const pArgs: array of string): TDLRunResult;
begin
  Result := TDLEngine.Run(pArgs, FDir);
end;

function TDLV169TtReconVerbTest.CopyRepo(const pName: string): string;
begin
  Result := TPath.Combine(FDir, pName + '.dlrepo');
  TFile.Copy(FRepo, Result, True);
end;

function TDLV169TtReconVerbTest.ReportJson(const pRepo: string; const pMore: array of string): TJSONObject;
var
  VArgs: TArray<string>;
  VOne: string;
  VR: TDLRunResult;
begin
  VArgs := ['repo', 'reconcile', '--repo', pRepo, '--dfm', FDfms, '--json'];
  for VOne in pMore do
    VArgs := VArgs + [VOne];
  VR := Run(VArgs);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'reconcile --json: ' + VR.StdErr);
  Result := TJSONObject.ParseJSONValue(VR.StdOut) as TJSONObject;
  Assert.IsNotNull(Result, 'reconcile --json printed no JSON: ' + VR.StdOut);
end;

procedure TDLV169TtReconVerbTest.SetupFixture;
var
  VFx: string;
  VR: TDLRunResult;
begin
  FDir := TDLWorkDir.New('v169ttrecon');
  VFx := TPath.Combine(FDir, 'fx');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), VFx);
  FDfms := TPath.Combine(VFx, 'uRc1.dfm') + ';' + TPath.Combine(VFx, 'uRc2.dfm') + ';' + TPath.Combine(VFx, 'uRc3.dfm');
  FRepo4 := TPath.Combine(FDir, 'r4.dlrepo');
  VR := Run(['repo', 'restore', '--repo', FRepo4, '--in', TPath.Combine(VFx, 'repo4.txt')]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'restore: ' + VR.StdErr);
  FRepo := TPath.Combine(FDir, 'r.dlrepo');
  TFile.Copy(FRepo4, FRepo, True);
  VR := Run(['repo', 'migrate', '--repo', FRepo, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'migrate: ' + VR.StdErr);
  FReport := ReportJson(FRepo, ['--include-agree']);
end;

procedure TDLV169TtReconVerbTest.TearDownFixture;
begin
  FreeAndNil(FReport);
  TDLWorkDir.Drop(FDir);
end;

class function TDLV169TtReconVerbTest.RowOf(pReport: TJSONObject; const pKey: string): TJSONObject;
var
  VField, VRow: TJSONValue;
begin
  for VField in pReport.GetValue<TJSONArray>('fields') do
    for VRow in (VField as TJSONObject).GetValue<TJSONArray>('rows') do
      if SameText((VRow as TJSONObject).GetValue<string>('key'), pKey) then
        Exit(VRow as TJSONObject);
  Result := nil;
end;

function TDLV169TtReconVerbTest.Status(pReport: TJSONObject; const pKey: string): string;
var
  VRow: TJSONObject;
begin
  VRow := RowOf(pReport, pKey);
  Result := if VRow = nil then '<no row>' else VRow.GetValue<string>('status');
end;

function TDLV169TtReconVerbTest.Preselect(pReport: TJSONObject; const pKey: string): string;
var
  VRow: TJSONObject;
begin
  VRow := RowOf(pReport, pKey);
  if (VRow = nil) or (VRow.GetValue('preselect') is TJSONNull) then
    Exit('<none>');
  Result := VRow.GetValue<string>('preselect');
end;

procedure TDLV169TtReconVerbTest.S1_Schema10;
var
  VR: TDLRunResult;
begin
  Assert.AreEqual<Integer>(11, FReport.GetValue<Integer>('repositorySchema'));  // dl:ok magic-literal@b111 -- REVIEWED 2026-12-16 v169 INT-ROLL8: the repository schema version this check is about
  Assert.AreEqual('reconcile/1', FReport.GetValue<string>('schema'));
  VR := Run(['repo', 'info', '--repo', FRepo]);
  Assert.Contains(VR.StdOut, 'DL_FIELD_PROVENANCE: 0 rows', VR.StdOut);
end;

procedure TDLV169TtReconVerbTest.R1_Majority;
begin
  Assert.AreEqual('conflict', Status(FReport, KEY_A));
  Assert.AreEqual('Alpha', Preselect(FReport, KEY_A));
  Assert.AreEqual('majority 2 of 3', RowOf(FReport, KEY_A).GetValue<string>('why'));
end;

procedure TDLV169TtReconVerbTest.R2_Tie;
begin
  Assert.AreEqual('tie', Status(FReport, KEY_B));
  Assert.AreEqual('<none>', Preselect(FReport, KEY_B));
end;

procedure TDLV169TtReconVerbTest.R3_R10_FieldNameLastGridVotes;
var
  VAlt: TJSONObject;
begin
  Assert.AreEqual('conflict', Status(FReport, KEY_C));
  Assert.AreEqual('Cee', Preselect(FReport, KEY_C));
  VAlt := RowOf(FReport, KEY_C).GetValue<TJSONArray>('alternatives').Items[1] as TJSONObject;
  Assert.AreEqual('Cee', VAlt.GetValue<string>('value'));
  Assert.AreEqual<Integer>(1, VAlt.GetValue<Integer>('gridVotes'), 'the grid Caption is the vote');
  Assert.AreEqual('cxGrid1DBTableView1C', (VAlt.GetValue<TJSONArray>('sources').Items[0] as TJSONObject)
    .GetValue<string>('column'));
end;

procedure TDLV169TtReconVerbTest.R4_FieldNameCaption;
begin
  Assert.AreEqual('fill', Status(FReport, KEY_D));
  Assert.AreEqual('D', Preselect(FReport, KEY_D));
  Assert.AreEqual('drift', Status(FReport, KEY_I));
  Assert.AreEqual('<none>', Preselect(FReport, KEY_I), 'the field name never overwrites the caption Eye');
end;

procedure TDLV169TtReconVerbTest.R5_Silent;
begin
  Assert.AreEqual('fill', Status(FReport, KEY_E));
  Assert.AreEqual<Integer>(2, RowOf(FReport, KEY_E).GetValue<Integer>('silent'));
end;

procedure TDLV169TtReconVerbTest.R5b_AbsentVotes;
var
  VReport: TJSONObject;
  VFirst: TJSONObject;
begin
  VReport := ReportJson(FRepo, ['--absent-votes', '--property', 'Precision']);
  try
    Assert.AreEqual('conflict', Status(VReport, KEY_E));
    VFirst := RowOf(VReport, KEY_E).GetValue<TJSONArray>('alternatives').Items[0] as TJSONObject;
    Assert.IsTrue(VFirst.GetValue<Boolean>('isDefault'));
    Assert.AreEqual<Integer>(1, RowOf(VReport, KEY_E).GetValue<Integer>('preselectId'));
    Assert.AreEqual<Integer>(1, VReport.GetValue<TJSONObject>('totals').GetValue<Integer>('rows'), '--property lists one row');
  finally
    VReport.Free;
  end;
end;

procedure TDLV169TtReconVerbTest.R6_TwoFills;
begin
  Assert.AreEqual('fill', Status(FReport, 'T|F|FIELD_PROPS:ReadOnly'));
  Assert.AreEqual('fill', Status(FReport, 'T|F|FIELD_PROPS:Required'));
end;

procedure TDLV169TtReconVerbTest.R7_FormLocal;
begin
  Assert.AreEqual('formLocal', Status(FReport, KEY_G));
  Assert.AreEqual('<none>', Preselect(FReport, KEY_G));
  Assert.IsFalse(RowOf(FReport, KEY_G).GetValue<Boolean>('pickable'));
end;

procedure TDLV169TtReconVerbTest.R8_IdenticalBodies;
begin
  Assert.IsTrue(RowOf(FReport, KEY_H).GetValue<Boolean>('identical'));
  Assert.AreEqual<Integer>(1, RowOf(FReport, KEY_H).GetValue<TJSONArray>('alternatives').Count);
  Assert.AreEqual('Text := {{H}}.AsString + ''!'';', Preselect(FReport, KEY_H));
end;

procedure TDLV169TtReconVerbTest.R9_BodyDiff;
var
  VAlts: TJSONArray;
begin
  Assert.AreEqual('tie', Status(FReport, KEY_J));
  Assert.IsFalse(RowOf(FReport, KEY_J).GetValue<Boolean>('identical'));
  VAlts := RowOf(FReport, KEY_J).GetValue<TJSONArray>('alternatives');
  Assert.IsTrue((VAlts.Items[0] as TJSONObject).GetValue('diff') is TJSONNull, 'the reference has no diff');
  Assert.AreEqual('- Text := ''J'' + {{J}}.AsString;'#10'+ Text := {{J}}.AsString;',
    (VAlts.Items[1] as TJSONObject).GetValue<string>('diff'));
end;

procedure TDLV169TtReconVerbTest.R10_EmptyCaptionNoVote;
var
  VAlt: TJSONValue;
  VVotes: Integer;
begin
  VVotes := 0;
  for VAlt in RowOf(FReport, KEY_A).GetValue<TJSONArray>('alternatives') do
  begin
    Assert.AreEqual<Integer>(0, (VAlt as TJSONObject).GetValue<Integer>('gridVotes'), 'cxGrid1DBTableView1A states no Caption');
    Inc(VVotes, (VAlt as TJSONObject).GetValue<Integer>('votes'));
  end;
  Assert.AreEqual<Integer>(3, VVotes);  // dl:ok magic-literal@7767 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
end;

procedure TDLV169TtReconVerbTest.R11_GridLocalNotListed;
var
  VField, VRow: TJSONValue;
begin
  for VField in FReport.GetValue<TJSONArray>('fields') do
    if (VField as TJSONObject).GetValue<string>('field') = 'A' then
      for VRow in (VField as TJSONObject).GetValue<TJSONArray>('rows') do
        Assert.AreEqual('DISPLAY_LABEL', (VRow as TJSONObject).GetValue<string>('property'), 'A has one row');
end;

procedure TDLV169TtReconVerbTest.R12_SchemaDrift;
begin
  Assert.AreEqual('schemaDrift', Status(FReport, KEY_HS));
  Assert.AreEqual('<none>', Preselect(FReport, KEY_HS));
  Assert.AreEqual('agree', Status(FReport, 'T|J|STRING_SIZE'));
end;

procedure TDLV169TtReconVerbTest.R13_ApplyProvenanceStale;
var
  VRepo, VPicks, VBackupText: string;
  VR: TDLRunResult;
  VAfter: TJSONObject;
begin
  VRepo := CopyRepo('apply');
  VPicks := TPath.Combine(FDir, 'picks.txt');
  TFile.WriteAllText(VPicks, '# plan ' + FReport.GetValue<string>('plan') + #13#10 + KEY_A + #9'preselect'#13#10 +
    KEY_B + #9'2'#13#10 + KEY_E + #9'1'#13#10 + KEY_J + #9'=Text := {{J}}.AsString;'#13#10, TEncoding.ASCII);
  VR := Run(['repo', 'reconcile', '--repo', VRepo, '--dfm', FDfms, '--apply', '--select', VPicks]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.StdOut + VR.StdErr);
  Assert.Contains(VR.StdOut, 'applied: 4 picks; backup: ', VR.StdOut);
  Assert.AreEqual<Integer>(1, Length(TDirectory.GetFiles(FDir, 'apply.dlrepo.before-reconcile-*.txt')), 'one backup');
  VR := Run(['repo', 'backup', '--repo', VRepo, '--output', TPath.Combine(FDir, 'apply.txt')]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'backup: ' + VR.StdErr);
  VBackupText := TFile.ReadAllText(TPath.Combine(FDir, 'apply.txt'));
  Assert.Contains(VBackupText, '[DL_FIELD_PROVENANCE T|A|DISPLAY_LABEL]', 'provenance row of A');
  Assert.Contains(VBackupText, 'DECIDED_BY=preselect');
  Assert.Contains(VBackupText, 'ORIGIN_KIND=owner', 'the typed J body');
  Assert.Contains(VBackupText, '#end DL_FIELD_PROVENANCE 4');
  Assert.Contains(VBackupText, '[DL_META reconcile_last_plan]');
  VAfter := ReportJson(VRepo, ['--include-agree']);
  try
    Assert.AreEqual('agree', Status(VAfter, KEY_A), 'R13 re-run: reconciled is agree');
    Assert.AreEqual('agree', Status(VAfter, KEY_B));
    Assert.AreEqual('agree', Status(VAfter, KEY_E));
    Assert.AreEqual('agree', Status(VAfter, KEY_J), 'the typed J body is reconciled too');
    Assert.AreEqual('conflict', Status(VAfter, KEY_C), 'an unpicked row is unchanged');
  finally
    VAfter.Free;
  end;
  VR := Run(['repo', 'reconcile', '--repo', VRepo, '--dfm', FDfms, '--apply', '--select', VPicks]);
  Assert.AreEqual<Integer>(2, VR.ExitCode, 'stale plan: ' + VR.StdErr);
  Assert.Contains(VR.StdErr, 'stale picks');
end;

procedure TDLV169TtReconVerbTest.R13b_BadPicks;
var
  VRepo, VPicks, VPlan: string;
  VR: TDLRunResult;
  VBefore, VAfter: TBytes;
  VLine: string;
begin
  VRepo := CopyRepo('bad');
  VBefore := TFile.ReadAllBytes(VRepo);
  VPlan := '# plan ' + FReport.GetValue<string>('plan') + #13#10;
  VPicks := TPath.Combine(FDir, 'bad.txt');
  for VLine in [KEY_G + #9'1', KEY_A + #9'9', 'T|NOPE|DISPLAY_LABEL'#9'1', KEY_HS + #9'1'] do
  begin
    TFile.WriteAllText(VPicks, VPlan + KEY_B + #9'1'#13#10 + VLine + #13#10, TEncoding.ASCII);
    VR := Run(['repo', 'reconcile', '--repo', VRepo, '--dfm', FDfms, '--apply', '--select', VPicks]);
    Assert.AreEqual<Integer>(2, VR.ExitCode, VLine + ': ' + VR.StdErr);
  end;
  Assert.AreEqual<Integer>(0, Length(TDirectory.GetFiles(FDir, 'bad.dlrepo.before-reconcile-*.txt')), 'no backup: nothing written');
  VAfter := TFile.ReadAllBytes(VRepo);
  Assert.IsTrue((Length(VAfter) = Length(VBefore)) and CompareMem(@VBefore[0], @VAfter[0], Length(VBefore)),
    'the repository bytes are unchanged');
end;

procedure TDLV169TtReconVerbTest.R13c_CheckProvenanceOrphan;
var
  VRepo, VPicks, VText, VCut: string;
  VR: TDLRunResult;
  VStart, VEnd: Integer;
begin
  VRepo := CopyRepo('orphan');
  VPicks := TPath.Combine(FDir, 'orphan.txt');
  TFile.WriteAllText(VPicks, '# plan ' + FReport.GetValue<string>('plan') + #13#10 + KEY_A + #9'1'#13#10, TEncoding.ASCII);
  VR := Run(['repo', 'reconcile', '--repo', VRepo, '--dfm', FDfms, '--apply', '--select', VPicks]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.StdErr);
  VR := Run(['repo', 'check', '--repo', VRepo]);
  Assert.DoesNotContain(VR.StdOut + VR.StdErr, 'provenance-orphan', 'control: the field row is there');
  VR := Run(['repo', 'backup', '--repo', VRepo, '--output', TPath.Combine(FDir, 'orphan-bk.txt')]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.StdErr);
  VText := TFile.ReadAllText(TPath.Combine(FDir, 'orphan-bk.txt'));
  VStart := Pos('[DL_FIELDS_INFO T|A]', VText);
  VEnd := Pos(#13#10#13#10, VText, VStart);
  Assert.IsTrue((VStart > 0) and (VEnd > VStart), 'the backup has the T|A record');
  VCut := Copy(VText, 1, VStart - 1) + Copy(VText, VEnd + 4, MaxInt);  // dl:ok magic-literal@fdbb -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  VCut := VCut.Replace('#end DL_FIELDS_INFO 10', '#end DL_FIELDS_INFO 9');
  TFile.WriteAllText(TPath.Combine(FDir, 'orphan-cut.txt'), VCut, TEncoding.ASCII);
  VR := Run(['repo', 'restore', '--repo', TPath.Combine(FDir, 'orphan2.dlrepo'), '--in', TPath.Combine(FDir, 'orphan-cut.txt')]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'restore without T|A: ' + VR.StdErr);
  VR := Run(['repo', 'check', '--repo', TPath.Combine(FDir, 'orphan2.dlrepo')]);
  Assert.Contains(VR.StdOut + VR.StdErr, 'provenance-orphan');
  Assert.Contains(VR.StdOut + VR.StdErr, 'T.A DISPLAY_LABEL');
end;

procedure TDLV169TtReconVerbTest.R14_ReadDfmRespectsProvenance;
var
  VRepo, VPicks: string;
  VR: TDLRunResult;
begin
  VRepo := CopyRepo('r14');
  VPicks := TPath.Combine(FDir, 'r14.txt');
  TFile.WriteAllText(VPicks, '# plan ' + FReport.GetValue<string>('plan') + #13#10 + KEY_A + #9'1'#13#10, TEncoding.ASCII);
  VR := Run(['repo', 'reconcile', '--repo', VRepo, '--dfm', FDfms, '--apply', '--select', VPicks]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.StdErr);
  VR := Run(['repo', 'read-dfm', '--repo', VRepo, '--dfm', FDfms, '--direction', 'dfm-to-repo', '--json']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.StdErr);
  Assert.Contains(VR.StdOut, 'T.A DISPLAY_LABEL: reconciled ', 'the reason names the reconcile');
  Assert.Contains(VR.StdOut, ': Alpha; the DFM value stays unchecked');
  Assert.DoesNotContain(VR.StdOut, 'T.B DISPLAY_LABEL: reconciled', 'an unpicked row is not marked');
end;

procedure TDLV169TtReconVerbTest.P1_NoDisagreement;
var
  VR: TDLRunResult;
  VReport: TJSONObject;
  VByStatus: TJSONObject;
begin
  VR := Run(['repo', 'reconcile', '--repo', FRepo, '--dfm', FDfms.Split([';'])[2], '--json']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.StdErr);
  VReport := TJSONObject.ParseJSONValue(VR.StdOut) as TJSONObject;
  try
    VByStatus := VReport.GetValue<TJSONObject>('totals').GetValue<TJSONObject>('byStatus');
    Assert.AreEqual<Integer>(0, VByStatus.GetValue<Integer>('conflict'));
    Assert.AreEqual<Integer>(0, VByStatus.GetValue<Integer>('tie'));
    Assert.IsTrue(VByStatus.GetValue<Integer>('fill') > 0, 'control: the one form does state values');
  finally
    VReport.Free;
  end;
end;

procedure TDLV169TtReconVerbTest.U1_UsageExits;
var
  VR: TDLRunResult;
  VPicks: string;
begin
  VR := Run(['repo', 'reconcile', '--repo', FRepo]);
  Assert.AreEqual<Integer>(2, VR.ExitCode, 'no forms');
  VR := Run(['repo', 'reconcile', '--repo', FRepo, '--dfm', FDfms, '--apply']);
  Assert.AreEqual<Integer>(2, VR.ExitCode, '--apply without --select');
  VPicks := TPath.Combine(FDir, 'u1.txt');
  TFile.WriteAllText(VPicks, '# plan x'#13#10, TEncoding.ASCII);
  VR := Run(['repo', 'reconcile', '--repo', FRepo4, '--dfm', FDfms, '--apply', '--select', VPicks]);
  Assert.AreEqual<Integer>(1, VR.ExitCode, 'schema 4: ' + VR.StdErr);
  Assert.Contains(VR.StdErr, 'run repo migrate --apply first');
end;

procedure TDLV169TtReconVerbTest.T1_TextPlanLine;
var
  VR: TDLRunResult;
begin
  VR := Run(['repo', 'reconcile', '--repo', FRepo, '--dfm', FDfms]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.StdErr);
  Assert.Contains(VR.StdOut, '# plan ' + FReport.GetValue<string>('plan'));
  Assert.Contains(VR.StdOut, 'report only: nothing written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169TtReconVerbTest);

end.
