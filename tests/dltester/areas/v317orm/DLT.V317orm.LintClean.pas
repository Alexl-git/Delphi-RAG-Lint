unit DLT.V317orm.LintClean;

/// <summary>2.17 lane ORMNOTES318: a new unit of gen-orm-tests has no finding of grouped-declaration and duplicate-code, and a unit in the older
/// form keeps it. The fixture holds the four units 2.16 wrote for pair.sql.</summary>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>gen-orm-tests.</summary>
  [TestFixture]
  [Category('v317orm')]
  TDLTV317OrmLintClean = class
  strict private
    FRig: TOrmRig;
    function OldUnits: string;
    function Count(const pDir, pRule: string): Integer;
    procedure WriteTests(const pScript, pDir: string);
  public
    /// <summary>The scripts and the older units in a scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Two tables of the same shape: neither rule has a finding in new units. Control: both have in the units of 2.16.</summary>
    [Test] procedure NewUnitsHaveNoFinding;
    /// <summary>With --begin-end on the style rule missing-begin-end has none either.</summary>
    [Test] procedure BeginEndHasNoFinding;
    /// <summary>With --stream-form both, which adds the test of Writer and Reader, neither rule has a finding; the binary form alone holds nothing
    /// of that test.</summary>
    [Test] procedure BothStreamFormsHaveNoFinding;
    /// <summary>The same tables again: every unit of 2.16 stays byte for byte.</summary>
    [Test] procedure OldUnitsStay;
    /// <summary>A table with one more column: its units get the column and keep the older form, and the other table's units stay.</summary>
    [Test] procedure OldFormTakesANewColumn;
    /// <summary>A unit in the new form stays when it is generated again.</summary>
    [Test] procedure NewUnitsStay;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, DLT.Process, DLT.T3s1.Common;

const
  FIXTURE_317 = 'tests\dltester\areas\v317orm\fixture\';
  GROUPED = 'grouped-declaration';
  DUPLICATE = 'duplicate-code';
  BEGIN_END = 'missing-begin-end';
  UNITS: TArray<string> = ['Test.BinRoundTrip.CODE.pas', 'Test.BinRoundTrip.NOTE.pas', 'Test.ServerLoad.CODE.pas', 'Test.ServerLoad.NOTE.pas'];

procedure TDLTV317OrmLintClean.Setup;
begin
  FRig:= TOrmRig.Create('v317orm', FIXTURE_317);
end;

procedure TDLTV317OrmLintClean.TearDown;
begin
  FreeAndNil(FRig);
end;

{ a folder with the units of 2.16 }
function TDLTV317OrmLintClean.OldUnits: string;
begin
  Result:= FRig.Fx.P('old');
  TDirectory.CreateDirectory(Result);
  for var Name: string in UNITS do
    TFile.Copy(FRig.Fx.P(Name), TPath.Combine(Result, Name));
end;

{ writes the test units of the tables of pScript into the folder pDir }
procedure TDLTV317OrmLintClean.WriteTests(const pScript, pDir: string);
begin
  var Repo: string:= pScript + '.dlrepo';
  if not TFile.Exists(FRig.Fx.P(Repo)) then
    FRig.NewRepository(Repo, pScript);
  TDirectory.CreateDirectory(pDir);
  FRig.Verb(Repo, ['gen-orm-tests', '--tests-dir', pDir, '--apply', '--no-backup']);
end;

{ the findings of one rule in the units of a folder }
function TDLTV317OrmLintClean.Count(const pDir, pRule: string): Integer;
begin
  var Db: string:= pDir + '.sqlite';
  if not TFile.Exists(Db) then
  begin
    var Made: TDLProcResult:= TT3.Go(FRig.Fx, ['index', pDir, '--db', Db]);
    Assert.AreEqual(0, Made.ExitCode, Made.Both);
  end;
  FRig.Fx.Put('every-body.json', '{"params":{"missing-begin-end":{"bodies":"all"}}}');
  var Lint: TDLProcResult:= TT3.Go(FRig.Fx, ['lint-all', '--db', Db, '--config', FRig.Fx.P('every-body.json'), '--enable', pRule, '--rule',
    pRule, '--json']);
  var Rows: TJSONValue:= TJSONObject.ParseJSONValue(Lint.StdOut);
  try
    Assert.IsTrue(Rows is TJSONArray, Lint.Both);
    Result:= TJSONArray(Rows).Count;
  finally
    Rows.Free;
  end;
