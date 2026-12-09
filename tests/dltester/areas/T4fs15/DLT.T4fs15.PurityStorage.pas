unit DLT.T4fs15.PurityStorage;

/// <summary>Twin of run_purity_storage.ps1: the three purity columns (effect_free / effect_summary / effect_witness) exist on symbol_facts after Migrate, the purity stage fills every routine row's verdict in the same index run, a second index run keeps the columns AND every verdict, a legacy DB whose three columns were dropped is readable by a read-only verb (`document --unit` preview: exit 0, no "no such column") and a writable `index` run adds the columns back; POSITIVE CONTROL: FQPutSymbolFacts' prepared INSERT OR REPLACE (read from the engine's own source) never names the three columns.</summary>
/// <remarks>Twin of run_purity_storage.ps1, check for check (8 checks, 1:1). The runner's DlSqlite ALTER TABLE ... DROP COLUMN is FireDAC SQLite on a scratch DB; every engine call is spawned (TDLProcess) from the scratch folder, stdout and stderr merged as the runner's 2&gt;&amp;1; the engine source is read from the worktree (TDLPaths.Repo). PowerShell -match is case-insensitive, so every -match arm uses roIgnoreCase. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_storage.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15PurityStorageTest = class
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
    procedure T1S15PurityStorageCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Id1 = '1. fixture indexed';
  Id2 = '2. effect_free / effect_summary / effect_witness columns exist';
  Id2b = '2b. after an index run every routine row carries a verdict (the stage filled what the walk left NULL)';
  Id3 = '3. a second index run keeps the columns AND every verdict (Migrate is idempotent, PutSymbolFacts does not reset them)';
  Id5a = '5a. legacy fixture lacks the three columns (precondition for 5b)';
  Id5b = '5b. read-only verb on the column-less DB: exit 0, no "no such column"';
  Id5c = '5c. a writable index run on the legacy DB adds the columns (Migrate ALTER)';
  Id4 = '4. FQPutSymbolFacts does NOT write the three columns';
  ColSql = 'SELECT sql FROM sqlite_master WHERE type = ''table'' AND name = ''symbol_facts''';
  FilledSql = 'SELECT count(*) FROM symbol_facts WHERE ifnull(body_loc, 0) > 0 AND effect_free IS NOT NULL';
  RowsSql = 'SELECT count(*) FROM symbol_facts WHERE ifnull(body_loc, 0) > 0';
  UOne = 'unit uOne;'#10'interface'#10'function AddUp(A, B: Integer): Integer;'#10'implementation'#10'function AddUp(A, B: Integer): Integer;'#10'begin'#10'  Result := A + B;'#10'end;'#10'end.'#10;
  EffectCols: array[0..2] of string = ('effect_free', 'effect_summary', 'effect_witness');

{ PowerShell -match: case-insensitive. }
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

{ [int]([regex]::Match($text, '^\s*(\d+)\s*$', 'Multiline').Groups[1].Value): 0 when nothing matches. }
function FirstCount(const pText: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, '^\s*(\d+)\s*$', [roMultiLine]);
  Result:= if M.Success then StrToIntDef(M.Groups[1].Value, 0) else 0;
end;

function SqlText(const pEng, pWork, pDb, pQuery: string): string;
begin
  Result:= TDLProcess.Run(pEng, ['sql', '--db', pDb, '--format', 'text', '--query', pQuery], pWork).Both;
end;

