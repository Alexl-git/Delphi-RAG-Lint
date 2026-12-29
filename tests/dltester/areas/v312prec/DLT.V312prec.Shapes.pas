unit DLT.V312prec.Shapes;

/// <summary>Shapes that were read wrong until 2.12: a not or a minus before a pointer access, a not that covers only the left
/// operand, a default property after `inherited`, and a type alias in the parameter list of create-overload.</summary>
/// <remarks>The parser reads `not P^` as `(not P)^`. Category v312prec.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces;

type
  /// <summary>The rules on fixtures\small: a finding stands on every line marked HIT and on no other.</summary>
  [TestFixture]
  [Category('v312prec')]
  TDLTV312ShapeRulesTest = class
  strict private
    FWork: string;
    FDb  : string;
    procedure MarkedLinesOnly(const AFile, ARule, AMark: string);
  public
    /// <summary>Copies and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>nil-then-used sees the pointer behind a not and behind a minus; a guard or an address handed over stays silent.</summary>
    [Test] procedure NilThenUsedSeesBehindASign;
    /// <summary>`inherited Items[0]` has no short form and is no finding; a named object still is one.</summary>
    [Test] procedure InheritedDefaultPropertyIsNoFinding;
    /// <summary>`not A = B` compares (not A) with B: the condition is no plain negation.</summary>
    [Test] procedure ANotOfTheLeftOperandIsNoNegation;
  end;

  /// <summary>create-overload compares the types themselves, not their names.</summary>
  [TestFixture]
  [Category('v312prec')]
  TDLTV312OverloadAliasTest = class
  strict private
    FWork : string;
    FStore: ISymbolStore;
    function Answer(const ARoutine, AParams, AArg: string): string;
  public
    /// <summary>Copies and indexes the project fixtures\small\over.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>An alias, an alias of an alias with its unit before it, an alias of string and LongInt beside Integer are the same type
    /// for the compiler (E2004): refused as overload-collision.</summary>
    [Test] procedure AnAliasIsTheSameType;
    /// <summary>`type Integer` and `type string` are types of their own; an alias of that name in a unit nobody uses decides nothing.</summary>
    [Test] procedure ATypeOfItsOwnStillPlans;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DRagLint.Refactor.CreateOverload,
  DRagLint.Storage.SQLite;

const
  FIXTURE = 'tests\dltester\areas\v312prec\fixtures\small';
  COLLISION = 'overload-collision';

{ TDLTV312ShapeRulesTest }

procedure TDLTV312ShapeRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v312shapes');
  FDb  := TPath.Combine(FWork, 's.sqlite');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  for var Path: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE), '*.pas') do
    TFile.Copy(Path, TPath.Combine(Src, TPath.GetFileName(Path)));
  TDLEngine.Run(['index', Src, '--db', FDb, '--library-db', 'none'], FWork);
end;

procedure TDLTV312ShapeRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV312ShapeRulesTest.MarkedLinesOnly(const AFile, ARule, AMark: string);
begin
  var Path: string:= TPath.Combine(FWork, 'src\' + AFile);
  var Want: string:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(Path);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(AMark) then Want:= Want + (I + 1).ToString + ' ';
  var Got: TList<Integer>:= TList<Integer>.Create;
  var Said: string:= TDLEngine.Run(['lint', Path, '--db', FDb, '--library-db', 'none', '--json', '--quiet', '--rule', ARule], FWork).StdOut;
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(Said);
  try
    Assert.IsTrue(Json is TJSONArray, 'the answer is a list: ' + Said);
    for var Item: TJSONValue in TJSONArray(Json) do
      if Item.GetValue<string>('rule') = ARule then Got.Add(Item.GetValue<Integer>('start_line'));
    Got.Sort;
    var Found: string:= '';
    for var Line: Integer in Got do Found:= Found + Line.ToString + ' ';
    Assert.AreEqual(Want, Found, ARule + ' in ' + AFile);
  finally
    Json.Free;
    Got.Free;
  end;
end;

procedure TDLTV312ShapeRulesTest.NilThenUsedSeesBehindASign;
begin
  MarkedLinesOnly('uDeref.pas', 'nil-then-used', '// HIT');
end;

procedure TDLTV312ShapeRulesTest.InheritedDefaultPropertyIsNoFinding;
begin
  MarkedLinesOnly('uShort.pas', 'explicit-default-property-reference', '// HIT explicit-default-property-reference');
end;

procedure TDLTV312ShapeRulesTest.ANotOfTheLeftOperandIsNoNegation;
begin
  MarkedLinesOnly('uShort.pas', 'negated-condition-with-else', '// HIT negated-condition-with-else');
end;

{ TDLTV312OverloadAliasTest }

procedure TDLTV312OverloadAliasTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v312alias');
  var Src: string:= TPath.Combine(FWork, 'over');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE + '\over'), Src);
  var Db: string:= TPath.Combine(FWork, 'o.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(Src, 'Over.dpr'), '--db', Db, '--library-db', 'none'], FWork);
  FStore:= TSQLiteSymbolStore.Create(Db, True);
end;

procedure TDLTV312OverloadAliasTest.TearDownFixture;
begin
  FStore:= nil;
  TDLWorkDir.Drop(FWork);
end;

{ The refusal code of a plan ('none' = planned), with the reason behind it. }
function TDLTV312OverloadAliasTest.Answer(const ARoutine, AParams, AArg: string): string;
begin
  var Req: TCreateOverloadRequest:= Default(TCreateOverloadRequest);
  Req.Target   := 'uPlan.' + ARoutine;
  Req.NewParams:= AParams;
  Req.Args     := [AArg];
  var Plan: TCreateOverloadPlan:= PlanCreateOverload(FStore, Req);
  Result:= CreateOverloadRefusalCode(Plan.Refusal);
end;

procedure TDLTV312OverloadAliasTest.AnAliasIsTheSameType;
begin
  Assert.AreEqual(COLLISION, Answer('PlanDate', 'ADays: Integer', 'TStDate(ADays)'), 'TStDate = Integer');
  Assert.AreEqual(COLLISION, Answer('PlanChain', 'ADays: Integer', 'uDates.TChained(ADays)'), 'uDates.TChained = TStDate = Integer');
  Assert.AreEqual(COLLISION, Answer('PlanTitle', 'const AText: string', 'TTitle(AText)'), 'TTitle = string');
  Assert.AreEqual(COLLISION, Answer('PlanLong', 'ANumber: Integer', 'LongInt(ANumber)'), 'LongInt and Integer');
end;

procedure TDLTV312OverloadAliasTest.ATypeOfItsOwnStillPlans;
begin
  Assert.AreEqual('none', Answer('PlanChain', 'const AText: string', 'TChained(AText)'), 'control: another type plans');
  Assert.AreEqual('none', Answer('PlanCount', 'ADays: Integer', 'TDayCount(ADays)'), 'TDayCount = type Integer');
  Assert.AreEqual('none', Answer('PlanCode', 'const AText: string', 'TCode(AText)'), 'TCode = type string');
  Assert.AreEqual('none', Answer('PlanMark', 'ANumber: Integer', 'TMark(ANumber)'), 'TMark is the class of uMarks, not the alias in a unit nobody uses');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312ShapeRulesTest);
  TDUnitX.RegisterTestFixture(TDLTV312OverloadAliasTest);

end.