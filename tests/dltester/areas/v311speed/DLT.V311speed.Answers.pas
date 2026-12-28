unit DLT.V311speed.Answers;

/// <summary>2.11: object-leak for a source no index holds; the answers of rules whose search was made shorter.</summary>
/// <remarks>Sources are written by the test, ~ stands for a line break. Category v311speed.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lints small sources written by the test, with and without an index.</summary>
  [TestFixture]
  [Category('v311speed')]
  TDLTV311SpeedTest = class
  strict private
    FWork: string;
    function Put(const pName, pText: string): string;
    function LinesOf(const pArgs: TArray<string>; const pRule: string): string;
    function LintAllLines(const pRule: string): string;
    function LeakLines(const pUses, pText: string): string;
  public
    /// <summary>Makes the work folder and an empty lint configuration.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>object-leak on a file that no index holds: the well-known classes are judged, nothing else is.</summary>
    /// <param name="pUses">The uses clause of the unit.</param>
    /// <param name="pText">The code behind `implementation`; its first line is line 5.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('NeverFreed', 'Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~end;|8', '|')]
    [TestCase('ScopedUnit', 'System.Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~end;|8', '|')]
    [TestCase('Freed', 'Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~  L.Free;~end;|-', '|')]
    [TestCase('HandedOver', 'Classes|procedure P(A: TList);~var L: TStringList;~begin~  L := TStringList.Create;~  A.Add(L);~end;|-', '|')]
    [TestCase('Discarded', 'Classes|procedure P;~begin~  TStringList.Create;~end;|7', '|')]
    [TestCase('ComponentWithOwner', 'Classes, ExtCtrls|procedure P(A: TComponent);~var T: TTimer;~begin~  T := TTimer.Create(A);~  T.Tag := 1;~end;|-', '|')]
    [TestCase('UnitNotUsed', 'SysUtils|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~end;|-', '|')]
    [TestCase('OwnClassOfTheName', 'Classes|type~  TStringList = class(TOther)~  end;~procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~end;|-', '|')]
    [TestCase('HelperInTheUnit', 'Classes|type~  TH = class helper for TStringList~    procedure Keep;~  end;~procedure TH.Keep;~begin~  Held := Self;~end;~procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Keep;~end;|-', '|')]
    [TestCase('UnknownClass', 'Classes|procedure P;~var L: TOther;~begin~  L := TOther.Create;~  L.Add(''a'');~end;|-', '|')]
    procedure LeakWithoutIndex(const pUses, pText, pLines: string);
    /// <summary>low-cohesion counts methods joined by a field, by a call in either direction and by the name of an overload.</summary>
    [Test]
    procedure CohesionByNames;
    /// <summary>local-hides-unit-level-name names the own unit before a used one, and of two used units the one indexed first.</summary>
    [Test]
    procedure HiddenNameOfTheNearestUnit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  RULE_LEAK     = 'object-leak';
  RULE_COHESION = 'low-cohesion';
  RULE_HIDES    = 'local-hides-unit-level-name';
  CONFIG_NAME   = 'lint.json';
  NO_LINES      = '-';
  LEAK_UNIT     = 'unit U;~interface~uses %s;~implementation~%s~end.~';
  { A-B share FOne, C calls D, E names an overload of F, G stands alone: 4 parts }
  COHESION_UNIT = 'unit U;~interface~type~  TParts = class~  private~    FOne, FTwo: Integer;~  public~    procedure A;~    procedure B;~    procedure C;~' +
    '    procedure D;~    procedure E;~    procedure F(X: Integer); overload;~    procedure F(X: string); overload;~    procedure G;~  end;~implementation~' +
    'procedure TParts.A;~begin~  FOne := 1;~end;~procedure TParts.B;~begin~  Writeln(FONE);~end;~procedure TParts.C;~begin~  d;~end;~procedure TParts.D;~begin~end;~' +
    'procedure TParts.E;~begin~  F(1);~end;~procedure TParts.F(X: Integer);~begin~end;~procedure TParts.F(X: string);~begin~end;~procedure TParts.G;~begin~  FTwo := 2;~end;~end.~';

procedure TDLTV311SpeedTest.Setup;
begin
  FWork:= TDLWorkDir.New('v311speed');
  Put(CONFIG_NAME, '{}');
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'src'));
end;

procedure TDLTV311SpeedTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV311SpeedTest.Put(const pName, pText: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TFile.WriteAllText(Result, pText.Replace('~', #13#10), TEncoding.ASCII);
end;

{ The lines of the findings of pRule, with the message behind it when pRule is not object-leak. }
function TDLTV311SpeedTest.LinesOf(const pArgs: TArray<string>; const pRule: string): string;
begin
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(pArgs + ['--library-db', 'none', '--json', '--rule', pRule,
    '--config', TPath.Combine(FWork, CONFIG_NAME), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  Result:= '';
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = pRule then
      Result:= Result + (if Result = '' then '' else #10) + Item.StartLine.ToString + (if pRule = RULE_LEAK then '' else ' ' + Item.Message);
  if Result = '' then Result:= NO_LINES;
end;

function TDLTV311SpeedTest.LeakLines(const pUses, pText: string): string;
begin
  TDLProcess.PlainDefaults:= True;  { else maybe-object-leak would count as object-leak }
  try
    Result:= LinesOf(['lint', Put('U.pas', Format(LEAK_UNIT, [pUses, pText]))], RULE_LEAK);
  finally
    TDLProcess.PlainDefaults:= False;
  end;
end;

{ The findings of lint-all on an index of the folder src. }
function TDLTV311SpeedTest.LintAllLines(const pRule: string): string;
begin
  var Db: string:= TPath.Combine(FWork, 'u.sqlite');
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', Db], FWork);
  Assert.IsTrue(TFile.Exists(Db), 'no index');
  Result:= LinesOf(['lint-all', '--db', Db, '--quiet'], pRule);
end;

procedure TDLTV311SpeedTest.LeakWithoutIndex(const pUses, pText, pLines: string);
begin
  // positive-control: object-leak
  Assert.AreEqual(pLines, LeakLines(pUses, pText));
end;

procedure TDLTV311SpeedTest.CohesionByNames;
begin
  // positive-control: low-cohesion
  Put('src\U.pas', COHESION_UNIT);
  Put(CONFIG_NAME, '{"thresholds": {"low-cohesion": 1}}');
  Assert.Contains(LintAllLines(RULE_COHESION), 'TParts has LCOM4=4 ');
end;

procedure TDLTV311SpeedTest.HiddenNameOfTheNearestUnit;
begin
  // positive-control: local-hides-unit-level-name
  Put('src\UA.pas', 'unit UA;~interface~var~  Total, Both: Integer;~implementation~end.~');
  Put('src\UB.pas', 'unit UB;~interface~var~  Both, Other: Integer;~implementation~end.~');
  Put('src\UC.pas', 'unit UC;~interface~uses UB, UA;~implementation~var~  Total: Integer;~procedure P;~var~  Total, Both, Other, Below, None: Integer;~begin~' +
    '  Total := 1; Both := Total; Other := Both; Below := Other; None := Below; Writeln(None);~end;~var~  Below: Integer;~end.~');
  var Text: string:= LintAllLines(RULE_HIDES);
  Assert.Contains(Text, '9 ');
  Assert.AreEqual<Integer>(3, Length(Text.Split([#10])), Text);
  Assert.IsFalse(Text.Contains('Below'), Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311SpeedTest);

end.