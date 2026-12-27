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

initialization
  TDUnitX.RegisterTestFixture(TDLV290W42cCycleNamesakeTest);

end.