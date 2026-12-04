unit DLT.T2d3.ConvertScaffoldAssignability;

/// <summary>convert-scaffold restricts its auto-#link targets to valid assignment targets: the default (dfm) surface
/// takes published properties only, `--surface pas` also takes public leaves and fields, a read-only const is never a
/// target on either surface, an unreachable target is reported DROPPED on the From side, and the emitted rules
/// round-trip through convert-validate with exactly the three expected unreachable warnings.</summary>
/// <remarks>Twin of tests\autotest\run_convert_scaffold_assignability.ps1 (21 checks -> 21 tests; the three scaffold
/// runs and the round trip happen once in SetupFixture). Fixture ScafFix.pas is inline. Category t2d3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_convert_scaffold_assignability.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d3')]
  TDLT2d3ConvertScaffoldAssignabilityTest = class
  strict private
    FWork: string;
    FIndexExit, FDfmExit, FExplicitExit, FPasExit, FOutExit, FValExit, FBadExit: Integer;
    FDfm, FExplicit, FPas, FValOut, FBadOut: string;
    FEmitted: string;
  public
    /// <summary>Stages the fixture, indexes it and runs every verb once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure Index_Exit0;
    /// <summary>default scaffold exits 0.</summary>
    [Test] procedure Default_Exit0;
    /// <summary>default: Color gets a concrete #link.</summary>
    [Test] procedure Default_ColorLinked;
    /// <summary>default: KMax (read-only) is not mentioned.</summary>
    [Test] procedure Default_KMaxAbsent;
    /// <summary>default: Caption gets no #link.</summary>
    [Test] procedure Default_CaptionNoLink;
    /// <summary>default: Caption gets no #default.</summary>
    [Test] procedure Default_CaptionNoDefault;
    /// <summary>default: Caption is reported DROPPED on the From side.</summary>
    [Test] procedure Default_CaptionDropped;
    /// <summary>default: FThing gets no #link.</summary>
    [Test] procedure Default_FThingNoLink;
    /// <summary>default: FThing gets no #default.</summary>
    [Test] procedure Default_FThingNoDefault;
    /// <summary>default: FThing is reported DROPPED on the From side.</summary>
    [Test] procedure Default_FThingDropped;
    /// <summary>--surface dfm exits 0.</summary>
    [Test] procedure Explicit_Exit0;
    /// <summary>--surface dfm output equals the default output.</summary>
    [Test] procedure Explicit_EqualsDefault;
    /// <summary>--surface pas exits 0.</summary>
    [Test] procedure Pas_Exit0;
    /// <summary>pas: Color still gets a concrete #link.</summary>
    [Test] procedure Pas_ColorLinked;
    /// <summary>pas: Caption (public-only) is now included.</summary>
    [Test] procedure Pas_CaptionIncluded;
    /// <summary>pas: KMax is still not mentioned.</summary>
    [Test] procedure Pas_KMaxAbsent;
    /// <summary>pas: FThing (writable field) is now included.</summary>
    [Test] procedure Pas_FThingIncluded;
    /// <summary>--out exits 0.</summary>
    [Test] procedure Out_Exit0;
    /// <summary>The emitted file exists.</summary>
    [Test] procedure Out_FileExists;
    /// <summary>Round trip: convert-validate OK with exactly the three unreachable warnings.</summary>
    [Test] procedure RoundTrip_ThreeUnreachableWarnings;
    /// <summary>A bad --surface value exits 2.</summary>
    [Test] procedure BadSurface_Exit2;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine,
  DLT.T2d1.Common;

