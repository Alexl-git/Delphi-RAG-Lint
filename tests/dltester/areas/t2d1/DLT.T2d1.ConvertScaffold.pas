unit DLT.T2d1.ConvertScaffold;

/// <summary>convert-scaffold emits a valid conversion-rules file from the property trees of a From and a To type:
/// the #convert header, a concrete #link, an ambiguous `#link Color &lt;- ???` with a candidates note, a DROPPED
/// note, a clean convert-validate round trip of the emitted file, and the bad-argument exit codes.</summary>
/// <remarks>Twin of tests\autotest\run_convert_scaffold.ps1 (13 checks -> 13 tests, one per printed check, same order). Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_convert_scaffold.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1ConvertScaffoldTest = class
  strict private
    FWork: string;
    FIndexCode, FScafExit, FOutExit, FValExit, FNoArgsExit, FBadFromExit: Integer;
    FScaf, FValOut, FBadFromOut, FEmitted: string;
  public
    /// <summary>Indexes the ConvFix fixture and runs every call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure Index_ExitsZero;
    /// <summary>scaffold exits 0.</summary>
    [Test] procedure Scaffold_ExitsZero;
    /// <summary>header #convert TFrom -> TTo.</summary>
    [Test] procedure Header_Convert;
    /// <summary>at least one concrete #link (no ???).</summary>
    [Test] procedure Concrete_Link;
    /// <summary>ambiguous #link Color &lt;- ???.</summary>
    [Test] procedure Ambiguous_Link;
    /// <summary>candidates: note present.</summary>
    [Test] procedure Candidates_Note;
    /// <summary>DROPPED note for Gone.</summary>
    [Test] procedure Dropped_Note;
    /// <summary>scaffold --out exits 0 and the file exists.</summary>
    [Test] procedure Out_ExitsZero;
    /// <summary>the emitted file exists.</summary>
    [Test] procedure Out_FileExists;
    /// <summary>round-trip convert-validate exits 0.</summary>
    [Test] procedure RoundTrip_ValidateExit0;
    /// <summary>missing --from/--to exits 2.</summary>
    [Test] procedure MissingArgs_Exit2;
    /// <summary>unresolved --from exits 1.</summary>
    [Test] procedure UnresolvedFrom_Exit1;
    /// <summary>unresolved --from names the type.</summary>
    [Test] procedure UnresolvedFrom_NamesType;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  FIX = 'unit ConvFix;'#10'interface'#10'type'#10'  TSub = class(TPersistent)'#10'  private'#10'    FColor: Integer;'#10'  published'#10 +
    '    property Color: Integer read FColor write FColor;'#10'  end;'#10'  TFrom = class(TPersistent)'#10'  private'#10'    FColor: Integer;'#10 +
    '    FSub: TSub;'#10'    FGone: Integer;'#10'  published'#10'    property Color: Integer read FColor write FColor;'#10 +
    '    property Sub: TSub read FSub write FSub;'#10'    property Gone: Integer read FGone write FGone;'#10'  end;'#10 +
    '  TTo = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10'    FColor: Integer;'#10'    FSub: TSub;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'    property Color: Integer read FColor write FColor;'#10 +
    '    property Sub: TSub read FSub write FSub;'#10'  end;'#10'implementation'#10'end.'#10;

procedure TDLT2d1ConvertScaffoldTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-scaffold');
  var Src: string:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(Src);
  TDA.Write(TPath.Combine(Src, 'ConvFix.pas'), FIX);
  var Db: string:= TPath.Combine(FWork, 'convfix.sqlite');
  FIndexCode:= TDA.Run(['index', Src, '--db', Db], FWork).ExitCode;
  var R:= TDA.Run(['convert-scaffold', '--from', 'ConvFix.TFrom', '--to', 'ConvFix.TTo', '--db', Db], FWork);
  FScaf:= R.Both;
  FScafExit:= R.ExitCode;
  FEmitted:= TPath.Combine(FWork, 'emitted-rules.txt');
  FOutExit:= TDA.Run(['convert-scaffold', '--from', 'ConvFix.TFrom', '--to', 'ConvFix.TTo', '--out', FEmitted, '--db', Db], FWork).ExitCode;
  var V:= TDA.Run(['convert-validate', '--rules', FEmitted, '--from', 'ConvFix.TFrom', '--to', 'ConvFix.TTo', '--db', Db], FWork);
  FValExit:= V.ExitCode;
  FValOut:= V.Both;
  FNoArgsExit:= TDA.Run(['convert-scaffold'], FWork).ExitCode;
  var B:= TDA.Run(['convert-scaffold', '--from', 'ConvFix.TNope', '--to', 'ConvFix.TTo', '--db', Db], FWork);
  FBadFromExit:= B.ExitCode;
  FBadFromOut:= B.Both;
end;

procedure TDLT2d1ConvertScaffoldTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1ConvertScaffoldTest.Index_ExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit');
end;

procedure TDLT2d1ConvertScaffoldTest.Scaffold_ExitsZero;
begin
  Assert.AreEqual(0, FScafExit, 'scaffold exit: ' + FScaf);
end;

procedure TDLT2d1ConvertScaffoldTest.Header_Convert;
begin
  Assert.IsTrue(TDA.Rx(FScaf, '#convert\s+ConvFix\.TFrom\s+->\s+ConvFix\.TTo'), FScaf);
end;

procedure TDLT2d1ConvertScaffoldTest.Concrete_Link;
begin
  Assert.IsTrue(TDA.Rx(FScaf, '(?m)^\s*#link\s+\S+\s+<-\s+(?!\?\?\?)\S'), FScaf);
end;

procedure TDLT2d1ConvertScaffoldTest.Ambiguous_Link;
begin
  Assert.IsTrue(TDA.Rx(FScaf, '#link\s+Color\s+<-\s+\?\?\?'), FScaf);
end;

procedure TDLT2d1ConvertScaffoldTest.Candidates_Note;
begin
  Assert.IsTrue(TDA.Rx(FScaf, '#note\s+candidates:'), FScaf);
end;

procedure TDLT2d1ConvertScaffoldTest.Dropped_Note;
begin
  Assert.IsTrue(TDA.Rx(FScaf, '#note\s+DROPPED\s+Gone'), FScaf);
end;

procedure TDLT2d1ConvertScaffoldTest.Out_ExitsZero;
begin
  Assert.AreEqual(0, FOutExit, 'scaffold --out exit');
end;

procedure TDLT2d1ConvertScaffoldTest.Out_FileExists;
begin
  Assert.IsTrue(TFile.Exists(FEmitted), 'emitted file exists');
end;

procedure TDLT2d1ConvertScaffoldTest.RoundTrip_ValidateExit0;
begin
  Assert.AreEqual(0, FValExit, FValOut);
end;

procedure TDLT2d1ConvertScaffoldTest.MissingArgs_Exit2;
begin
  Assert.AreEqual(2, FNoArgsExit, 'exit');
end;

procedure TDLT2d1ConvertScaffoldTest.UnresolvedFrom_Exit1;
begin
  Assert.AreEqual(1, FBadFromExit, FBadFromOut);
end;

procedure TDLT2d1ConvertScaffoldTest.UnresolvedFrom_NamesType;
begin
  Assert.IsTrue(TDA.Rx(FBadFromOut, 'ConvFix\.TNope'), FBadFromOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1ConvertScaffoldTest);

end.
