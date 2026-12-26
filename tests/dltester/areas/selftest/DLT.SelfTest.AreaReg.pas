unit DLT.SelfTest.AreaReg;

/// <summary>Area-registration guard of the tester (AREAREG25): an area folder, or a fixture unit inside one, that is
/// not explicitly wired in is silently found 0 times, so the guard names it.</summary>
/// <remarks>Why (IDESETTINGS24, v240houseprofb24): DLTester1.dpr links an area only through one explicit
/// 'DLT.Area.X in ''areas\x\...''' line, and an area unit runs a fixture only through its uses list. A folder with no
/// dpr line, or a fixture unit its area unit never uses, is not compiled in: DUnitX finds nothing, no test fails, the
/// run reads green. Three checks: (a) every folder under tests\dltester\areas has its DLT.Area.* unit listed in
/// DLTester1.dpr; (b) every unit of an area folder that declares a fixture is named in its area unit, and every fixture
/// class is given to RegisterTestFixture (the linker drops a class nobody names); (c) a battery
/// run report (a results.tsv, see DLT.Results) shows at least one PASS/FAIL line for every area folder, unless the
/// folder is listed in tests\dltester\AREAREG-ALLOW.tsv (folder TAB reason, # starts a comment; a reason is required).
/// (c) reads the file named by the environment variable DLTESTER_AREAREG_REPORT, which DLBattery.exe sets for the
/// final areareg pass of a full run; without it the check says so and passes (a filtered run has no full report).
/// There is one tester exe today (DLTester1.dpr); a DLTesterN.dpr is checked the same way once it exists.
/// Category selftest; no process is spawned. Positive controls plant a folder, a fixture unit and a report.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>Pure helpers of the area-registration guard (public so the positive controls reuse them).</summary>
  TDLAreaReg = class
  public
    /// <summary>The area units (DLT.Area.*) found in an area folder.</summary>
    /// <param name="pFolderPath">Absolute folder path.</param>
    /// <returns>Unit names without extension.</returns>
    class function AreaUnits(const pFolderPath: string): TArray<string>; static;
    /// <summary>Check (a): folders of pAreasDir (that declare a fixture) whose area unit is missing or not listed in the tester .dpr text.</summary>
    /// <param name="pDprText">Text of DLTester1.dpr.</param>
    /// <param name="pAreasDir">The areas folder.</param>
    /// <returns>One entry per offender: folder(reason).</returns>
    class function UnlistedAreas(const pDprText, pAreasDir: string): TArray<string>; static;
    /// <summary>Check (b): fixture units of an area folder that its area unit never names.</summary>
    /// <param name="pAreasDir">The areas folder.</param>
    /// <returns>One entry per offender: folder\File.pas.</returns>
    class function UnusedFixtureUnits(const pAreasDir: string): TArray<string>; static;
    /// <summary>Check (b), second half: fixture classes of the area units that no RegisterTestFixture names.</summary>
    /// <param name="pAreasDir">The areas folder; only the units directly in an area folder are read, not its test data.</param>
    /// <returns>One entry per offender: folder\File.pas(TClass).</returns>
    class function UnregisteredFixtures(const pAreasDir: string): TArray<string>; static;
    /// <summary>The allow-list of areas that may run 0 tests.</summary>
    /// <param name="pText">File text: folder TAB reason per line; # comments and blank lines ignored.</param>
    /// <returns>Dictionary folder (lower case) -> reason; the caller frees it. A line without a reason maps to ''.</returns>
    class function ParseAllowList(const pText: string): TDictionary<string, string>; static;
    /// <summary>Areas (lower case) that have a PASS or FAIL test line in a results report.</summary>
    /// <param name="pReport">results.tsv text (column 4 = area, column 6 = outcome).</param>
    /// <returns>The set as a dictionary (value unused); the caller frees it.</returns>
    class function AreasWithTests(const pReport: string): TDictionary<string, Boolean>; static;
    /// <summary>Check (c): area folders that ran no test in the report and are not allowed.</summary>
    /// <param name="pReport">results.tsv text.</param>
    /// <param name="pAreasDir">The areas folder.</param>
    /// <param name="pAllowText">Allow-list file text.</param>
    /// <returns>One entry per offender; an allow-list line without a reason is an offender too. An empty report offends.</returns>
    class function ZeroRunAreas(const pReport, pAreasDir, pAllowText: string): TArray<string>; static;
  end;

  /// <summary>The guard itself, over the real repository, plus its positive controls.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLAreaRegCases = class
  public
    /// <summary>(a) every area folder has its area unit listed in DLTester1.dpr.</summary>
    [Test] procedure EveryAreaFolderIsListedInTheDpr;
    /// <summary>(b) every fixture unit of an area folder is used by its area unit.</summary>
    [Test] procedure EveryFixtureUnitIsUsedByItsAreaUnit;
    /// <summary>(b) every fixture class of an area unit is registered.</summary>
    [Test] procedure EveryFixtureClassIsRegistered;
    /// <summary>(c) the battery report (when given) has tests for every area folder or an allow-list reason.</summary>
    [Test] procedure NoAreaRanZeroTestsInTheBatteryReport;
    /// <summary>Positive control: a planted folder missing from the dpr text is reported, a listed one is not.</summary>
    [Test] procedure PlantedUnlistedAreaIsRed;
    /// <summary>Positive control: a planted fixture unit the area unit does not use is reported, a used one is not.</summary>
    [Test] procedure PlantedUnusedFixtureUnitIsRed;
    /// <summary>Positive control: of two planted fixture classes the one without RegisterTestFixture is reported.</summary>
    [Test] procedure PlantedUnregisteredFixtureIsRed;
    /// <summary>Positive control: a planted report without an area is red, allowed with a reason is green, allowed without is red.</summary>
    [Test] procedure PlantedZeroRunAreaIsRed;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  DLT.Paths,
  DLT.SelfTest.ZeroArea,
  DLT.WorkDir;