const
  FIX_BODY = 'unit ScafFix;'#10#10'interface'#10#10'type'#10'  TFrom = class(TPersistent)'#10'  private'#10'    FColor: Integer;'#10 +
    '    FCaption: string;'#10'  public'#10'    FThing: Integer;'#10'  published'#10'    property Color: Integer read FColor write FColor;'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10#10'  TTo = class(TPersistent)'#10'  private'#10 +
    '    FColor: Integer;'#10'    FCaption: string;'#10'  public'#10'    FThing: Integer;'#10'    const KMax: Integer = 5;'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  published'#10'    property Color: Integer read FColor write FColor;'#10 +
    '  end;'#10#10'implementation'#10#10'end.'#10;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d3-scafassign');
  var Fx: string:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(Fx);
  TDA.Write(TPath.Combine(Fx, 'ScafFix.pas'), FIX_BODY);
  var Db: string:= TPath.Combine(FWork, 'scaffix.sqlite');
  FIndexExit:= TDA.Run(['index', Fx, '--db', Db], FWork).ExitCode;
  var R: TDLRunResult:= TDA.Run(['convert-scaffold', '--from', 'ScafFix.TFrom', '--to', 'ScafFix.TTo', '--db', Db], FWork);
  FDfmExit:= R.ExitCode;
  FDfm:= R.StdOut;
  R:= TDA.Run(['convert-scaffold', '--from', 'ScafFix.TFrom', '--to', 'ScafFix.TTo', '--surface', 'dfm', '--db', Db], FWork);
  FExplicitExit:= R.ExitCode;
  FExplicit:= R.StdOut;
  R:= TDA.Run(['convert-scaffold', '--from', 'ScafFix.TFrom', '--to', 'ScafFix.TTo', '--surface', 'pas', '--db', Db], FWork);
  FPasExit:= R.ExitCode;
  FPas:= R.StdOut;
  FEmitted:= TPath.Combine(FWork, 'emitted-pas-rules.txt');
  FOutExit:= TDA.Run(['convert-scaffold', '--from', 'ScafFix.TFrom', '--to', 'ScafFix.TTo', '--surface', 'pas', '--out', FEmitted,
    '--db', Db], FWork).ExitCode;
  R:= TDA.Run(['convert-validate', '--rules', FEmitted, '--from', 'ScafFix.TFrom', '--to', 'ScafFix.TTo', '--db', Db], FWork);
  FValExit:= R.ExitCode;
  FValOut:= R.StdOut;
  R:= TDA.Run(['convert-scaffold', '--from', 'ScafFix.TFrom', '--to', 'ScafFix.TTo', '--surface', 'bogus', '--db', Db], FWork);
  FBadExit:= R.ExitCode;
  FBadOut:= R.Both;
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Index_Exit0;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit');
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_Exit0;
begin
  Assert.AreEqual(0, FDfmExit, FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_ColorLinked;
begin
  Assert.IsTrue(TDA.Rx(FDfm, '#link\s+Color\s+<-\s+Color'), FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_KMaxAbsent;
begin
  Assert.IsFalse(TDA.Rx(FDfm, 'KMax'), FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_CaptionNoLink;
begin
  Assert.IsFalse(TDA.Rx(FDfm, '#link\s+Caption'), FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_CaptionNoDefault;
begin
  Assert.IsFalse(TDA.Rx(FDfm, '#default\s+Caption'), FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_CaptionDropped;
begin
  Assert.IsTrue(TDA.Rx(FDfm, '#note\s+DROPPED\s+Caption\s+\(no T target\)'), FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_FThingNoLink;
begin
  Assert.IsFalse(TDA.Rx(FDfm, '#link\s+FThing'), FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_FThingNoDefault;
begin
  Assert.IsFalse(TDA.Rx(FDfm, '#default\s+FThing'), FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Default_FThingDropped;
begin
  Assert.IsTrue(TDA.Rx(FDfm, '#note\s+DROPPED\s+FThing\s+\(no T target\)'), FDfm);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Explicit_Exit0;
begin
  Assert.AreEqual(0, FExplicitExit, FExplicit);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Explicit_EqualsDefault;
begin
  Assert.AreEqual(FDfm, FExplicit, '--surface dfm output differs from the default output');
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Pas_Exit0;
begin
  Assert.AreEqual(0, FPasExit, FPas);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Pas_ColorLinked;
begin
  Assert.IsTrue(TDA.Rx(FPas, '#link\s+Color\s+<-\s+Color'), FPas);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Pas_CaptionIncluded;
begin
  Assert.IsTrue(TDA.Rx(FPas, '#link\s+Caption\s+<-\s+Caption'), FPas);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Pas_KMaxAbsent;
begin
  Assert.IsFalse(TDA.Rx(FPas, 'KMax'), FPas);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Pas_FThingIncluded;
begin
  Assert.IsTrue(TDA.Rx(FPas, '#link\s+FThing\s+<-\s+FThing'), FPas);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Out_Exit0;
begin
  Assert.AreEqual(0, FOutExit, 'scaffold --out exit');
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.Out_FileExists;
begin
  Assert.IsTrue(TFile.Exists(FEmitted), FEmitted);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.RoundTrip_ThreeUnreachableWarnings;
begin
  var Lines: Integer:= 0;
  var Warn: Integer:= 0;
  var Cap, ToThing, FromThing: Integer;
  Cap:= 0;
  ToThing:= 0;
  FromThing:= 0;
  for var L: string in FValOut.Replace(#13#10, #10).Split([#10]) do
  begin
    if not TDA.Rx(L, '^\s*line \d+: ') then
      Continue;
    Inc(Lines);
    if TDA.Rx(L, ': warning: .* never applied unless a descendant class changes its visibility\s*$') then
    begin
      Inc(Warn);
      if TDA.Rx(L, ': warning: Caption: Caption is public in ScafFix\.TTo;') then
        Inc(Cap);
      if TDA.Rx(L, ': warning: FThing: FThing is public in ScafFix\.TTo;') then
        Inc(ToThing);
      if TDA.Rx(L, ': warning: FThing: FThing is public in ScafFix\.TFrom;') then
        Inc(FromThing);
    end;
  end;
  var CountsOk: Boolean:= (Lines = 3) and (Warn = 3) and (Cap = 1);  // dl:ok magic-literal@c890 -- REVIEWED 2026-12-04 DLINT: ordinal of the planted cycle / fixture entry this test inspects
  var ThingsOk: Boolean:= (ToThing = 1) and (FromThing = 1);
  Assert.IsTrue((FValExit = 0) and TDA.Rx(FValOut, '(?m)^OK') and CountsOk and ThingsOk, 'exit=' + FValExit.ToString + ' lines=' + Lines.ToString + ' warn=' + Warn.ToString + '; out=' + FValOut);
end;

procedure TDLT2d3ConvertScaffoldAssignabilityTest.BadSurface_Exit2;
begin
  Assert.AreEqual(2, FBadExit, FBadOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3ConvertScaffoldAssignabilityTest);

end.
