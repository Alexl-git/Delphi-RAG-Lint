unit DLT.T2c2.ConsumerContract;

/// <summary>The four consumer-facing contract items (INBOX 2.4, 2.6, 2.8): `query --exact` suppresses the
/// fuzzy fallback, `--name` accepts a dotted qualified name, `surface` lists ENUM members in declaration
/// order with ordinals, and `--quiet` / `--json` keep the config banner off stdout.</summary>
/// <remarks>Twin of tests\autotest\run_consumer_contract.ps1 (21 checks -> 21 tests, same expectations).
/// The runner ran the banner section from C:\Projects (a folder under a .drag-lint.json) with two
/// redirected process streams; here the banner is provoked by a .drag-lint.json written next to the
/// fixture and the in-process run captures stdout and stderr separately. Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_consumer_contract.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ConsumerContractTest = class
  strict private
    FIndexExit: Integer;
    FLoose: TJSONArray;
    FStrict: TJSONArray;
    FStill: TJSONArray;
    FQualified: TJSONArray;
    FBare: TJSONArray;
    FEnum: TJSONObject;
    FLoudJson: TArray<string>;
    FQuietJson: TArray<string>;
    FLoudText: TArray<string>;
    FQuietText: TArray<string>;
    function Q(pExtra: array of string; const pDb, pWork: string): TArray<string>;
    function ArrayLen(pArr: TJSONArray): Integer;
    function Cell(pArr: TJSONArray; const pName: string): string;
    function ValidJson(const pText: string): Boolean;
  public
    /// <summary>Indexes the fixture and runs every verb call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>2.4a without --exact a near-miss gets a suggestion.</summary>
    [Test] procedure NearMissGetsSuggestion;
    /// <summary>2.4a and it is labelled match_kind=fuzzy.</summary>
    [Test] procedure SuggestionLabelledFuzzy;
    /// <summary>2.4a with --exact the same query returns nothing.</summary>
    [Test] procedure ExactSuppressesFuzzy;
    /// <summary>2.4a --exact still returns a real hit.</summary>
    [Test] procedure ExactStillFindsRealHit;
    /// <summary>2.4a and labels it match_kind=exact.</summary>
    [Test] procedure ExactHitLabelledExact;
    /// <summary>2.4b a dotted --name resolves.</summary>
    [Test] procedure DottedNameResolves;
    /// <summary>2.4b it is the right symbol.</summary>
    [Test] procedure DottedNameRightSymbol;
    /// <summary>2.4b and an exact match, not a fuzzy consolation.</summary>
    [Test] procedure DottedNameIsExact;
    /// <summary>2.4b a bare name still resolves as before.</summary>
    [Test] procedure BareNameStillResolves;
    /// <summary>2.6 surface accepts an enum.</summary>
    [Test] procedure SurfaceAcceptsEnum;
    /// <summary>2.6 all three members are returned.</summary>
    [Test] procedure EnumHasThreeMembers;
    /// <summary>2.6 in declaration order.</summary>
    [Test] procedure EnumDeclarationOrder;
    /// <summary>2.6 ordinals are 0..N-1.</summary>
    [Test] procedure EnumOrdinals;
    /// <summary>2.6 each member carries its qualified name.</summary>
    [Test] procedure EnumMemberQualifiedName;
    /// <summary>2.8 text mode without --quiet the banner is emitted (de-vacuates the next checks).</summary>
    [Test] procedure TextBannerEmitted;
    /// <summary>2.8 text mode with --quiet the banner is gone.</summary>
    [Test] procedure TextQuietBannerGone;
    /// <summary>2.8 --json alone suppresses the banner.</summary>
    [Test] procedure JsonSuppressesBanner;
    /// <summary>2.8 --json --quiet the banner is gone.</summary>
    [Test] procedure JsonQuietBannerGone;
    /// <summary>2.8 stdout alone is valid JSON without --quiet.</summary>
    [Test] procedure StdoutJsonWithoutQuiet;
    /// <summary>2.8 stdout alone is valid JSON with --quiet.</summary>
    [Test] procedure StdoutJsonWithQuiet;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.T2c2.Common;

