unit DLT.T4fs14.IndexPathRelative;

/// <summary>Twin of run_index_path_relative.ps1: one file on disk is ONE row in `files` whether the index root was given absolute or relative. Arm 1 (prevention): absolute-then-relative and relative-then-absolute each yield one row stored ABSOLUTE with the symbol not duplicated, and after an edit the reader prints no stale-file note. Arm 2 (migration): a split DB (a relative duplicate injected as a pre-fix run left it) is merged on the next writable open keeping the FRESHER vintage (stale duplicate: the old row goes; newer duplicate: the injected row survives, re-spelled absolute), with no orphaned symbols.</summary>
/// <remarks>Twin of run_index_path_relative.ps1. 20 checks, label for label. Every engine call runs with the scratch folder as cwd (a relative root only means something against a cwd). The runner's DlSqlite reads are `sql --json` calls; its INSERT of the relative duplicate is TT4.Exec on the scratch DB. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_path_relative.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14IndexPathRelativeTest = class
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
    procedure T1IndexPathRelativeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1.Common,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

type
  { Get-Db of the runner: files paths and ids (ORDER BY path), the Routine_Relative symbol count and the orphaned-symbol count. }
  TDbState = record
    Paths: TArray<string>;
    Ids: TArray<string>;
    Symbols: Integer;
    Orphans: Integer;
  end;

const
  UnitV1 = 'unit RelUnit;'#10#10'interface'#10#10'procedure Routine_Relative;'#10#10'implementation'#10#10'procedure Routine_Relative;'#10'begin'#10'end;'#10#10'end.'#10;
  UnitV2 = 'unit RelUnit;'#10#10'interface'#10#10'procedure Routine_Relative;'#10'procedure Routine_AddedLater;'#10#10'implementation'#10#10 +
    'procedure Routine_Relative;'#10'begin'#10'end;'#10#10'procedure Routine_AddedLater;'#10'begin'#10'end;'#10#10'end.'#10;
  StaleDeltaSec = -3600;
  FresherDeltaSec = 3600;
  AbsPath = '^[A-Za-z]:\\';

{ The rows of a sql --json answer (nil when it does not parse); the caller frees pOwner. }
function RowsOf(const pJson: string; out pOwner: TJSONValue): TJSONArray;
begin
  Result:= nil;
  pOwner:= TJSONObject.ParseJSONValue(pJson);
  if (pOwner is TJSONObject) and (TJSONObject(pOwner).GetValue('rows') is TJSONArray) then
    Result:= TJSONArray(TJSONObject(pOwner).GetValue('rows'));
end;

