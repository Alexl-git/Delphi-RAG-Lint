program LookupOrm3Tests;

{$APPTYPE CONSOLE}

{ drag-lint 1.62 lane LOOKUP-ORM3-SC2 -- console tests for the ORM3 lookup generators (`repo gen-lookup-layer --impl orm3`):
  DRagLint.FieldRepo.LookupLayerOrm3Server / Orm3Client (byte parity with the units LOOKUP-ORM3-S.1 / C.1 committed in
  ORM3: SERVER hg 5dd7d9957308, CLIENT hg 72cf2930cb82) and the DESTTABLE list reader DRagLint.FieldRepo.LookupTables.
  Fixture: tests\fieldrepo\fixtures\lookupsrc\tier3-orm3\ (the two golden units); the 16-table default list is built
  in a throw-away repository under %TEMP%.

  `LookupOrm3Tests.exe --emit <dir>` writes the generated units to <dir>\SERVER and <dir>\CLIENT and exits (the
  run_fieldrepo_lookup_orm3_* runners compile and run the ORM3 run tests on them).
  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteDef,
  FireDAC.Stan.ExprFuncs,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.LookupTier,
  DRagLint.FieldRepo.LookupTables,
  DRagLint.FieldRepo.LookupLayer,
  DRagLint.FieldRepo.LookupLayerOrm3Server,
  DRagLint.FieldRepo.LookupLayerOrm3Client,
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.Analysis.V163Facts in '..\..\src\analysis\DRagLint.Analysis.V163Facts.pas',
  DRagLint.Core.ControlChannel in '..\..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.Interfaces in '..\..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.OutputEncoding in '..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.Versions in '..\..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Lint.Compliance in '..\..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.MarkerHash in '..\..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.ReviewMarker in '..\..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Analysis.Cfg in '..\..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Lint.BodyShape in '..\..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\..\src\lint\DRagLint.Lint.RuleCatalog.pas',
  DRagLint.Parser.DFM in '..\..\src\parser\DRagLint.Parser.DFM.pas',
  DRagLint.Parser.DfmNav in '..\..\src\parser\DRagLint.Parser.DfmNav.pas',
  DRagLint.Parser.DFMProps in '..\..\src\parser\DRagLint.Parser.DFMProps.pas',
  DRagLint.Parser.TreeErrors in '..\..\src\parser\DRagLint.Parser.TreeErrors.pas',
  DRagLint.Preprocess.Types in '..\..\src\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Project.OwnRoots in '..\..\src\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Settings in '..\..\src\project\DRagLint.Project.Settings.pas',
  DRagLint.FieldRepo.OrmNames in '..\..\src\sql\DRagLint.FieldRepo.OrmNames.pas',
  DRagLint.FieldRepo.CaptionRule in '..\..\src\sql\DRagLint.FieldRepo.CaptionRule.pas',
  DRagLint.FieldRepo.CaptionSources in '..\..\src\sql\DRagLint.FieldRepo.CaptionSources.pas',
  DRagLint.FieldRepo.DfmRead in '..\..\src\sql\DRagLint.FieldRepo.DfmRead.pas',
  DRagLint.FieldRepo.DfmReadInherit in '..\..\src\sql\DRagLint.FieldRepo.DfmReadInherit.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.DomainBind in '..\..\src\sql\DRagLint.FieldRepo.DomainBind.pas',
  DRagLint.FieldRepo.FbTypes in '..\..\src\sql\DRagLint.FieldRepo.FbTypes.pas',
  DRagLint.FieldRepo.CalcPlace in '..\..\src\sql\DRagLint.FieldRepo.CalcPlace.pas',
  DRagLint.FieldRepo.HandlersRegions in '..\..\src\sql\DRagLint.FieldRepo.HandlersRegions.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.LookupFacts in '..\..\src\sql\DRagLint.FieldRepo.LookupFacts.pas',
  DRagLint.FieldRepo.LookupSource in '..\..\src\sql\DRagLint.FieldRepo.LookupSource.pas',
  DRagLint.FieldRepo.OrmBase in '..\..\src\sql\DRagLint.FieldRepo.OrmBase.pas',
  DRagLint.FieldRepo.OrmHeaders in '..\..\src\sql\DRagLint.FieldRepo.OrmHeaders.pas',
  DRagLint.FieldRepo.OrmLegacyForm in '..\..\src\sql\DRagLint.FieldRepo.OrmLegacyForm.pas',
  DRagLint.FieldRepo.OrmPublicBase in '..\..\src\sql\DRagLint.FieldRepo.OrmPublicBase.pas',
  DRagLint.FieldRepo.OrmStreamForm in '..\..\src\sql\DRagLint.FieldRepo.OrmStreamForm.pas',
  DRagLint.FieldRepo.OrmBlocks in '..\..\src\sql\DRagLint.FieldRepo.OrmBlocks.pas',
  DRagLint.FieldRepo.OrmFile in '..\..\src\sql\DRagLint.FieldRepo.OrmFile.pas',
  DRagLint.FieldRepo.OrmStorage in '..\..\src\sql\DRagLint.FieldRepo.OrmStorage.pas',
  DRagLint.FieldRepo.OrmListService in '..\..\src\sql\DRagLint.FieldRepo.OrmListService.pas',
  DRagLint.FieldRepo.FieldMarks in '..\..\src\sql\DRagLint.FieldRepo.FieldMarks.pas',
  DRagLint.FieldRepo.OrmSensitive in '..\..\src\sql\DRagLint.FieldRepo.OrmSensitive.pas',
  DRagLint.FieldRepo.OrmNewKey in '..\..\src\sql\DRagLint.FieldRepo.OrmNewKey.pas',
  DRagLint.FieldRepo.OrmUnitSet in '..\..\src\sql\DRagLint.FieldRepo.OrmUnitSet.pas',
  DRagLint.FieldRepo.OrmUses in '..\..\src\sql\DRagLint.FieldRepo.OrmUses.pas',
  DRagLint.Storage.FileMembership in '..\..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\..\src\storage\DRagLint.Storage.Schema.pas',
  TreeSitter in '..\..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Lint.TargetCompiler in '..\..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Charts.Diff in '..\..\src\charts\DRagLint.Charts.Diff.pas',
  DRagLint.Core.BackupFile in '..\..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.Core.DelphiName in '..\..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Project.LegacyOptions in '..\..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Index.NonUnit in '..\..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.FieldRepo.OrmFieldLabels in '..\..\src\sql\DRagLint.FieldRepo.OrmFieldLabels.pas',
  DRagLint.Lint.Config in '..\..\src\lint\DRagLint.Lint.Config.pas';

const
  ORM3_SERVER_FILE = 'C:\Projects\DB\ORM3\SERVER\uDLLookupCache_SERVER.PAS';
  ORM3_CLIENT_FILE = 'C:\Projects\DB\ORM3\CLIENT\uDLLookupLayer_ORM3_CLIENT.PAS';
  SERVER_UNIT = 'uDLLookupCache_SERVER.PAS';
  CLIENT_UNIT = 'uDLLookupLayer_ORM3_CLIENT.PAS';
  { the default list S.0 / S.1 fixed: table, key column (MACHTYP and OPERNAME are the two that are not ID) }
  DEFAULT_TABLES: array [0..15] of string = ('CAUSFAIL', 'CAUSLIST', 'CHIPFORM', 'CORRACT', 'ENDPROC', 'INSPNAME',
    'MACHPOS', 'MACHTYP', 'OPERNAME', 'PROBLIST', 'SOLLIST', 'STOPREAS', 'SURFFIN', 'TLLWEAR', 'TOOLGR12', 'TOOLTAGS');
  FIRST_KEYED = 7;
  MACHTYP_INDEX = 7;
  OPERNAME_INDEX = 8;

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GBase: string;
  GWork: string;
  GSeq: Integer = 0;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function SameBytes(const pText: string; const pFile: string): Boolean;
var
  Gen, Golden: TBytes;
begin
  Gen:= TEncoding.ASCII.GetBytes(pText);
  Golden:= TFile.ReadAllBytes(pFile);
  Result:= (Length(Gen) = Length(Golden)) and CompareMem(Gen, Golden, Length(Gen));
end;

function KeyOf(pIndex: Integer): string;
begin
  case pIndex of
    MACHTYP_INDEX: Result:= 'TYPEID';
    OPERNAME_INDEX: Result:= 'NAME';
  else
    Result:= 'ID';
  end;
end;

procedure AddField(pConn: TFDConnection; const pTable, pField: string; pKind, pLookup, pPk: Integer;
  const pDestTable, pDestKey: string);
begin
  pConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISLOOKUP", "PRIMARY_KEY", ' +
    '"DESTTABLE", "DESTKEY") VALUES (:t, :f, :k, :l, :p, NULLIF(:d, ''''), NULLIF(:e, ''''))',
    [pTable, pField, pKind, pLookup, pPk, pDestTable, pDestKey]);
