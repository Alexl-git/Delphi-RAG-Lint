program V164RepoFactsTests;
{$APPTYPE CONSOLE}
{ 1.64 lane R0 REPO-FACTS: a thin console front for DRagLint.V164.RepoFacts, so the runner
  tests\autotest\run_v164_R0_repofacts.ps1 can ask the reader on a fixture, and the fixture builder of the field-repo
  rule lanes (R1, R2, R3) can make a repository without Python or a database.
    V164RepoFactsTests build-repo <repo> <spec>       creates <repo> (the current schema, 9 since 1.67) and inserts the rows of <spec>:
                                                     one row per line `TABLE|COL=VALUE|COL=VALUE ...`, '#' = comment
    V164RepoFactsTests facts <repo>                  prints what LoadLintRepoFacts read (lines below)
    V164RepoFactsTests excepted <repo> <rule> <dataset-key> <table> <field>   prints excepted|kept
    V164RepoFactsTests lint <db> --project <x.dproj> prints LintRepoFactsOf + RepoFormsOf of the index (verb lint:
                                                     SchemaRepositoryOf reads --project only on a lint command line)
  Output is TAB-separated, one fact per line (`field`, `column`, `dsinfo`, `enum`, `form`, `key`, `dstable`, `facts`).
  Exit 0, 1 on an exception, 2 on a usage error. Build: build\_build_v164_repofacts_tests_local.bat. }
uses
  {$IFDEF EurekaLog}
  EMemLeaks,
  EResLeaks,
  EDebugExports,
  EFixSafeCallException,
  EMapWin32,
  EAppConsole,
  EDialogConsole,
  DRagLint.Core.EurekaLogStart in '..\src\core\DRagLint.Core.EurekaLogStart.pas', { directly before ExceptionLog7: no thread at the start }
  ExceptionLog7,
  DRagLint.Core.EurekaLogStarted in '..\src\core\DRagLint.Core.EurekaLogStarted.pas', { directly behind it }
  {$ENDIF EurekaLog}
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.Exceptions,
  DRagLint.Sql.WideBind in '..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.V164.RepoFacts in '..\src\lint\v164\DRagLint.V164.RepoFacts.pas',
  DRagLint.Analysis.Purity in '..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Core.ControlChannel in '..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FileTime in '..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.JsonFile in '..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.Model in '..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.OutputEncoding in '..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.Versions in '..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Index.CallResolver in '..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.DispatchResolver in '..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Index.Manifest in '..\src\index\DRagLint.Index.Manifest.pas',
  DRagLint.Lint.SchemaRules in '..\src\lint\DRagLint.Lint.SchemaRules.pas',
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
  DRagLint.FieldRepo.Kinds in '..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.Locate in '..\src\sql\DRagLint.FieldRepo.Locate.pas',
  DRagLint.FieldRepo.SchemaFacts in '..\src\sql\DRagLint.FieldRepo.SchemaFacts.pas',
  DRagLint.Storage.FastRows in '..\src\storage\DRagLint.Storage.FastRows.pas',
  DRagLint.Storage.FileMembership in '..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\src\storage\DRagLint.Storage.Schema.pas',
  TreeSitter in '..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Core.FormText in '..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Index.AncestorScope in '..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Index.AnonScopes in '..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Core.DelphiName in '..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Index.OverloadChoice in '..\src\index\DRagLint.Index.OverloadChoice.pas',
  DRagLint.Index.NonUnit in '..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  ARG_VERB = 1;
  ARG_A = 2;
  ARG_B = 3;
  ARG_C = 4;
  ARG_D = 5;
  ARG_E = 6;
  ROLE_TEXT: array[TRepoDfmRole] of string = ('other', 'field', 'column');
  SOURCE_TEXT: array[TRepoTableSource] of string = ('none', 'grid-rows', 'lookup-rows', 'dfm-table', 'conflict');
  TAB = #9;
  SPEC_SEP = '|';
  SPEC_COMMENT = '#';

procedure Say(const pParts: array of string);
begin
  Writeln(string.Join(TAB, pParts));
end;