{ The first cell of a one-row scalar query, '' when none. }
function Scalar(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  var Owner: TJSONValue:= nil;
  try
    var Rows: TJSONArray:= RowsOf(TT14.Sql(pFx, pDb, pQuery), Owner);
    Result:= (if (Rows <> nil) and (Rows.Count > 0) then TJSONArray(Rows.Items[0]).Items[0].Value else '');
  finally
    Owner.Free;
  end;
end;

function GetDb(pFx: TC4Fx; const pDb: string): TDbState;
begin
  Result.Paths:= nil;
  Result.Ids:= nil;
  var Owner: TJSONValue:= nil;
  try
    var Rows: TJSONArray:= RowsOf(TT14.Sql(pFx, pDb, 'SELECT path, id FROM files ORDER BY path'), Owner);
    if Rows <> nil then
      for var R: TJSONValue in Rows do
      begin
        Result.Paths:= Result.Paths + [TJSONArray(R).Items[0].Value];
        Result.Ids:= Result.Ids + [TJSONArray(R).Items[1].Value];
      end;
  finally
    Owner.Free;
  end;
  Result.Symbols:= StrToIntDef(Scalar(pFx, pDb, 'SELECT COUNT(*) FROM symbols WHERE name = ''Routine_Relative'''), -1);
  Result.Orphans:= StrToIntDef(Scalar(pFx, pDb, 'SELECT COUNT(*) FROM symbols s LEFT JOIN files f ON f.id = s.file_id WHERE f.id IS NULL'), -1);
end;

function Joined(const pItems: TArray<string>): string;
begin
  Result:= string.Join(' | ', pItems);
end;

function First(const pItems: TArray<string>): string;
begin
  Result:= (if Length(pItems) > 0 then pItems[0] else '');
end;

{ Add-RelativeDuplicate: a second files row spelled RELATIVE to pBase, with a symbol of its own, parsed_at offset by pDelta seconds. Returns the injected file id. }
function AddRelativeDuplicate(pFx: TC4Fx; const pDb: string; pDelta: Integer; const pBase: string): string;
begin
  var Owner: TJSONValue:= nil;
  var CurPath: string:= '';
  var Parsed: Int64:= 0;
  try
    var Rows: TJSONArray:= RowsOf(TT14.Sql(pFx, pDb, 'SELECT id, path, parsed_at FROM files LIMIT 1'), Owner);
    if (Rows <> nil) and (Rows.Count > 0) then
    begin
      CurPath:= TJSONArray(Rows.Items[0]).Items[1].Value;
      Parsed:= StrToInt64Def(TJSONArray(Rows.Items[0]).Items[2].Value, 0);
    end;
  finally
    Owner.Free;
  end;
  var Q: string:= ExtractRelativePath(IncludeTrailingPathDelimiter(pBase), CurPath).Replace('''', '''''');
  TT4.Exec(pDb, 'INSERT INTO files(path, mtime_unix, sha256, parsed_at, language) VALUES (''' + Q + ''', 1, ''injectedsha'', ' + IntToStr(Parsed + pDelta) +  // dl:ok sql-injection-concat@1952 -- REVIEWED 2026-12-09 DTEST4F: scratch fixture DB statement built from engine-reported values and literals of the twin, never user input (the engine sql verb is read-only, so the plant needs a hand SQLite writer)
    ', ''pascal''); INSERT INTO symbols(file_id, kind, name, qualified_name, start_line, start_col, end_line, end_col) VALUES ((SELECT id FROM files WHERE path = ''' + Q +
    '''), ''procedure'', ''Routine_Relative'', ''RelUnit.Routine_Relative'', 1, 1, 1, 1);');
  Result:= Scalar(pFx, pDb, 'SELECT id FROM files WHERE path = ''' + Q + '''');  // dl:ok sql-injection-concat@41c7 -- REVIEWED 2026-12-09 DTEST4F: scratch fixture DB statement built from engine-reported values and literals of the twin, never user input (the engine sql verb is read-only, so the plant needs a hand SQLite writer)
end;

procedure TDLT4fs14IndexPathRelativeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-pathrel');
  try
    Fx.Put('src\RelUnit.pas', UnitV1);
    var SrcDir: string:= Fx.P('src');

    // Arm 1 -- prevention: absolute and relative roots, one row
    var DbA: string:= Fx.P('abs_then_rel.sqlite');
    TT14.Idx(Fx, SrcDir, DbA, ['--quiet']);
    var A1: TDbState:= GetDb(Fx, DbA);
    FRec.Add('absolute index writes exactly one files row', Length(A1.Paths) = 1, 'rows=' + IntToStr(Length(A1.Paths)));

    TT14.Idx(Fx, 'src', DbA, ['--quiet']);
    var A2: TDbState:= GetDb(Fx, DbA);
    FRec.Add('re-indexing under a RELATIVE root does NOT add a row', Length(A2.Paths) = 1, 'rows=' + IntToStr(Length(A2.Paths)) + ' -> ' + Joined(A2.Paths));
    FRec.Add('the symbol was not duplicated', A2.Symbols = 1, 'Routine_Relative rows=' + IntToStr(A2.Symbols));
    FRec.Add('the stored path is ABSOLUTE', TRegEx.IsMatch(First(A2.Paths), AbsPath), 'path=' + First(A2.Paths));

    // Reversed order
    var DbB: string:= Fx.P('rel_then_abs.sqlite');
    TT14.Idx(Fx, 'src', DbB, ['--quiet']);
    TT14.Idx(Fx, SrcDir, DbB, ['--quiet']);
    var B: TDbState:= GetDb(Fx, DbB);
    FRec.Add('relative-then-absolute also yields one row', Length(B.Paths) = 1, 'rows=' + IntToStr(Length(B.Paths)) + ' -> ' + Joined(B.Paths));
    FRec.Add('relative-first still ends up stored ABSOLUTE', TRegEx.IsMatch(First(B.Paths), AbsPath), 'path=' + First(B.Paths));

    // the reader's freshness warning, only after the file was EDITED after the absolute index
    var DbF: string:= Fx.P('freshness.sqlite');
    TT14.Idx(Fx, SrcDir, DbF, ['--quiet']);
    Fx.Put('src\RelUnit.pas', UnitV2);
    TT14.Idx(Fx, 'src', DbF, ['--quiet']);
    var QR: TDLProcResult:= TT3.Go(Fx, ['query', '--name', 'Routine_Relative', '--db', TT4fDb.Guard(DbF)]);
    var QTxt: string:= QR.StdOut + QR.StdErr;
    FRec.Add('control: the reader ran and exited 0', QR.ExitCode = 0, 'exit=' + IntToStr(QR.ExitCode));
    FRec.Add('control: the reader found the symbol', TT14.Rx(QTxt, 'Routine_Relative'), 'len=' + IntToStr(Length(QTxt)));
    FRec.Add('a freshly-indexed tree reports NO stale files to the reader', not TT14.Rx(QTxt, 'indexed file\(s\) changed'), 'stale note present');

    // Arm 2 -- migration: an already-split DB is merged on next writable open
    var DbC: string:= Fx.P('split_stale.sqlite');
    TT14.Idx(Fx, SrcDir, DbC, ['--quiet']);
    var InjId: string:= AddRelativeDuplicate(Fx, DbC, StaleDeltaSec, Fx.Work);
    var Split: TDbState:= GetDb(Fx, DbC);
    FRec.Add('precondition: the DB is split across two rows', Length(Split.Paths) = 2, 'rows=' + IntToStr(Length(Split.Paths)));
    FRec.Add('precondition: the injected row carries its own symbol', Split.Symbols = 2, 'Routine_Relative rows=' + IntToStr(Split.Symbols));

    TT14.Idx(Fx, SrcDir, DbC, ['--quiet']);
    var Merged: TDbState:= GetDb(Fx, DbC);
    FRec.Add('the split is repaired to one row', Length(Merged.Paths) = 1, 'rows=' + IntToStr(Length(Merged.Paths)) + ' -> ' + Joined(Merged.Paths));
    FRec.Add('the survivor is stored ABSOLUTE', TRegEx.IsMatch(First(Merged.Paths), AbsPath), 'path=' + First(Merged.Paths));
    FRec.Add('the stale row''s dependent symbols went with it', Merged.Symbols = 1, 'Routine_Relative rows=' + IntToStr(Merged.Symbols));
    FRec.Add('the STALE row is the one deleted', First(Merged.Ids) <> InjId, 'survivor id=' + First(Merged.Ids) + ', injected id=' + InjId);
    FRec.Add('no orphaned symbol rows survive the merge', Merged.Orphans = 0, 'orphans=' + IntToStr(Merged.Orphans));

    // vintage, not spelling, decides the survivor
    var DbD: string:= Fx.P('split_newer.sqlite');
    TT14.Idx(Fx, SrcDir, DbD, ['--quiet']);
    var InjD: string:= AddRelativeDuplicate(Fx, DbD, FresherDeltaSec, Fx.Work);
    FRec.Add('precondition: the newer-duplicate DB is split', Length(GetDb(Fx, DbD).Paths) = 2);
    TT14.Idx(Fx, SrcDir, DbD, ['--quiet']);
    var D: TDbState:= GetDb(Fx, DbD);
    FRec.Add('exactly one row survives the newer-duplicate case', Length(D.Paths) = 1, 'rows=' + IntToStr(Length(D.Paths)));
    FRec.Add('the FRESHER row is the survivor, not the absolutely-spelled one', First(D.Ids) = InjD, 'survivor id=' + First(D.Ids) + ', injected (fresher) id=' + InjD);
    FRec.Add('and it is rewritten to the absolute spelling', TRegEx.IsMatch(First(D.Paths), AbsPath), 'path=' + First(D.Paths));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14IndexPathRelativeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14IndexPathRelativeTest.T1IndexPathRelativeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexPathRelativeCheck', ['absolute index writes exactly one files row', 're-indexing under a RELATIVE root does NOT add a row',
    'the symbol was not duplicated', 'the stored path is ABSOLUTE', 'relative-then-absolute also yields one row', 'relative-first still ends up stored ABSOLUTE',
    'control: the reader ran and exited 0', 'control: the reader found the symbol', 'a freshly-indexed tree reports NO stale files to the reader',
    'precondition: the DB is split across two rows', 'precondition: the injected row carries its own symbol', 'the split is repaired to one row',
    'the survivor is stored ABSOLUTE', 'the stale row''s dependent symbols went with it', 'the STALE row is the one deleted',
    'no orphaned symbol rows survive the merge', 'precondition: the newer-duplicate DB is split', 'exactly one row survives the newer-duplicate case',
    'the FRESHER row is the survivor, not the absolutely-spelled one', 'and it is rewritten to the absolute spelling']);
  TDUnitX.RegisterTestFixture(TDLT4fs14IndexPathRelativeTest);

end.
