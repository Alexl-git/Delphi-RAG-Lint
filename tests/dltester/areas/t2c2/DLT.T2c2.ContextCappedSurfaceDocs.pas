unit DLT.T2c2.ContextCappedSurfaceDocs;

/// <summary>`context` on a big type under --max-body-tokens: the Class surface drops the doc of every member whose
/// body was cut, keeps the docs of kept members and every declaration, keeps a focus word's doc; an uncapped
/// run, a small type and --full-surface keep every doc.</summary>
/// <remarks>Twin of tests\autotest\run_context_capped_surface_docs.ps1 (9 checks -> 9 tests, same
/// expectations; the generated routine bodies come from TC2.CapImpl). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_capped_surface_docs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextCappedSurfaceDocsTest = class
  strict private
    FDb: string;
    FBundle: string;
    FCappedSurface: string;
    FFocusSurface: string;
    FUncappedSurface: string;
    FSmallSurface: string;
    FFullSurface: string;
  public
    /// <summary>Writes and indexes the fixture and builds the six bundles.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>V2 the surface section exists.</summary>
    [Test] procedure SurfaceSectionExists;
    /// <summary>S1 capped: docs of omitted members are dropped.</summary>
    [Test] procedure OmittedMemberDocsDropped;
    /// <summary>S2 capped: docs of kept members stay.</summary>
    [Test] procedure KeptMemberDocsStay;
    /// <summary>S4 declarations of omitted members stay.</summary>
    [Test] procedure OmittedDeclarationsStay;
    /// <summary>S3 a focus word keeps that member's doc.</summary>
    [Test] procedure FocusWordKeepsDoc;
    /// <summary>C1 CONTROL uncapped keeps every doc.</summary>
    [Test] procedure UncappedKeepsEveryDoc;
    /// <summary>C2 CONTROL a small type keeps its docs.</summary>
    [Test] procedure SmallTypeKeepsDocs;
    /// <summary>C3 CONTROL --full-surface keeps every doc.</summary>
    [Test] procedure FullSurfaceKeepsEveryDoc;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c2.Common;

const
  HEAD_TEXT = '''
    unit uCap;


    interface

    type
      TBig = class
      private
        FX: Integer;
      public
        /// DOCHELPER helper doc
        procedure Helper;
        /// DOCALPHA alpha doc
        procedure Alpha;
        /// DOCBETA beta doc
        procedure Beta;
        /// DOCBULKY bulky doc
        procedure Bulky;
        /// DOCFOCUS focus doc
        procedure Focus;
      end;

      TSmall = class
      public
        /// DOCONE one doc
        procedure One;
        procedure Two;
      end;

    implementation


    ''';
  CAP = '350';

procedure TDLT2c2ContextCappedSurfaceDocsTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ContextCappedSurfaceDocs', Src);
  TC2.Put(Src, 'uCap.pas', HEAD_TEXT + TC2.CapImpl + #10 + 'end.' + #10);
  FDb:= TPath.Combine(Dir, 'fx.sqlite');
  TC2.Index(Src, FDb, Dir);
  FBundle:= TC2.Ctx(FDb, 'modify uCap.TBig', ['--max-body-tokens', CAP], Dir).StdOut;
  FCappedSurface:= TC2.Section(FBundle, 'Class surface');
  FFocusSurface:= TC2.Section(TC2.Ctx(FDb, 'modify uCap.TBig Focus', ['--max-body-tokens', CAP], Dir).StdOut, 'Class surface');
  FUncappedSurface:= TC2.Section(TC2.Ctx(FDb, 'modify uCap.TBig', ['--max-body-tokens', '0'], Dir).StdOut, 'Class surface');
  FSmallSurface:= TC2.Section(TC2.Ctx(FDb, 'modify uCap.TSmall', [], Dir).StdOut, 'Class surface');
  FFullSurface:= TC2.Section(TC2.Ctx(FDb, 'modify uCap.TBig', ['--max-body-tokens', CAP, '--full-surface'], Dir).StdOut, 'Class surface');
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.SurfaceSectionExists;
begin
  Assert.AreNotEqual('', FCappedSurface, TC2.Flat(FBundle));
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.OmittedMemberDocsDropped;
begin
  Assert.IsFalse(TC2.Has(FCappedSurface, 'DOCBETA') or TC2.Has(FCappedSurface, 'DOCBULKY'), TC2.Flat(FCappedSurface));
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.KeptMemberDocsStay;
begin
  Assert.IsTrue(TC2.Has(FCappedSurface, 'DOCHELPER') and TC2.Has(FCappedSurface, 'DOCALPHA'), TC2.Flat(FCappedSurface));
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.OmittedDeclarationsStay;
begin
  Assert.IsTrue(TC2.Has(FCappedSurface, 'procedure Beta;') and TC2.Has(FCappedSurface, 'procedure Bulky;'), TC2.Flat(FCappedSurface));
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.FocusWordKeepsDoc;
begin
  Assert.IsTrue(TC2.Has(FFocusSurface, 'DOCFOCUS'), TC2.Flat(FFocusSurface));
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.UncappedKeepsEveryDoc;
begin
  Assert.IsTrue(TC2.Has(FUncappedSurface, 'DOCBETA') and TC2.Has(FUncappedSurface, 'DOCBULKY') and TC2.Has(FUncappedSurface, 'DOCHELPER'), TC2.Flat(FUncappedSurface));
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.SmallTypeKeepsDocs;
begin
  Assert.IsTrue(TC2.Has(FSmallSurface, 'DOCONE'), TC2.Flat(FSmallSurface));
end;

procedure TDLT2c2ContextCappedSurfaceDocsTest.FullSurfaceKeepsEveryDoc;
begin
  Assert.IsTrue(TC2.Has(FFullSurface, 'DOCBETA') and TC2.Has(FFullSurface, 'DOCBULKY'), TC2.Flat(FFullSurface));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextCappedSurfaceDocsTest);

end.
