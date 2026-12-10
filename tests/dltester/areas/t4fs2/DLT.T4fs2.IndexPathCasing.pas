unit DLT.T4fs2.IndexPathCasing;

/// <summary>Twin of run_index_path_casing.ps1 (PLAN-autodoc-phaseC B6): one file on disk is ONE row in `files` whatever case the drive letter
/// was spelled with on the command line. Arm 1 (prevention): indexing the same file under both casings, in both orders, yields one row with an
/// upper-case drive letter and does not double the symbols. Arm 2 (migration): a DB already split across two rows (the duplicate injected the
/// way a pre-fix run left it) is merged on the next writable open -- the stale row and its symbols go, the FRESHER row survives (also when
/// it is the non-canonically spelled one), no orphaned symbols remain.</summary>
/// <remarks>One test per Check line of the runner (17). The runner's two python helpers (read paths / ids / symbol and orphan counts;
/// inject a lower-case-drive duplicate row plus its symbol) are ported to FireDAC SQLite on the scratch DB (the engine's own driver), opened
/// only while no engine runs. Every engine call is spawned. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_path_casing.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2IndexPathCasingTest = class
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
    procedure T1IndexPathCasingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Variants,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  UNIT_TEXT = '''
    unit CasingUnit;

    interface

    procedure Routine_Casing;

    implementation

    procedure Routine_Casing;
    begin
    end;

    end.
    ''';
  HOUR = 3600;

type
  /// <summary>What db.py returned.</summary>
  TDbState = record
    Paths: TArray<string>;
    Ids: TArray<Int64>;
    Symbols: Integer;
    Orphans: Integer;
  end;