end;

procedure TDLTV317OrmLintClean.NewUnitsHaveNoFinding;
begin
  var Old: string:= OldUnits;
  Assert.IsTrue(Count(Old, GROUPED) > 0, 'control: ' + GROUPED);
  Assert.IsTrue(Count(Old, DUPLICATE) > 0, 'control: ' + DUPLICATE);
  var Fresh: string:= FRig.Fx.P('new');
  WriteTests('pair.sql', Fresh);
  Assert.AreEqual(0, Count(Fresh, GROUPED), GROUPED);
  Assert.AreEqual(0, Count(Fresh, DUPLICATE), DUPLICATE);
end;

procedure TDLTV317OrmLintClean.BeginEndHasNoFinding;
begin
  var Plain: string:= FRig.Fx.P('plain');
  WriteTests('pair.sql', Plain);
  Assert.IsTrue(Count(Plain, BEGIN_END) > 0, 'control');
  var Bracketed: string:= FRig.Fx.P('bracketed');
  TDirectory.CreateDirectory(Bracketed);
  FRig.Verb('pair.sql.dlrepo', ['gen-orm-tests', '--tests-dir', Bracketed, '--begin-end', 'on', '--apply', '--no-backup']);
  for var Rule: string in [BEGIN_END, GROUPED, DUPLICATE] do
    Assert.AreEqual(0, Count(Bracketed, Rule), Rule);
end;

procedure TDLTV317OrmLintClean.BothStreamFormsHaveNoFinding;
const
  SENDER = 'UnreadAfterMStreams';
begin
  var Plain: string:= FRig.Fx.P('plain');
  WriteTests('pair.sql', Plain);
  var Both: string:= FRig.Fx.P('both');
  TDirectory.CreateDirectory(Both);
  FRig.Verb('pair.sql.dlrepo', ['gen-orm-tests', '--tests-dir', Both, '--stream-form', 'both', '--apply', '--no-backup']);
  for var Rule: string in [GROUPED, DUPLICATE] do
    Assert.AreEqual(0, Count(Both, Rule), Rule);
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Both, UNITS[0])), SENDER);
  var Text: string:= TFile.ReadAllText(TPath.Combine(Plain, UNITS[0]));
  Assert.DoesNotContain(Text, SENDER);
  Assert.DoesNotContain(Text, 'pFrom');
end;

procedure TDLTV317OrmLintClean.OldUnitsStay;
begin
  var Old: string:= OldUnits;
  WriteTests('pair.sql', Old);
  for var Name: string in UNITS do
    Assert.AreEqual(TFile.ReadAllText(FRig.Fx.P(Name)), TFile.ReadAllText(TPath.Combine(Old, Name)), Name);
end;

procedure TDLTV317OrmLintClean.OldFormTakesANewColumn;
begin
  var Old: string:= OldUnits;
  WriteTests('grown.sql', Old);
  for var Name: string in ['Test.BinRoundTrip.NOTE.pas', 'Test.ServerLoad.NOTE.pas'] do
    Assert.AreEqual(TFile.ReadAllText(FRig.Fx.P(Name)), TFile.ReadAllText(TPath.Combine(Old, Name)), Name);
  var Load: string:= TFile.ReadAllText(TPath.Combine(Old, 'Test.ServerLoad.CODE.pas'));
  Assert.Contains(Load, 'NAME = NULL, SORT = NULL');
  Assert.Contains(Load, '  A, B: TmcCODE;');
  Assert.DoesNotContain(Load, 'SaveNullsAndReload');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Old, 'Test.BinRoundTrip.CODE.pas')), '  A, B, C: TmcCODE;');
end;

procedure TDLTV317OrmLintClean.NewUnitsStay;
begin
  var Fresh: string:= FRig.Fx.P('new');
  WriteTests('pair.sql', Fresh);
  var Before: TArray<string>:= nil;
  for var Name: string in UNITS do
    Before:= Before + [TFile.ReadAllText(TPath.Combine(Fresh, Name))];
  WriteTests('pair.sql', Fresh);
  for var I: Integer:= 0 to High(UNITS) do
    Assert.AreEqual(Before[I], TFile.ReadAllText(TPath.Combine(Fresh, UNITS[I])), UNITS[I]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV317OrmLintClean);

end.