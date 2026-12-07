unit DLT.T4as5.V166Gh25;

/// <summary>Twin of run_v166_GH25.ps1 (GitHub #25): `info` says verdict files-changed (with the reindex remedy and stale_files) once an indexed file changed since the build, in json and text form; a fresh and a reindexed index stay current with stale_files 0.</summary>
/// <remarks>Same 12 checks as the runner, in the runner's order (the file is changed, then reindexed); every engine call is spawned. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GH25.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V166Gh25Test = class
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
    procedure T5Gh25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  DLT.Process,
  DLT.T4as5.Common;

// One field of indexes[0] of an `info --json` answer as text; empty when absent.
function InfoField(const pOut, pField: string): string;
begin
  Result:= '';
  var J: TJSONValue:= TT45.Json(pOut);
  try
    var V: TJSONValue:= nil;
    if J <> nil then
      V:= J.FindValue('indexes[0].' + pField);
    if V <> nil then
      Result:= V.Value;
  finally
    J.Free;
  end;
end;

procedure TDLT4as5V166Gh25Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5gh25');
  try
    Fx.Put('src\UA.pas', TT45.Ln(['unit UA;', '', 'interface', '', 'procedure PA;', '', 'implementation', '', 'procedure PA;', 'begin', 'end;', '', 'end.']));
    var Src: string:= Fx.P('src');
    FRec.Add('index exits 0', TT45.Go(Fx, ['index', Src, '--db', Fx.Db]).ExitCode = 0, '');
    var R: TDLProcResult:= TT45.Go(Fx, ['info', '--json', '--db', Fx.Db]);
    FRec.Add('control: fresh index verdict current', InfoField(R.StdOut, 'verdict') = 'current', InfoField(R.StdOut, 'verdict'));
    FRec.Add('control: fresh index stale_files 0', InfoField(R.StdOut, 'stale_files') = '0', InfoField(R.StdOut, 'stale_files'));
    var Ua: string:= Fx.P('src\UA.pas');
    TFile.WriteAllText(Ua, '{ a }'#13#10'{ b }'#13#10'{ c }'#13#10'{ d }'#13#10 + TFile.ReadAllText(Ua, TEncoding.ASCII), TEncoding.ASCII);
    TFile.SetLastWriteTimeUtc(Ua, IncMinute(TTimeZone.Local.ToUniversalTime(Now), 5));  // dl:ok magic-literal@372b -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    R:= TT45.Go(Fx, ['info', '--json', '--db', Fx.Db]);
    FRec.Add('changed file: verdict files-changed', InfoField(R.StdOut, 'verdict') = 'files-changed', InfoField(R.StdOut, 'verdict'));
    FRec.Add('changed file: stale_files 1', InfoField(R.StdOut, 'stale_files') = '1', InfoField(R.StdOut, 'stale_files'));
    FRec.Add('changed file: remedy names index', TT45.Rx(InfoField(R.StdOut, 'remedy'), 'index '), InfoField(R.StdOut, 'remedy'));
    FRec.Add('changed file: info exit 0', R.ExitCode = 0, IntToStr(R.ExitCode));
    var T: TDLProcResult:= TT45.Go(Fx, ['info', '--db', Fx.Db]);
    FRec.Add('text form: verdict files-changed', TT45.Rx(T.StdOut, 'verdict: files-changed'), T.StdOut);
    FRec.Add('text form: remedy line', TT45.Rx(T.StdOut, '(?m)^\s+remedy: .*index '), T.StdOut);
    FRec.Add('reindex exits 0', TT45.Go(Fx, ['index', Src, '--db', Fx.Db]).ExitCode = 0, '');
    R:= TT45.Go(Fx, ['info', '--json', '--db', Fx.Db]);
    FRec.Add('control: after reindex verdict current', InfoField(R.StdOut, 'verdict') = 'current', InfoField(R.StdOut, 'verdict'));
    FRec.Add('control: after reindex stale_files 0', InfoField(R.StdOut, 'stale_files') = '0', InfoField(R.StdOut, 'stale_files'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V166Gh25Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V166Gh25Test.T5Gh25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5Gh25Check', ['index exits 0', 'control: fresh index verdict current', 'control: fresh index stale_files 0',
    'changed file: verdict files-changed', 'changed file: stale_files 1', 'changed file: remedy names index', 'changed file: info exit 0',
    'text form: verdict files-changed', 'text form: remedy line', 'reindex exits 0', 'control: after reindex verdict current', 'control: after reindex stale_files 0']);
  TDUnitX.RegisterTestFixture(TDLT4as5V166Gh25Test);

end.
