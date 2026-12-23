unit DLT.SelfTest.ZeroArea;

/// <summary>Zero-test guard of the tester: FAILS when an area listed in DLTester1.dpr runs 0 tests under
/// -Include of its category, or when a test unit of such an area declares a fixture it never registers.</summary>
/// <remarks>Why (ZEROAREA, finding D12C): DUnitX finds a fixture from exactly two sources, the explicit
/// TDUnitX.RegisterTestFixture registry and a TRttiContext.GetTypes scan (UseRTTI, DUnitX.FixtureProvider). The scan
/// only sees classes the linker kept; a fixture class nothing references is smart-linked away, so a unit that is
/// listed in the manifest but never calls RegisterTestFixture contributes 0 tests and the area reads green.
/// This unit mirrors that discovery in-process (registry plus RTTI scan, class-level [Category], methods carrying
/// [Test] / [TestCase] / a case provider, not [Ignore]) and compares it with the categories each area folder
/// declares in its sources (folder name when it declares none). Category selftest; no process is spawned.
/// Positive controls: a planted empty category must be reported, a planted registered fixture must not.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>Pure helpers of the zero-test guard (public so the positive controls and area lanes can reuse them).</summary>
  TDLZeroArea = class
  public
    /// <summary>Tests per category (case-insensitive) as the DUnitX runner would discover them in this exe.</summary>
    /// <returns>Dictionary category -> test count; the caller frees it.</returns>
    class function CountByCategory: TDictionary<string, Integer>; static;
    /// <summary>The categories of pExpected that have no test in pCounts.</summary>
    class function EmptyCategories(const pExpected: TArray<string>; pCounts: TDictionary<string, Integer>): TArray<string>; static;
    /// <summary>Area folder names listed by the 'DLT.Area.X in areas\folder\...' lines of a tester .dpr text.</summary>
    class function DprAreaFolders(const pDprText: string): TArray<string>; static;
    /// <summary>The distinct categories (comma lists split, lower case) named by Category attributes that start a line (or follow other attributes on it), so a doc comment or string mentioning one does not count.</summary>
    class function CategoriesInText(const pText: string): TArray<string>; static;
    /// <summary>True when the text declares a TestFixture class but never calls RegisterTestFixture.</summary>
    class function HasUnregisteredFixture(const pText: string): Boolean; static;
  end;

  /// <summary>The guard itself, over the real area folders of the repository.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLZeroAreaCases = class
  public
    /// <summary>Every area listed in DLTester1.dpr has at least one test under each category its folder declares.</summary>
    [Test] procedure NoListedAreaRunsZeroTests;
    /// <summary>Every test unit of a listed area that declares a fixture also registers it.</summary>
    [Test] procedure NoListedAreaUnitLeavesAFixtureUnregistered;
    /// <summary>Positive control: a planted category with no fixture is reported empty; a planted registered one is not.</summary>
    [Test] procedure PlantedEmptyAreaIsRed;
    /// <summary>Positive control: source text with a fixture and no registration call is flagged; with the call it is not.</summary>
    [Test] procedure PlantedUnregisteredFixtureTextIsRed;
  end;

  /// <summary>Planted fixture (category zeroareaplant) so the positive control has a non-empty category to pass.</summary>
  [TestFixture]
  [Category('zeroareaplant')]
  TDLZeroAreaPlant = class
  public
    /// <summary>The one test that makes category zeroareaplant non-empty.</summary>
    [Test] procedure Present;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Rtti,
  DLT.Paths;

const
  PLANT_EMPTY = 'zeroareaplantempty';
  PLANT_FULL = 'zeroareaplant';
  DPR_REL = 'tests\dltester\DLTester1.dpr';
  AREAS_REL = 'tests\dltester\areas\';
  MAX_LISTED = 40;  { offenders spelled out in a failure message }

{ ---- discovery ---- }

function CountTestMethods(pType: TRttiType): Integer;
var
  vMethod: TRttiMethod;
  vAttr: TCustomAttribute;
  vTest, vIgnore: Boolean;
begin
  Result:= 0;
  for vAttr in pType.GetAttributes do
    if vAttr is IgnoreAttribute then Exit;
  for vMethod in pType.GetMethods do
  begin
    vTest:= False;
    vIgnore:= False;
    for vAttr in vMethod.GetAttributes do
      if vAttr is TestAttribute then vTest:= vTest or TestAttribute(vAttr).Enabled
      else if (vAttr is CustomTestCaseAttribute) or (vAttr is TestCaseProviderAttribute) then vTest:= True
      else if vAttr is IgnoreAttribute then vIgnore:= True;
    if vTest and not vIgnore then Inc(Result);
  end;
