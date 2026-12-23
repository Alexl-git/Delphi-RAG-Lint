unit DLT.T4bs4.BkRulefp;

/// <summary>Twin of run_v152_BK-RULEFP.ps1: BK-RULEFP: index-possibly-out-of-range is silent in the ten fixed false-positive routines of tests\lint\idxfp\IdxFp.pas, fires in the seven control routines, runs by default and is default_enabled in the catalog.</summary>
/// <remarks>Same 19 checks as the runner (one test per Check line). The fixture folder is copied to the scratch folder with an empty drag-lint.json; each finding is bucketed into the routine whose header precedes its line. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-RULEFP.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4BkRulefpTest = class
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
    procedure T1BkRulefpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4BkRulefpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4bkr');
  try
    TT4s.CopyTop(Fx, 'tests\lint\idxfp', 'idxfp');
    Fx.Put('idxfp\drag-lint.json', '{}');
    var Rule: string:= 'index-possibly-out-of-range';
    var Db: string:= Fx.P('idxfp.sqlite');
    TT3.Go(Fx, ['index', Fx.P('idxfp'), '--db', Db]);
    var Unit_: string:= Fx.P('idxfp\IdxFp.pas');
    var F: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint', Unit_, '--db', Db, '--rule', Rule, '--json']).StdOut, Rule);
    var Lines: TArray<string>:= TFile.ReadAllLines(Unit_);
    var Owner: TArray<string>:= nil;
    SetLength(Owner, Length(Lines) + 2);
    var Cur: string:= '';
    for var I: Integer:= 0 to High(Lines) do
    begin
      var M: TMatch:= TRegEx.Match(Lines[I], '^(procedure|function)\s+(\w+)', [roIgnoreCase]);
      if M.Success then
        Cur:= M.Groups[2].Value;
      Owner[I + 1]:= Cur;
    end;
    var Hit: TStringList:= TStringList.Create;
    try
      Hit.CaseSensitive:= True;
      for var X: TS4Find in F do
        if (X.Line > 0) and (X.Line < Length(Owner)) and (Hit.IndexOf(Owner[X.Line]) < 0) then
          Hit.Add(Owner[X.Line]);
      for var R: string in ['MarkAfter', 'PickSx', 'PickSxRange', 'NssFrom', 'TryParse', 'Targets', 'Rows6', 'Rows7', 'Rows8', 'MarkOne'] do
        FRec.Add('silent in ' + R + ' (FP class fixed)', Hit.IndexOf(R) < 0, 'findings in routines: ' + Hit.CommaText);
      for var R: string in ['MarkAfterBad', 'PickSxBad', 'NssFromBad', 'TryParseBad', 'TargetsBad', 'Rows6Bad', 'Rows8Bad'] do
        FRec.Add('positive control fires in ' + R, Hit.IndexOf(R) >= 0, 'findings in routines: ' + Hit.CommaText);
    finally
      Hit.Free;
    end;
    var D: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint', Unit_, '--db', Db, '--json']).StdOut, Rule);
    FRec.Add('default OFF from 2.4: silent without a config', (Length(D) = 0) and (Length(F) > 0), 'got ' + IntToStr(Length(D)) + ', narrowed ' + IntToStr(Length(F)));
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json']).StdOut);
    var Enabled: Boolean:= False;
    try
      var Rs: TJSONValue:= (if Cat = nil then nil else Cat.FindValue('rules'));
      if Rs is TJSONArray then
        for var E: TJSONValue in TJSONArray(Rs) do
          if (E.GetValue<string>('id', '') = Rule) and not E.GetValue<Boolean>('default_enabled', True) then
            Enabled:= True;
    finally
      Cat.Free;
    end;
    FRec.Add('rules --json: default_enabled false (2.4)', Enabled);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4BkRulefpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4BkRulefpTest.T1BkRulefpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkRulefpCheck', ['silent in MarkAfter (FP class fixed)',
    'silent in PickSx (FP class fixed)',
    'silent in PickSxRange (FP class fixed)',
    'silent in NssFrom (FP class fixed)',
    'silent in TryParse (FP class fixed)',
    'silent in Targets (FP class fixed)',
    'silent in Rows6 (FP class fixed)',
    'silent in Rows7 (FP class fixed)',
    'silent in Rows8 (FP class fixed)',
    'silent in MarkOne (FP class fixed)',
    'positive control fires in MarkAfterBad',
    'positive control fires in PickSxBad',
    'positive control fires in NssFromBad',
    'positive control fires in TryParseBad',
    'positive control fires in TargetsBad',
    'positive control fires in Rows6Bad',
    'positive control fires in Rows8Bad',
    'default OFF from 2.4: silent without a config',
    'rules --json: default_enabled false (2.4)']);
  TDUnitX.RegisterTestFixture(TDLT4bs4BkRulefpTest);

end.