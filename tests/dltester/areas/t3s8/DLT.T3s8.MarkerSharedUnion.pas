unit DLT.T3s8.MarkerSharedUnion;

/// <summary>Twin of run_marker_shared_union.ps1 (MARKER-SHARED-UNION): `lint-all --shared-db` merges the marker evidence of several project indexes, so a closure-dependent dl:ok on a dl:shared unit gets a verdict (stale or unused only if NO participating DB produces the finding; judged only when as many DBs scanned the unit as its dl:shared lists; no --shared-db, or a --db A --db B whose second slot is the library, keeps the skip). Also the manifest-resolved peers (no --shared-db) and the refusals (missing peer: exit 2, another verb: exit 3).</summary>
/// <remarks>38 runner checks -> 38 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go; stdout and stderr merged where the runner merges them, stdout alone for --json). The fixture (shared / common / bside / plain / aonly units and a two-section manifest) is built into a scratch folder under the run root and indexed with `index --all --config ... --only SecA|SecB --jobs 1`. For the runner's check 13 (no account temp file left behind) the whole fixture runs with TEMP / TMP / DRAGLINT_TEMP pointing at a private folder (restored afterwards), so any leftover draglint-marker-account-* file is attributable to the run. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_shared_union.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8MarkerSharedUnionTest = class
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
    procedure T1SharedUnionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s8.Common;