const
  DPR_REL = 'tests\dltester\DLTester1.dpr';
  AREAS_REL = 'tests\dltester\areas';
  ALLOW_REL = 'tests\dltester\AREAREG-ALLOW.tsv';
  REPORT_ENV = 'DLTESTER_AREAREG_REPORT';
  COL_AREA = 3;
  COL_OUTCOME = 5;
  FIXTURE_MARK = '[Test' + 'Fixture';
  { the attribute, further attributes and comments, then the class name }
  FIXTURE_CLASS = '\[TestFixture[^\]]*\](?:\s*(?:\[[^\]]*\]|//[^\r\n]*|\{[^}]*\}))*\s*(\w+)(?:<[^>]*>)?\s*=\s*class';
  MAX_LISTED = 40;  { offenders spelled out in a failure message }

function ReadAscii(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ANSI);
end;

function Join(const pItems: TArray<string>): string;
var
  vI, vShown: Integer;
begin
  Result:= '';
  vShown:= Min(Length(pItems), MAX_LISTED);
  for vI:= 0 to vShown - 1 do
    Result:= Result + (if vI > 0 then ', ' else '') + pItems[vI];  // dl:ok concat-in-loop -- REVIEWED 2026-12-23 AREAREG25: at most MAX_LISTED short names in a failure message
  if Length(pItems) > vShown then Result:= Result + Format(' ... (+%d more)', [Length(pItems) - vShown]);
end;

function FolderNames(const pAreasDir: string): TArray<string>;
var
  vDir: string;
begin
  Result:= nil;
  for vDir in TDirectory.GetDirectories(pAreasDir) do
    Result:= Result + [ExtractFileName(vDir)];
end;

{ a folder of data only (PARITY.tsv ...) or of helpers is not an area: it needs an area unit only when a unit declares a fixture }
function HasFixtureUnit(const pFolderPath: string): Boolean;
var
  vFile: string;
begin
  Result:= False;
  for vFile in TDirectory.GetFiles(pFolderPath, '*.pas') do
    if ReadAscii(vFile).Contains('[TestFixture') then Exit(True);
