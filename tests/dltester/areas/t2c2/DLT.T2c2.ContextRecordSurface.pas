unit DLT.T2c2.ContextRecordSurface;

/// <summary>`context` lean surface: the DFM component-field filter applies only to a CLASS owner. A RECORD target (and a
/// method target on a record) lists every field, documented or not; a form-like class still has its component
/// fields stripped in lean mode (and keeps a public plain field and its handler); --full-surface shows them.</summary>
/// <remarks>Twin of tests\autotest\run_context_record_surface.ps1 (12 checks -> 12 tests, same expectations).
/// Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_record_surface.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextRecordSurfaceTest = class
  strict private
    FRec: string;
    FMethod: string;
    FLean: string;
    FFull: string;
    FDbBuilt: Boolean;
    function HasField(const pText, pName, pType: string): Boolean;
    function Surface(const pDb, pDir, pTask: string; const pExtra: array of string): string;
  public
    /// <summary>Writes and indexes the fixture and builds the four surfaces.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure FixtureIndexBuilt;
    /// <summary>V the record target has a Class surface section.</summary>
    [Test] procedure RecordTargetHasSurface;
    /// <summary>T1a undocumented field Alpha is listed.</summary>
    [Test] procedure UndocumentedAlphaListed;
    /// <summary>T1b documented field Beta is listed.</summary>
    [Test] procedure DocumentedBetaListed;
    /// <summary>T1c undocumented field Gamma is listed.</summary>
    [Test] procedure UndocumentedGammaListed;
    /// <summary>T1d documented field Delta is listed.</summary>
    [Test] procedure DocumentedDeltaListed;
    /// <summary>T1e the method Describe is listed too.</summary>
    [Test] procedure MethodListedToo;
    /// <summary>T1f CONTROL an invented member is absent.</summary>
    [Test] procedure InventedMemberAbsent;
    /// <summary>T2 a METHOD target on the record lists all four fields in its owner surface.</summary>
    [Test] procedure MethodTargetListsAllFields;
    /// <summary>P1 POSITIVE CONTROL a form-like class still has Button1/Edit1 stripped in lean mode.</summary>
    [Test] procedure FormComponentFieldsStrippedWhenLean;
    /// <summary>P1b and keeps its handler, its public plain field and its public method.</summary>
    [Test] procedure FormKeepsHandlerFieldAndMethod;
    /// <summary>P2 POSITIVE CONTROL --full-surface shows the component fields again.</summary>
    [Test] procedure FullSurfaceShowsComponentFields;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c2.Common;

const
  UNIT_TEXT = '''
    unit uRec;

    interface

    type
      TPayload = record
        Alpha: Integer;
        /// <summary>Documented beta.</summary>
        Beta: string;
        Gamma: Boolean;
        /// <summary>Documented delta.</summary>
        Delta: Int64;
        function Describe: string;
      end;

      TMainForm = class(TForm)
        Button1: TButton;
        Edit1: TEdit;
        procedure Button1Click(Sender: TObject);
      public
        FCount: Integer;
        procedure Refresh;
      end;

    implementation

    function TPayload.Describe: string;
    begin
      Result := Beta;
    end;

    procedure TMainForm.Button1Click(Sender: TObject);
    begin
      FCount := FCount + 1;
    end;

    procedure TMainForm.Refresh;
    begin
      FCount := 0;
    end;

    end.
    ''';

function TDLT2c2ContextRecordSurfaceTest.HasField(const pText, pName, pType: string): Boolean;
begin
  Result:= TC2.Has(pText, '(?m)^\s*' + pName + '\s*:\s*' + pType + '\s*;');
end;

function TDLT2c2ContextRecordSurfaceTest.Surface(const pDb, pDir, pTask: string; const pExtra: array of string): string;
begin
  Result:= TC2.Section(TC2.Ctx(pDb, pTask, pExtra, pDir).StdOut, 'Class surface');
end;

procedure TDLT2c2ContextRecordSurfaceTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ContextRecordSurface', Src);
  TC2.Put(Src, 'uRec.pas', UNIT_TEXT);
  var Db: string:= TPath.Combine(Dir, 'fx.sqlite');
  TC2.Index(Src, Db, Dir);
  FDbBuilt:= TFile.Exists(Db);
  FRec:= Surface(Db, Dir, 'modify uRec.TPayload', []);
  FMethod:= Surface(Db, Dir, 'modify uRec.TPayload.Describe', []);
  FLean:= Surface(Db, Dir, 'modify uRec.TMainForm', []);
  FFull:= Surface(Db, Dir, 'modify uRec.TMainForm', ['--full-surface']);
end;

procedure TDLT2c2ContextRecordSurfaceTest.FixtureIndexBuilt;
begin
  Assert.IsTrue(FDbBuilt, 'the fixture index database was not written');
end;

procedure TDLT2c2ContextRecordSurfaceTest.RecordTargetHasSurface;
begin
  Assert.AreNotEqual('', FRec, 'no surface at all');
end;

procedure TDLT2c2ContextRecordSurfaceTest.UndocumentedAlphaListed;
begin
  Assert.IsTrue(HasField(FRec, 'Alpha', 'Integer'), TC2.Flat(FRec));
end;

procedure TDLT2c2ContextRecordSurfaceTest.DocumentedBetaListed;
begin
  Assert.IsTrue(HasField(FRec, 'Beta', 'string'), TC2.Flat(FRec));
end;

procedure TDLT2c2ContextRecordSurfaceTest.UndocumentedGammaListed;
begin
  Assert.IsTrue(HasField(FRec, 'Gamma', 'Boolean'), TC2.Flat(FRec));
end;

procedure TDLT2c2ContextRecordSurfaceTest.DocumentedDeltaListed;
begin
  Assert.IsTrue(HasField(FRec, 'Delta', 'Int64'), TC2.Flat(FRec));
end;

procedure TDLT2c2ContextRecordSurfaceTest.MethodListedToo;
begin
  Assert.IsTrue(TC2.Has(FRec, 'function Describe'), TC2.Flat(FRec));
end;

procedure TDLT2c2ContextRecordSurfaceTest.InventedMemberAbsent;
begin
  Assert.IsFalse(TC2.Has(FRec, 'ZzNotAMember'), 'the match is not vacuous');
end;

procedure TDLT2c2ContextRecordSurfaceTest.MethodTargetListsAllFields;
begin
  Assert.IsTrue(HasField(FMethod, 'Alpha', 'Integer') and HasField(FMethod, 'Beta', 'string') and HasField(FMethod, 'Gamma', 'Boolean')
    and HasField(FMethod, 'Delta', 'Int64'), TC2.Flat(FMethod));
end;

procedure TDLT2c2ContextRecordSurfaceTest.FormComponentFieldsStrippedWhenLean;
begin
  Assert.IsTrue((FLean <> '') and not HasField(FLean, 'Button1', 'TButton') and not HasField(FLean, 'Edit1', 'TEdit'), TC2.Flat(FLean));
end;

procedure TDLT2c2ContextRecordSurfaceTest.FormKeepsHandlerFieldAndMethod;
begin
  Assert.IsTrue(TC2.Has(FLean, 'Button1Click') and HasField(FLean, 'FCount', 'Integer') and TC2.Has(FLean, 'procedure Refresh'), TC2.Flat(FLean));
end;

procedure TDLT2c2ContextRecordSurfaceTest.FullSurfaceShowsComponentFields;
begin
  Assert.IsTrue(HasField(FFull, 'Button1', 'TButton') and HasField(FFull, 'Edit1', 'TEdit'), TC2.Flat(FFull));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextRecordSurfaceTest);

end.
