unit DLT.T2c2.ConstCasingWordFix;

/// <summary>`lint --fix --fix-rule const-casing`: the rename is word-aware (split at '_' and at a
/// lower-to-upper step), asks the index before it renames, and falls to UPPER_CASE when the PascalCase
/// name already exists (the existing name is left alone).</summary>
/// <remarks>Twin of tests\autotest\run_const_casing_word_fix.ps1 (5 checks -> 5 tests, same expectations).
/// The three fixes run in order on one file, as the runner does; the env switch
/// DRAGLINT_RENAME_TEST_UNGATED=1 (the rename proof's test seam) is set around the fixture and restored.
/// Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_const_casing_word_fix.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ConstCasingWordFixTest = class
  strict private
    FFound: TArray<Integer>;
    FAfter1: string;
    FAfter2: string;
    FAfter3: string;
    FOut1: string;
    FOut3: string;
    function FixLine(const pUnit, pProject, pDb, pWork: string; pLine: Integer): string;
    function Show(const pLines: TArray<Integer>): string;
  public
    /// <summary>Indexes the fixture, lints it, then applies the three fixes in order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the env switch.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 premise: lines 6, 7, 8 are findings, StationName (9) is not.</summary>
    [Test] procedure PremiseThreeBadNames;
    /// <summary>W1 StationType_Operator becomes StationTypeOperator, declaration and use.</summary>
    [Test] procedure UnderscoreWordRenamed;
    /// <summary>W2 wrStr becomes WrStr.</summary>
    [Test] procedure LeadingLowerRenamed;
    /// <summary>C1 Station_Name becomes STATION_NAME because StationName already exists (index check).</summary>
    [Test] procedure FallsToUpperCaseWhenTaken;
    /// <summary>C2 the existing StationName is untouched.</summary>
    [Test] procedure ExistingNameUntouched;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.T2c2.Common;

const
  ENV_SWITCH = 'DRAGLINT_RENAME_TEST_UNGATED';
  UNIT_TEXT = '''
    unit uCcWord;

    interface

    const
      StationType_Operator = 1;
      wrStr = 'x';
      Station_Name = 2;
      StationName = 3;

    function Total: Integer;
    function Text: string;

    implementation

    function Total: Integer;
    begin
      Result:= StationType_Operator + Station_Name + StationName;
    end;

    function Text: string;
    begin
      Result:= wrStr;
    end;

    end.
    ''';
  DPR_TEXT = '''
    program CcWord;
    uses
      uCcWord in 'uCcWord.pas';
    begin
    end.
    ''';
  LINE_UNDERSCORE = 6;
  LINE_LEADING = 7;
  LINE_TAKEN = 8;
  LINE_EXISTING = 9;

function TDLT2c2ConstCasingWordFixTest.Show(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

function TDLT2c2ConstCasingWordFixTest.FixLine(const pUnit, pProject, pDb, pWork: string; pLine: Integer): string;
begin
  TDLEngine.Run(['index', '--project', pProject, '--db', pDb], pWork);
  Result:= TDLEngine.Run(['lint', '--file', pUnit, '--db', pDb, '--fix', '--fix-line', IntToStr(pLine),
    '--fix-rule', 'const-casing', '--enable', 'const-casing', '--apply'], pWork).Both;
end;

procedure TDLT2c2ConstCasingWordFixTest.SetupFixture;
begin
  SetEnvironmentVariable(ENV_SWITCH, '1');
  var Src: string;
  var Dir: string:= TC2.NewDir('ConstCasingWordFix', Src);
  TC2.Put(Dir, 'uCcWord.pas', UNIT_TEXT);
  TC2.Put(Dir, 'CcWord.dpr', DPR_TEXT);
  var U: string:= TPath.Combine(Dir, 'uCcWord.pas');
  var Prj: string:= TPath.Combine(Dir, 'CcWord.dpr');
  var Db: string:= TPath.Combine(Dir, 'cc.sqlite');
  TDLEngine.Run(['index', '--project', Prj, '--db', Db], Dir);
  var Arr: TJSONArray:= TC2.JsonArr(TDLEngine.Run(['lint', U, '--db', Db, '--rule', 'const-casing', '--json'], Dir).StdOut);
  try
    if Arr <> nil then
      for var V: TJSONValue in Arr do
        FFound:= FFound + [V.GetValue<Integer>('start_line')];
  finally
    Arr.Free;
  end;
  FOut1:= FixLine(U, Prj, Db, Dir, LINE_UNDERSCORE);
  FAfter1:= TFile.ReadAllText(U);
  FixLine(U, Prj, Db, Dir, LINE_LEADING);
  FAfter2:= TFile.ReadAllText(U);
  FOut3:= FixLine(U, Prj, Db, Dir, LINE_TAKEN);
  FAfter3:= TFile.ReadAllText(U);
end;

procedure TDLT2c2ConstCasingWordFixTest.TearDownFixture;
begin
  SetEnvironmentVariable(ENV_SWITCH, nil);
end;

procedure TDLT2c2ConstCasingWordFixTest.PremiseThreeBadNames;
begin
  var Has: TFunc<Integer, Boolean>:=
    function(pLine: Integer): Boolean
    begin
      Result:= False;
      for var L: Integer in FFound do
        if L = pLine then
          Exit(True);
    end;
  Assert.IsTrue(Has(LINE_UNDERSCORE) and Has(LINE_LEADING) and Has(LINE_TAKEN) and not Has(LINE_EXISTING), 'lines: ' + Show(FFound));
end;

procedure TDLT2c2ConstCasingWordFixTest.UnderscoreWordRenamed;
begin
  Assert.IsTrue(TC2.HasC(FAfter1, '(?m)^\s*StationTypeOperator = 1;') and TC2.HasC(FAfter1, 'Result:= StationTypeOperator \+')
    and not TC2.HasC(FAfter1, 'StationType_Operator'), TC2.Head(FOut1));
end;

procedure TDLT2c2ConstCasingWordFixTest.LeadingLowerRenamed;
begin
  Assert.IsTrue(TC2.HasC(FAfter2, '(?m)^\s*WrStr = ') and TC2.HasC(FAfter2, 'Result:= WrStr;'), 'WrStr declaration and use');
end;

procedure TDLT2c2ConstCasingWordFixTest.FallsToUpperCaseWhenTaken;
begin
  Assert.IsTrue(TC2.HasC(FAfter3, '(?m)^\s*STATION_NAME = 2;') and TC2.HasC(FAfter3, '\+ STATION_NAME \+'), TC2.Head(FOut3));
end;

procedure TDLT2c2ConstCasingWordFixTest.ExistingNameUntouched;
begin
  Assert.IsTrue(TC2.HasC(FAfter3, '(?m)^\s*StationName = 3;') and TC2.HasC(FAfter3, '\+ StationName;'), 'StationName declaration and use');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ConstCasingWordFixTest);

end.