end;

function NamesUnit(const pText, pUnit: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '\b' + TRegEx.Escape(pUnit) + '\b');
end;

{ ---- helpers ---- }

class function TDLAreaReg.AreaUnits(const pFolderPath: string): TArray<string>;
var
  vFile: string;
begin
  Result:= nil;
  for vFile in TDirectory.GetFiles(pFolderPath, 'DLT.Area.*.pas') do
    Result:= Result + [TPath.GetFileNameWithoutExtension(vFile)];
end;

class function TDLAreaReg.UnlistedAreas(const pDprText, pAreasDir: string): TArray<string>;
var
  vFolder, vUnit: string;
  vUnits: TArray<string>;
begin
  Result:= nil;
  for vFolder in FolderNames(pAreasDir) do
  begin
    vUnits:= AreaUnits(TPath.Combine(pAreasDir, vFolder));
    if Length(vUnits) = 0 then
    begin
      if HasFixtureUnit(TPath.Combine(pAreasDir, vFolder)) then Result:= Result + [vFolder + '(fixtures but no DLT.Area.* unit)'];
    end
    else
      for vUnit in vUnits do
        if not TRegEx.IsMatch(pDprText, '\b' + TRegEx.Escape(vUnit) + ' in ''areas\\' + TRegEx.Escape(vFolder) + '\\', [roIgnoreCase]) then
          Result:= Result + [vFolder + '(' + vUnit + ' not in the dpr)'];
  end;
end;

class function TDLAreaReg.UnusedFixtureUnits(const pAreasDir: string): TArray<string>;
var
  vFolder, vFile, vArea, vAreaText, vUnit: string;
  vUnits: TArray<string>;
