unit DLT.T2f1.IndexCallsResolveAnnounce;

/// <summary>The call-target resolve announces which shape it is about to run (WHOLE-DB or SCOPED) and why, BEFORE it runs:
/// a first index of a fresh DB announces the whole-DB pass with the new-database reason, one edited file of six announces
/// a SCOPED pass instead, and the "starting" line precedes the finished line.</summary>
/// <remarks>Twin of tests\autotest\run_index_calls_resolve_announce.ps1 (7 checks -> 7 tests, same expectations). The two index
/// runs happen once, in the fixture set-up; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_calls_resolve_announce.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexCallsResolveAnnounceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes six units, edits one body and indexes again.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure F1CallsAnnounceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2f1.Common;

function UnitSrc(const pName, pBody: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'procedure ' + pName + 'Go;'#10'implementation'#10'procedure ' + pName + 'Helper;'#10'begin'#10'end;'#10 +
    'procedure ' + pName + 'Go;'#10'begin'#10 + pBody + #10'end;'#10'end.'#10;
end;

procedure TDLT2f1IndexCallsResolveAnnounceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1callsann');
  try
    for var N: string in ['u1', 'u2', 'u3', 'u4', 'u5', 'u6'] do
      Fx.Put('src\' + N + '.pas', UnitSrc(N, '  ' + N + 'Helper;'));
    var R1: string:= Fx.Index(Fx.P('src')).Out;
    FRec.Add('1a', C4Rx(R1, 'calls\s+starting WHOLE-DB pass over all \d+ indexed file\(s\)'), R1);
    FRec.Add('1b', C4Rx(R1, 'calls\s+\.\.\. whole database because .+'), R1);
    FRec.Add('1c', C4Rx(R1, 'the database held no files before this run \(a new database\): 6 file\(s\), all new'), TT2f.Lines(R1, 'whole database because'));
    FRec.Add('1d', not C4Rx(R1, 'running, not hung'), R1);
    var IStart: Integer:= R1.IndexOf('starting WHOLE-DB pass');
    var IDone: Integer:= R1.IndexOf('WHOLE DB  [');
    FRec.Add('3', (IStart >= 0) and (IDone >= 0) and (IStart < IDone), Format('startIdx=%d doneIdx=%d', [IStart, IDone]));
    TT2f.Settle;
    Fx.Put('src\u3.pas', UnitSrc('u3', '  u3Helper;'#13#10'  u3Helper;'));
    var R2: string:= Fx.Index(Fx.P('src')).Out;
    FRec.Add('2a', C4Rx(R2, 'calls\s+starting SCOPED pass over \d+ changed file\(s\)'), TT2f.Lines(R2, 'calls\s+starting'));
    FRec.Add('2b', not C4Rx(R2, 'starting WHOLE-DB pass'), R2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexCallsResolveAnnounceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexCallsResolveAnnounceTest.F1CallsAnnounceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1CallsAnnounceCheck', ['1a', '1b', '1c', '1d', '3', '2a', '2b']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexCallsResolveAnnounceTest);

end.
