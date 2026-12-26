unit DLT.T2g1.NamingFixStalePosition;

/// <summary>A naming fix the STALE INDEX cannot place is reported as "skipped (stale index)" with a reindex command, never as "no fixable
/// findings": the index holds the constant at line 5, the file on disk at line 8 (the fix is asked for line 8). S1 no "no fixable findings"; S2 "1 skipped (stale index)";
/// S3 the hint names `index --project "&lt;the .dpr&gt;"`, never `index &lt;dir&gt;`; S4 the file is byte-identical; P1 after a reindex the same
/// command finds 1 fixable finding; G1 the live Micronite2027 index (size and mtime) is untouched.</summary>
/// <remarks>Twin of tests\autotest\run_naming_fix_stale_position.ps1, complete (6 checks, one test each). The database sits at
/// work\_D-RAG\Cc.sqlite beside work\Cc.dpr. DRAGLINT_RENAME_TEST_UNGATED=1 is set and restored. G1 only stats the live file read-only.
/// Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_naming_fix_stale_position.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1NamingFixStalePositionTest = class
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
    procedure G1StalePositionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows;

const
  LIVE_DB = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';  // dl:ok hardcoded-absolute-path@6691 -- REVIEWED 2026-12-03 DTEST2g: stat-only guard on the live index, as the runner G1 check

/// <summary>Size and mtime of the live index, or 'absent'.</summary>
function LiveStamp: string;
begin
  Result:= 'absent';
  if TFile.Exists(LIVE_DB) then
    Result:= IntToStr(TFile.GetSize(LIVE_DB)) + '|' + DateTimeToStr(TFile.GetLastWriteTimeUtc(LIVE_DB), TFormatSettings.Invariant);
end;

procedure TDLT2g1NamingFixStalePositionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1stalepos');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  var LiveBefore: string:= LiveStamp;
  try
    Fx.Put('uCc.pas', 'unit uCc;'#10#10'interface'#10#10'const Lot_Notes = ''x'';'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('Cc.dpr', 'program Cc;'#10'uses'#10'  uCc in ''uCc.pas'';'#10'begin'#10'end.'#10);
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    var Db: string:= Fx.P('_D-RAG\Cc.sqlite');
    var Dpr: string:= Fx.P('Cc.dpr');
    Fx.Run(['index', '--project', Dpr, '--db', Db]);
    Fx.Put('uCc.pas', 'unit uCc;'#10#10'interface'#10#10'// a'#10'// b'#10'// c'#10'const Lot_Notes = ''x'';'#10#10'implementation'#10#10'end.'#10);
    var Before: TBytes:= Fx.Bytes('uCc.pas');
    var O: string:= Fx.Run(['lint', '--file', Fx.P('uCc.pas'), '--db', Db, '--fix', '--fix-line', '8', '--fix-rule', 'const-casing', '--enable', 'const-casing']).Out;
    FRec.Add('S1', not C4Rx(O, 'no fixable findings'), O);
    FRec.Add('S2', C4Rx(O, '1 skipped \(stale index\)'), O);
    FRec.Add('S3', O.Contains('index --project "' + Dpr + '"') and not O.Contains('index <dir>'), O);
    FRec.Add('S4', C4SameBytes(Before, Fx.Bytes('uCc.pas')), 'the file changed');
    Fx.Run(['index', '--project', Dpr, '--db', Db]);
    var O2: string:= Fx.Run(['lint', '--file', Fx.P('uCc.pas'), '--db', Db, '--fix', '--fix-line', '8', '--fix-rule', 'const-casing', '--enable', 'const-casing']).Out;
    FRec.Add('P1', C4Rx(O2, '1 fixable finding'), O2);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
  var LiveAfter: string:= LiveStamp;
  FRec.Add('G1', LiveBefore = LiveAfter, LiveBefore + ' -> ' + LiveAfter);
end;

procedure TDLT2g1NamingFixStalePositionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1NamingFixStalePositionTest.G1StalePositionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1StalePositionCheck', ['S1', 'S2', 'S3', 'S4', 'P1', 'G1']);
  TDUnitX.RegisterTestFixture(TDLT2g1NamingFixStalePositionTest);

end.