begin
  Result:= nil;
  for vFolder in FolderNames(pAreasDir) do
  begin
    vUnits:= AreaUnits(TPath.Combine(pAreasDir, vFolder));
    if Length(vUnits) = 0 then Continue;  { reported by check (a) }
    vAreaText:= '';
    for vArea in vUnits do
      vAreaText:= vAreaText + ReadAscii(TPath.Combine(TPath.Combine(pAreasDir, vFolder), vArea + '.pas'));
    for vFile in TDirectory.GetFiles(TPath.Combine(pAreasDir, vFolder), '*.pas') do
    begin
      vUnit:= TPath.GetFileNameWithoutExtension(vFile);
      if vUnit.StartsWith('DLT.Area.') then Continue;
      if ReadAscii(vFile).Contains('[TestFixture') and not NamesUnit(vAreaText, vUnit) then
        Result:= Result + [vFolder + '\' + ExtractFileName(vFile)];
    end;
  end;
end;

class function TDLAreaReg.UnregisteredFixtures(const pAreasDir: string): TArray<string>;
var
  vFolder, vFile, vText: string;
begin
  Result:= nil;
  for vFolder in FolderNames(pAreasDir) do
    for vFile in TDirectory.GetFiles(TPath.Combine(pAreasDir, vFolder), '*.pas') do
    begin
      vText:= ReadAscii(vFile);
      if not vText.Contains(FIXTURE_MARK) then Continue;
      for var vClass: TMatch in TRegEx.Matches(vText, FIXTURE_CLASS, [roSingleLine]) do
        if not TRegEx.IsMatch(vText, '\bRegisterTestFixture\s*\(\s*' + vClass.Groups[1].Value + '\s*[,)<]', [roIgnoreCase]) then  // dl:ok regex-created-in-loop -- REVIEWED 2026-12-25 W3-1: the pattern holds the class name, another one on every pass
          Result:= Result + [Format('%s\%s(%s)', [vFolder, ExtractFileName(vFile), vClass.Groups[1].Value])];
    end;
end;

class function TDLAreaReg.ParseAllowList(const pText: string): TDictionary<string, string>;
var
  vLine, vTrim: string;
  vTab: Integer;
begin
  Result:= TDictionary<string, string>.Create;
  for vLine in pText.Split([#10]) do
  begin
    vTrim:= Trim(vLine);
    if (vTrim = '') or vTrim.StartsWith('#') then Continue;
    vTab:= vTrim.IndexOf(#9);
    if vTab < 0 then
      Result.AddOrSetValue(vTrim.ToLower, '')
    else
      Result.AddOrSetValue(Copy(vTrim, 1, vTab).ToLower, Trim(Copy(vTrim, vTab + 2, MaxInt)));
  end;
end;

class function TDLAreaReg.AreasWithTests(const pReport: string): TDictionary<string, Boolean>;
var
  vLine: string;
  vCols: TArray<string>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for vLine in pReport.Split([#10]) do
  begin
    vCols:= vLine.TrimRight([#13]).Split([#9]);
    if Length(vCols) <= COL_OUTCOME then Continue;  { RUN-START / RUN-END frame lines are shorter }
    if (vCols[COL_OUTCOME] = 'PASS') or (vCols[COL_OUTCOME] = 'FAIL') then
      Result.AddOrSetValue(vCols[COL_AREA].ToLower, True);
  end;
end;

class function TDLAreaReg.ZeroRunAreas(const pReport, pAreasDir, pAllowText: string): TArray<string>;
var
  vRan: TDictionary<string, Boolean>;
  vAllow: TDictionary<string, string>;
  vPair: TPair<string, string>;
  vFolder, vFile, vCat: string;
  vHit: Boolean;
begin
  Result:= nil;
  vRan:= AreasWithTests(pReport);
  vAllow:= ParseAllowList(pAllowText);
  try
    if vRan.Count = 0 then
    begin
      Result:= ['the report holds no PASS/FAIL test line at all'];
      Exit;
    end;
    for vPair in vAllow do
      if vPair.Value = '' then Result:= Result + [vPair.Key + '(allow-list line without a reason)'];
    for vFolder in FolderNames(pAreasDir) do
    begin
      if not HasFixtureUnit(TPath.Combine(pAreasDir, vFolder)) then Continue;  { data-only / helper folder: no test expected }
      vHit:= vRan.ContainsKey(vFolder.ToLower) or vAllow.ContainsKey(vFolder.ToLower);
      if not vHit then
        for vFile in TDirectory.GetFiles(TPath.Combine(pAreasDir, vFolder), '*.pas') do
        begin
          for vCat in TDLZeroArea.CategoriesInText(ReadAscii(vFile)) do
            vHit:= vHit or vRan.ContainsKey(vCat);
          if vHit then Break;
        end;
      if not vHit then Result:= Result + [vFolder + '(ran 0 tests, not in AREAREG-ALLOW.tsv)'];
    end;
  finally
    vAllow.Free;
    vRan.Free;
  end;
end;

{ ---- the guard ---- }

procedure TDLAreaRegCases.EveryAreaFolderIsListedInTheDpr;
var
  vOffenders: TArray<string>;
begin
  vOffenders:= TDLAreaReg.UnlistedAreas(ReadAscii(TDLPaths.Repo(DPR_REL)), TDLPaths.Repo(AREAS_REL));
  Assert.AreEqual<Integer>(0, Length(vOffenders),
    'area folder(s) not wired into DLTester1.dpr (found 0 times, silently): ' + Join(vOffenders));
end;

procedure TDLAreaRegCases.EveryFixtureUnitIsUsedByItsAreaUnit;
var
  vOffenders: TArray<string>;
begin
  vOffenders:= TDLAreaReg.UnusedFixtureUnits(TDLPaths.Repo(AREAS_REL));
  Assert.AreEqual<Integer>(0, Length(vOffenders),
    'fixture unit(s) its area unit never uses (not compiled in, found 0 times): ' + Join(vOffenders));
end;

procedure TDLAreaRegCases.EveryFixtureClassIsRegistered;
var
  vOffenders: TArray<string>;
begin
  vOffenders:= TDLAreaReg.UnregisteredFixtures(TDLPaths.Repo(AREAS_REL));
  Assert.AreEqual<Integer>(0, Length(vOffenders),
    'fixture class(es) without TDUnitX.RegisterTestFixture (found 0 times, silently): ' + Join(vOffenders));
end;

procedure TDLAreaRegCases.NoAreaRanZeroTestsInTheBatteryReport;
var
  vReport, vAllow: string;
  vOffenders: TArray<string>;
begin
  vReport:= GetEnvironmentVariable(REPORT_ENV);
  if (vReport = '') or not TFile.Exists(vReport) then
  begin
    Assert.Pass(REPORT_ENV + ' not set (or no such file): no full battery report to check in this run');
    Exit;
  end;
  vAllow:= '';
  if TFile.Exists(TDLPaths.Repo(ALLOW_REL)) then vAllow:= ReadAscii(TDLPaths.Repo(ALLOW_REL));
  vOffenders:= TDLAreaReg.ZeroRunAreas(TDLWorkDir.ReadShared(vReport), TDLPaths.Repo(AREAS_REL), vAllow);
  Assert.AreEqual<Integer>(0, Length(vOffenders), 'area(s) that ran 0 tests in the battery report: ' + Join(vOffenders));
end;

procedure TDLAreaRegCases.PlantedUnlistedAreaIsRed;
var
  vDir, vAreas: string;
  vOff: TArray<string>;
begin
  vDir:= TDLWorkDir.New('areareg');
  try
    vAreas:= TPath.Combine(vDir, 'areas');
    TDirectory.CreateDirectory(TPath.Combine(vAreas, 'plantx'));
    TFile.WriteAllText(TPath.Combine(TPath.Combine(vAreas, 'plantx'), 'DLT.Area.PlantX.pas'), 'unit DLT.Area.PlantX;', TEncoding.ANSI);
    TDirectory.CreateDirectory(TPath.Combine(vAreas, 'plantnounit'));
    TFile.WriteAllText(TPath.Combine(TPath.Combine(vAreas, 'plantnounit'), 'DLT.PlantN.Fix.pas'), '[Test' + 'Fixture] TX = class end;', TEncoding.ANSI);
    TDirectory.CreateDirectory(TPath.Combine(vAreas, 'plantdataonly'));
    TFile.WriteAllText(TPath.Combine(TPath.Combine(vAreas, 'plantdataonly'), 'PARITY.tsv'), 'x', TEncoding.ANSI);
    vOff:= TDLAreaReg.UnlistedAreas('  DLT.Area.Other in ''areas\other\DLT.Area.Other.pas'',', vAreas);
    Assert.AreEqual<Integer>(2, Length(vOff), 'planted unlisted area and planted fixture folder without an area unit are reported, a data-only folder is not: ' + Join(vOff));
    vOff:= TDLAreaReg.UnlistedAreas('  DLT.Area.PlantX in ''areas\plantx\DLT.Area.PlantX.pas'',', vAreas);
    Assert.AreEqual<Integer>(1, Length(vOff), 'a listed area is not reported: ' + Join(vOff));
    Assert.IsTrue(vOff[0].StartsWith('plantnounit'));
  finally
    TDLWorkDir.Drop(vDir);
  end;
end;

procedure TDLAreaRegCases.PlantedUnusedFixtureUnitIsRed;
const
  FIXTURE = 'unit DLT.PlantY.Used; [Test' + 'Fixture] TX = class end;';
var
  vDir, vFolder: string;
  vOff: TArray<string>;
begin
  vDir:= TDLWorkDir.New('areareg');
  try
    vFolder:= TPath.Combine(TPath.Combine(vDir, 'areas'), 'planty');
    TDirectory.CreateDirectory(vFolder);
    TFile.WriteAllText(TPath.Combine(vFolder, 'DLT.Area.PlantY.pas'), 'unit DLT.Area.PlantY; uses DLT.PlantY.Used;', TEncoding.ANSI);
    TFile.WriteAllText(TPath.Combine(vFolder, 'DLT.PlantY.Used.pas'), FIXTURE, TEncoding.ANSI);
    TFile.WriteAllText(TPath.Combine(vFolder, 'DLT.PlantY.Forgotten.pas'), StringReplace(FIXTURE, 'Used', 'Forgotten', []), TEncoding.ANSI);
    TFile.WriteAllText(TPath.Combine(vFolder, 'DLT.PlantY.Helper.pas'), 'unit DLT.PlantY.Helper;', TEncoding.ANSI);
    vOff:= TDLAreaReg.UnusedFixtureUnits(TPath.Combine(vDir, 'areas'));
    Assert.AreEqual<Integer>(1, Length(vOff), 'only the forgotten fixture unit is reported: ' + Join(vOff));
    Assert.AreEqual<string>('planty\DLT.PlantY.Forgotten.pas', vOff[0]);
  finally
    TDLWorkDir.Drop(vDir);
  end;
end;

procedure TDLAreaRegCases.PlantedUnregisteredFixtureIsRed;
const
  TWO = 'unit DLT.PlantZ.Two; [Test' + 'Fixture] [Category(''plantz'')] TSeen = class end; [Test' + 'Fixture] TLost = class end; ' +
    'initialization TDUnitX.RegisterTestFixture(TSeen);';
var
  vDir, vFolder: string;
  vOff: TArray<string>;
begin
  vDir:= TDLWorkDir.New('areareg');
  try
    vFolder:= TPath.Combine(TPath.Combine(vDir, 'areas'), 'plantz');
    TDirectory.CreateDirectory(vFolder);
    TFile.WriteAllText(TPath.Combine(vFolder, 'DLT.PlantZ.Two.pas'), TWO, TEncoding.ANSI);
    vOff:= TDLAreaReg.UnregisteredFixtures(TPath.Combine(vDir, 'areas'));
    Assert.AreEqual<string>('plantz\DLT.PlantZ.Two.pas(TLost)', Join(vOff));
  finally
    TDLWorkDir.Drop(vDir);
  end;
end;

procedure TDLAreaRegCases.PlantedZeroRunAreaIsRed;
const
  LINE = '2026-12-23T00:00:00'#9'r1'#9'x.exe'#9'%s'#9'T.A'#9'%s'#9'1'#9'm';
var
  vDir, vAreas, vReport: string;
begin
  vDir:= TDLWorkDir.New('areareg');
  try
    vAreas:= TPath.Combine(vDir, 'areas');
    TDirectory.CreateDirectory(TPath.Combine(vAreas, 'ran'));
    TDirectory.CreateDirectory(TPath.Combine(vAreas, 'silent'));
    TDirectory.CreateDirectory(TPath.Combine(vAreas, 'dataonly'));
    TFile.WriteAllText(TPath.Combine(TPath.Combine(vAreas, 'ran'), 'DLT.Ran.Fix.pas'), '[Test' + 'Fixture] TX = class end;', TEncoding.ANSI);
    TFile.WriteAllText(TPath.Combine(TPath.Combine(vAreas, 'silent'), 'DLT.Silent.Fix.pas'), '[Test' + 'Fixture] TX = class end;', TEncoding.ANSI);
    vReport:= Format(LINE, ['ran', 'PASS']) + #13#10 + Format(LINE, ['silent', 'SKIP']) + #13#10;
    Assert.AreEqual<Integer>(1, Length(TDLAreaReg.ZeroRunAreas(vReport, vAreas, '')), 'silent area (only a SKIP line) is red; a folder without a fixture is not an area');
    Assert.AreEqual<Integer>(0, Length(TDLAreaReg.ZeroRunAreas(vReport, vAreas, 'silent'#9'ignored on purpose')), 'allowed with a reason is green');
    Assert.AreEqual<Integer>(1, Length(TDLAreaReg.ZeroRunAreas(vReport, vAreas, 'silent')), 'allowed without a reason is red');
    Assert.AreEqual<Integer>(1, Length(TDLAreaReg.ZeroRunAreas('', vAreas, 'silent'#9'x')), 'an empty report is red');
  finally
    TDLWorkDir.Drop(vDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLAreaRegCases);

end.