procedure BuildRepo(const pRepo, pSpec: string);
var
  VConn: TFDConnection;
  VLines: TStringList;
  VLine: string;
  VParts: TArray<string>;
  VCols, VMarks: TArray<string>;
  VQuery: TFDQuery;
  VAt: Integer;
  VRows: Integer;
begin
  CreateRepository(pRepo);
  VRows := 0;
  VLines := TStringList.Create;
  VConn := OpenRepository(pRepo, False);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := VConn;
    VLines.LoadFromFile(pSpec);
    for VLine in VLines do
    begin
      if (Trim(VLine) = '') or Trim(VLine).StartsWith(SPEC_COMMENT) then
        Continue;
      VParts := VLine.Split([SPEC_SEP]);
      VCols := nil;
      VMarks := nil;
      for VAt := 1 to High(VParts) do
      begin
        VCols := VCols + [Copy(VParts[VAt], 1, Pos('=', VParts[VAt]) - 1)];
        VMarks := VMarks + [':p' + IntToStr(VAt)];
      end;
      VQuery.SQL.Text := 'INSERT INTO ' + Trim(VParts[0]) + ' (' + string.Join(', ', VCols) + ') VALUES (' +
        string.Join(', ', VMarks) + ')';
      for VAt := 1 to High(VParts) do
        VQuery.ParamByName('p' + IntToStr(VAt)).AsString := Copy(VParts[VAt], Pos('=', VParts[VAt]) + 1, MaxInt);
      VQuery.ExecSQL;
      Inc(VRows);
    end;
  finally
    VQuery.Free;
    VConn.Free;
    VLines.Free;
  end;
  Say(['built', pRepo, IntToStr(VRows)]);
end;

procedure DumpFacts(const pFacts: ILintRepoFacts);
var
  VFact: TRepoFieldFact;
  VTables: TDictionary<string, Boolean>;
  VTable: string;
  VCol: TRepoGridColumn;
  VFound: TRepoGridColumn;
  VInfo: TRepoDatasetInfo;
begin
  VTables := TDictionary<string, Boolean>.Create;
  try
    for VFact in pFacts.AllFields do
    begin
      Say(['field', VFact.Table, VFact.Field, VFact.DisplayLabel, IntToStr(VFact.NullFlag), IntToStr(VFact.CharLength),
        IntToStr(VFact.FieldKind), VFact.LookupDataset, BoolToStr(VFact.Visible, True), VFact.EnumType]);
      VTables.AddOrSetValue(UpperCase(VFact.Table), True);
    end;
    for VTable in VTables.Keys do
    begin
      Say(['table', VTable, IntToStr(Length(pFacts.FieldsOf(LowerCase(VTable))))]);
      if pFacts.FindDatasetInfo(VTable, VInfo) then
        Say(['dsinfo', VInfo.UpdateTable, VInfo.KeyField, VInfo.NameGenerator]);
    end;
    for VFact in pFacts.AllFields do
      if VFact.EnumType <> '' then
        Say(['enum', VFact.EnumType, IntToStr(Length(pFacts.EnumValuesOf(VFact.EnumType)))]);
    for VFact in pFacts.AllFields do
      if VFact.LookupDataset <> '' then
        Say(['lookupof', VFact.LookupDataset, IntToStr(Length(pFacts.LookupFieldsOf(LowerCase(VFact.LookupDataset))))]);
    for VCol in pFacts.GridColumnsOf('FRMCUST') do
    begin
      Say(['column', VCol.Form, VCol.View, VCol.Column, VCol.Table, VCol.Field, VCol.Caption, IntToStr(VCol.Width)]);
      if pFacts.FindGridColumn('frmcust', LowerCase(VCol.Column), VFound) then
        Say(['findcolumn', VFound.Column]);
    end;
    Say(['knows', 'customer', BoolToStr(pFacts.KnowsTable('customer'), True)]);
    Say(['knows', 'NOSUCH', BoolToStr(pFacts.KnowsTable('NOSUCH'), True)]);
  finally
    VTables.Free;
  end;
end;

procedure Facts(const pRepo: string);
var
  VNote: string;
  VFacts: ILintRepoFacts;