const
  HDR = ' // dl:shared SecA, SecB';
  HDR_TRIPLE = ' // dl:shared SecA, SecB, SecC';
  EXIT_REFUSED_PEER = 2;
  EXIT_REFUSED_VERB = 3;
  CRUNCH_BODY = 'var'#10'  LTotal, LScaled: Integer;'#10'  LRatio: Double;'#10'  LTarget: TTarget;'#10'  LBuffer: TStringBuilder;'#10'  LStatus: string;'#10'begin'#10 +
    '  LTotal := LTotal + ComputeWeight(ASource.Alpha, ASource.Beta);'#10'  if LTotal > FUpperBound then LTotal := FUpperBound;'#10 +
    '  LScaled := Round(LTotal * FScaleFactor) + FOffsetBase;'#10'  LBuffer.Append(Format(''%s=%d'', [ASource.Caption, LScaled]));'#10 +
    '  if not TryResolveTarget(ASource.Handle, LTarget) then Exit(False);'#10'  LTarget.Rebind(LScaled, FUpperBound - LTotal);'#10 +
    '  FHistory.Add(TSample.Create(LTarget.Id, LScaled, Now));'#10'  while FHistory.Count > FRetentionLimit do FHistory.Delete(0);'#10 +
    '  LRatio := LScaled / (FUpperBound + FOffsetBase + 1);'#10'  if LRatio < FMinimumRatio then FlagUnderflow(ASource.Caption, LRatio);'#10 +
    '  LStatus := DescribeRatio(LRatio, FMinimumRatio, FUpperBound);'#10'  FLogger.Trace(''rebind'', LStatus, LTarget.Id, LScaled, LRatio);'#10 +
    '  LBuffer.Free;'#10'  Result := True;'#10'end;';
  DRIFT_BODY = 'var'#10'  QCount: Int64;'#10'  QName, QPath: string;'#10'  QStream: TStream;'#10'  QList: TStringList;'#10'begin'#10'  QList := TStringList.Create;'#10 +
    '  QStream := TFileStream.Create(AInput.Location, fmOpenRead);'#10'  QList.LoadFromStream(QStream, TEncoding.UTF8);'#10 +
    '  for QName in QList do QTable.Insert(QName.ToUpper, QName.Length, AInput.Owner);'#10 +
    '  QPath := TPath.Combine(AInput.Folder, ChangeFileExt(AInput.Title, ''.bak''));'#10'  if TFile.Exists(QPath) then TFile.Delete(QPath);'#10 +
    '  QCount := QTable.Purge(AInput.Cutoff, AInput.Grace * 2, not AInput.Forced);'#10'  QAudit.Write(''purged'', QCount, AInput.Title, QPath, DateTimeToStr(Now));'#10 +
    '  repeat QCount := QCount - QQueue.Drain(AInput.Batch) until QCount <= AInput.Floor;'#10 +
    '  QNotifier.Publish(TNotice.Build(AInput.Topic, QCount, QPath), AInput.Channel);'#10'  QStream.Free;'#10'  QList.Free;'#10'  Result := QCount > AInput.Floor;'#10'end;';
  OTHER_PAS = 'unit other; // dl:shared SecA, SecB'#10#10'interface'#10#10'procedure Poke(var B: Integer);'#10#10'implementation'#10#10'procedure Poke(var B: Integer);'#10'begin'#10 +
    '  B := 1; // dl:ok self-assignment -- planted, no finding on this line'#10'end;'#10#10'end.'#10;
  A_PAS = 'unit a;'#10#10'interface'#10#10'procedure RunA;'#10#10'implementation'#10#10'uses'#10'  thing, drift, gone, triple, aonly, other, solo;'#10#10'procedure RunA;'#10'var'#10 +
    '  N: Integer;'#10'begin'#10'  thing.Crunch;'#10'  drift.Sweep;'#10'  gone.Touchgone(N);'#10'  triple.Touchtriple(N);'#10'  aonly.Touchaonly(N);'#10'  solo.Lonely;'#10 +
    '  other.Poke(N);'#10'end;'#10#10'end.'#10;
  B_PAS = 'unit b;'#10#10'interface'#10#10'procedure RunB;'#10#10'implementation'#10#10'uses'#10'  thing, drift, gone, triple, other, solo;'#10#10'procedure RunB;'#10'var'#10 +
    '  N: Integer;'#10'begin'#10'  gone.Touchgone(N);'#10'  triple.Touchtriple(N);'#10'  solo.Lonely;'#10'  other.Poke(N);'#10'  N := N + 1;'#10'end;'#10#10'end.'#10;
  SOLO_PAS = 'unit solo;'#10#10'interface'#10#10'procedure Lonely; // dl:ok unused-public-symbol -- unshared control'#10#10'implementation'#10#10'procedure Lonely;'#10'begin'#10'end;'#10#10'end.'#10;
  MANIFEST = '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10'  "indexes": {'#10'    "outDir": "out",'#10 +
    '    "sections": ['#10'      { "name": "SecA", "db": "a.sqlite", "include": ["shared", "common", "plain", "aonly"] },'#10 +
    '      { "name": "SecB", "db": "b.sqlite", "include": ["shared", "bside", "plain"] }'#10'    ]'#10'  }'#10'}'#10;

type
  /// <summary>The fixture folder and its two project DBs.</summary>
  TShared = record
    Fx: TC4Fx;
    DbA: string;
    DbB: string;
  end;

/// <summary>The runner's UnitText: a unit with one Boolean function and a given body.</summary>
function UnitText(const pName, pHeader, pFn, pParam, pBody: string): string;
begin
  Result:= 'unit ' + pName + ';' + pHeader + #10#10'interface'#10#10'function ' + pFn + '(' + pParam + '): Boolean;'#10#10'implementation'#10#10'function ' + pFn + '(' + pParam + '): Boolean;'#10 + pBody + #10'end.'#10;
end;

/// <summary>The runner's NoFindingUnit: a unit whose planted duplicate-code marker has no finding under any DB.</summary>
function NoFindingUnit(const pName, pHeader: string): string;
begin
  Result:= 'unit ' + pName + ';' + pHeader + #10#10'interface'#10#10'procedure Touch' + pName + '(var B: Integer);'#10#10'implementation'#10#10'procedure Touch' + pName + '(var B: Integer);'#10 +
    'begin'#10'  B := B + 1; // dl:ok duplicate-code@1a2b -- planted: no finding on this line under any DB'#10'end;'#10#10'end.'#10;
end;

/// <summary>The runner's HintAt: the output has a line for the file with the rule on it.</summary>
function HintAt(const pOut, pFile, pRule: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pOut, pFile + '[:\w\\/.]*:\d+:\d+[^\r\n]*' + pRule, [roIgnoreCase, roMultiLine]);
end;

/// <summary>The runner's UnusedAt.</summary>
function UnusedAt(const pOut, pFile: string): Boolean;
begin
  Result:= HintAt(pOut, pFile, 'review-marker-unused');
end;

/// <summary>`lint-all` with the given arguments, stdout and stderr merged (the runner's 2&gt;&amp;1).</summary>
function LintAll(const pS: TShared; const pArgs: array of string): string;
begin
  var A: TArray<string>:= ['lint-all'];
  for var X: string in pArgs do
    A:= A + [X];
  Result:= TT3.Go(pS.Fx, A).Both;
end;

/// <summary>Index one section of the manifest (`index --all --config ... --only SEC --jobs 1`).</summary>
procedure IndexSection(const pS: TShared; const pSection: string);
begin
  TT3.Go(pS.Fx, ['index', '--all', '--config', pS.Fx.P('manifest.drag-lint.json'), '--only', pSection, '--jobs', '1']);
end;

/// <summary>Records a sanity check "0b" and, when the finding is there, writes the marker with `allow` and records "0c".</summary>
procedure RecordMarker(pRec: TC4Rec; const pS: TShared; const pPre, pUnit: string);
begin
  var M: TMatch:= TRegEx.Match(pPre, pUnit + '\.pas:(\d+):\d+\s+\[\w+\]\s+duplicate-code', [roIgnoreCase, roMultiLine]);
  pRec.Add('0b. sanity: duplicate-code fires on ' + pUnit + '.pas under B', M.Success, '');
  if M.Success then
    TT3.Go(pS.Fx, ['allow', pS.Fx.P('shared\' + pUnit + '.pas'), '--fix-line', M.Groups[1].Value, '--fix-rule', 'duplicate-code', '--apply']);
  pRec.Add('0c. sanity: a dl:ok duplicate-code marker was written on ' + pUnit + '.pas', TFile.ReadAllText(pS.Fx.P('shared\' + pUnit + '.pas')).Contains('dl:ok duplicate-code@'), '');
end;

/// <summary>The sections of the runner after the fixture is indexed: 0 .. 14 and 13.</summary>
procedure RunChecks(pRec: TC4Rec; const pS: TShared);
begin
  pRec.Add('0. sanity: both DBs exist', TFile.Exists(pS.DbA) and TFile.Exists(pS.DbB), '');

  // record the two real markers against B's report
  var Pre: string:= LintAll(pS, ['--db', pS.DbB, '--rule', 'duplicate-code']);
  RecordMarker(pRec, pS, Pre, 'thing');
  RecordMarker(pRec, pS, Pre, 'drift');
  var PreA: string:= LintAll(pS, ['--db', pS.DbA, '--rule', 'duplicate-code']);
  pRec.Add('0d. sanity: duplicate-code does NOT fire on thing/drift under A', not TRegEx.IsMatch(PreA, '(thing|drift)\.pas:\d+:\d+\s+\[\w+\]\s+duplicate-code', [roIgnoreCase, roMultiLine]), '');
  // corrupt drift's hash: its finding exists only under B, so only B can call it stale
  var Dp: string:= pS.Fx.P('shared\drift.pas');
  var Dt: string:= TFile.ReadAllText(Dp);
  var HM: TMatch:= TRegEx.Match(Dt, 'dl:ok duplicate-code@([0-9a-fA-F]{4})');
  var H: string:= if HM.Success then HM.Groups[1].Value else '';  // no marker written (the sanity checks above failed)
  var Bad: string:= (if SameText(H, 'beef') then 'cafe' else 'beef');
  TFile.WriteAllText(Dp, Dt.Replace('duplicate-code@' + H, 'duplicate-code@' + Bad), TEncoding.ASCII);

  var Solo: string:= LintAll(pS, ['--db', pS.DbA]);
  var Two: string:= LintAll(pS, ['--db', pS.DbA, '--db', pS.DbB]);
  for var U: string in ['thing', 'drift', 'gone', 'triple', 'aonly'] do
    pRec.Add('1. one DB keeps the skip: ' + U + '.pas not reported unused', not UnusedAt(Solo, U + '\.pas'), '');
  pRec.Add('1b. --db A --db B is NOT a union (second slot = library): gone.pas stays skipped', not UnusedAt(Two, 'gone\.pas'), '');
  pRec.Add('1c. one DB: drift.pas is not called stale (A has no finding)', not HintAt(Solo, 'drift\.pas', 'review-marker-stale'), '');

  var Un: string:= LintAll(pS, ['--db', pS.DbA, '--shared-db', pS.DbB]);
  pRec.Add('2. POSITIVE CONTROL: a marker no DB produces a finding for IS reported unused', UnusedAt(Un, 'gone\.pas'), '');
  pRec.Add('3. a marker live only under the peer is NOT reported unused', not UnusedAt(Un, 'thing\.pas'), '');
  pRec.Add('4. a marker stale under the peer IS reported stale', HintAt(Un, 'drift\.pas', 'review-marker-stale'), '');
  pRec.Add('4b. ...and not also unused (the peer did produce the finding)', not UnusedAt(Un, 'drift\.pas'), '');
  pRec.Add('5. fewer DBs than dl:shared lists: triple.pas stays skipped', not UnusedAt(Un, 'triple\.pas'), '');
  pRec.Add('6. the peer does not scan aonly.pas: it stays skipped', not UnusedAt(Un, 'aonly\.pas'), '');
  pRec.Add('7. CONTROL: unshared solo.pas marker still reported unused', UnusedAt(Un, 'solo\.pas'), '');
  pRec.Add('7b. CONTROL: AST-rule marker on a shared unit still reported unused', UnusedAt(Un, 'other\.pas'), '');
  pRec.Add('7c. the run names what it judged and left', TRegEx.IsMatch(Un, '^lint-all: --shared-db: \d+ marker\(s\) judged across 2 DB\(s\), \d+ left unjudged', [roIgnoreCase, roMultiLine]), '');

  var Rev: string:= LintAll(pS, ['--db', pS.DbB, '--shared-db', pS.DbA]);
  pRec.Add('8. from the other side: gone.pas reported unused', UnusedAt(Rev, 'gone\.pas'), '');
  pRec.Add('8b. from the other side: thing.pas live here, not unused', not UnusedAt(Rev, 'thing\.pas'), '');
  pRec.Add('8c. from the other side: the finding itself stays suppressed', not HintAt(Rev, 'thing\.pas', '\bduplicate-code\b(?!.*review)'), '');

  var Self: string:= LintAll(pS, ['--db', pS.DbA, '--shared-db', pS.DbA]);
  pRec.Add('9. the primary as its own peer is not a second witness: gone.pas stays skipped', not UnusedAt(Self, 'gone\.pas'), '');

  var Missing: string:= pS.Fx.P('nosuch.sqlite');
  var Mo: TDLProcResult:= TT3.Go(pS.Fx, ['lint-all', '--db', pS.DbA, '--shared-db', Missing]);
  pRec.Add('10. a --shared-db that does not exist refuses (exit 2, named)', (Mo.ExitCode = EXIT_REFUSED_PEER) and C4Rx(Mo.Both, 'nosuch\.sqlite'), 'exit=' + IntToStr(Mo.ExitCode));

  var Junk: string:= pS.Fx.P('junk.sqlite');
  TFile.WriteAllText(Junk, 'this is not a database');
  var Jo: string:= LintAll(pS, ['--db', pS.DbA, '--shared-db', Junk]);
  pRec.Add('10b. a peer that cannot run is no evidence: gone.pas stays skipped', not UnusedAt(Jo, 'gone\.pas'), '');
  pRec.Add('10c. ...and the run says so', TRegEx.IsMatch(Jo, '--shared-db.*junk\.sqlite', [roIgnoreCase, roMultiLine]), '');

  var JsonOut: string:= Trim(TT3.Go(pS.Fx, ['lint-all', '--db', pS.DbA, '--shared-db', pS.DbB, '--json']).StdOut);
  var GoneRows: Integer:= 0;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(JsonOut);
  try
    if Doc is TJSONArray then
      for var E: TJSONValue in TJSONArray(Doc) do
      begin
        var Rule: string;
        var Path: string;
        if E.TryGetValue<string>('rule', Rule) and E.TryGetValue<string>('file_path', Path) and (Rule = 'review-marker-unused') and C4Rx(Path, 'gone\.pas') then
          Inc(GoneRows);
      end;
  finally
    Doc.Free;
  end;
  pRec.Add('11. --json: stdout stays one document and carries the verdict', GoneRows >= 1, 'rows=' + IntToStr(GoneRows));

  var Lp: TDLProcResult:= TT3.Go(pS.Fx, ['lint', pS.Fx.P('shared\gone.pas'), '--db', pS.DbA, '--shared-db', pS.DbB]);
  pRec.Add('12. --shared-db on another verb refuses instead of being ignored', (Lp.ExitCode = EXIT_REFUSED_VERB) and C4Rx(Lp.Both, 'shared-db.*lint-all only'), 'exit=' + IntToStr(Lp.ExitCode));

  // 14. (149 RT item 6) no --shared-db: the owning DBs come from the manifest the run reads
  var Au: string:= LintAll(pS, ['--db', pS.DbA, '--config', pS.Fx.P('manifest.drag-lint.json')]);
  pRec.Add('14. manifest-resolved peers: gone.pas reported unused with no --shared-db', UnusedAt(Au, 'gone\.pas'), '');
  pRec.Add('14b. manifest-resolved peers: thing.pas live under SecB, not unused', not UnusedAt(Au, 'thing\.pas'), '');
  pRec.Add('14c. manifest-resolved peers: drift.pas stale under SecB', HintAt(Au, 'drift\.pas', 'review-marker-stale'), '');
  pRec.Add('14d. manifest-resolved peers: triple.pas (SecC unresolvable) stays skipped', not UnusedAt(Au, 'triple\.pas'), '');
  pRec.Add('14e. manifest-resolved peers: aonly.pas stays skipped', not UnusedAt(Au, 'aonly\.pas'), '');
  pRec.Add('14f. the run names the peers it resolved', TRegEx.IsMatch(Au, '^lint-all: --shared-db: running .*b\.sqlite', [roIgnoreCase, roMultiLine]), '');
  var Left: Integer:= Length(TDirectory.GetFiles(pS.Fx.P('tmp'), 'draglint-marker-account-*'));
  pRec.Add('13. no account temp file left behind', Left = 0, 'left=' + IntToStr(Left));
end;

procedure TDLT3s8MarkerSharedUnionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var S: TShared;
  S.Fx:= TC4Fx.Create('t3s8shareduni');
  TDirectory.CreateDirectory(S.Fx.P('tmp'));
  // a private TEMP for the whole fixture: check 13 looks for account files in it
  var OldTemp: string:= TT3s8.SwapEnv('TEMP', S.Fx.P('tmp'));
  var OldTmp: string:= TT3s8.SwapEnv('TMP', S.Fx.P('tmp'));
  var OldDl: string:= TT3s8.SwapEnv('DRAGLINT_TEMP', S.Fx.P('tmp'));
  try
    S.DbA:= S.Fx.P('out\a.sqlite');
    S.DbB:= S.Fx.P('out\b.sqlite');
    S.Fx.Put('shared\thing.pas', UnitText('thing', HDR, 'Crunch', 'const ASource: TSourceRec', CRUNCH_BODY));
    S.Fx.Put('bside\dup.pas', UnitText('dup', '', 'Crunch2', 'const ASource: TSourceRec', CRUNCH_BODY));
    S.Fx.Put('shared\drift.pas', UnitText('drift', HDR, 'Sweep', 'const AInput: TInputRec', DRIFT_BODY));
    S.Fx.Put('bside\dup3.pas', UnitText('dup3', '', 'Sweep2', 'const AInput: TInputRec', DRIFT_BODY));
    S.Fx.Put('shared\gone.pas', NoFindingUnit('gone', HDR));
    S.Fx.Put('shared\triple.pas', NoFindingUnit('triple', HDR_TRIPLE));
    S.Fx.Put('aonly\aonly.pas', NoFindingUnit('aonly', HDR));
    S.Fx.Put('shared\other.pas', OTHER_PAS);
    S.Fx.Put('common\a.pas', A_PAS);
    S.Fx.Put('bside\b.pas', B_PAS);
    S.Fx.Put('plain\solo.pas', SOLO_PAS);
    S.Fx.Put('manifest.drag-lint.json', MANIFEST);
    IndexSection(S, 'SecA');
    IndexSection(S, 'SecB');
    RunChecks(FRec, S);
  finally
    TT3s8.SwapEnv('TEMP', OldTemp);
    TT3s8.SwapEnv('TMP', OldTmp);
    TT3s8.SwapEnv('DRAGLINT_TEMP', OldDl);
    S.Fx.Free;
  end;
end;

procedure TDLT3s8MarkerSharedUnionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8MarkerSharedUnionTest.T1SharedUnionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SharedUnionCheck', [
    '0. sanity: both DBs exist', '0b. sanity: duplicate-code fires on thing.pas under B', '0c. sanity: a dl:ok duplicate-code marker was written on thing.pas',
    '0b. sanity: duplicate-code fires on drift.pas under B', '0c. sanity: a dl:ok duplicate-code marker was written on drift.pas',
    '0d. sanity: duplicate-code does NOT fire on thing/drift under A',
    '1. one DB keeps the skip: thing.pas not reported unused', '1. one DB keeps the skip: drift.pas not reported unused', '1. one DB keeps the skip: gone.pas not reported unused',
    '1. one DB keeps the skip: triple.pas not reported unused', '1. one DB keeps the skip: aonly.pas not reported unused',
    '1b. --db A --db B is NOT a union (second slot = library): gone.pas stays skipped', '1c. one DB: drift.pas is not called stale (A has no finding)',
    '2. POSITIVE CONTROL: a marker no DB produces a finding for IS reported unused', '3. a marker live only under the peer is NOT reported unused',
    '4. a marker stale under the peer IS reported stale', '4b. ...and not also unused (the peer did produce the finding)',
    '5. fewer DBs than dl:shared lists: triple.pas stays skipped', '6. the peer does not scan aonly.pas: it stays skipped',
    '7. CONTROL: unshared solo.pas marker still reported unused', '7b. CONTROL: AST-rule marker on a shared unit still reported unused',
    '7c. the run names what it judged and left', '8. from the other side: gone.pas reported unused', '8b. from the other side: thing.pas live here, not unused',
    '8c. from the other side: the finding itself stays suppressed', '9. the primary as its own peer is not a second witness: gone.pas stays skipped',
    '10. a --shared-db that does not exist refuses (exit 2, named)', '10b. a peer that cannot run is no evidence: gone.pas stays skipped', '10c. ...and the run says so',
    '11. --json: stdout stays one document and carries the verdict', '12. --shared-db on another verb refuses instead of being ignored',
    '14. manifest-resolved peers: gone.pas reported unused with no --shared-db', '14b. manifest-resolved peers: thing.pas live under SecB, not unused',
    '14c. manifest-resolved peers: drift.pas stale under SecB', '14d. manifest-resolved peers: triple.pas (SecC unresolvable) stays skipped',
    '14e. manifest-resolved peers: aonly.pas stays skipped', '14f. the run names the peers it resolved', '13. no account temp file left behind']);
  TDUnitX.RegisterTestFixture(TDLT3s8MarkerSharedUnionTest);

end.
