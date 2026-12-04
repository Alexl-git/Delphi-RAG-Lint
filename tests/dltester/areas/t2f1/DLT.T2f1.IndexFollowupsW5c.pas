unit DLT.T2f1.IndexFollowupsW5c;

/// <summary>Two `index` defects of the W4-cfg lane: `index --dry-run` must not touch the disk (no _D-RAG home, no DB file, an existing
/// DB byte-identical; the same command without --dry-run DOES create the DB), and a `.drag-lint.json` "path" key must not swallow
/// the POSITIONAL path (positional wins, no positional takes the config path, `--dir` wins too).</summary>
/// <remarks>Twin of tests\autotest\run_index_followups_w5c.ps1 (9 checks -> 9 tests, same expectations). The runs happen once, in
/// the fixture set-up, each from its own working directory; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_followups_w5c.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFollowupsW5cTest = class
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
    procedure F1FollowupsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DLT.Engine,
  DLT.T2f1.Common;

const
  EMPTY_UNIT = 'unit %s;'#10'interface'#10'implementation'#10'end.'#10;

procedure TDLT2f1IndexFollowupsW5cTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1w5c');
  try
    Fx.Put('src\U1.pas', Format(EMPTY_UNIT, ['U1']));
    Fx.Put('cfg\app\A1.pas', Format(EMPTY_UNIT, ['A1']));
    Fx.Put('cfg\other\O1.pas', Format(EMPTY_UNIT, ['O1']));
    var Db1: string:= Fx.P('newhome\a1.sqlite');
    var A1: TDLRunResult:= TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Db1, '--dry-run']);
    FRec.Add('A1a', A1.ExitCode = 0, Format('exit=%d err=''%s''', [A1.ExitCode, A1.StdErr.Trim]));
    FRec.Add('A1b', not TDirectory.Exists(Fx.P('newhome')), '--dry-run created the DB home dir');
    FRec.Add('A1c', not TFile.Exists(Db1), '--dry-run created the DB file');
    var Db2: string:= Fx.P('a2.sqlite');
    TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Db2]);
    FRec.Add('Aplus', TFile.Exists(Db2), 'index without --dry-run did not create the DB file');
    var H0: string:= THashSHA2.GetHashStringFromFile(Db2);
    Fx.Put('src\U2.pas', Format(EMPTY_UNIT, ['U2']));
    var A2: TDLRunResult:= TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Db2, '--dry-run']);
    FRec.Add('A2', H0 = THashSHA2.GetHashStringFromFile(Db2), 'exit=' + IntToStr(A2.ExitCode));
    Fx.Put('cfg\.drag-lint.json', '{"path":"' + Fx.P('cfg\other').Replace('\', '\\') + '"}');
    var B: TDLRunResult:= TT2f.Eng(Fx, ['index', Fx.P('cfg\app'), '--dry-run'], Fx.P('cfg'));
    FRec.Add('Ba', B.ExitCode = 0, Format('exit=%d out=''%s'' err=''%s''', [B.ExitCode, B.StdOut.Trim, B.StdErr.Trim]));
    FRec.Add('Bb', C4Rx(B.StdOut, 'Database: .*\\app\\') and not C4Rx(B.StdOut, 'Database: .*\\other\\'), B.StdOut);
    var BP: TDLRunResult:= TT2f.Eng(Fx, ['index', '--dry-run'], Fx.P('cfg'));
    FRec.Add('Bplus', C4Rx(BP.StdOut, 'Database: .*\\other\\'), Format('exit=%d out=''%s''', [BP.ExitCode, BP.StdOut.Trim]));
    var B2: TDLRunResult:= TT2f.Eng(Fx, ['index', '--dir', Fx.P('cfg\app'), '--dry-run'], Fx.P('cfg'));
    FRec.Add('B2', C4Rx(B2.StdOut, 'Database: .*\\app\\'), Format('exit=%d out=''%s''', [B2.ExitCode, B2.StdOut.Trim]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFollowupsW5cTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFollowupsW5cTest.F1FollowupsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FollowupsCheck', ['A1a', 'A1b', 'A1c', 'Aplus', 'A2', 'Ba', 'Bb', 'Bplus', 'B2']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFollowupsW5cTest);

end.