procedure TDLT4fs15PurityStorageTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-puritystor');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    Fx.Put('src\uOne.pas', UOne);
    var Src: string:= Fx.P('src');
    var Db: string:= TT4fDb.Guard(Fx.P('s.sqlite'));

    TDLProcess.Run(Eng, ['index', Src, '--db', Db], Work);
    FRec.Add(Id1, TFile.Exists(Db), Db);
    var Cols: string:= SqlText(Eng, Work, Db, ColSql);
    FRec.Add(Id2, Rx(Cols, '\beffect_free\b') and Rx(Cols, '\beffect_summary\b') and Rx(Cols, '\beffect_witness\b'), TRegEx.Replace(Cols, '\s+', ' '));
    var NRows: Integer:= FirstCount(SqlText(Eng, Work, Db, RowsSql));
    var NFill: Integer:= FirstCount(SqlText(Eng, Work, Db, FilledSql));
    FRec.Add(Id2b, (NRows >= 1) and (NFill = NRows), 'rows=' + IntToStr(NRows) + ' filled=' + IntToStr(NFill));
    TDLProcess.Run(Eng, ['index', Src, '--db', Db], Work);
    var Cols2: string:= SqlText(Eng, Work, Db, ColSql);
    var NFill2: Integer:= FirstCount(SqlText(Eng, Work, Db, FilledSql));
    FRec.Add(Id3, Rx(Cols2, '\beffect_witness\b') and (NFill2 = NRows), 'filled=' + IntToStr(NFill2) + ' rows=' + IntToStr(NRows));

    // 5: a schema-current DB without the effect_* columns
    var Db2: string:= TT4fDb.Guard(Fx.P('legacy.sqlite'));
    TDLProcess.Run(Eng, ['index', Src, '--db', Db2], Work);
    var DropOut: string:= '';
    var C: TFDConnection:= TFDConnection.Create(nil);
    try
      C.DriverName:= 'SQLite';
      C.Params.Values['Database']:= Db2;
      C.LoginPrompt:= False;
      C.Open;
      for var Col: string in EffectCols do
        try
          C.ExecSQL('ALTER TABLE symbol_facts DROP COLUMN ' + Col);  // dl:ok query-in-loop@0dcb -- REVIEWED 2026-12-09 DTEST4F: one ALTER per dropped column on a scratch DB, as the runner does
        except
          on E: Exception do DropOut:= DropOut + 'DROP COLUMN ' + Col + ' failed: ' + E.Message + ' ';
        end;
      C.Close;
    finally
      C.Free;
    end;
    var Cols5: string:= SqlText(Eng, Work, Db2, ColSql);
    FRec.Add(Id5a, Rx(Cols5, '\bwiring\b') and not Rx(Cols5, 'effect_free') and not Rx(Cols5, 'effect_summary') and not Rx(Cols5, 'effect_witness'), DropOut);
    var Doc: TDLProcResult:= TDLProcess.Run(Eng, ['document', '--unit', TPath.Combine(Src, 'uOne.pas'), '--db', Db2, '--json'], Work);
    var DocOut: string:= Doc.Both;
    var FirstErr: string:= '';
    for var L: string in DocOut.Replace(#13#10, #10).Split([#10]) do
      if Rx(L, 'FATAL|no such column|error') then
      begin
        FirstErr:= L;
        Break;
      end;
    FRec.Add(Id5b, (Doc.ExitCode = 0) and not Rx(DocOut, 'no such column'), 'exit=' + IntToStr(Doc.ExitCode) + ' ' + FirstErr);
    TDLProcess.Run(Eng, ['index', Src, '--db', Db2], Work);
    FRec.Add(Id5c, Rx(SqlText(Eng, Work, Db2, ColSql), '\beffect_witness\b'));
  finally
    Fx.Free;
  end;

  // POSITIVE CONTROL against the source: the prepared UPSERT must not name them
  var Sqlite: string:= TFile.ReadAllText(TDLPaths.Repo('src\storage\DRagLint.Storage.SQLite.pas'));
  var Upsert: string:= TRegEx.Match(Sqlite, 'FQPutSymbolFacts:= NewQuery\((.*?)\);', [roSingleLine]).Groups[1].Value;
  FRec.Add(Id4, Rx(Upsert, 'INSERT OR REPLACE INTO symbol_facts') and Rx(Upsert, '\bwiring\b') and not Rx(Upsert, 'effect_free') and not Rx(Upsert, 'effect_summary') and not Rx(Upsert, 'effect_witness'));
end;

procedure TDLT4fs15PurityStorageTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15PurityStorageTest.T1S15PurityStorageCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15PurityStorageCheck', [Id1, Id2, Id2b, Id3, Id5a, Id5b, Id5c, Id4]);
  TDUnitX.RegisterTestFixture(TDLT4fs15PurityStorageTest);

end.