begin
  VFacts := LoadLintRepoFacts(pRepo, VNote);
  if VFacts = nil then
  begin
    Say(['facts', 'nil', VNote]);
    Exit;
  end;
  Say(['facts', 'ok', ExtractFileName(VFacts.RepoFile)]);
  DumpFacts(VFacts);
end;

procedure Excepted(const pRepo, pRule, pDatasetKey, pTable, pField: string);
var
  VNote: string;
  VFacts: ILintRepoFacts;
  VKey: TFrFinding;
begin
  VFacts := LoadLintRepoFacts(pRepo, VNote);
  VKey := Default(TFrFinding);
  VKey.RuleId := pRule;
  VKey.DatasetKey := pDatasetKey;
  VKey.TableName := pTable;
  VKey.FieldName := pField;
  Say(['excepted', IfThen((VFacts <> nil) and VFacts.Excepted(VKey), 'excepted', 'kept')]);
end;

procedure Keys(const pDb: string);
var
  VStore: TSQLiteSymbolStore;
  VIntf: ISymbolStore;
  VFacts: ILintRepoFacts;
  VForm: IRepoForm;
  VComp: TRepoDfmComponent;
  VKey: TRepoKey;
  VOk: Boolean;
  VTable: string;
  VSource: TRepoTableSource;
  VSeen: TDictionary<string, Boolean>;
begin
  VStore := TSQLiteSymbolStore.Create(pDb, True);
  VIntf := VStore;
  VFacts := LintRepoFactsOf(VIntf);
  if VFacts = nil then
  begin
    Say(['facts', 'nil']);
    Exit;
  end;
  Say(['facts', 'ok', ExtractFileName(VFacts.RepoFile)]);
  Say(['cached', BoolToStr(LintRepoFactsOf(VIntf) = VFacts, True)]);
  VSeen := TDictionary<string, Boolean>.Create;
  try
    for VForm in RepoFormsOf(VIntf, VFacts) do
    begin
      Say(['form', ExtractFileName(VForm.DfmPath), VForm.FormName, VForm.FormUnit,
        BoolToStr(RepoFormOf(VIntf, VForm.FileId, VFacts) = VForm, True)]);
      for VComp in VForm.Components do
      begin
        if VComp.Role <> rdrOther then
        begin
          VOk := VForm.RepoKeyOf(VComp.Name, VKey);
          Say(['key', VComp.Name, ROLE_TEXT[VComp.Role], BoolToStr(VOk, True), VKey.Table,
            VKey.Field, VKey.RecordedField, BoolToStr(VKey.ColumnRow, True), VKey.Dataset, SOURCE_TEXT[VKey.TableSource]]);
        end;
        if VComp.ClassName.StartsWith('TFD') and not VSeen.ContainsKey(VComp.Name) then
        begin
          VSeen.Add(VComp.Name, True);
          VSource := VForm.DatasetTable(VComp.Name, VTable);
          Say(['dstable', VComp.Name, SOURCE_TEXT[VSource], VTable, VForm.DatasetKey(VComp.Name)]);
        end;
      end;
    end;
  finally
    VSeen.Free;
  end;
end;

begin
  try
    if (ParamCount >= ARG_B) and SameText(ParamStr(ARG_VERB), 'build-repo') then
      BuildRepo(ParamStr(ARG_A), ParamStr(ARG_B))
    else if (ParamCount >= ARG_A) and SameText(ParamStr(ARG_VERB), 'facts') then
      Facts(ParamStr(ARG_A))
    else if (ParamCount >= ARG_E) and SameText(ParamStr(ARG_VERB), 'excepted') then
      Excepted(ParamStr(ARG_A), ParamStr(ARG_B), ParamStr(ARG_C), ParamStr(ARG_D), ParamStr(ARG_E))
    else if (ParamCount >= ARG_A) and SameText(ParamStr(ARG_VERB), 'lint') then
      Keys(ParamStr(ARG_A))
    else
    begin
      Writeln('usage: V164RepoFactsTests build-repo <repo> <spec> | facts <repo> | excepted <repo> <rule> <dskey> <table> <field> | lint <db> --project <x.dproj>');
      Halt(2);
    end;
  except
    on E: Exception do
    begin
      Writeln('error', TAB, E.ClassName, TAB, E.Message);
      Halt(1);
    end;
  end;
end.
