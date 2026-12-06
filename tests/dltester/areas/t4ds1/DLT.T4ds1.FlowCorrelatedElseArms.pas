unit DLT.T4ds1.FlowCorrelatedElseArms;

/// <summary>Twin of run_flow_correlated_else_arms.ps1: used-before-assignment is suppressed for a variable assigned and read in the ELSE arms of the same bare-identifier predicate (signed guard tokens), and still reported for then-assign / else-read and for a rewritten predicate (positive controls).</summary>
/// <remarks>All 6 checks (1:1). Fixture tests\dltester\areas\t4ds1\fixtures\flow\flow_correlated_else_arms.1.txt, indexed in the scratch folder; `lint-all --output` is read as the report. Every engine call is a spawned engine (TT3.Go) in a scratch folder. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_correlated_else_arms.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1FlowCorrelatedElseArmsTest = class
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
    procedure T1FlowCorrelatedElseArmsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

/// <summary>The routine (function TT.Name) a 1-based source line belongs to, '?' before the first.</summary>
function OwnerOf(const pSrc: TArray<string>; pLine: Integer): string;
begin
  Result:= '?';
  for var I: Integer:= 0 to pLine - 1 do
    if I < Length(pSrc) then
    begin
      var M: TMatch:= TRegEx.Match(pSrc[I], '^function TT\.(\w+)');
      if M.Success then
        Result:= M.Groups[1].Value;
    end;
end;

procedure TDLT4ds1FlowCorrelatedElseArmsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1c4else');
  try
    Fx.Put('c4shapes.pas', TT4.Fix('flow\flow_correlated_else_arms.1.txt'));
    var Db: string:= Fx.P('p.sqlite');
    var Rep: string:= Fx.P('rep.txt');
    var Idx: string:= TT3.Go(Fx, ['index', Fx.Work, '--db', Db]).Both;
    TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']);
    var Out: TArray<string>:= (if TFile.Exists(Rep) then TFile.ReadAllLines(Rep) else nil);
    FRec.Add('control: the fixture parsed with no errors', not Idx.Contains('-> 0 symbols') and not TRegEx.IsMatch(Idx, ', [1-9]\d* errors'),
      'a parse failure would make every negative arm pass by silence');
    var Uba: TArray<string>:= nil;
    for var L: string in Out do
      if L.Contains('used-before-assignment') then
        Uba:= Uba + [L];
    FRec.Add('control: the rule ran and still reports something', Length(Uba) > 0, 'used-before-assignment lines=' + IntToStr(Length(Uba)));
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('c4shapes.pas'));
    var Hit: TList<string>:= TList<string>.Create;
    try
      for var L: string in Uba do
      begin
        var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s+\[\w+\]\s+used-before-assignment');
        if M.Success then
          Hit.Add(OwnerOf(Src, StrToInt(M.Groups[1].Value)));
      end;
      FRec.Add('ELSE/ELSE correlation is suppressed (the defect)', not Hit.Contains('ElseElse'), 'assigned and read in the else arm of one predicate');
      FRec.Add('CONTROL: THEN/THEN stays suppressed', not Hit.Contains('ThenThen'), 'the path that already worked must not regress');
      FRec.Add('POSITIVE CONTROL: then-assign / else-read IS still reported', Hit.Contains('ThenAssignElseRead'), 'polarity-blind matching would wrongly silence this genuine bug');
      FRec.Add('POSITIVE CONTROL: a rewritten predicate IS still reported', Hit.Contains('PredicateRewritten'), 'the bare-name AssignedInRange safety check must survive the signed token');
    finally
      Hit.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1FlowCorrelatedElseArmsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1FlowCorrelatedElseArmsTest.T1FlowCorrelatedElseArmsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FlowCorrelatedElseArmsCheck', ['control: the fixture parsed with no errors', 'control: the rule ran and still reports something',
    'ELSE/ELSE correlation is suppressed (the defect)', 'CONTROL: THEN/THEN stays suppressed', 'POSITIVE CONTROL: then-assign / else-read IS still reported',
    'POSITIVE CONTROL: a rewritten predicate IS still reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds1FlowCorrelatedElseArmsTest);

end.