end;

function IsFixtureClass(pType: TRttiType): Boolean;
var
  vAttr: TCustomAttribute;
begin
  Result:= False;
  for vAttr in pType.GetAttributes do
    if vAttr is TestFixtureAttribute then Exit(True);
end;

procedure AddCategories(pCounts: TDictionary<string, Integer>; pType: TRttiType; const pTests: Integer);
var
  vAttr: TCustomAttribute;
  vCat: string;
  vPrev: Integer;
begin
  for vAttr in pType.GetAttributes do
    if vAttr is CategoryAttribute then
      for vCat in CategoryAttribute(vAttr).Category.Split([',']) do
      begin
        if not pCounts.TryGetValue(Trim(vCat).ToLower, vPrev) then vPrev:= 0;
        pCounts.AddOrSetValue(Trim(vCat).ToLower, vPrev + pTests);
      end;
  { a [Category] on a test method (DUnitX runs it under -Include too): one test per such method }
  if pTests > 0 then
    for var vMethod: TRttiMethod in pType.GetMethods do
      for vAttr in vMethod.GetAttributes do
        if vAttr is CategoryAttribute then
          for vCat in CategoryAttribute(vAttr).Category.Split([',']) do
          begin
            if not pCounts.TryGetValue(Trim(vCat).ToLower, vPrev) then vPrev:= 0;
            pCounts.AddOrSetValue(Trim(vCat).ToLower, vPrev + 1);
          end;
end;

class function TDLZeroArea.CountByCategory: TDictionary<string, Integer>;
var
  vCtx: TRttiContext;
  vType: TRttiType;
  vSeen: TDictionary<TClass, Integer>;
  vPair: TPair<TClass, string>;
  vSeenPair: TPair<TClass, Integer>;
begin
  Result:= TDictionary<string, Integer>.Create;
  vSeen:= TDictionary<TClass, Integer>.Create;
  vCtx:= TRttiContext.Create;
  try
    for vPair in TDUnitX.RegisteredFixtures do
      vSeen.AddOrSetValue(vPair.Key, 0);
    for vType in vCtx.GetTypes do   { the UseRTTI scan of DUnitX.FixtureProvider }
      if (vType.TypeKind = TTypeKind.tkClass) and (vType is TRttiInstanceType) and
         not TRttiInstanceType(vType).MetaclassType.InheritsFrom(TPersistent) and
         IsFixtureClass(vType) then
        vSeen.AddOrSetValue(TRttiInstanceType(vType).MetaclassType, 0);
    for vSeenPair in vSeen do
    begin
      vType:= vCtx.GetType(vSeenPair.Key);
      if vType <> nil then AddCategories(Result, vType, CountTestMethods(vType));
    end;
  finally
    vSeen.Free;
    vCtx.Free;
  end;
end;

class function TDLZeroArea.EmptyCategories(const pExpected: TArray<string>; pCounts: TDictionary<string, Integer>): TArray<string>;
var
  vCat: string;
  vN: Integer;
begin
  Result:= nil;
  for vCat in pExpected do
    if not pCounts.TryGetValue(vCat.ToLower, vN) or (vN <= 0) then
      Result:= Result + [vCat];
end;

class function TDLZeroArea.DprAreaFolders(const pDprText: string): TArray<string>;
var
  vM: TMatch;
begin
  Result:= nil;
  vM:= TRegEx.Match(pDprText, 'DLT\.Area\.\w+ in ''areas\\(\w+)\\');
  while vM.Success do
  begin
    Result:= Result + [vM.Groups[1].Value];
    vM:= vM.NextMatch;
  end;
end;

class function TDLZeroArea.CategoriesInText(const pText: string): TArray<string>;
var
  vM: TMatch;
  vCat, vLow: string;
  vSet: TList<string>;
begin
  vSet:= TList<string>.Create;
  try
    vM:= TRegEx.Match(pText, '(?m)^\s*(\[[^\]\r\n]*\]\s*)*?\[Category\(''([^'']+)''\)');
    while vM.Success do
    begin
      for vCat in vM.Groups[2].Value.Split([',']) do
      begin
        vLow:= Trim(vCat).ToLower;
        if (vLow <> '') and not vSet.Contains(vLow) then vSet.Add(vLow);
      end;
      vM:= vM.NextMatch;
    end;
    Result:= vSet.ToArray;
  finally
    vSet.Free;
  end;
end;

class function TDLZeroArea.HasUnregisteredFixture(const pText: string): Boolean;
begin
  Result:= pText.Contains('[TestFixture') and not pText.Contains('RegisterTestFixture');
end;

{ ---- the guard ---- }

function ReadAscii(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ANSI);
end;

