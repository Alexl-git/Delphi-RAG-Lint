unit DLT.T2c2.ContextMemberSurfaceLean;

/// <summary>`context` on a METHOD target keeps the owner's Class surface lean: every member signature is listed, but the
/// other members' `///` docs, `//` notes and the target's own `///` line are not; a TYPE target keeps the
/// member docs, --full-surface keeps them for every target, and the target's own doc stays in ## Doc.</summary>
/// <remarks>Twin of tests\autotest\run_context_member_surface_lean.ps1 (9 checks -> 9 tests, same
/// expectations). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_member_surface_lean.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextMemberSurfaceLeanTest = class
  strict private
    FDb: string;
    FBundle: string;
    FSurface: string;
    FTypeSurface: string;
    FFullSurface: string;
  public
    /// <summary>Writes and indexes the fixture and builds the four bundles.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure FixtureIndexBuilt;
    /// <summary>V the method target has a Class surface section.</summary>
    [Test] procedure MethodTargetHasSurface;
    /// <summary>T1 the other members' /// prose is not in the surface.</summary>
    [Test] procedure OtherMemberDocsNotInSurface;
    /// <summary>T2 a // note line is not in the surface.</summary>
    [Test] procedure NoteLineNotInSurface;
    /// <summary>T3 the target's own /// line is not repeated in the surface.</summary>
    [Test] procedure OwnDocNotRepeated;
    /// <summary>C1 CONTROL every member signature is still listed.</summary>
    [Test] procedure EverySignatureListed;
    /// <summary>C2 CONTROL the target's own doc is still in ## Doc.</summary>
    [Test] procedure OwnDocInDocSection;
    /// <summary>C3 CONTROL a TYPE target keeps the member docs.</summary>
    [Test] procedure TypeTargetKeepsMemberDocs;
    /// <summary>C4 CONTROL --full-surface keeps the member docs.</summary>
    [Test] procedure FullSurfaceKeepsMemberDocs;
  end;

implementation

uses
  System.IOUtils,
  DLT.T2c2.Common;

const
  UNIT_TEXT = '''
    unit uLean;

    interface

    type
      TWorker = class
      public
        /// <summary>OneDocProse for One.</summary>
        procedure One;
        /// <summary>TwoDocProse for Two.</summary>
        /// <param name="A">TwoParamProse.</param>
        function Two(A: Integer): Integer;
        // LooseNoteProse about Three.
        procedure Three;
      end;

    implementation

    procedure TWorker.One;
    begin
    end;

    function TWorker.Two(A: Integer): Integer;
    begin
      Result := A;
    end;

    procedure TWorker.Three;
    begin
    end;

    end.
    ''';

procedure TDLT2c2ContextMemberSurfaceLeanTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ContextMemberSurfaceLean', Src);
  TC2.Put(Src, 'uLean.pas', UNIT_TEXT);
  var Db: string:= TPath.Combine(Dir, 'fx.sqlite');
  FDb:= Db;
  TC2.Index(Src, Db, Dir);
  FBundle:= TC2.Ctx(Db, 'modify uLean.TWorker.One', [], Dir).StdOut;
  FSurface:= TC2.Section(FBundle, 'Class surface', False);
  FTypeSurface:= TC2.Section(TC2.Ctx(Db, 'modify uLean.TWorker', [], Dir).StdOut, 'Class surface', False);
  FFullSurface:= TC2.Section(TC2.Ctx(Db, 'modify uLean.TWorker.One', ['--full-surface'], Dir).StdOut, 'Class surface', False);
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.FixtureIndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.MethodTargetHasSurface;
begin
  Assert.AreNotEqual('', FSurface, TC2.Flat(FBundle));
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.OtherMemberDocsNotInSurface;
begin
  Assert.IsFalse(TC2.Has(FSurface, 'TwoDocProse|TwoParamProse'), TC2.Flat(FSurface));
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.NoteLineNotInSurface;
begin
  Assert.IsFalse(TC2.Has(FSurface, 'LooseNoteProse'), TC2.Flat(FSurface));
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.OwnDocNotRepeated;
begin
  Assert.IsFalse(TC2.Has(FSurface, 'OneDocProse'), TC2.Flat(FSurface));
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.EverySignatureListed;
begin
  Assert.IsTrue(TC2.Has(FSurface, 'procedure One;') and TC2.Has(FSurface, 'function Two\(A: Integer\): Integer;') and TC2.Has(FSurface, 'procedure Three;'),
    TC2.Flat(FSurface));
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.OwnDocInDocSection;
begin
  Assert.IsTrue(TC2.Has(TC2.Section(FBundle, 'Doc', False), 'OneDocProse'), 'the ## Doc section');
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.TypeTargetKeepsMemberDocs;
begin
  Assert.IsTrue(TC2.Has(FTypeSurface, 'TwoDocProse') and TC2.Has(FTypeSurface, 'OneDocProse'), TC2.Flat(FTypeSurface));
end;

procedure TDLT2c2ContextMemberSurfaceLeanTest.FullSurfaceKeepsMemberDocs;
begin
  Assert.IsTrue(TC2.Has(FFullSurface, 'TwoDocProse') and TC2.Has(FFullSurface, 'LooseNoteProse'), TC2.Flat(FFullSurface));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextMemberSurfaceLeanTest);

end.
