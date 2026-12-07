unit DLT.T4cs3.IndexWalkProgress;

/// <summary>Twin of run_index_walk_progress.ps1: the folder walk reports n/total with an ETA on STDERR and the total counts only files the walk would actually index: the fixture holds three units plus Notes.txt and __history\uStale.pas, the announced total must be exactly 3 (not 5), counters [1/3]..[3/3] with an ETA, only the three units are indexed, the stdout per-file line keeps its old shape and the counter does not leak into stdout.</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1 (ids = the runner Check names). One spawned hermetic engine call; stdout and stderr are read separately. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_walk_progress.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexWalkProgressTest = class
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
    procedure T1IndexWalkProgressCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4cs3.Common;

const
  ID_ANNOUNCED = 'a total is announced on stderr';
  ID_TOTAL = 'total is 3, not 5 -- excluded files are NOT counted';
  ID_THREE = 'three counters emitted';
  ID_FIRST = 'first counter is [1/3]';
  ID_LAST = 'last counter is [3/3]';
  ID_ETA = 'an ETA accompanies progress';
  ID_ALPHA = 'uAlpha indexed';
  ID_BETA = 'uBeta indexed';
  ID_GAMMA = 'uGamma indexed';
  ID_TXT = 'the .txt was never indexed';
  ID_HIST = 'the __history unit was never indexed';
  ID_SHAPE = 'stdout still carries the old per-file shape';
  ID_NOLEAK = 'the counter did NOT leak into stdout';
  WALKED = 3;


procedure TDLT4cs3IndexWalkProgressTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3walk');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src + '\__history');
    for var N: string in ['uAlpha', 'uBeta', 'uGamma'] do
      TFile.WriteAllText(Src + '\' + N + '.pas', TT4cs3.TinyUnit(N), TEncoding.ASCII);
    TFile.WriteAllText(Src + '\Notes.txt', 'just prose'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(Src + '\__history\uStale.pas', TT4cs3.TinyUnit('uStale'), TEncoding.ASCII);
    var R: TDLProcResult:= TT4cs3.Eng(Fx, ['index', Src, '--db', Fx.P('walk.sqlite')]);
    var Total: Integer:= -1;
    var M: TMatch:= TRegEx.Match(R.StdErr, 'walking (\d+) file\(s\)');
    if M.Success then
      Total:= StrToInt(M.Groups[1].Value);
    var Counters: string:= '';
    var Count: Integer:= 0;
    for var C: TMatch in TRegEx.Matches(R.StdErr, '\[(\d+)/(\d+)\]') do
    begin
      Counters:= Counters + C.Value + ' ';
      Inc(Count);
    end;
    FRec.Add(ID_ANNOUNCED, M.Success);
    FRec.Add(ID_TOTAL, Total = WALKED, 'total=' + IntToStr(Total));
    FRec.Add(ID_THREE, Count = WALKED, 'got ' + IntToStr(Count));
    FRec.Add(ID_FIRST, Counters.Contains('[1/3]'), 'got=' + Counters);
    FRec.Add(ID_LAST, Counters.Contains('[3/3]'), 'got=' + Counters);
    FRec.Add(ID_ETA, TT4cs3.Rx(R.StdErr, 'left'));
    FRec.Add(ID_ALPHA, TT4cs3.Rx(R.StdOut, 'uAlpha\.pas -> \d+ symbols'));
    FRec.Add(ID_BETA, TT4cs3.Rx(R.StdOut, 'uBeta\.pas -> \d+ symbols'));
    FRec.Add(ID_GAMMA, TT4cs3.Rx(R.StdOut, 'uGamma\.pas -> \d+ symbols'));
    FRec.Add(ID_TXT, not TT4cs3.Rx(R.StdOut, 'Notes\.txt'));
    FRec.Add(ID_HIST, not TT4cs3.Rx(R.StdOut, 'uStale\.pas'));
    FRec.Add(ID_SHAPE, TT4cs3.Rx(R.StdOut, '\S+\.pas -> \d+ symbols, \d+ refs, \d+ errors'));
    FRec.Add(ID_NOLEAK, not TT4cs3.Rx(R.StdOut, '\[\d+/\d+\]'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexWalkProgressTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexWalkProgressTest.T1IndexWalkProgressCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexWalkProgressCheck', [
    ID_ANNOUNCED,
    ID_TOTAL,
    ID_THREE,
    ID_FIRST,
    ID_LAST,
    ID_ETA,
    ID_ALPHA,
    ID_BETA,
    ID_GAMMA,
    ID_TXT,
    ID_HIST,
    ID_SHAPE,
    ID_NOLEAK]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexWalkProgressTest);

end.