function Join(const pItems: TArray<string>): string;
var
  vI, vShown: Integer;
begin
  Result:= '';
  vShown:= Length(pItems);
  if vShown > MAX_LISTED then vShown:= MAX_LISTED;
  for vI:= 0 to vShown - 1 do
    Result:= Result + (if vI > 0 then ', ' else '') + pItems[vI];
  if Length(pItems) > vShown then Result:= Result + Format(' ... (+%d more)', [Length(pItems) - vShown]);
end;

procedure TDLZeroAreaCases.NoListedAreaRunsZeroTests;
var
  vCounts: TDictionary<string, Integer>;
  vFolder, vFile, vPath: string;
  vExpected: TList<string>;
  vOffenders: TArray<string>;
  vCat: string;
  vEmpty: TArray<string>;
begin
  vCounts:= TDLZeroArea.CountByCategory;
  vExpected:= TList<string>.Create;
  try
    vOffenders:= nil;
    for vFolder in TDLZeroArea.DprAreaFolders(ReadAscii(TDLPaths.Repo(DPR_REL))) do
    begin
      vExpected.Clear;
      vPath:= TDLPaths.Repo(AREAS_REL + vFolder);
      for vFile in TDirectory.GetFiles(vPath, '*.pas') do
        for vCat in TDLZeroArea.CategoriesInText(ReadAscii(vFile)) do
          if not vExpected.Contains(vCat) then vExpected.Add(vCat);
      if vExpected.Count = 0 then vExpected.Add(vFolder.ToLower);  { no declared category: -Include <folder> must find tests }
      vEmpty:= TDLZeroArea.EmptyCategories(vExpected.ToArray, vCounts);
      if Length(vEmpty) > 0 then
        vOffenders:= vOffenders + [vFolder + '(' + Join(vEmpty) + ')'];
    end;
    Assert.AreEqual<Integer>(0, Length(vOffenders),
      'area(s) that run 0 tests (a silent 0 reads as green; register each fixture with an initialization TDUnitX.RegisterTestFixture): ' + Join(vOffenders));
  finally
    vExpected.Free;
    vCounts.Free;
  end;
end;

procedure TDLZeroAreaCases.NoListedAreaUnitLeavesAFixtureUnregistered;
var
  vFolder, vFile: string;
  vOffenders: TArray<string>;
begin
  vOffenders:= nil;
  for vFolder in TDLZeroArea.DprAreaFolders(ReadAscii(TDLPaths.Repo(DPR_REL))) do
    for vFile in TDirectory.GetFiles(TDLPaths.Repo(AREAS_REL + vFolder), '*.pas') do
      if TDLZeroArea.HasUnregisteredFixture(ReadAscii(vFile)) then
        vOffenders:= vOffenders + [vFolder + '\' + ExtractFileName(vFile)];
  Assert.AreEqual<Integer>(0, Length(vOffenders),
    'unit(s) declaring a fixture without TDUnitX.RegisterTestFixture: ' + Join(vOffenders));
end;

procedure TDLZeroAreaCases.PlantedEmptyAreaIsRed;
var
  vCounts: TDictionary<string, Integer>;
  vEmpty: TArray<string>;
begin
  vCounts:= TDLZeroArea.CountByCategory;
  try
    vEmpty:= TDLZeroArea.EmptyCategories([PLANT_EMPTY, PLANT_FULL], vCounts);
    Assert.AreEqual<Integer>(1, Length(vEmpty), 'only the planted empty category is reported');
    Assert.AreEqual<string>(PLANT_EMPTY, vEmpty[0]);
  finally
    vCounts.Free;
  end;
end;

procedure TDLZeroAreaCases.PlantedUnregisteredFixtureTextIsRed;
const
  DECL = '[Test' + 'Fixture] TX = class end;';
  CALL = 'initialization TDUnitX.Register' + 'TestFixture(TX);';
begin
  Assert.IsTrue(TDLZeroArea.HasUnregisteredFixture(DECL), 'fixture without a registration call is flagged');
  Assert.IsFalse(TDLZeroArea.HasUnregisteredFixture(DECL + CALL), 'fixture with the call is not flagged');
  Assert.AreEqual<Integer>(2, Length(TDLZeroArea.CategoriesInText('  [TestFixture] [Cate' + 'gory(''A, b'')]'#13#10'  [Cate' + 'gory(''a'')]'#13#10'// [Cate' + 'gory(''ignored'')]')), 'comma list split, duplicates folded');
end;

procedure TDLZeroAreaPlant.Present;
begin
  Assert.IsTrue(True);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLZeroAreaCases);
  TDUnitX.RegisterTestFixture(TDLZeroAreaPlant);

end.
