program V163ExtFactsStoreTests;
{$APPTYPE CONSOLE}
{ 1.63 EXT163-EMIT commit 1: store-level round trip of the 1.63 fact tables (contract C1,
  CONTRACTS-163 sections 0.3 / 0.4 / 2) -- string_exprs, member_string_writes, call_arg_counts
  written by ISymbolStore.PutExtFacts, refs.access_mode written by UpsertReference.
  Parser-independent: hand-built rows, read back through the raw connection.
    T1  Migrate creates the three tables and refs.access_mode.
    T2  a first PutExtFacts writes every row as given (NULL symbol_id for 0).
    T3  a second PutExtFacts with FEWER rows leaves exactly the new set (stale parts of an
        expression, stale member writes and stale call positions are deleted).
    T4  UpsertReference stores AccessMode; '' stays NULL.
  Build: build\_build_v163_extfacts_store_tests_local.bat; run from the repo root. }
uses
  System.SysUtils,
  System.Variants,
  FireDAC.Comp.Client,
  DRagLint.Core.Model      in '..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.Interfaces in '..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Storage.SQLite  in '..\src\storage\DRagLint.Storage.SQLite.pas';

var
  GPass, GFail: Integer;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  if ACond then
  begin
    Inc(GPass);
    Writeln('PASS  ', AName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL  ', AName, '  ', ADetail);
  end;
end;

function Scalar(AStore: TSQLiteSymbolStore; const ASql: string): string;
var
  V: Variant;
begin
  try
    V:= AStore.GetConnection.ExecSQLScalar(ASql);
    Result:= VarToStrDef(V, '<null>');
  except
    on E: Exception do Result:= '<error ' + E.Message + '>';
  end;
end;

function Part(AOrd, AIdx, ALine: Integer; const AKind, AText: string; AParam: Integer): TStringExprPartRow;
begin
  Result:= Default(TStringExprPartRow);
  Result.Ordinal    := AOrd;
  Result.PartIndex  := AIdx;
  Result.Line       := ALine;
  Result.Col        := 10;
  Result.Shape      := SE_SHAPE_CONCAT;
  Result.PartLine   := ALine;
  Result.PartCol    := 10 + AIdx;
  Result.PartKind   := AKind;
  Result.PartText   := AText;
  Result.ParamIndex := AParam;
  Result.FmtArgIndex:= -1;
end;

function Write1(ALine: Integer; const AValue: string; AComplete: Integer): TMemberStringWriteRow;
begin
  Result:= Default(TMemberStringWriteRow);
  Result.Line        := ALine;
  Result.Col         := 3;
  Result.TargetText  := 'Q.SQL.Text';
  Result.NameText    := 'Text';
  Result.ReceiverText:= 'Q.SQL';
  Result.Value       := AValue;
  Result.Complete    := AComplete;
  Result.ExprOrdinal := -1;
end;

function ArgCount(ALine, ACol, ACount, AParens: Integer): TCallArgCountRow;
begin
  Result:= Default(TCallArgCountRow);
  Result.CallLine := ALine;
  Result.CallCol  := ACol;
  Result.ArgCount := ACount;
  Result.HasParens:= AParens;
end;

procedure PutFacts(AStore: ISymbolStore; const AFacts: TExtFileFacts);
var
  Tok: TFileTxToken;
begin
  Tok:= AStore.OpenFileTx('v163probe.pas', 0, 'sha', 'delphi13');
  try
    AStore.PutExtFacts(Tok, AFacts, nil);
    AStore.CommitFileTx(Tok);
  except
    AStore.RollbackFileTx(Tok);
    raise;
  end;
end;

procedure TestExtFacts;
const
  DB_PATH = 'tests\v163extfacts.sqlite';
var
  Obj  : TSQLiteSymbolStore;
  Store: ISymbolStore;
  F    : TExtFileFacts;
  Tok  : TFileTxToken;
  Ref  : TReference;
begin
  if FileExists(DB_PATH) then DeleteFile(DB_PATH);
  Obj  := TSQLiteSymbolStore.Create(DB_PATH);
  Store:= Obj;
  Store.Migrate;

  { T1 }
  Check('T1 string_exprs exists', Scalar(Obj, 'SELECT COUNT(*) FROM sqlite_master WHERE name = ''string_exprs''') = '1');
  Check('T1 member_string_writes exists', Scalar(Obj, 'SELECT COUNT(*) FROM sqlite_master WHERE name = ''member_string_writes''') = '1');
  Check('T1 call_arg_counts exists', Scalar(Obj, 'SELECT COUNT(*) FROM sqlite_master WHERE name = ''call_arg_counts''') = '1');
  Check('T1 refs.access_mode exists', Scalar(Obj, 'SELECT COUNT(*) FROM pragma_table_info(''refs'') WHERE name = ''access_mode''') = '1');

  { T2: two expressions (3 parts + 2 parts), two member writes, three call positions }
  F:= Default(TExtFileFacts);
  F.StringExprs:= [Part(0, 0, 18, SE_PART_LIT, 'SELECT * FROM ', -1), Part(0, 1, 18, SE_PART_PARAM, 'ATable', 0),
                   Part(0, 2, 18, SE_PART_LIT, ' WHERE ', -1),
                   Part(1, 0, 20, SE_PART_LIT, 'A', -1), Part(1, 1, 20, SE_PART_IDENT, 'X', -1)];
  F.MemberStringWrites:= [Write1(22, 'SELECT * FROM ORDERS', 1), Write1(23, '', 0)];
  F.CallArgCounts:= [ArgCount(30, 5, 0, 0), ArgCount(31, 5, 0, 1), ArgCount(32, 5, 2, 1)];
  PutFacts(Store, F);
  Check('T2 string_exprs rows', Scalar(Obj, 'SELECT COUNT(*) FROM string_exprs') = '5', Scalar(Obj, 'SELECT COUNT(*) FROM string_exprs'));
  Check('T2 string_exprs part order', Scalar(Obj, 'SELECT group_concat(part_kind || '':'' || part_text || '':'' || param_index, ''|'') ' +
    'FROM (SELECT * FROM string_exprs WHERE ordinal = 0 ORDER BY part_index)') = 'lit:SELECT * FROM :-1|param:ATable:0|lit: WHERE :-1',
    Scalar(Obj, 'SELECT group_concat(part_kind || '':'' || part_text, ''|'') FROM string_exprs'));
  Check('T2 string_exprs symbol_id 0 -> NULL', Scalar(Obj, 'SELECT COUNT(*) FROM string_exprs WHERE symbol_id IS NULL') = '5');
  Check('T2 member_string_writes rows', Scalar(Obj, 'SELECT group_concat(ordinal || '':'' || line || '':'' || value || '':'' || complete, ''|'') ' +
    'FROM (SELECT * FROM member_string_writes ORDER BY ordinal)') = '0:22:SELECT * FROM ORDERS:1|1:23::0',
    Scalar(Obj, 'SELECT group_concat(line || '':'' || value, ''|'') FROM member_string_writes'));
  Check('T2 call_arg_counts rows', Scalar(Obj, 'SELECT group_concat(call_line || '':'' || arg_count || '':'' || has_parens, ''|'') ' +
    'FROM (SELECT * FROM call_arg_counts ORDER BY call_line)') = '30:0:0|31:0:1|32:2:1',
    Scalar(Obj, 'SELECT group_concat(call_line, ''|'') FROM call_arg_counts'));

  { T3: expression 0 loses its third part, expression 1 goes, one member write and the call at
    line 31 go, the call at line 32 changes its count }
  F:= Default(TExtFileFacts);
  F.StringExprs:= [Part(0, 0, 18, SE_PART_LIT, 'SELECT * FROM ', -1), Part(0, 1, 18, SE_PART_PARAM, 'ATable', 0)];
  F.MemberStringWrites:= [Write1(22, 'SELECT * FROM ORDERS', 1)];
  F.CallArgCounts:= [ArgCount(30, 5, 0, 0), ArgCount(32, 5, 3, 1)];
  PutFacts(Store, F);
  Check('T3 string_exprs cut back', Scalar(Obj, 'SELECT group_concat(ordinal || ''.'' || part_index, ''|'') ' +
    'FROM (SELECT * FROM string_exprs ORDER BY ordinal, part_index)') = '0.0|0.1',
    Scalar(Obj, 'SELECT group_concat(ordinal || ''.'' || part_index, ''|'') FROM string_exprs'));
  Check('T3 member_string_writes trimmed', Scalar(Obj, 'SELECT COUNT(*) FROM member_string_writes') = '1');
  Check('T3 call_arg_counts stale position deleted, changed count written',
    Scalar(Obj, 'SELECT group_concat(call_line || '':'' || arg_count, ''|'') FROM (SELECT * FROM call_arg_counts ORDER BY call_line)') = '30:0|32:3',
    Scalar(Obj, 'SELECT group_concat(call_line || '':'' || arg_count, ''|'') FROM call_arg_counts'));

  { T3b: an empty fact set clears the file }
  PutFacts(Store, Default(TExtFileFacts));
  Check('T3b empty facts clear the three tables', Scalar(Obj, 'SELECT (SELECT COUNT(*) FROM string_exprs) + ' +
    '(SELECT COUNT(*) FROM member_string_writes) + (SELECT COUNT(*) FROM call_arg_counts)') = '0');

  { T4 }
  Tok:= Store.OpenFileTx('v163refs.pas', 0, 'sha', 'delphi13');
  Ref:= Default(TReference);
  Ref.Kind:= 'member-access';
  Ref.NameText:= 'Filtered';
  Ref.StartLine:= 35;
  Ref.StartCol:= 5;
  Ref.EndLine:= 35;
  Ref.EndCol:= 13;
  Ref.AccessMode:= REF_ACCESS_WRITE;
  Store.UpsertReference(Tok, Ref);
  Ref.Kind:= 'read';
  Ref.NameText:= 'Q';
  Ref.StartCol:= 3;
  Ref.AccessMode:= '';
  Store.UpsertReference(Tok, Ref);
  Store.CommitFileTx(Tok);
  Check('T4 refs.access_mode written', Scalar(Obj, 'SELECT access_mode FROM refs WHERE name_text = ''Filtered''') = REF_ACCESS_WRITE);
  Check('T4 refs.access_mode empty -> NULL', Scalar(Obj, 'SELECT COUNT(*) FROM refs WHERE name_text = ''Q'' AND access_mode IS NULL') = '1');
  Store:= nil;
  if FileExists(DB_PATH) then DeleteFile(DB_PATH);
end;

begin
  try
    TestExtFacts;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL  exception ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('V163ExtFactsStoreTests: %d pass, %d fail', [GPass, GFail]));
  if GFail > 0 then ExitCode:= 1;
end.
