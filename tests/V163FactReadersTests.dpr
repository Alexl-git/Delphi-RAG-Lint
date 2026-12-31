program V163FactReadersTests;
{$APPTYPE CONSOLE}
{ 1.63 EXT163-FACTS: a thin console front for the readers of DRagLint.Analysis.V163Facts, so the
  runner tests\autotest\run_v163_X6_readers.ps1 can ask each reader on a fixture index.
    V163FactReadersTests <db> <min-extractor> member   <name>
    V163FactReadersTests <db> <min-extractor> param    <routine> <marker>
    V163FactReadersTests <db> <min-extractor> sqltext  <target>
    V163FactReadersTests <db> <min-extractor> argcount <path-suffix> <line> <col>
  <min-extractor> '-' = V163_FACTS_MIN_EXTRACTOR. Prints one line: proved|doubt <TAB> value <TAB>
  reason; exit 0, or 2 on a usage error. The DB is opened READ-ONLY (a pre-1.63 index stays as
  it is). Build: build\_build_v163_fact_readers_tests_local.bat. }
uses
  System.SysUtils,
  DRagLint.Core.Model              in '..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.Interfaces         in '..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.Versions           in '..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Sql.WideBind in '..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.Storage.SQLite          in '..\src\storage\DRagLint.Storage.SQLite.pas',
  DRagLint.Analysis.V163Facts      in '..\src\analysis\DRagLint.Analysis.V163Facts.pas',
  DRagLint.Analysis.Purity in '..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Core.ControlChannel in '..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FileTime in '..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.OutputEncoding in '..\src\core\DRagLint.Core.OutputEncoding.pas',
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
  ARG_DB   = 1;
  ARG_MIN  = 2;
  ARG_VERB = 3;
  ARG_A    = 4;
  ARG_B    = 5;
  ARG_C    = 6;
  VERDICT_TEXT: array[TV163Verdict] of string = ('proved', 'doubt');

var
  Store : TSQLiteSymbolStore;
  Reader: TV163FactReader;
  Ans   : TV163Answer;
  MinExt: string;
  Verb  : string;
begin
  if ParamCount < ARG_A then
  begin
    Writeln('usage: V163FactReadersTests <db> <min-extractor> member|param|sqltext|argcount ...');
    Halt(2);
  end;
  MinExt:= ParamStr(ARG_MIN);
  if MinExt = '-' then MinExt:= V163_FACTS_MIN_EXTRACTOR;
  Verb:= LowerCase(ParamStr(ARG_VERB));
  Store:= TSQLiteSymbolStore.Create(ParamStr(ARG_DB), True);
  try
    Reader:= TV163FactReader.Create(Store.GetConnection, MinExt);
    try
      if Verb = 'member' then Ans:= Reader.MemberOnlyRead(ParamStr(ARG_A))
      else if Verb = 'param' then Ans:= Reader.ParamAfterMarker(ParamStr(ARG_A), ParamStr(ARG_B))
      else if Verb = 'sqltext' then Ans:= Reader.MemberStringValues(ParamStr(ARG_A))
      else if Verb = 'argcount' then Ans:= Reader.ArgCountAt(ParamStr(ARG_A), StrToIntDef(ParamStr(ARG_B), 0), StrToIntDef(ParamStr(ARG_C), 0))
      else
      begin
        Writeln('unknown verb ', Verb);
        Halt(2);
      end;
      Writeln(VERDICT_TEXT[Ans.Verdict], #9, StringReplace(Ans.Value, #10, '|', [rfReplaceAll]), #9, Ans.Reason);
    finally
      Reader.Free;
    end;
  finally
    Store.Free;
  end;
end.
