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
    T5  (X1) a re-emit through the claimed-row paths (unchanged / moved / changed) keeps the ids
        and leaves the rows a full UPDATE leaves.
  Build: build\_build_v163_extfacts_store_tests_local.bat; run from the repo root. }
uses
  System.SysUtils,
  System.Variants,
  FireDAC.Comp.Client,
  DRagLint.Core.Model      in '..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.Interfaces in '..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Sql.WideBind in '..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.Storage.SQLite  in '..\src\storage\DRagLint.Storage.SQLite.pas',
  DRagLint.Analysis.Purity in '..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Core.ControlChannel in '..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FileTime in '..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.OutputEncoding in '..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.Versions in '..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Index.CallResolver in '..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.DispatchResolver in '..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Preprocess.Decls in '..\src\preprocess\DRagLint.Preprocess.Decls.pas',
  DRagLint.Preprocess.Expr in '..\src\preprocess\DRagLint.Preprocess.Expr.pas',
  DRagLint.Preprocess.Lexer in '..\src\preprocess\DRagLint.Preprocess.Lexer.pas',
  DRagLint.Preprocess in '..\src\preprocess\DRagLint.Preprocess.pas',
  DRagLint.Project.LegacyOptions in '..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Preprocess.Profile in '..\src\preprocess\DRagLint.Preprocess.Profile.pas',
  DRagLint.Preprocess.Tolerance in '..\src\preprocess\DRagLint.Preprocess.Tolerance.pas',
  DRagLint.Preprocess.Types in '..\src\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Query.Callers in '..\src\query\DRagLint.Query.Callers.pas',
  DRagLint.Query.IdentWords in '..\src\query\DRagLint.Query.IdentWords.pas',
  DRagLint.Storage.FastRows in '..\src\storage\DRagLint.Storage.FastRows.pas',
  DRagLint.Storage.FileMembership in '..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\src\storage\DRagLint.Storage.Schema.pas',
  TreeSitter in '..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Core.FormText in '..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Index.AncestorScope in '..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Index.AnonScopes in '..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Index.OverloadChoice in '..\src\index\DRagLint.Index.OverloadChoice.pas',
  DRagLint.Index.NonUnit in '..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  { fixture positions (any distinct values; the checks below spell the same numbers) }
  EXPR_COL   = 10;
  L_EXPR0    = 18;
  L_EXPR1    = 20;
  L_WRITE0   = 22;
  L_WRITE1   = 23;
  L_CALL0    = 30;
  L_CALL1    = 31;
  L_CALL2    = 32;
  CALL_COL   = 5;
  ARGS_TWO   = 2;
  ARGS_THREE = 3;
  PART_THIRD = 2;
  L_TA       = 3;
  L_TB       = 10;
  L_TB_MOVED = 11;
  L_TC       = 20;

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
  Result.Col        := EXPR_COL;
  Result.Shape      := SE_SHAPE_CONCAT;
  Result.PartLine   := ALine;
  Result.PartCol    := EXPR_COL + AIdx;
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

function Sym3(const AName: string; ALine: Integer; const AMods: string): TSymbol;
begin
  Result:= Default(TSymbol);
  Result.Kind         := skClass;
  Result.Name         := AName;
  Result.QualifiedName:= 'uSym.' + AName;
  Result.ParentId     := -1;
  Result.Modifiers    := AMods;
  Result.StartLine    := ALine;
  Result.StartCol     := 3;
  Result.EndLine      := ALine + 2;
  Result.EndCol       := 7;
end;

{ T5 (X1): a re-emit through the claimed-row paths -- unchanged (no write), moved (positions
  only), changed (full UPDATE) -- keeps every id and leaves the rows a fresh write gives. }
procedure TestClaimedRows(AObj: TSQLiteSymbolStore; AStore: ISymbolStore);
var
  Tok       : TFileTxToken;
  IdA, IdB, IdC: Int64;
  Ids2      : string;
begin
  Tok:= AStore.OpenFileTx('v163sym.pas', 0, 'sha', 'delphi13');
  IdA:= AStore.UpsertSymbol(Tok, Sym3('TA', L_TA, ''));
  IdB:= AStore.UpsertSymbol(Tok, Sym3('TB', L_TB, ''));
  IdC:= AStore.UpsertSymbol(Tok, Sym3('TC', L_TC, ''));
  AStore.CommitFileTx(Tok);
  Tok:= AStore.OpenFileTx('v163sym.pas', 0, 'sha2', 'delphi13');
  Ids2:= IntToStr(AStore.UpsertSymbol(Tok, Sym3('TA', L_TA, ''))) + ',' +
         IntToStr(AStore.UpsertSymbol(Tok, Sym3('TB', L_TB_MOVED, ''))) + ',' +
         IntToStr(AStore.UpsertSymbol(Tok, Sym3('TC', L_TC, 'sealed')));
  AStore.CommitFileTx(Tok);
  Check('T5 claimed ids kept', Ids2 = Format('%d,%d,%d', [IdA, IdB, IdC]), Ids2);
  Check('T5 rows after unchanged / moved / changed re-emit',
    Scalar(AObj, 'SELECT group_concat(name || '':'' || start_line || '':'' || end_line || '':'' || modifiers, ''|'') ' +
      'FROM (SELECT * FROM symbols WHERE name IN (''TA'', ''TB'', ''TC'') ORDER BY id)') = 'TA:3:5:|TB:11:13:|TC:20:22:sealed',
    Scalar(AObj, 'SELECT group_concat(name || '':'' || start_line || '':'' || modifiers, ''|'') FROM symbols'));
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
  if (not DeleteFile(DB_PATH)) and FileExists(DB_PATH) then raise EInOutError.Create('cannot delete ' + DB_PATH);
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
  F.StringExprs:= [Part(0, 0, L_EXPR0, SE_PART_LIT, 'SELECT * FROM ', -1), Part(0, 1, L_EXPR0, SE_PART_PARAM, 'ATable', 0),
                   Part(0, PART_THIRD, L_EXPR0, SE_PART_LIT, ' WHERE ', -1),
                   Part(1, 0, L_EXPR1, SE_PART_LIT, 'A', -1), Part(1, 1, L_EXPR1, SE_PART_IDENT, 'X', -1)];
  F.MemberStringWrites:= [Write1(L_WRITE0, 'SELECT * FROM ORDERS', 1), Write1(L_WRITE1, '', 0)];
  F.CallArgCounts:= [ArgCount(L_CALL0, CALL_COL, 0, 0), ArgCount(L_CALL1, CALL_COL, 0, 1), ArgCount(L_CALL2, CALL_COL, ARGS_TWO, 1)];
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
  F.StringExprs:= [Part(0, 0, L_EXPR0, SE_PART_LIT, 'SELECT * FROM ', -1), Part(0, 1, L_EXPR0, SE_PART_PARAM, 'ATable', 0)];
  F.MemberStringWrites:= [Write1(L_WRITE0, 'SELECT * FROM ORDERS', 1)];
  F.CallArgCounts:= [ArgCount(L_CALL0, CALL_COL, 0, 0), ArgCount(L_CALL2, CALL_COL, ARGS_THREE, 1)];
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
  TestClaimedRows(Obj, Store);
  Store:= nil;
  if (not DeleteFile(DB_PATH)) and FileExists(DB_PATH) then raise EInOutError.Create('cannot delete ' + DB_PATH);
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
