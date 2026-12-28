unit DLT.V290speed29.OneFile;

/// <summary>2.9 SPEED29: lint of one file reads the uses clauses of the file once per index and pass, as lint-all does; what it kept ends
/// with the file, and two threads keep apart what they read.</summary>
/// <remarks>Category v290speed29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The memories of one check.</summary>
  [TestFixture]
  [Category('v290speed29')]
  TDLTV290speed29OneFileTest = class
  strict private
    FFx: TC4Fx;
    procedure Index;
    function Lint(const pTarget: string): string;
  public
    /// <summary>Two units that call a routine of the same name with another meaning.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Forty names of another unit do not cost forty reads of the uses clauses.</summary>
    [Test] procedure Lint_ReadsTheUsesClausesOnce;
    /// <summary>A folder run gives each file the findings of its own run.</summary>
    [Test] procedure Folder_KeepsNothingForTheNextFile;
    /// <summary>A kept answer by name is the old one until ForgetNameAnswers, then the index is asked again.</summary>
    [Test] procedure NameAnswers_EndWithForget;
    /// <summary>Without a run each question reads; with one the first; a run of another thread changes neither.</summary>
    [Test] procedure Reach_KeepsPerRunAndThread;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Lint.InReach,
  DRagLint.Storage.SQLite;

const
  NAMES      = 40;
  MOST_READS = 8; { index and library, the query rules and the file pass }
  DB         = 'p.sqlite';