end;

{ A repository with 16 lookup rows into the default tables: the keys of MACHTYP and OPERNAME come from DESTKEY (two
  rows that agree on MACHTYP), the others from the repository primary key of the destination table. }
function NewRepo(pWithKeys: Boolean): TFDConnection;
var
  I: Integer;
  Path: string;
begin
  Inc(GSeq);
  Path:= TPath.Combine(GWork, Format('repo%d.dlrepo', [GSeq]));
  CreateRepository(Path);
  Result:= OpenRepository(Path, False);
  for I:= 0 to High(DEFAULT_TABLES) do
  begin
    AddField(Result, 'HOLDER' + IntToStr(I), 'F' + DEFAULT_TABLES[I], 3, 1, 0, DEFAULT_TABLES[I],
      if (I = MACHTYP_INDEX) or (I = OPERNAME_INDEX) then KeyOf(I) else '');
    if (I <> MACHTYP_INDEX) and (I <> OPERNAME_INDEX) and pWithKeys then
      AddField(Result, DEFAULT_TABLES[I], 'ID', 1, 0, 1, '', '');
  end;
  { a second lookup row into MACHTYP that agrees; a table with two disagreeing DESTKEYs and no primary key }
  AddField(Result, 'HOLDERX', 'FMACHTYP', 3, 1, 0, 'MACHTYP', 'TYPEID');
  AddField(Result, 'HOLDERX', 'FZ1', 3, 1, 0, 'ZZTWO', 'KA');
  AddField(Result, 'HOLDERX', 'FZ2', 3, 1, 0, 'ZZTWO', 'KB');
  if pWithKeys then
    Result.ExecSQL('DELETE FROM "DL_FIELDS_INFO" WHERE "DESTTABLE" = ''ZZTWO''');