const
  UNIT_TEXT = '''
    unit ContractKit;

    interface

    type
      TAlignKind = (akLeft, akCenter, akRight);

      TWidget = class(TObject)
      private
        FAlign: TAlignKind;
      public
        property Align: TAlignKind read FAlign write FAlign;
      end;

    implementation

    end.
    ''';
  BANNER_MARK = 'loaded defaults';
  ENUM_MEMBERS: Integer = 3;

function TDLT2c2ConsumerContractTest.Q(pExtra: array of string; const pDb, pWork: string): TArray<string>;
begin
  // Result[0] = stdout, Result[1] = stderr of `query <pExtra> --db <pDb>`.
  var Args: TArray<string>:= ['query'];
  for var A: string in pExtra do
    Args:= Args + [A];
  Args:= Args + ['--db', pDb];
  var R: TDLRunResult:= TDLEngine.Run(Args, pWork);
  Result:= [R.StdOut, R.StdErr];
end;

function TDLT2c2ConsumerContractTest.ArrayLen(pArr: TJSONArray): Integer;
begin
  Result:= (if pArr = nil then 0 else pArr.Count);
end;

function TDLT2c2ConsumerContractTest.Cell(pArr: TJSONArray; const pName: string): string;
begin
  Result:= '';
  if (pArr <> nil) and (pArr.Count > 0) then
    pArr.Items[0].TryGetValue<string>(pName, Result);
end;

function TDLT2c2ConsumerContractTest.ValidJson(const pText: string): Boolean;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  Result:= V <> nil;
  V.Free;
end;

procedure TDLT2c2ConsumerContractTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ConsumerContract', Src);
  TC2.Put(Src, 'ContractKit.pas', UNIT_TEXT);
  var Db: string:= TPath.Combine(Dir, 'contract.sqlite');
  FIndexExit:= TC2.Index(Src, Db, Dir).ExitCode;
  FLoose:= TC2.JsonArr(Q(['--name', 'TWidgetX', '--json'], Db, Dir)[0]);
  FStrict:= TC2.JsonArr(Q(['--name', 'TWidgetX', '--exact', '--json'], Db, Dir)[0]);
  FStill:= TC2.JsonArr(Q(['--name', 'TWidget', '--exact', '--json'], Db, Dir)[0]);
  FQualified:= TC2.JsonArr(Q(['--name', 'ContractKit.TWidget', '--json'], Db, Dir)[0]);
  FBare:= TC2.JsonArr(Q(['--name', 'TWidget', '--json'], Db, Dir)[0]);
  FEnum:= TC2.Json(TDLEngine.Run(['surface', '--qname', 'ContractKit.TAlignKind', '--db', Db, '--format', 'json'], Dir).StdOut);
  // 2.8: a .drag-lint.json above the working directory gives the banner a reason to fire.
  var Cfg: string:= TPath.Combine(Dir, 'banner');
  TC2.Put(Cfg, '.drag-lint.json', '{}');
  FLoudJson:= Q(['--name', 'TWidget', '--json'], Db, Cfg);
  FQuietJson:= Q(['--name', 'TWidget', '--json', '--quiet'], Db, Cfg);
  FLoudText:= Q(['--name', 'TWidget'], Db, Cfg);
  FQuietText:= Q(['--name', 'TWidget', '--quiet'], Db, Cfg);
end;

procedure TDLT2c2ConsumerContractTest.TearDownFixture;
begin
  FLoose.Free;
  FStrict.Free;
  FStill.Free;
  FQualified.Free;
  FBare.Free;
  FEnum.Free;
end;

procedure TDLT2c2ConsumerContractTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLT2c2ConsumerContractTest.NearMissGetsSuggestion;
begin
  Assert.IsTrue(ArrayLen(FLoose) > 0, 'rows=' + ArrayLen(FLoose).ToString);
end;

procedure TDLT2c2ConsumerContractTest.SuggestionLabelledFuzzy;
begin
  Assert.AreEqual('fuzzy', Cell(FLoose, 'match_kind'), 'match_kind');
end;

procedure TDLT2c2ConsumerContractTest.ExactSuppressesFuzzy;
begin
  Assert.AreEqual(0, ArrayLen(FStrict), 'rows');
end;