{ A routine of the unit hands the field to forty routines: whether one of them writes it is asked of the index. }
function MainUnit: string;
begin
  Result:= 'unit uMain;'#10'interface'#10'uses uOther;'#10'type'#10'  TBox = class'#10'  private'#10'    FItem: Integer;'#10'  public'#10'    function Item: Integer;'#10'  end;'#10 +
    'procedure Feed(ABox: TBox);'#10'implementation'#10'function TBox.Item: Integer;'#10'begin'#10'  Result:= FItem;'#10'end;'#10'procedure Feed(ABox: TBox);'#10'begin'#10;
  for var I: Integer:= 1 to NAMES do Result:= Result + Format('  Take%d(ABox.FItem);'#10, [I]);  // dl:ok concat-in-loop@a290 -- REVIEWED 2026-12-27 R8: forty short lines of a fixture
  Result:= Result + 'end;'#10'end.'#10;
end;

function OtherUnit(const pMore: string): string;
begin
  Result:= 'unit uOther;'#10'interface'#10;
  for var I: Integer:= 1 to NAMES do Result:= Result + Format('procedure Take%d(AValue: Integer);'#10, [I]);  // dl:ok concat-in-loop@e77c -- REVIEWED 2026-12-27 R8: forty short lines of a fixture
  Result:= Result + pMore + 'implementation'#10;
  for var I: Integer:= 1 to NAMES do Result:= Result + Format('procedure Take%d(AValue: Integer);'#10'begin'#10'  if AValue > 0 then Halt(AValue);'#10'end;'#10, [I]);  // dl:ok concat-in-loop@a232 -- REVIEWED 2026-12-27 R8: forty short lines of a fixture
  Result:= Result + 'end.'#10;
end;

procedure TDLTV290speed29OneFileTest.Index;
begin
  var Run: TDLProcResult:= TT3.Go(FFx, ['index', FFx.P('src'), '--db', FFx.P(DB)], True);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

function TDLTV290speed29OneFileTest.Lint(const pTarget: string): string;
begin
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    Result:= TT3.Go(FFx, ['lint', FFx.P(pTarget), '--db', FFx.P(DB), '--library-db', 'none', '--no-budget'], True).Both;
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

procedure TDLTV290speed29OneFileTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290speed29');
  FFx.Put('src\uMain.pas', MainUnit);
  FFx.Put('src\uOther.pas', OtherUnit(''));
  { the same field and the same names, but here they write what they get }
  FFx.Put('src\uSecond.pas', MainUnit.Replace('uMain', 'uSecond').Replace('uOther', 'uThird').Replace('TBox', 'TCrate'));
  FFx.Put('src\uThird.pas', OtherUnit('').Replace('uOther', 'uThird').Replace('(AValue: Integer)', '(var AValue: Integer)'));
  Index;
end;

procedure TDLTV290speed29OneFileTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV290speed29OneFileTest.Lint_ReadsTheUsesClausesOnce;
begin
  var Text: string:= Lint('src\uMain.pas');
  Assert.Contains(Text, 'referenced-never-set', Text);
  var Hit: TMatch:= TRegEx.Match(Text, 'uses clauses read (\d+) time');
  Assert.IsTrue(Hit.Success, Text);
  Assert.IsTrue((StrToInt(Hit.Groups[1].Value) > 0) and (StrToInt(Hit.Groups[1].Value) <= MOST_READS), Hit.Value);
end;

procedure TDLTV290speed29OneFileTest.Folder_KeepsNothingForTheNextFile;

  function Findings(const pText, pUnit: string): string;
  begin
    Result:= '';
    for var Row: string in pText.Split([#13#10, #10]) do
      if ContainsText(Row, pUnit + '.pas') and ContainsText(Row, 'referenced-never-set') then Result:= Result + Row + #10;
  end;

begin
  var Folder: string:= Lint('src');
  Assert.AreNotEqual('', Findings(Folder, 'uMain'), Folder);
  Assert.AreEqual('', Findings(Folder, 'uSecond'), 'its calls write the field');
  Assert.AreEqual('', Findings(Lint('src\uSecond.pas'), 'uSecond'));
end;

procedure TDLTV290speed29OneFileTest.NameAnswers_EndWithForget;
const
  LATE = 'AddedLater';
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FFx.P(DB), True);
  var Kept: INameAnswers:= Store as INameAnswers;
  Kept.KeepNameAnswers;
  Assert.AreEqual<Integer>(0, Length(Store.FindSymbolsByExactName(LATE)));
  FFx.Put('src\uOther.pas', OtherUnit('const AddedLater = 1;'#10));
  Index;
  Assert.AreEqual<Integer>(0, Length(Store.FindSymbolsByExactName(LATE)), 'kept');
  Kept.ForgetNameAnswers;
  Assert.AreEqual<Integer>(1, Length(Store.FindSymbolsByExactName(LATE)), 'read again');
end;

procedure TDLTV290speed29OneFileTest.Reach_KeepsPerRunAndThread;
var
  Store: ISymbolStore;
  Main : Int64;

  function ReadsOfThree: Integer;
  begin
    Result:= InReachUsesReads;
    for var I: Integer:= 1 to 3 do
      Assert.AreEqual<Integer>(1, Length(BareInReach(Store, Main, Store.FindSymbolsByExactName('Take' + IntToStr(I)))));
    Result:= InReachUsesReads - Result;
  end;

begin
  Store:= TSQLiteSymbolStore.Create(FFx.P(DB), True);
  Main := Store.FindFileIdByPath(FFx.P('src\uMain.pas'));
  Assert.IsTrue(Main > 0);
  Assert.AreEqual(3, ReadsOfThree, 'no run: every question reads');
  InReachBeginRun;
  try
    Assert.AreEqual(1, ReadsOfThree, 'a run: the first reads');
    var Other: TThread:= TThread.CreateAnonymousThread(
      procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-27 R8: two calls that raise nothing; the test would fail on their absence
      begin
        InReachBeginRun;
        InReachEndRun;
      end);
    Other.FreeOnTerminate:= False;
    try
      Other.Start;
      Other.WaitFor;
    finally
      Other.Free;
    end;
    Assert.AreEqual(0, ReadsOfThree, 'the run of another thread ended, this one did not');
  finally
    InReachEndRun;
  end;
  Assert.AreEqual(3, ReadsOfThree, 'after the run every question reads again');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290speed29OneFileTest);

end.
