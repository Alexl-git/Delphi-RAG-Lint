unit DLT.T2c3.OldPlatformEnum;

/// <summary>`convert-apply --old-platform-db` (1.43 ENUMMAP): the From side of an enum type #migrate
/// reads its members from the old platform's index first, matching by name never by ordinal;
/// the old index never answers for a target, is never written, and a missing one exits 2.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_old_platform_enum.ps1 (24 checks -> 24 tests,
/// same expectations; fixtures are the repo's tests\autotest\fixtures\migrate_old_platform, copied
/// and laid out like the runner). Category t2c3.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_convert_apply_old_platform_enum.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3OldPlatformEnumTest = class
  strict private
    FWork: string;
    FCj: TJSONValue;
    FFj: TJSONValue;
    FEj: TJSONValue;
    FIj: TJSONValue;
    FVBuilt: Boolean;
    FCCode: Integer;
    FCOut: string;
    FFCode: Integer;
    FFOut: string;
    FACode: Integer;
    FAOut: string;
    FAText: string;
    FAOldIntact: Boolean;
    FRCode: Integer;
    FROut: string;
    FRText: string;
    FInfoOut: string;
    class function Kind(pRoot: TJSONValue; const pKind: string): TArray<TJSONValue>;
    class function Applied(const pItems: TArray<TJSONValue>; const pFrom, pTo: string): Integer;
    class function Show(const pItems: TArray<TJSONValue>): string;
    class function Texts(const pItems: TArray<TJSONValue>): string;
    class function Line(pItem: TJSONValue): Integer;
    function CountWhere(const pItems: TArray<TJSONValue>; pLineMode: Integer; const pTextRx: string): Integer;
    function Apply(const pRules: string; const pExtra: array of string; out pOut: string): Integer;
  public
    /// <summary>Lays out the fixture, indexes both platforms and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed reports and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: both fixture indexes were built.</summary>
    [Test] procedure V_IndexesBuilt;
    /// <summary>C1: no flag: JSON parsed, exit 0.</summary>
    [Test] procedure C1_NoFlagParsed;
    /// <summary>C2: today's members map by name, never by ordinal.</summary>
    [Test] procedure C2_TodaysMembersByName;
    /// <summary>C3: pcrSQLWait has no item at all without the flag.</summary>
    [Test] procedure C3_SqlWaitNoItem;
    /// <summary>C4: the old-only enum is a rule-level migrate-check, gcoWait not renamed.</summary>
    [Test] procedure C4_OldOnlyEnumRuleCheck;
    /// <summary>F1: --old-platform-db: JSON parsed, exit 0.</summary>
    [Test] procedure F1_FlagParsed;
    /// <summary>F2: pcrSQLWait maps by name.</summary>
    [Test] procedure F2_SqlWaitMaps;
    /// <summary>F3: pcrDefault / pcrHourGlass by name, never by ordinal.</summary>
    [Test] procedure F3_ByNameNeverOrdinal;
    /// <summary>F4: pcrAdded still maps.</summary>
    [Test] procedure F4_AddedMaps;
    /// <summary>F5: an enum only the old platform declares maps too.</summary>
    [Test] procedure F5_OldOnlyEnumMaps;
    /// <summary>F6: unmatched pcrOther is a migrate-check on its line naming the fix.</summary>
    [Test] procedure F6_UnmatchedMemberCheck;
    /// <summary>F7: the old index never answers for a target.</summary>
    [Test] procedure F7_OldIndexNeverTarget;
    /// <summary>F8: no rule-level complaint about TGoneCursor any more.</summary>
    [Test] procedure F8_NoGoneCursorComplaint;
    /// <summary>E1: explicit member lines win.</summary>
    [Test] procedure E1_ExplicitLinesWin;
    /// <summary>E2: no member warning is left.</summary>
    [Test] procedure E2_NoMemberWarning;
    /// <summary>A1: --apply exits 0.</summary>
    [Test] procedure A1_ApplyExit0;
    /// <summary>A2: mapped members written.</summary>
    [Test] procedure A2_MappedMembersWritten;
    /// <summary>A3: the unmatched member and the unresolved target stay as written.</summary>
    [Test] procedure A3_UnmatchedStays;
    /// <summary>A4: a comment is not touched.</summary>
    [Test] procedure A4_CommentUntouched;
    /// <summary>A5: uses gains CurPlat, never the old-platform unit.</summary>
    [Test] procedure A5_UsesGainsCurPlat;
    /// <summary>A6: the old-platform index was not written.</summary>
    [Test] procedure A6_OldIndexNotWritten;
    /// <summary>R1: a missing old-platform index: exit 2, it says so.</summary>
    [Test] procedure R1_MissingIndexExit2;
    /// <summary>R2: and nothing was written.</summary>
    [Test] procedure R2_NothingWritten;
    /// <summary>G1: info capability old_platform_enum_map.</summary>
    [Test] procedure G1_CapabilityEnumMap;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c3.Common,
  DLT.WorkDir;

