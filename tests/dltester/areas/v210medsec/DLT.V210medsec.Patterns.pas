unit DLT.V210medsec.Patterns;

/// <summary>The pattern rules db-transport-not-secured (CWE-319 / CWE-295) and ssh-host-key-not-checked (CWE-295) over
/// the fixtures in tests\lint\medsec.</summary>
/// <remarks>A fixture line marked {FIRE} must give exactly one finding (positive control); every other line must give
/// none. The form-file half of db-transport-not-secured runs over dfm\dbform.dfm: components named Fire* report,
/// components named Quiet* do not. Category v210medsec.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Fixture, form file and catalog checks of the two pattern rules.</summary>
  [TestFixture]
  [Category('v210medsec')]
  TDLTV210MedsecPatternsTest = class
  strict private
    FWork: string;
    function FindLines(const pRule, pUnit: string): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rule reports exactly the {FIRE} lines of its fixture.</summary>
    /// <param name="pRule">Rule id; the fixture is tests\lint\medsec\&lt;rule&gt;.pas.</param>
    /// <param name="pCount">Number of {FIRE} lines, so an emptied fixture fails.</param>
    [Test]
    [TestCase('DbTransport', 'db-transport-not-secured,15')]
    [TestCase('SshHostKey', 'ssh-host-key-not-checked,6')]
    procedure FiresOnMarkedLinesOnly(const pRule: string; pCount: Integer);
    /// <summary>db-transport-not-secured reads FireDAC parameters and ADO connection strings stored in a form file: the
    /// three Fire* components report; a secured, a local and a file-database connection stay silent.</summary>
    [Test]
    procedure FormFileConnections;
    /// <summary>Both rules are in the catalog, category security, OFF (no project with such code to measure them on), with their CWE.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pCwe">CWE id the compliance block must name.</param>
    [Test]
    [TestCase('DbTransport', 'db-transport-not-secured,CWE-319')]
    [TestCase('SshHostKey', 'ssh-host-key-not-checked,CWE-295')]
    procedure InCatalog(const pRule, pCwe: string);
  end;

implementation

// positive-control: db-transport-not-secured
// positive-control: ssh-host-key-not-checked

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE_DIR = 'tests\lint\medsec\';
  FORM_FIXTURE = 'tests\lint\medsec\dfm\dbform';
  RULE_DB = 'db-transport-not-secured';
  FIRE_MARK = '{FIRE}';
  FIRE_OBJECT = 'object Fire';
  FIRE_OBJECTS = 3;

function ParseAt(const pText, pOpen: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

procedure TDLTV210MedsecPatternsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v210medsec');
end;

procedure TDLTV210MedsecPatternsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The sorted start lines of one rule's findings in one unit (and its form file), comma-joined.</summary>
function TDLTV210MedsecPatternsTest.FindLines(const pRule, pUnit: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Doc: TJSONArray:= ParseAt(TDLEngine.Run(['lint', '--json', '--rules-dir', TDLPaths.Repo('rules'), '--enable',
      pRule, TDLPaths.Repo(pUnit)], FWork).StdOut, '[') as TJSONArray;
    try
      Assert.IsNotNull(Doc, 'lint --json parsed');
      for var F: TJSONValue in Doc do
        if (F as TJSONObject).GetValue<string>('rule') = pRule then
          Lines.Add((F as TJSONObject).GetValue<Integer>('start_line'));
    finally
      Doc.Free;
    end;
    Lines.Sort;
    Result:= '';
    for var L: Integer in Lines do
      Result:= Result + IntToStr(L) + ',';
  finally
    Lines.Free;
  end;
end;

// positive-control: db-transport-not-secured
// positive-control: ssh-host-key-not-checked
procedure TDLTV210MedsecPatternsTest.FiresOnMarkedLinesOnly(const pRule: string; pCount: Integer);
begin
  var Want: string:= '';
  var Marked: Integer:= 0;
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE_DIR + pRule + '.pas'));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(FIRE_MARK) then
    begin
      Want:= Want + IntToStr(I + 1) + ',';
      Inc(Marked);
    end;
  Assert.AreEqual(pCount, Marked, 'fixture marks');
  Assert.AreEqual(Want, FindLines(pRule, FIXTURE_DIR + pRule + '.pas'), pRule + ': finding lines vs {FIRE} lines');
end;

procedure TDLTV210MedsecPatternsTest.FormFileConnections;
begin
  var Dfm: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FORM_FIXTURE + '.dfm'));
  var Want: string:= '';
  var Marked: Integer:= 0;
  var InFire: Boolean:= False;
  for var I: Integer:= 0 to High(Dfm) do
    if Dfm[I].Contains('object ') then
      InFire:= Dfm[I].Contains(FIRE_OBJECT)
    else if InFire and (Dfm[I].Contains('Encrypt=No') or Dfm[I].Contains('TrustServer') or
      Dfm[I].Contains('ConnectionString =')) then
    begin
      Want:= Want + IntToStr(I + 1) + ',';
      Inc(Marked);
    end;
  Assert.AreEqual(FIRE_OBJECTS, Marked, 'fixture carries the Fire* lines');
  Assert.AreEqual(Want, FindLines(RULE_DB, FORM_FIXTURE + '.pas'), 'form-file finding lines');
end;

procedure TDLTV210MedsecPatternsTest.InCatalog(const pRule, pCwe: string);
begin
  var Cat: TJSONObject:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut,
    '{') as TJSONObject;
  try
    Assert.IsNotNull(Cat, 'rules --json parsed');
    var Hit: TJSONObject:= nil;
    for var R: TJSONValue in (Cat.GetValue('rules') as TJSONArray) do
      if (R as TJSONObject).GetValue<string>('id') = pRule then
        Hit:= R as TJSONObject;
    Assert.IsNotNull(Hit, pRule + ' is in rules --json');
    Assert.AreEqual('security', Hit.GetValue<string>('category'), 'category');
    Assert.IsFalse(Hit.GetValue<Boolean>('default_enabled'), pRule + ' is OFF by default');
    Assert.Contains(Hit.GetValue('compliance').ToJSON, pCwe);
  finally
    Cat.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210MedsecPatternsTest);

end.
