unit DLT.T2a4.ClosureMainsource;

/// <summary>B12: the compile closure of a .dproj starts from the program file named in MainSource, not from the
/// sibling name.dpr (other.dpr, sub\Main.dpr, a .dpk); groups 4 (no MainSource) and 5 (MainSource names a missing
/// file) are the unchanged-behaviour positive controls.</summary>
/// <remarks>Twin of tests\autotest\run_closure_mainsource.ps1 (8 checks -> 5 tests, one per group; every assert
/// message names its Check). Driven through `index --project --dry-run`; a dry run writes no DB. Category t2a4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_closure_mainsource.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4ClosureMainsourceTest = class
  strict private
    FWork: string;
    procedure WriteUnit(const pPath, pName: string);
    procedure WriteDproj(const pDir, pMain: string);
    procedure SiblingCase(const pGroup, pMain: string);
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>[1] MainSource names other.dpr; a decoy sibling P.dpr holds different units.</summary>
    [Test] procedure MainSourceBeatsSibling;
    /// <summary>[2] MainSource in a subfolder, `in` paths relative to that program.</summary>
    [Test] procedure MainSourceInSubfolder;
    /// <summary>[3] MainSource names a .dpk and no sibling program exists.</summary>
    [Test] procedure MainSourceIsPackage;
    /// <summary>[4] control: no MainSource, sibling P.dpr (unchanged).</summary>
    [Test] procedure NoMainSourceUsesSibling;
    /// <summary>[5] control: MainSource names a missing file, sibling P.dpr answers (unchanged).</summary>
    [Test] procedure MissingMainSourceFallsBack;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2a4.Common;

procedure TDLT2a4ClosureMainsourceTest.WriteUnit(const pPath, pName: string);
begin
  TT2a.Put(pPath, ['unit ' + pName + ';', 'interface', 'implementation', 'end.']);
end;

procedure TDLT2a4ClosureMainsourceTest.WriteDproj(const pDir, pMain: string);
begin
  var Ms: string:= if pMain <> '' then '<MainSource>' + pMain + '</MainSource>' else '';
  TT2a.Put(TPath.Combine(pDir, 'P.dproj'), ['<Project><PropertyGroup>' + Ms + '<ProjectVersion>20.1</ProjectVersion></PropertyGroup></Project>']);
end;

procedure TDLT2a4ClosureMainsourceTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('closmain');
end;

procedure TDLT2a4ClosureMainsourceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4ClosureMainsourceTest.MainSourceBeatsSibling;
begin
  var D: string:= TPath.Combine(FWork, 'g1');
  TT2a.Put(TPath.Combine(D, 'other.dpr'), ['program Other;', 'uses', '  RealA in ''RealA.pas'';', 'begin', 'end.']);
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  DecoyA in ''DecoyA.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'RealA.pas'), 'RealA');
  WriteUnit(TPath.Combine(D, 'DecoyA.pas'), 'DecoyA');
  WriteDproj(D, 'other.dpr');
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(Length(C.Files) >= 1, 'the closure printed (raw shape): ' + C.Raw);
  Assert.IsTrue(C.LeafCount('RealA.pas') > 0, 'RealA.pas (member of other.dpr) is in the closure: ' + C.Show);
  Assert.IsTrue(C.LeafCount('DecoyA.pas') = 0, 'DecoyA.pas (member of the sibling P.dpr) is not: ' + C.Show);
end;

procedure TDLT2a4ClosureMainsourceTest.MainSourceInSubfolder;
begin
  var D: string:= TPath.Combine(FWork, 'g2');
  TT2a.Put(TPath.Combine(D, 'sub\Main.dpr'), ['program Main;', 'uses', '  SubA in ''SubA.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'sub\SubA.pas'), 'SubA');
  WriteDproj(D, 'sub\Main.dpr');
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.LeafCount('SubA.pas') > 0, 'SubA.pas is in the closure: ' + C.Show);
end;

procedure TDLT2a4ClosureMainsourceTest.MainSourceIsPackage;
begin
  var D: string:= TPath.Combine(FWork, 'g3');
  TT2a.Put(TPath.Combine(D, 'Pkg.dpk'), ['package Pkg;', 'contains', '  PkgA in ''PkgA.pas'';', 'end.']);
  WriteUnit(TPath.Combine(D, 'PkgA.pas'), 'PkgA');
  WriteDproj(D, 'Pkg.dpk');
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.LeafCount('PkgA.pas') > 0, 'PkgA.pas is in the closure: ' + C.Show);
end;

procedure TDLT2a4ClosureMainsourceTest.SiblingCase(const pGroup, pMain: string);
begin
  var D: string:= TPath.Combine(FWork, pGroup);
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  SibA in ''SibA.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'SibA.pas'), 'SibA');
  WriteDproj(D, pMain);
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.LeafCount('SibA.pas') > 0, 'SibA.pas is in the closure: ' + C.Show);
end;

procedure TDLT2a4ClosureMainsourceTest.NoMainSourceUsesSibling;
begin
  SiblingCase('g4', '');
end;

procedure TDLT2a4ClosureMainsourceTest.MissingMainSourceFallsBack;
begin
  SiblingCase('g5', 'gone.dpr');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4ClosureMainsourceTest);

end.