var
  GUnit: string;
  GDb: string;
  GOldDb: string;

class function TDLT2c3OldPlatformEnumTest.Kind(pRoot: TJSONValue; const pKind: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= TCA.Node(pRoot, 'items');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if SameText(TCA.Str(E, 'kind'), pKind) then
        Result:= Result + [E];
end;

class function TDLT2c3OldPlatformEnumTest.Applied(const pItems: TArray<TJSONValue>; const pFrom, pTo: string): Integer;
begin
  Result:= 0;
  for var E: TJSONValue in pItems do
  begin
    var Val: TJSONValue:= TCA.Node(E, 'value');
    if (Val <> nil) and (Val is not TJSONNull) and SameText(TCA.Str(E, 'path'), pFrom) and SameText(TCA.Str(E, 'value'), pTo) then
      Inc(Result);
  end;
end;

class function TDLT2c3OldPlatformEnumTest.Show(const pItems: TArray<TJSONValue>): string;
begin
  var Parts: TArray<string>:= nil;
  for var E: TJSONValue in pItems do
    Parts:= Parts + [TCA.Str(E, 'path') + '->' + TCA.Str(E, 'value') + '@' + TCA.Str(E, 'line')];
  Result:= TCA.Join(Parts, ', ');
end;

class function TDLT2c3OldPlatformEnumTest.Texts(const pItems: TArray<TJSONValue>): string;
begin
  var Parts: TArray<string>:= nil;
  for var E: TJSONValue in pItems do
    Parts:= Parts + [TCA.Str(E, 'line') + ': ' + TCA.Str(E, 'text')];
  Result:= TCA.Join(Parts, ' | ');
end;

class function TDLT2c3OldPlatformEnumTest.Line(pItem: TJSONValue): Integer;
begin
  Result:= StrToIntDef(TCA.Str(pItem, 'line'), -1);
end;

function TDLT2c3OldPlatformEnumTest.CountWhere(const pItems: TArray<TJSONValue>; pLineMode: Integer; const pTextRx: string): Integer;
begin
  // pLineMode: 0 = line = 0, 1 = line > 0, 2 = any line
  Result:= 0;
  for var E: TJSONValue in pItems do
  begin
    var Ok: Boolean:= (pLineMode = 2) or ((pLineMode = 0) and (Line(E) = 0)) or ((pLineMode = 1) and (Line(E) > 0));
    if Ok and TCA.Rx(TCA.Str(E, 'text'), pTextRx) then
      Inc(Result);
  end;
end;

function TDLT2c3OldPlatformEnumTest.Apply(const pRules: string; const pExtra: array of string; out pOut: string): Integer;
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', GUnit, '--rules', TPath.Combine(FWork, pRules), '--db', GDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TCA.Run(Args, FWork);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

procedure TDLT2c3OldPlatformEnumTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-oldplat');
  var Src: string:= TDLPaths.Repo('tests\autotest\fixtures\migrate_old_platform');
  var OldHome: string:= TPath.Combine(FWork, 'oldplat');
  var Project: string:= TPath.Combine(FWork, 'project');
  TDirectory.Copy(TPath.Combine(Src, 'old'), OldHome);
  TDirectory.CreateDirectory(Project);
  TDirectory.Copy(TPath.Combine(Src, 'cur'), TPath.Combine(Project, 'cur'));
  TDirectory.Copy(TPath.Combine(Src, 'app'), TPath.Combine(Project, 'app'));
  TFile.Copy(TPath.Combine(Src, 'enum.rules'), TPath.Combine(FWork, 'enum.rules'), True);
  TFile.Copy(TPath.Combine(Src, 'explicit.rules'), TPath.Combine(FWork, 'explicit.rules'), True);
  GOldDb:= TPath.Combine(FWork, 'old.sqlite');
  GDb:= TPath.Combine(FWork, 'fx.sqlite');
  GUnit:= TPath.Combine(Project, 'app\EnumUser.pas');
  var Orig: TBytes:= TFile.ReadAllBytes(GUnit);
  TCA.Index(OldHome, GOldDb, FWork);
  TCA.Index(Project, GDb, FWork);
  FVBuilt:= TFile.Exists(GOldDb) and TFile.Exists(GDb);
  // positive control: no flag
  FCCode:= Apply('enum.rules', ['--format', 'json'], FCOut);
  FCj:= TCA.Json(FCOut);
  // the flag: dry run
  var Before: TDateTime:= TFile.GetLastWriteTimeUtc(GOldDb);
  var Len: Int64:= TFile.GetSize(GOldDb);
  FFCode:= Apply('enum.rules', ['--old-platform-db', GOldDb, '--format', 'json'], FFOut);
  FFj:= TCA.Json(FFOut);
  // explicit member lines beat the name match
  var EOut: string;
  Apply('explicit.rules', ['--old-platform-db', GOldDb, '--format', 'json'], EOut);
  FEj:= TCA.Json(EOut);
  // the bytes
  FACode:= Apply('enum.rules', ['--old-platform-db', GOldDb, '--apply', '--no-backup', '--no-reindex'], FAOut);
  FAText:= TFile.ReadAllText(GUnit, TEncoding.ASCII);
  FAOldIntact:= (CompareDateTime(TFile.GetLastWriteTimeUtc(GOldDb), Before) = 0) and (TFile.GetSize(GOldDb) = Len);
  // refusals and the gate
  TFile.WriteAllBytes(GUnit, Orig);
  FRCode:= Apply('enum.rules', ['--old-platform-db', TPath.Combine(FWork, 'nosuch.sqlite'), '--apply', '--no-backup', '--no-reindex'], FROut);
  FRText:= TFile.ReadAllText(GUnit, TEncoding.ASCII);
  FInfoOut:= TCA.Run(['info', '--json', '--db', GDb], FWork).Both;
  FIj:= TCA.Json(FInfoOut);
end;

procedure TDLT2c3OldPlatformEnumTest.TearDownFixture;
begin
  FCj.Free;
  FFj.Free;
  FEj.Free;
  FIj.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3OldPlatformEnumTest.V_IndexesBuilt;
begin
  Assert.IsTrue(FVBuilt, 'both fixture indexes were built');
end;

procedure TDLT2c3OldPlatformEnumTest.C1_NoFlagParsed;
begin
  Assert.IsTrue((FCCode = 0) and (FCj <> nil), FCOut);
end;

procedure TDLT2c3OldPlatformEnumTest.C2_TodaysMembersByName;
begin
  var Ma: TArray<TJSONValue>:= Kind(FCj, 'migrate-applied');
  Assert.IsTrue((Applied(Ma, 'pcrDefault', 'ncrDefault') = 1) and (Applied(Ma, 'pcrAdded', 'ncrAdded') = 1) and
    (Applied(Ma, 'pcrDefault', 'ncrNone') = 0), Show(Ma));
end;

procedure TDLT2c3OldPlatformEnumTest.C3_SqlWaitNoItem;
begin
  var Ma: TArray<TJSONValue>:= Kind(FCj, 'migrate-applied');
  var Mc: TArray<TJSONValue>:= Kind(FCj, 'migrate-check');
  var N: Integer:= 0;
  for var E: TJSONValue in Ma + Mc do
    if SameText(TCA.Str(E, 'path'), 'pcrSQLWait') or TCA.Rx(TCA.Str(E, 'text'), 'pcrSQLWait') then
      Inc(N);
  Assert.AreEqual(0, N, Show(Ma));
end;

procedure TDLT2c3OldPlatformEnumTest.C4_OldOnlyEnumRuleCheck;
begin
  var Ma: TArray<TJSONValue>:= Kind(FCj, 'migrate-applied');
  var Mc: TArray<TJSONValue>:= Kind(FCj, 'migrate-check');
  Assert.IsTrue((CountWhere(Mc, 0, 'TGoneCursor resolves in no supplied index') = 1) and (Applied(Ma, 'gcoWait', 'ngnWait') = 0), Texts(Mc));
end;

procedure TDLT2c3OldPlatformEnumTest.F1_FlagParsed;
begin
  Assert.IsTrue((FFCode = 0) and (FFj <> nil), FFOut);
end;

procedure TDLT2c3OldPlatformEnumTest.F2_SqlWaitMaps;
begin
  var Ma: TArray<TJSONValue>:= Kind(FFj, 'migrate-applied');
  Assert.AreEqual(1, Applied(Ma, 'pcrSQLWait', 'ncrSQLWait'), Show(Ma));
end;

procedure TDLT2c3OldPlatformEnumTest.F3_ByNameNeverOrdinal;
begin
  var Ma: TArray<TJSONValue>:= Kind(FFj, 'migrate-applied');
  var NoneCount: Integer:= 0;
  for var E: TJSONValue in Ma do
    if SameText(TCA.Str(E, 'value'), 'ncrNone') then
      Inc(NoneCount);
  Assert.IsTrue((Applied(Ma, 'pcrDefault', 'ncrDefault') = 1) and (Applied(Ma, 'pcrHourGlass', 'ncrHourGlass') = 1) and (NoneCount = 0), Show(Ma));
end;

procedure TDLT2c3OldPlatformEnumTest.F4_AddedMaps;
begin
  var Ma: TArray<TJSONValue>:= Kind(FFj, 'migrate-applied');
  Assert.AreEqual(1, Applied(Ma, 'pcrAdded', 'ncrAdded'), Show(Ma));
end;

procedure TDLT2c3OldPlatformEnumTest.F5_OldOnlyEnumMaps;
begin
  var Ma: TArray<TJSONValue>:= Kind(FFj, 'migrate-applied');
  Assert.AreEqual(1, Applied(Ma, 'gcoWait', 'ngnWait'), Show(Ma));
end;

procedure TDLT2c3OldPlatformEnumTest.F6_UnmatchedMemberCheck;
begin
  var Ma: TArray<TJSONValue>:= Kind(FFj, 'migrate-applied');
  var Mc: TArray<TJSONValue>:= Kind(FFj, 'migrate-check');
  var N: Integer:= 0;
  for var E: TJSONValue in Mc do
  begin
    var T: string:= TCA.Str(E, 'text');
    if (Line(E) > 0) and TCA.Rx(T, 'pcrOther') and TCA.Rx(T, 'no counterpart') and TCA.Rx(T, '#migrate pcrOther -> <member>') then
      Inc(N);
  end;
  Assert.IsTrue((N = 1) and (Applied(Ma, 'pcrOther', '') = 0), Texts(Mc));
end;

procedure TDLT2c3OldPlatformEnumTest.F7_OldIndexNeverTarget;
begin
  var Ma: TArray<TJSONValue>:= Kind(FFj, 'migrate-applied');
  var Mc: TArray<TJSONValue>:= Kind(FFj, 'migrate-check');
  var Only: Integer:= 0;
  for var E: TJSONValue in Ma do
    if SameText(TCA.Str(E, 'value'), 'TOnlyInOld') then
      Inc(Only);
  Assert.IsTrue((CountWhere(Mc, 1, 'TStuckOld') >= 1) and (CountWhere(Mc, 0, 'TOnlyInOld resolves in no supplied index') = 1) and (Only = 0), Texts(Mc));
end;

procedure TDLT2c3OldPlatformEnumTest.F8_NoGoneCursorComplaint;
begin
  var Mc: TArray<TJSONValue>:= Kind(FFj, 'migrate-check');
  Assert.AreEqual(0, CountWhere(Mc, 2, 'TGoneCursor resolves in no supplied index'), Texts(Mc));
end;

procedure TDLT2c3OldPlatformEnumTest.E1_ExplicitLinesWin;
begin
  var Ma: TArray<TJSONValue>:= Kind(FEj, 'migrate-applied');
  Assert.IsTrue((Applied(Ma, 'pcrOther', 'ncrNone') = 1) and (Applied(Ma, 'pcrSQLWait', 'ncrHourGlass') = 1) and
    (Applied(Ma, 'pcrSQLWait', 'ncrSQLWait') = 0), Show(Ma));
end;

procedure TDLT2c3OldPlatformEnumTest.E2_NoMemberWarning;
begin
  var Mc: TArray<TJSONValue>:= Kind(FEj, 'migrate-check');
  Assert.AreEqual(0, CountWhere(Mc, 2, 'no counterpart'), Texts(Mc));
end;

procedure TDLT2c3OldPlatformEnumTest.A1_ApplyExit0;
begin
  Assert.AreEqual(0, FACode, FAOut);
end;

procedure TDLT2c3OldPlatformEnumTest.A2_MappedMembersWritten;
begin
  Assert.IsTrue(FAText.Contains('C:= ncrDefault;') and FAText.Contains('C:= ncrHourGlass;') and FAText.Contains('C:= ncrSQLWait;') and
    FAText.Contains('C:= ncrAdded;') and FAText.Contains('G:= ngnWait;'), FAText);
end;

procedure TDLT2c3OldPlatformEnumTest.A3_UnmatchedStays;
begin
  Assert.IsTrue(FAText.Contains('C:= pcrOther;') and FAText.Contains('S: TStuckOld;'), FAText);
end;

procedure TDLT2c3OldPlatformEnumTest.A4_CommentUntouched;
begin
  Assert.IsTrue(FAText.Contains('{ pcrDefault stays in this comment }'), FAText);
end;

procedure TDLT2c3OldPlatformEnumTest.A5_UsesGainsCurPlat;
begin
  Assert.IsTrue(TCA.Rx(FAText, '\bCurPlat\b') and not TCA.Rx(FAText, '\bOldPlatDb\b'), FAText);
end;

procedure TDLT2c3OldPlatformEnumTest.A6_OldIndexNotWritten;
begin
  Assert.IsTrue(FAOldIntact, 'old-platform index mtime and length unchanged');
end;

procedure TDLT2c3OldPlatformEnumTest.R1_MissingIndexExit2;
begin
  Assert.IsTrue((FRCode = 2) and TCA.Rx(FROut, '--old-platform-db'), FROut);
end;

procedure TDLT2c3OldPlatformEnumTest.R2_NothingWritten;
begin
  Assert.IsTrue(FRText.Contains('C:= pcrSQLWait;'), 'unit unchanged');
end;

procedure TDLT2c3OldPlatformEnumTest.G1_CapabilityEnumMap;
begin
  Assert.IsTrue(TCA.Node(FIj, 'capabilities.old_platform_enum_map') is TJSONTrue, Copy(FInfoOut, 1, 300));  // dl:ok large-magic-number@914f, magic-literal@914f -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3OldPlatformEnumTest);

end.