procedure TDLT2c2ConsumerContractTest.ExactStillFindsRealHit;
begin
  Assert.AreEqual(1, ArrayLen(FStill), 'rows');
end;

procedure TDLT2c2ConsumerContractTest.ExactHitLabelledExact;
begin
  Assert.AreEqual('exact', Cell(FStill, 'match_kind'), 'match_kind');
end;

procedure TDLT2c2ConsumerContractTest.DottedNameResolves;
begin
  Assert.AreEqual(1, ArrayLen(FQualified), 'rows');
end;

procedure TDLT2c2ConsumerContractTest.DottedNameRightSymbol;
begin
  Assert.AreEqual('ContractKit.TWidget', Cell(FQualified, 'qualified_name'), 'qname');
end;

procedure TDLT2c2ConsumerContractTest.DottedNameIsExact;
begin
  Assert.AreEqual('exact', Cell(FQualified, 'match_kind'), 'match_kind');
end;

procedure TDLT2c2ConsumerContractTest.BareNameStillResolves;
begin
  Assert.AreEqual(1, ArrayLen(FBare), 'rows');
end;

procedure TDLT2c2ConsumerContractTest.SurfaceAcceptsEnum;
begin
  Assert.IsNotNull(FEnum, 'surface on an enum returned a JSON object');
end;

procedure TDLT2c2ConsumerContractTest.EnumHasThreeMembers;
begin
  Assert.IsNotNull(FEnum, 'surface object');
  Assert.AreEqual(ENUM_MEMBERS, FEnum.GetValue<TJSONArray>('members').Count, 'members');
end;

procedure TDLT2c2ConsumerContractTest.EnumDeclarationOrder;
begin
  Assert.IsNotNull(FEnum, 'surface object');
  var Names: string:= '';
  for var M: TJSONValue in FEnum.GetValue<TJSONArray>('members') do
    Names:= Names + (if Names = '' then '' else ',') + M.GetValue<string>('name');
  Assert.AreEqual('akLeft,akCenter,akRight', Names, 'order');
end;

procedure TDLT2c2ConsumerContractTest.EnumOrdinals;
begin
  Assert.IsNotNull(FEnum, 'surface object');
  var Ords: string:= '';
  for var M: TJSONValue in FEnum.GetValue<TJSONArray>('members') do
    Ords:= Ords + (if Ords = '' then '' else ',') + M.GetValue<Integer>('ordinal').ToString;
  Assert.AreEqual('0,1,2', Ords, 'ordinals');
end;

procedure TDLT2c2ConsumerContractTest.EnumMemberQualifiedName;
begin
  Assert.IsNotNull(FEnum, 'surface object');
  Assert.AreEqual('ContractKit.TAlignKind.akLeft', FEnum.GetValue<TJSONArray>('members').Items[0].GetValue<string>('qualified_name'), 'first member');
end;

procedure TDLT2c2ConsumerContractTest.TextBannerEmitted;
begin
  Assert.IsTrue(TC2.Has(FLoudText[1], BANNER_MARK), 'stderr=''' + FLoudText[1] + '''');
end;

procedure TDLT2c2ConsumerContractTest.TextQuietBannerGone;
begin
  Assert.IsFalse(TC2.Has(FQuietText[1], BANNER_MARK), 'stderr=''' + FQuietText[1] + '''');
end;

procedure TDLT2c2ConsumerContractTest.JsonSuppressesBanner;
begin
  Assert.IsFalse(TC2.Has(FLoudJson[1], BANNER_MARK), 'stderr=''' + FLoudJson[1] + '''');
end;

procedure TDLT2c2ConsumerContractTest.JsonQuietBannerGone;
begin
  Assert.IsFalse(TC2.Has(FQuietJson[1], BANNER_MARK), 'stderr=''' + FQuietJson[1] + '''');
end;

procedure TDLT2c2ConsumerContractTest.StdoutJsonWithoutQuiet;
begin
  Assert.IsTrue(ValidJson(FLoudJson[0]), 'stdout alone parses as JSON');
end;

procedure TDLT2c2ConsumerContractTest.StdoutJsonWithQuiet;
begin
  Assert.IsTrue(ValidJson(FQuietJson[0]), 'stdout alone parses as JSON');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ConsumerContractTest);

end.