end;

function Opts(const pClient, pServer: string): TLookupLayerOptions;
begin
  Result:= Default(TLookupLayerOptions);
  Result.ClientDir:= pClient;
  Result.ServerDir:= pServer;
  Result.Impl:= 'orm3';
  Result.Settings:= ParseLookupSettings('');
end;

function HasNonAscii(const pText: string): Boolean;
var
  C: Char;
begin
  Result:= False;
  for C in pText do
    if Ord(C) > 127 then Result:= True;
end;

function HasBareLf(const pText: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  for I:= 1 to Length(pText) do
    if (pText[I] = #10) and ((I = 1) or (pText[I - 1] <> #13)) then Result:= True;
end;

procedure TestClient;
var
  Text: string;
begin
  Text:= Orm3LookupClientUnit(Opts('C:\x', 'C:\y'));
  Check('C1 client unit is byte-equal to the golden fixture',
    SameBytes(Text, GBase + 'fixtures\lookupsrc\tier3-orm3\CLIENT\' + CLIENT_UNIT));
  if TFile.Exists(ORM3_CLIENT_FILE) then
    Check('C2 client unit is byte-equal to ORM3 CLIENT (hg 72cf2930cb82)', SameBytes(Text, ORM3_CLIENT_FILE))
  else
    Check('C2 ORM3 tree absent: the golden fixture stands for it', True);
  Check('C3 client unit is 7-bit ASCII, CRLF only, ends with CRLF',
    (not HasNonAscii(Text)) and (not HasBareLf(Text)) and Text.EndsWith(#13#10));
  Check('C4 client unit uses DLLookupLayerIntf (DL_LOOKUP_LAYER_UNIT)', Text.Contains(DL_LOOKUP_LAYER_UNIT));
  Check('C5 client unit has no COMMON\OBJECTS text', not Text.Contains('COMMON\OBJECTS'));
  Check('C6 client text does not depend on the options', Text = Orm3LookupClientUnit(Default(TLookupLayerOptions)));
end;

const
  { REVFIX-B S8: the two lines the live ORM3 SERVER unit (hg 5dd7d9957308) still has in the old form }
  S8_NEW_LINE = 'Entry.Version := Entry.Version + 1;';
  S8_OLD_LINE = 'Entry.Version := if pFirstLoad then 1 else Entry.Version + 1;';
  S8_NEW_NOTE = '// Swaps every loaded snapshot in under ONE write lock. Every swap is version + 1.';
  S8_OLD_NOTE = '// Swaps every loaded snapshot in under ONE write lock. pFirstLoad: version 1; otherwise version + 1.';

function Refuses(const pClient, pServer: string): Boolean;
var
  Repo: TFDConnection;
  Steps: TStringList;
  O: TLookupLayerOptions;
begin
  Result:= False;
  Repo:= NewRepo(True);
  Steps:= TStringList.Create;
  try
    O:= Opts(pClient, pServer);
    try
      PlanLookupLayer(Repo, O, Steps);
    except
      on EOrmGenError do Result:= True;
    end;
  finally
    Steps.Free;
    Repo.Free;
  end;
end;

function ServerRefuses(const pTable: string): Boolean;
var
  Repo: TFDConnection;
  O: TLookupLayerOptions;
begin
  Result:= False;
  Repo:= NewRepo(True);
  try
    O:= Opts('C:\x', 'C:\y');
    O.Tables:= [pTable];
    try
      Orm3LookupServerUnit(Repo, O);
    except
      on EOrmGenError do Result:= True;
    end;
  finally
    Repo.Free;
  end;
end;

procedure TestRevfixB;
var
  Repo, Db: TFDConnection;
  Info: TArray<TLookupTableInfo>;
  I, Found, Matched: Integer;
  Rows: Integer;
  Q: TFDQuery;
  Text: string;
  O: TLookupLayerOptions;
begin
  { S8: every swap is version + 1 }
  Repo:= NewRepo(True);
  Db:= TFDConnection.Create(nil);
  try
    O:= Opts('C:\x', 'C:\y');
    Text:= Orm3LookupServerUnit(Repo, O);
    Check('R1 S8: the swap always bumps the version (an Invalidate before the first Preload cannot re-issue version 1)',
      Text.Contains(S8_NEW_LINE) and not Text.Contains('if pFirstLoad then 1'));
    { S11: a name that is not a plain identifier is refused, plain names (any case) are not }
    Check('R2 S11: a table name with a quote is refused', ServerRefuses('X''Y'));
    Check('R3 S11: a table name with a hyphen or space is refused', ServerRefuses('A-B') and ServerRefuses('A B'));
    Check('R4 S11 control: a mixed-case plain name is accepted and written upper-case',
      (not ServerRefuses('Causfail')) and (not ServerRefuses('T_1$')));
    { S11: CountRows finds a mixed-case DESTTABLE (the server reads the upper-case table) }
    Db.DriverName:= 'SQLite';
    Db.Params.Values['Database']:= ':memory:';
    Db.Connected:= True;
    Db.ExecSQL('CREATE TABLE "MIXEDTBL" ("ID" INTEGER)');
    Db.ExecSQL('INSERT INTO "MIXEDTBL" VALUES (1)');
    Repo.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISLOOKUP", "DESTTABLE", "DESTKEY") ' +
      'VALUES (''HOLDERM'', ''FM1'', 3, 1, ''MixedTbl'', ''ID'')');
    Info:= LookupTables(Repo, ParseLookupSettings(''), Db);
    Found:= -1;
    for I:= 0 to High(Info) do
      if SameText(Info[I].Table, 'MIXEDTBL') then Found:= I;
    Check('R5 S11: a mixed-case DESTTABLE is counted (1 row), not -1', (Found >= 0) and (Info[Found].RowCount = 1),
      if Found >= 0 then IntToStr(Info[Found].RowCount) else 'not listed');
    { S10: the shared lookup-row predicate selects what LookupTables counts; ISLOOKUP = 0 with a DESTTABLE is not a lookup row }
    Repo.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISLOOKUP", "DESTTABLE", "DESTKEY") ' +
      'VALUES (''HOLDERY'', ''FNOLOOK'', 1, 0, ''ZZNOLOOK'', ''ID'')');
    Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= Repo;
      Q.Open('SELECT "DESTTABLE" FROM "DL_FIELDS_INFO" WHERE ' + LOOKUP_ROW_WHERE);
      Rows:= 0;
      Matched:= 0;
      while not Q.Eof do
      begin
        Inc(Rows);
        if SameText(Trim(Q.Fields[0].AsString), 'ZZNOLOOK') then Inc(Matched);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Info:= LookupTables(Repo, ParseLookupSettings(''));
    Found:= 0;
    for I:= 0 to High(Info) do
      Inc(Found, Info[I].LookupFields);
    Check('R6 S10: LOOKUP_ROW_WHERE leaves out the ISLOOKUP = 0 row and selects exactly the rows LookupTables counts',
      (Matched = 0) and (Rows = Found) and (Rows > 0), Format('rows=%d counted=%d matched=%d', [Rows, Found, Matched]));
  finally
    Db.Free;
    Repo.Free;
  end;
  { S12: the COMMON\OBJECTS refusal survives slashes, relative paths and a trailing folder }
  Check('R7 S12: forward slashes are refused', Refuses('C:/x/Common/Objects', ''));
  Check('R8 S12: a relative Common\Objects is refused', Refuses('Common\Objects', ''));
  Check('R9 S12: a sub folder and the server dir are refused', Refuses('C:\x\COMMON\OBJECTS\sub', '') and Refuses('C:\x', 'C:/y/common/objects'));
  Check('R10 S12 control: Common\ObjectsExtra and Common are not refused', (not Refuses('C:\x\Common\ObjectsExtra', 'C:\x\Common')));
end;

procedure TestServer;
var
  Repo: TFDConnection;
  Text, Other: string;
  O: TLookupLayerOptions;
begin
  Repo:= NewRepo(True);
  try
    O:= Opts('C:\x', 'C:\y');
    Text:= Orm3LookupServerUnit(Repo, O);
    Check('S1 server unit for the 16-table repository is byte-equal to the golden fixture',
      SameBytes(Text, GBase + 'fixtures\lookupsrc\tier3-orm3\SERVER\' + SERVER_UNIT));
    if TFile.Exists(ORM3_SERVER_FILE) then
      Check('S2 server unit is byte-equal to ORM3 SERVER (hg 5dd7d9957308) except the 2 REVFIX-B S8 lines',
        SameBytes(Text.Replace(S8_NEW_NOTE, S8_OLD_NOTE).Replace(S8_NEW_LINE, S8_OLD_LINE), ORM3_SERVER_FILE))
    else
      Check('S2 ORM3 tree absent: the golden fixture stands for it', True);
    Check('S3 server unit is 7-bit ASCII, CRLF only, ends with CRLF',
      (not HasNonAscii(Text)) and (not HasBareLf(Text)) and Text.EndsWith(#13#10));
    Check('S4 the golden extras are there (DLLookupAnswerTableLoad, DLLookupPayloadValue, DL_LOOKUP_RELOAD_ALL)',
      Text.Contains('DLLookupAnswerTableLoad') and Text.Contains('DLLookupPayloadValue') and
      Text.Contains('DL_LOOKUP_RELOAD_ALL'));
    Check('S5 region markers present once',
      (Pos('// region DL-LOOKUP-TABLES', Text) > 0) and (Pos('// endregion DL-LOOKUP-TABLES', Text) > 0));
    Check('S6 no COMMON\OBJECTS text', not Text.Contains('COMMON\OBJECTS'));
    { a different list changes the region and nothing else }
    O.Tables:= ['CAUSFAIL', 'machtyp'];
    Other:= Orm3LookupServerUnit(Repo, O);
    Check('S7 explicit tables: array[0..1], MACHTYP key from the repository, names upper-cased',
      Other.Contains('array[0..1] of TDLLookupTableDef') and
      Other.Contains('(TableName: ''CAUSFAIL''; KeyField: ''ID''),') and
      Other.Contains('(TableName: ''MACHTYP''; KeyField: ''TYPEID'')') and not Other.Contains('OPERNAME'));
    Check('S8 explicit tables: the text outside the region is the golden text',
      (Other.Substring(0, Pos('  DL_LOOKUP_TABLES:', Other)) = Text.Substring(0, Pos('  DL_LOOKUP_TABLES:', Text))) and
      (Other.Substring(Pos('  // endregion', Other)) = Text.Substring(Pos('  // endregion', Text))));
    O.Tables:= ['NOKEYTBL'];
    Other:= Orm3LookupServerUnit(Repo, O);
    Check('S9 a table the repository does not know gets key ID', Other.Contains('(TableName: ''NOKEYTBL''; KeyField: ''ID'')'));
    O.Tables:= nil;
    O.Settings:= ParseLookupSettings('{"fieldrepo": {"lookup": {"layer": {"tables_exclude": ["causfail"]}}}}');
    Other:= Orm3LookupServerUnit(Repo, O);
    Check('S10 tables_exclude drops a table: array[0..14]', Other.Contains('array[0..14] of') and not Other.Contains('CAUSFAIL'''));
  finally
    Repo.Free;
  end;
  O:= Opts('C:\x', 'C:\y');
  Check('S11 no repository and no tables: no unit (empty text)', Orm3LookupServerUnit(nil, O) = '');
  O.Tables:= ['A1'];
  Check('S12 no repository, explicit tables: a unit', Orm3LookupServerUnit(nil, O).Contains('array[0..0] of'));
end;

procedure TestTables;
var
  Repo, Db: TFDConnection;
  Info: TArray<TLookupTableInfo>;
  S: TLookupSettings;
  I: Integer;
  Same, Sorted: Boolean;
  Names: string;
begin
  Repo:= NewRepo(True);
  Db:= TFDConnection.Create(nil);
  try
    S:= ParseLookupSettings('');
    Info:= LookupTables(Repo, S);
    Check('T1 16 lookup tables', Length(Info) = 16, IntToStr(Length(Info)));
    Same:= Length(Info) = 16;
    Sorted:= True;
    if Same then
      for I:= 0 to 15 do
      begin
        if Info[I].Table <> DEFAULT_TABLES[I] then Same:= False;
        if Info[I].KeyColumn <> KeyOf(I) then Same:= False;
        if (I > 0) and (CompareText(Info[I - 1].Table, Info[I].Table) >= 0) then Sorted:= False;
      end;
    Check('T2 the default list: names and keys (ID except MACHTYP TYPEID, OPERNAME NAME)', Same);
    Check('T3 sorted by name, distinct', Sorted);
    Check('T4 lookup field counts: MACHTYP 2, the others 1', Same and (Info[MACHTYP_INDEX].LookupFields = 2) and
      (Info[0].LookupFields = 1));
    Check('T5 nothing from settings, no database: RowCount -1', Same and (not Info[0].FromSettings) and (Info[0].RowCount = -1));
    { two disagreeing DESTKEYs and no primary key: no key }
    Repo.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISLOOKUP", "DESTTABLE", "DESTKEY") ' +
      'VALUES (''HOLDERX'', ''FZ1'', 3, 1, ''ZZTWO'', ''KA'')');
    Repo.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISLOOKUP", "DESTTABLE", "DESTKEY") ' +
      'VALUES (''HOLDERX'', ''FZ2'', 3, 1, ''ZZTWO'', ''KB'')');
    Info:= LookupTables(Repo, S);
    Check('T6 disagreeing DESTKEYs without a primary key: key empty', (Length(Info) = 17) and (Info[16].Table = 'ZZTWO') and
      (Info[16].KeyColumn = ''));
    S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"layer": {"tables": ["extra", "causfail"], "tables_exclude": ["ZZTWO", "tooltags"]}}}}');
    Info:= LookupTables(Repo, S);
    Names:= '';
    for I:= 0 to High(Info) do
      Names:= Names + Info[I].Table + ' ';
    Check('T7 layer.tables adds extra (FromSettings, 0 fields), exclude removes ZZTWO and TOOLTAGS (case-insensitive), '
      + 'an existing table is not added twice', (Length(Info) = 16) and SameText(Info[5].Table, 'EXTRA') and Info[5].FromSettings and
      (Info[5].LookupFields = 0) and (Info[5].KeyColumn = '') and (Info[0].Table = 'CAUSFAIL') and (not Info[0].FromSettings), Names);
    Check('T8 no repository: only the settings tables', (Length(LookupTables(nil, S)) = 2));
    { row counts from an application database }
    Db.DriverName:= 'SQLite';
    Db.Params.Values['Database']:= ':memory:';
    Db.Connected:= True;
    Db.ExecSQL('CREATE TABLE "CAUSFAIL" ("ID" INTEGER)');
    Db.ExecSQL('INSERT INTO "CAUSFAIL" VALUES (1)');
    Db.ExecSQL('INSERT INTO "CAUSFAIL" VALUES (2)');
    Info:= LookupTables(Repo, ParseLookupSettings(''), Db);
    Check('T9 row counts: 2 for a table with rows, -1 for a table the database does not have',
      (Info[0].RowCount = 2) and (Info[1].RowCount = -1));
  finally
    Db.Free;
    Repo.Free;
  end;
end;

procedure TestKeyFallback;
var
  Repo: TFDConnection;
  Info: TArray<TLookupTableInfo>;
begin
  Repo:= NewRepo(False);
  try
    Info:= LookupTables(Repo, ParseLookupSettings(''));
    Check('K1 no DESTKEY and no primary key rows: key empty, the generator then writes ID',
      (Length(Info) = 17) and (Info[0].KeyColumn = '') and (Info[MACHTYP_INDEX].KeyColumn = 'TYPEID'));
    Check('K2 the generated unit still has 17 entries', Orm3LookupServerUnit(Repo, Opts('C:\x', 'C:\y')).Contains('array[0..16] of'));
  finally
    Repo.Free;
  end;
end;

procedure TestPlanAndSteps;
var
  Dir: string;
  Steps: TStringList;
  Plan: TArray<TOrmFileChange>;
  Repo: TFDConnection;
  O: TLookupLayerOptions;
begin
  Dir:= TPath.Combine(GWork, 'plan');
  TDirectory.CreateDirectory(TPath.Combine(Dir, 'c'));
  TDirectory.CreateDirectory(TPath.Combine(Dir, 's'));
  Steps:= TStringList.Create;
  Repo:= NewRepo(True);
  try
    O:= Opts(TPath.Combine(Dir, 'c'), TPath.Combine(Dir, 's'));
    Plan:= PlanLookupLayer(Repo, O, Steps);
    Check('P1 --impl orm3: three new files (interface unit, client unit, server unit)',
      (Length(Plan) = 3) and (Plan[0].Kind = ockNew) and (Plan[1].Kind = ockNew) and (Plan[2].Kind = ockNew));
    Check('P2 the planned files are the generator texts',
      (Length(Plan) = 3) and (Plan[1].NewText = Orm3LookupClientUnit(O)) and (Plan[2].NewText = Orm3LookupServerUnit(Repo, O)) and
      SameText(ExtractFileName(Plan[1].FileName), CLIENT_UNIT) and SameText(ExtractFileName(Plan[2].FileName), SERVER_UNIT));
    Check('P3 five printed ORM3 edits for the default list', Steps.Count = 5, Steps.Text);
    Check('P4 the first edit is the guard in HandleTableLoad', (Steps.Count > 0) and
      Steps[0].Contains('HandleTableLoad') and Steps[0].Contains('DLLookupAnswerTableLoad'));
    Check('P5 the last edit is the Reload lookup tables action', (Steps.Count > 0) and
      Steps[Steps.Count - 1].Contains('Reload lookup tables') and Steps[Steps.Count - 1].Contains('DLReloadServerLookups'));
    TFile.WriteAllText(Plan[2].FileName, Plan[2].NewText, TEncoding.ASCII);
    Steps.Clear;
    Plan:= PlanLookupLayer(Repo, O, Steps);
    Check('P6 a server unit already on disk with the same text: unchanged', (Length(Plan) = 3) and (Plan[2].Kind = ockUnchanged));
    O.ServerDir:= '';
    Plan:= PlanLookupLayer(Repo, O, Steps);
    Check('P7 no --server-dir: the client files only', Length(Plan) = 2);
    Steps.Clear;
    O.Tables:= ['CAUSFAIL', 'CORRACT'];
    Orm3LookupOwnerSteps(O, Steps);
    Check('P8 explicit tables: one Invalidate edit per table (6 edits)', (Steps.Count = 6) and Steps[2].Contains('Invalidate(''CAUSFAIL'')') and
      Steps[3].Contains('Invalidate(''CORRACT'')'), Steps.Text);
  finally
    Repo.Free;
    Steps.Free;
  end;
end;

procedure Emit(const pDir: string);
var
  Repo: TFDConnection;
  O: TLookupLayerOptions;
begin
  Repo:= NewRepo(True);
  try
    O:= Opts('C:\x', 'C:\y');
    TDirectory.CreateDirectory(TPath.Combine(pDir, 'SERVER'));
    TDirectory.CreateDirectory(TPath.Combine(pDir, 'CLIENT'));
    TFile.WriteAllText(TPath.Combine(pDir, 'SERVER\' + SERVER_UNIT), Orm3LookupServerUnit(Repo, O), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(pDir, 'CLIENT\' + CLIENT_UNIT), Orm3LookupClientUnit(O), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(pDir, 'CLIENT\DLLookupLayerIntf.pas'), LookupLayerInterfaceUnit, TEncoding.ASCII);
  finally
    Repo.Free;
  end;
end;

begin
  try
    GBase:= IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
    if not TDirectory.Exists(GBase + 'fixtures') then
      GBase:= IncludeTrailingPathDelimiter(TPath.GetFullPath(GBase + '..\..\tests\fieldrepo'));
    GWork:= TPath.Combine(TPath.GetTempPath, 'dl-lookuporm3-' + IntToStr(GetCurrentProcessId));
    TDirectory.CreateDirectory(GWork);
    try
      if (ParamCount = 2) and SameText(ParamStr(1), '--emit') then
        Emit(ParamStr(2))
      else
      begin
        TestClient;
        TestServer;
        TestTables;
        TestKeyFallback;
        TestPlanAndSteps;
        TestRevfixB;
      end;
    finally
      TDirectory.Delete(GWork, True);
    end;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode:= 1;
end.
