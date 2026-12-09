unit DLT.T4fs14.FtsTargetedPatch;

/// <summary>Twin of run_fts_targeted_patch.ps1: an incremental index patches the two FTS5 text indexes (string_fts, string_fts_tri) in set statements and the result is the same index a full rebuild produces. The bulk load from an empty table still REBUILDS; the incremental run prints 'fts patched both text indexes'; the patched indexes pass the FTS5 integrity-check; their fts5vocab 'instance' rows equal those of a rebuild of the same table (a changed literal, a removed one, an added one and a whole file pruned from disk); queries see the new text and not the old.</summary>
/// <remarks>Twin of run_fts_targeted_patch.ps1. 5 checks as the runner, same order and conditions. The runner's DlSqlite calls (integrity-check, rebuild, fts5vocab on a private copy, MATCH counts) are TT4fSqlite on scratch copies; the vocab rows are read as one ordered string per table (group_concat over the same ORDER BY 1,2,3,4). Every engine call is a spawned private engine on a scratch index. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fts_targeted_patch.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14FtsTargetedPatchTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FtsPatchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite;

const
  FtsTables: array[0..1] of string = ('string_fts', 'string_fts_tri');
  UnitTemplate = '''
unit %0:s;

interface

procedure Go;

implementation

procedure Go;
var
  S: string;
begin
%1:s
end;

end.
''';

procedure PutUnit(pFx: TC4Fx; const pName: string; const pTexts: array of string);
begin
  var Parts: TArray<string>:= nil;
  for var T: string in pTexts do
    Parts:= Parts + ['  S := ''' + T + ''';'];
  pFx.Put('src\' + pName + '.pas', Format(UnitTemplate, [pName, string.Join(#13#10, Parts)]));
end;

function VocabOf(const pPath: string): string;
begin
  var Cp: string:= TT4fDb.Guard(pPath + '.vocab');
  TFile.Copy(pPath, Cp, True);
  try
    var Sql: string:= '';
    for var T: string in FtsTables do
      Sql:= Sql + 'CREATE VIRTUAL TABLE IF NOT EXISTS v_' + T + ' USING fts5vocab(' + T + ', ''instance'');';
    TT4fSqlite.Exec(Cp, Sql);
    Result:= '';
    for var T: string in FtsTables do
      Result:= Result + T + '|' + TT4fSqlite.Scalar(Cp, 'SELECT group_concat(term || ''|'' || doc || ''|'' || col || ''|'' || offset, char(10)) ' +
        'FROM (SELECT term, doc, col, offset FROM v_' + T + ' ORDER BY 1,2,3,4)') + #10;
  finally
    TFile.Delete(Cp);
  end;
end;

function Integrity(const pPath: string): string;
begin
  var Sql: string:= '';
  for var T: string in FtsTables do
    Sql:= Sql + 'INSERT INTO ' + T + '(' + T + ', rank) VALUES(''integrity-check'', 1);';
  try
    TT4fSqlite.Exec(pPath, Sql);
    Result:= 'OK';
  except
    on E: ET4fSqlite do Result:= 'integrity-check failed';
  end;
end;

function VsRebuild(const pPath: string): string;
begin
  var Ref: string:= TT4fDb.Guard(pPath + '.rebuilt');
  TFile.Copy(pPath, Ref, True);
  try
    var Sql: string:= '';
    for var T: string in FtsTables do
      Sql:= Sql + 'INSERT INTO ' + T + '(' + T + ') VALUES(''rebuild'');';
    TT4fSqlite.Exec(Ref, Sql);
    var A: string:= VocabOf(pPath);
    var B: string:= VocabOf(Ref);
    Result:= if A = B then 'SAME' else 'DIFF patched=' + IntToStr(Length(A)) + ' rebuilt=' + IntToStr(Length(B));
  finally
    TFile.Delete(Ref);
  end;
end;

function MatchOf(const pPath: string; const pTerms: array of string): string;
begin
  Result:= '';
  for var T: string in pTerms do
    Result:= Result + T + '=' + TT4fSqlite.Scalar(pPath, 'SELECT COUNT(*) FROM string_fts WHERE string_fts MATCH ''"' + T + '"''') + '/' +
      TT4fSqlite.Scalar(pPath, 'SELECT COUNT(*) FROM string_fts_tri WHERE string_fts_tri MATCH ''"' + T + '"''') + #10;
end;

procedure TDLT4fs14FtsTargetedPatchTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-fts');
  try
    PutUnit(Fx, 'uA', ['alpha_one keep', 'SELECT * FROM CUSTOMER', 'gone_soon text']);
    PutUnit(Fx, 'uB', ['bravo_two', 'UPDATE ITEM SET X = 1']);
    PutUnit(Fx, 'uC', ['charlie_three']);
    PutUnit(Fx, 'uD', ['delta_four']);
    PutUnit(Fx, 'uE', ['echo_five']);
    PutUnit(Fx, 'uF', ['foxtrot_six pruned']);
    var Src: string:= Fx.P('src');
    var Db: string:= TT4fDb.Guard(Fx.P('idx.sqlite'));
    var Out1: string:= TT3.Go(Fx, ['index', Src, '--db', Db]).Both;
    FRec.Add('bulk load from an empty table REBUILDS the text indexes', TRegEx.IsMatch(Out1, 'fts +rebuilt both text indexes'), Out1);

    // A changed literal, a removed one, an added one -- and a whole file pruned.
    PutUnit(Fx, 'uA', ['omega_new keep', 'SELECT * FROM CUSTOMER', 'added_later text']);
    TFile.Delete(Fx.P('src\uF.pas'));
    var Out2: string:= TT3.Go(Fx, ['index', Src, '--db', Db]).Both;
    FRec.Add('the incremental run PATCHES the text indexes instead of rebuilding', TRegEx.IsMatch(Out2, 'fts +patched both text indexes'), Out2);

    var Integ: string:= Integrity(Db);
    FRec.Add('FTS5 integrity-check passes on both patched indexes', TRegEx.IsMatch(Integ, 'OK'), Integ);
    var Cmp: string:= VsRebuild(Db);
    FRec.Add('the patched indexes equal a rebuild of the same table (fts5vocab instance rows)', TRegEx.IsMatch(Cmp, 'SAME'), Cmp);
    var M: string:= MatchOf(Db, ['omega_new', 'alpha_one', 'added_later', 'gone_soon', 'foxtrot_six', 'bravo_two']);
    var NewSeen: Boolean:= M.Contains('omega_new=1/1') and M.Contains('alpha_one=0/0') and M.Contains('added_later=1/1');
    var OldGone: Boolean:= M.Contains('gone_soon=0/0') and M.Contains('foxtrot_six=0/0') and M.Contains('bravo_two=1/1');
    FRec.Add('queries see the new text, not the old, and untouched files stay', NewSeen and OldGone, M);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14FtsTargetedPatchTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14FtsTargetedPatchTest.T1FtsPatchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FtsPatchCheck', ['bulk load from an empty table REBUILDS the text indexes', 'the incremental run PATCHES the text indexes instead of rebuilding',
    'FTS5 integrity-check passes on both patched indexes', 'the patched indexes equal a rebuild of the same table (fts5vocab instance rows)',
    'queries see the new text, not the old, and untouched files stay']);
  TDUnitX.RegisterTestFixture(TDLT4fs14FtsTargetedPatchTest);

end.
