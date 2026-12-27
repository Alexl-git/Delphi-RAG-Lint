unit DLT.V290W42c.CycleNamesake;

/// <summary>2.9: `cycles --fix` over an index that holds two files of one unit name writes neither.</summary>
/// <remarks>Category v290w42c. The project is a copy of circular-demo; zz\ holds a second file of every Demo unit, with
/// CRLF and LF line ends mixed. Every file is compared byte for byte.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One indexed folder with both copies.</summary>
  [TestFixture]
  [Category('v290w42c')]
  TDLV290W42cCycleNamesakeTest = class
  private
    FFx: TC4Fx;
    function Snapshot: string;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Exit 2, both files of a unit are named, and no byte under the folder changes.</summary>
    /// <param name="pMode">'' = dry run, '--apply' = the writing run; a second word selects the group.</param>
    [Test]
    [TestCase('dry run', ',')]
    [TestCase('apply', '--apply,')]
    [TestCase('apply one group', '--apply,1')]
    procedure Refused(const pMode, pCycle: string);
    /// <summary>A second file of a unit that is in no cycle, and one of a unit of another cycle, refuse nothing.</summary>
    [Test] procedure OtherNamesake_DoesNotRefuse;
    /// <summary>--plan and --causes name the unit and both files, exit 2, instead of picking one.</summary>
    /// <param name="pSwitch">--plan or --causes.</param>
    [Test]
    [TestCase('plan', '--plan')]
    [TestCase('causes', '--causes')]
    procedure Report_NamesBothFiles(const pSwitch: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

const
  RUN_MS      = 900000;
  EXIT_REFUSED = 2;

procedure TDLV290W42cCycleNamesakeTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290w42ccyc');
  var Demo: string:= TDLPaths.Repo('circular-demo');
  TDirectory.CreateDirectory(FFx.P('proj\zz'));
  for var Src: string in TDirectory.GetFiles(Demo) do
  begin
    var Name: string:= ExtractFileName(Src);
    if not (Name.EndsWith('.pas', True) or Name.EndsWith('.dpr', True) or Name.EndsWith('.dproj', True)) then Continue;
    TFile.Copy(Src, FFx.P('proj\' + Name), True);
    if not Name.EndsWith('.pas', True) then Continue;
    var Parts: TArray<string>:= TFile.ReadAllText(Src, TEncoding.ANSI).Replace(#13#10, #10).Split([#10]);
    var Mixed: string:= '';
    for var I:= 0 to High(Parts) do
      Mixed:= Mixed + Parts[I] + (if I = High(Parts) then '' else if Odd(I) then #10 else #13#10);
    TFile.WriteAllText(FFx.P('proj\zz\' + Name), Mixed, TEncoding.ANSI);
  end;
  Assert.AreEqual(0, FFx.Index(FFx.P('proj')).Code, 'indexed');
end;

procedure TDLV290W42cCycleNamesakeTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV290W42cCycleNamesakeTest.Snapshot: string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(FFx.P('proj'), '*', TSearchOption.soAllDirectories) do
    if F.EndsWith('.pas', True) or F.EndsWith('.dpr', True) or F.EndsWith('.dproj', True) then
      Result:= Result + F + ' ' + THashSHA2.GetHashStringFromFile(F) + sLineBreak;
end;

procedure TDLV290W42cCycleNamesakeTest.Refused(const pMode, pCycle: string);
begin
  var Before: string:= Snapshot;
  var Args: TArray<string>:= ['cycles', '--fix', '--project', FFx.P('proj\CircularDemo.dproj'), '--db', FFx.Db, '--library-db', 'none',
    '--build-timeout', '600'];
  if pMode <> '' then Args:= Args + [pMode];
  if pCycle <> '' then Args:= Args + ['--cycle', pCycle];
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, Args, FFx.Work, RUN_MS);
  Assert.AreEqual(Before, Snapshot, 'a file was written' + sLineBreak + Ran.StdOut);
  Assert.AreEqual(EXIT_REFUSED, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdOut, 'proj\zz\DemoLogger.pas');
  Assert.Contains(Ran.StdOut, 'proj\DemoLogger.pas');
  Assert.Contains(Ran.StdOut, 'nothing written');
end;

procedure TDLV290W42cCycleNamesakeTest.OtherNamesake_DoesNotRefuse;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w42cother');
  try
    for var Src: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do
      if Src.EndsWith('.pas', True) or Src.EndsWith('.dpr', True) or Src.EndsWith('.dproj', True) then
      begin
        Fx.Put('proj\x.tmp', '');
        TFile.Copy(Src, Fx.P('proj\' + ExtractFileName(Src)), True);
      end;
    Fx.Put('proj\a\Zed.pas', 'unit Zed;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Fx.Put('proj\b\Zed.pas', 'unit Zed;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Assert.AreEqual(0, Fx.Index(Fx.P('proj')).Code, 'indexed');
    var Args: TArray<string>:= ['cycles', '--fix', '--project', Fx.P('proj\CircularDemo.dproj'), '--db', Fx.Db, '--library-db', 'none',
      '--build-timeout', '600', '--cycle', '1'];
    var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, Args, Fx.Work, RUN_MS);
    Assert.DoesNotContain(Ran.StdOut, 'indexed files');
    Assert.AreEqual(0, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
    { a namesake of a unit of cycle 1 only: cycle 2 is still planned }
    Fx.Put('proj\c\DemoLogger.pas', TFile.ReadAllText(Fx.P('proj\DemoLogger.pas'), TEncoding.ANSI));
    Assert.AreEqual(0, Fx.Index(Fx.P('proj')).Code, 'indexed again');
    Args[High(Args)]:= '2';
    Ran:= TDLProcess.Run(TT3.Exe, Args, Fx.Work, RUN_MS);
    Assert.DoesNotContain(Ran.StdOut, 'indexed files');
    Assert.AreNotEqual(2, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  finally
    Fx.Free;
  end;
end;

procedure TDLV290W42cCycleNamesakeTest.Report_NamesBothFiles(const pSwitch: string);
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['cycles', pSwitch, '--db', FFx.Db, '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(EXIT_REFUSED, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, 'proj\zz\DemoLogger.pas');
  Assert.Contains(Ran.StdErr, 'proj\DemoLogger.pas');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290W42cCycleNamesakeTest);

end.