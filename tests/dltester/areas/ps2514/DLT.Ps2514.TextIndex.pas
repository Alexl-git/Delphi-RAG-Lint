unit DLT.Ps2514.TextIndex;

/// <summary>Twin of the two tests\textindex design-spike scripts, fts5_spike.ps1 and schema_v10.ps1: the engine's own `--selftest-fts5` (FTS5 with the trigram tokenizer works) and `--selftest-schema` (an indexed DB holds the v10 string tables).</summary>
/// <remarks>Four checks, one per verdict of the scripts: fts5_spike exits 0 when `--selftest-fts5` exits 0; schema_v10 indexes a one-unit folder (`const C = 'hello world'`) and requires the `--selftest-schema` listing to name string_literals, string_fts and string_fts_tri, each its own check. The engine is TDLPaths.EngineExe, spawned. Category ps2514.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>tests\textindex spike scripts twin.</summary>
  [TestFixture]
  [Category('ps2514')]
  TDLPs2514TextIndexTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both self-tests once and records the four checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2514TextIndexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.Ps2514.Common;

const
  ID_FTS5 = 'fts5_spike: --selftest-fts5 exits 0 (FTS5 + trigram available)';
  ID_LIT = 'schema_v10: table string_literals exists';
  ID_FTS = 'schema_v10: table string_fts exists';
  ID_TRI = 'schema_v10: table string_fts_tri exists';
  PAS_SRC = 'unit A; interface implementation const C = ''hello world''; end.';

procedure TDLPs2514TextIndexTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2514ti');
  try
    var Fts: TDLProcResult:= Eng(Fx, ['--selftest-fts5']);
    FRec.Add(ID_FTS5, Fts.ExitCode = 0, 'exit=' + IntToStr(Fts.ExitCode) + ' ' + Fts.Both.Trim);
    Fx.Put('src\a.pas', PAS_SRC);
    var Db: string:= Fx.P('idx.sqlite');
    Eng(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Tables: string:= Eng(Fx, ['--selftest-schema', '--db', Db]).Both;
    // the runner's `-notmatch` is a case-insensitive regex over the whole listing
    FRec.Add(ID_LIT, Tables.ToLower.Contains('string_literals'), Tables.Trim);
    FRec.Add(ID_FTS, Tables.ToLower.Contains('string_fts'), Tables.Trim);
    FRec.Add(ID_TRI, Tables.ToLower.Contains('string_fts_tri'), Tables.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2514TextIndexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2514TextIndexTest.TPs2514TextIndexCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2514TextIndexCheck', [ID_FTS5, ID_LIT, ID_FTS, ID_TRI]);
  TDUnitX.RegisterTestFixture(TDLPs2514TextIndexTest);

end.