function Connect(const pDb: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  Result.DriverName:= 'SQLite';
  Result.Params.Values['Database']:= TT4fDb.Guard(pDb);
  Result.LoginPrompt:= False;
  Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-08 DTEST4F: the opened scratch-DB query is returned to the caller, which frees it in its own finally
end;

function GetDb(const pDb: string): TDbState;
begin
  Result:= Default(TDbState);
  var C: TFDConnection:= Connect(pDb);
  try
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open('SELECT path, id FROM files ORDER BY path');
      while not Q.Eof do
      begin
        Result.Paths:= Result.Paths + [Q.Fields[0].AsString];
        Result.Ids:= Result.Ids + [Q.Fields[1].AsLargeInt];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Result.Symbols:= C.ExecSQLScalar('SELECT COUNT(*) FROM symbols WHERE name = ''Routine_Casing''');
    Result.Orphans:= C.ExecSQLScalar('SELECT COUNT(*) FROM symbols s LEFT JOIN files f ON f.id = s.file_id WHERE f.id IS NULL');
  finally
    C.Free;
  end;
end;

/// <summary>inject.py: a second `files` row spelled with a lower-case drive letter, parsed_at shifted by pDelta, with its own symbol.</summary>
function Inject(const pDb: string; pDelta: Integer): Int64;
begin
  var C: TFDConnection:= Connect(pDb);
  try
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open('SELECT id, path, parsed_at FROM files LIMIT 1');
      var Path: string:= Q.FieldByName('path').AsString;
      var Parsed: Int64:= Q.FieldByName('parsed_at').AsLargeInt;
      Q.Close;
      var Other: string:= Path.Substring(0, 1).ToLower + Path.Substring(1);
      C.ExecSQL('INSERT INTO files(path, mtime_unix, sha256, parsed_at, language) VALUES (:p, 1, ''injectedsha'', :t, ''pascal'')',
        [Other, Parsed + pDelta]);
      Result:= C.ExecSQLScalar('SELECT id FROM files WHERE path = :p', [Other]);
      C.ExecSQL('INSERT INTO symbols(file_id, kind, name, qualified_name, start_line, start_col, end_line, end_col) ' +
        'VALUES (:f, ''procedure'', ''Routine_Casing'', ''CasingUnit.Routine_Casing'', 1, 1, 1, 1)', [Result]);
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

function Canonical(const pPath: string): Boolean;
begin
  Result:= (pPath.Length >= 3) and (pPath[1] >= 'A') and (pPath[1] <= 'Z') and (pPath[2] = ':') and (pPath[3] = '\');  // dl:ok magic-literal@cb32 -- REVIEWED 2026-12-08 DTEST4F: drive-letter shape test, character positions 1..3 of a Windows path
end;

function Rows(const pS: TDbState): string;
begin
  Result:= 'rows=' + IntToStr(Length(pS.Paths)) + ' -> ' + string.Join(' | ', pS.Paths);
end;

procedure TDLT4fs2IndexPathCasingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2case');
  try
    Fx.Put('src\CasingUnit.pas', UNIT_TEXT);
    var SrcDir: string:= Fx.P('src');
    var UpperRoot: string:= SrcDir.Substring(0, 1).ToUpper + SrcDir.Substring(1);
    var LowerRoot: string:= SrcDir.Substring(0, 1).ToLower + SrcDir.Substring(1);
    if UpperRoot = LowerRoot then
      raise EInOutError.Create('FATAL: WorkDir has no drive letter to re-case: ' + SrcDir);
    var Idx: TProc<string, string>:=
      procedure(pRoot, pDb: string)
      begin
        TS2.Go(Fx, ['index', pRoot, '--db', TT4fDb.Guard(pDb), '--quiet']);
      end;
    // ---- Arm 1
    var DbA: string:= Fx.P('upper_then_lower.sqlite');
    Idx(UpperRoot, DbA);
    var A1: TDbState:= GetDb(DbA);
    FRec.Add('first index writes exactly one files row', Length(A1.Paths) = 1, 'rows=' + IntToStr(Length(A1.Paths)));
    Idx(LowerRoot, DbA);
    var A2: TDbState:= GetDb(DbA);
    FRec.Add('re-indexing under the other drive casing does NOT add a row', Length(A2.Paths) = 1, Rows(A2));
    FRec.Add('the symbol was not duplicated', A2.Symbols = 1, 'Routine_Casing rows=' + IntToStr(A2.Symbols));
    FRec.Add('the stored path carries an UPPER-CASE drive letter', (Length(A2.Paths) > 0) and Canonical(A2.Paths[0]), Rows(A2));
    var DbB: string:= Fx.P('lower_then_upper.sqlite');
    Idx(LowerRoot, DbB);
    Idx(UpperRoot, DbB);
    var B: TDbState:= GetDb(DbB);
    FRec.Add('lower-then-upper also yields one row', Length(B.Paths) = 1, Rows(B));
    FRec.Add('lower-first still ends up canonically spelled', (Length(B.Paths) > 0) and Canonical(B.Paths[0]), Rows(B));
    // ---- Arm 2
    var DbC: string:= Fx.P('split_stale.sqlite');
    Idx(UpperRoot, DbC);
    var InjC: Int64:= Inject(DbC, -HOUR);
    var Split: TDbState:= GetDb(DbC);
    FRec.Add('precondition: the DB is split across two rows', Length(Split.Paths) = 2, 'rows=' + IntToStr(Length(Split.Paths)));
    FRec.Add('precondition: the injected row carries its own symbol', Split.Symbols = 2, 'Routine_Casing rows=' + IntToStr(Split.Symbols));
    Idx(UpperRoot, DbC);
    var Merged: TDbState:= GetDb(DbC);
    FRec.Add('the split is repaired to one row', Length(Merged.Paths) = 1, Rows(Merged));
    FRec.Add('the survivor is canonically spelled', (Length(Merged.Paths) > 0) and Canonical(Merged.Paths[0]), Rows(Merged));
    FRec.Add('the stale row''s dependent symbols went with it', Merged.Symbols = 1, 'Routine_Casing rows=' + IntToStr(Merged.Symbols));
    FRec.Add('the STALE row is the one deleted', (Length(Merged.Ids) > 0) and (Merged.Ids[0] <> InjC),
      'injected id=' + IntToStr(InjC));
    FRec.Add('no orphaned symbol rows survive the merge', Merged.Orphans = 0, 'orphans=' + IntToStr(Merged.Orphans));
    var DbD: string:= Fx.P('split_newer.sqlite');
    Idx(UpperRoot, DbD);
    var InjD: Int64:= Inject(DbD, HOUR);
    FRec.Add('precondition: the newer-duplicate DB is split', Length(GetDb(DbD).Paths) = 2);
    Idx(UpperRoot, DbD);
    var D: TDbState:= GetDb(DbD);
    FRec.Add('exactly one row survives the newer-duplicate case', Length(D.Paths) = 1, 'rows=' + IntToStr(Length(D.Paths)));
    FRec.Add('the FRESHER row is the survivor, not the canonically-spelled one', (Length(D.Ids) > 0) and (D.Ids[0] = InjD),
      'injected (fresher) id=' + IntToStr(InjD));
    FRec.Add('and it is rewritten to the canonical spelling', (Length(D.Paths) > 0) and Canonical(D.Paths[0]), Rows(D));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2IndexPathCasingTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2IndexPathCasingTest.T1IndexPathCasingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1IndexPathCasingCheck', [
    'first index writes exactly one files row', 're-indexing under the other drive casing does NOT add a row', 'the symbol was not duplicated',
    'the stored path carries an UPPER-CASE drive letter', 'lower-then-upper also yields one row', 'lower-first still ends up canonically spelled',
    'precondition: the DB is split across two rows', 'precondition: the injected row carries its own symbol', 'the split is repaired to one row',
    'the survivor is canonically spelled', 'the stale row''s dependent symbols went with it', 'the STALE row is the one deleted',
    'no orphaned symbol rows survive the merge', 'precondition: the newer-duplicate DB is split', 'exactly one row survives the newer-duplicate case',
    'the FRESHER row is the survivor, not the canonically-spelled one', 'and it is rewritten to the canonical spelling']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2IndexPathCasingTest);

end.
