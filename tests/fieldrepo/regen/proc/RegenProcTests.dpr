program RegenProcTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.63 lane RG-PROC -- console tests of procedural-object regeneration (PLAN-163 G3 + N2).
  A = the pure unit DRagLint.FieldRepo.RegenProc: trigger type decoding, ordering (empty-body pass), statement
  text, the equality check with its positive controls (every difference kind must be FOUND).
  F = live, on a private embedded Firebird 4 (folder in DL_TEST_FB_EMBED; its firebird.conf allows no remote
  provider): a SOURCE file created from source.sql, the catalog extraction, the N2 rebuild into a SECOND new file
  with 0 differences, the skip positive control (P_SKIP must come back as a MISS), the target refusals, and the
  source file unchanged. Output: PASS / FAIL / SKIP lines, then "SUMMARY pass=N fail=M"; exit 0 only when fail=0. }

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Variants,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.Phys.IBBase,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.RegenProc in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenProc.pas',
  DRagLint.FieldRepo.RegenProcFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenProcFb.pas',
  DRagLint.FieldRepo.DbProvider in '..\..\..\..\src\sql\DRagLint.FieldRepo.DbProvider.pas',
  DRagLint.Sql.WideBind in '..\..\..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.DbProviderFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.DbProviderFb.pas',
  DRagLint.FieldRepo.FbImport in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbImport.pas',
  DRagLint.FieldRepo.Kinds in '..\..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.Core.DirWalk in '..\..\..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.FieldRepo.Schema in '..\..\..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.Sql.FbConnString in '..\..\..\..\src\sql\DRagLint.Sql.FbConnString.pas';

const
  TT_BEFORE_INSERT = 1;
  TT_AFTER_INSERT = 2;
  TT_AFTER_DELETE = 6;
  TT_BEFORE_INSERT_UPDATE = 17;
  TT_BEFORE_ALL = 113;
  TT_AFTER_ALL = 114;
  TT_ON_CONNECT = 8192;
  TT_ON_ROLLBACK = 8196;
  TT_DDL_ANY = 16385;
  POS_3 = 3;
  FIXTURE_OBJECTS = 17;

var
  GPass, GFail: Integer;
  GDir: string;
  GFbLink: TFDPhysFBDriverLink;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, (if pDetail = '' then '' else ' -- ' + pDetail));
  end;
end;

function Raises(const pProc: TProc; const pFragment: string): Boolean;
begin
  try
    pProc;
    Result := False;
  except
    on E: Exception do
      Result := (pFragment = '') or E.Message.Contains(pFragment);
  end;
end;

function Obj(pKind: TRgKind; const pName, pSource: string): TRgObject;
begin
  Result := Default(TRgObject);
  Result.Kind := pKind;
  Result.Name := pName;
  Result.Source := pSource;
end;

function Param(const pName, pDecl: string; pOut: Boolean): TRgParam;
begin
  Result.Name := pName;
  Result.Declaration := pDecl;
  Result.IsOutput := pOut;
end;

function Names(const pObjects: TArray<TRgObject>): string;
var
  vObj: TRgObject;
begin
  Result := '';
  for vObj in pObjects do
    Result := Result + (if Result = '' then '' else ',') + vObj.Name;
end;

function IndexOfText(const pList: TArray<string>; const pFragment: string): Integer;
var
  vI: Integer;
begin
  for vI := 0 to High(pList) do
    if pList[vI].Contains(pFragment) then
      Exit(vI);
  Result := -1;
end;

function DiffLines(const pDiffs: TArray<TRgDifference>): string;
var
  vDiff: TRgDifference;
begin
  Result := '';
  for vDiff in pDiffs do
    Result := Result + (if Result = '' then '' else ' | ') + DifferenceText(vDiff);
end;

{ the small extract the pure tests share }
function SampleExtract: TRgExtract;
var
  vProc, vFunc, vView, vTrig, vPkg: TRgObject;
  vGrant: TRgGrant;
  vComment: TRgComment;
begin
  Result := Default(TRgExtract);
  vProc := Obj(rgkProcedure, 'P1', 'DECLARE L INTEGER;' + #10 + 'BEGIN' + #10 + '  R = X; SUSPEND;' + #10 + 'END');
  vProc.Params := [Param('X', 'INTEGER', False), Param('R', 'VARCHAR(10)', True)];
  vFunc := Obj(rgkFunction, 'F1', 'BEGIN RETURN X + 1; END');
  vFunc.Params := [Param('X', 'INTEGER', False)];
  vFunc.Returns := 'INTEGER';
  vFunc.Deterministic := True;
  vView := Obj(rgkView, 'V1', 'SELECT ID, A FROM T');
  vView.ViewColumns := ['I', 'B'];
  vTrig := Obj(rgkTrigger, 'T_BIU', 'AS BEGIN NEW.A = UPPER(NEW.A); END');
  vTrig.Relation := 'T';
  vTrig.TriggerType := TT_BEFORE_INSERT_UPDATE;
  vTrig.Position := POS_3;
  vPkg := Obj(rgkPackage, 'PK', 'BEGIN FUNCTION G RETURNS INTEGER; END');
  vPkg.BodySource := 'BEGIN FUNCTION G RETURNS INTEGER AS BEGIN RETURN 1; END END';
  Result.Objects := [vTrig, vView, vProc, Obj(rgkException, 'E_BAD', 'bad thing'), vFunc, vPkg];
  Result.Roles := ['R_READ'];
  vGrant.Key := 'S|0:T||13:R_READ|0';
  vGrant.Statement := 'GRANT SELECT ON "T" TO ROLE "R_READ"';
  Result.Grants := [vGrant];
  vComment.Target := 'PROCEDURE "P1"';
  vComment.Text := 'it''s a proc';
  Result.Comments := [vComment];
  Result.Dependencies := ['1:V1 -> 0:T.A'];
end;

procedure TestTriggerTypes;
var
  vText: string;
begin
  Check('A1 1 = BEFORE INSERT', TriggerTypeText(TT_BEFORE_INSERT, vText) and (vText = 'BEFORE INSERT'), vText);
  Check('A1b 2 = AFTER INSERT', TriggerTypeText(TT_AFTER_INSERT, vText) and (vText = 'AFTER INSERT'), vText);
  Check('A1c 6 = AFTER DELETE', TriggerTypeText(TT_AFTER_DELETE, vText) and (vText = 'AFTER DELETE'), vText);
  Check('A1d 17 = BEFORE INSERT OR UPDATE (measured on FB 4)', TriggerTypeText(TT_BEFORE_INSERT_UPDATE, vText) and (vText = 'BEFORE INSERT OR UPDATE'), vText);
  Check('A1e 113 = BEFORE INSERT OR UPDATE OR DELETE', TriggerTypeText(TT_BEFORE_ALL, vText) and (vText = 'BEFORE INSERT OR UPDATE OR DELETE'), vText);
  Check('A1e2 114 = AFTER INSERT OR UPDATE OR DELETE (found by F3: the top of the DML range)', TriggerTypeText(TT_AFTER_ALL, vText) and (vText = 'AFTER INSERT OR UPDATE OR DELETE'), vText);
  Check('A1f 8192 = ON CONNECT', TriggerTypeText(TT_ON_CONNECT, vText) and (vText = 'ON CONNECT'), vText);
  Check('A1g 8196 = ON TRANSACTION ROLLBACK', TriggerTypeText(TT_ON_ROLLBACK, vText) and (vText = 'ON TRANSACTION ROLLBACK'), vText);
  Check('A1h a DDL trigger is not decoded', not TriggerTypeText(TT_DDL_ANY, vText) and (vText = ''), vText);
  Check('A1i 0 is no trigger type', not TriggerTypeText(0, vText));
end;

procedure TestBasics;
begin
  Check('A2 QuoteName doubles quotes', QuoteName('Mixed "Q"') = '"Mixed ""Q"""', QuoteName('Mixed "Q"'));
  Check('A2b QuoteText doubles quotes', QuoteText('it''s') = '''it''''s''', QuoteText('it''s'));
  Check('A2c NormaliseSource collapses CR LF TAB and runs', NormaliseSource('  BEGIN'#13#10#9'X  =  1;'#10'END  ') = 'BEGIN X = 1; END',
    NormaliseSource('  BEGIN'#13#10#9'X  =  1;'#10'END  '));
  Check('A2d ObjectKey', (ObjectKey(Obj(rgkProcedure, 'P1', '')) = 'PROCEDURE P1') and (ObjectKey(Obj(rgkTrigger, 'T', '')) = 'TRIGGER T')
    and (ObjectKey(Obj(rgkPackage, 'K', '')) = 'PACKAGE K'), ObjectKey(Obj(rgkProcedure, 'P1', '')));
end;

procedure TestOrder;
var
  vVa, vVb, vVc, vCy1, vCy2: TRgObject;
  vOrdered: TArray<TRgObject>;
begin
  vVa := Obj(rgkView, 'VA', '');
  vVa.DependsOn := ['VB'];
  vVb := Obj(rgkView, 'VB', '');
  vVb.DependsOn := ['VC', 'NOT_IN_LIST'];
  vVc := Obj(rgkView, 'VC', '');
  vOrdered := OrderObjects([vVa, Obj(rgkTrigger, 'TR', ''), vVb, Obj(rgkProcedure, 'PZ', ''), vVc, Obj(rgkException, 'EX', ''),
    Obj(rgkFunction, 'FA', ''), Obj(rgkPackage, 'PK', '')]);
  Check('A3 kind rank, then views topologically (VC before VB before VA)', Names(vOrdered) = 'EX,FA,PZ,PK,VC,VB,VA,TR', Names(vOrdered));
  vCy1 := Obj(rgkView, 'C1', '');
  vCy1.DependsOn := ['C2'];
  vCy2 := Obj(rgkView, 'C2', '');
  vCy2.DependsOn := ['C1'];
  vOrdered := OrderObjects([vCy2, vCy1]);
  Check('A3b a cycle does not hang and loses nothing', Names(vOrdered) = 'C1,C2', Names(vOrdered));
end;

procedure TestStatements;
var
  vExtract: TRgExtract;
  vStmts: TArray<string>;
  vStub, vBody, vView, vTrig, vPkgHead, vPkgBody: Integer;
  vScript: string;
begin
  vExtract := SampleExtract;
  vStmts := ProceduralStatements(vExtract);
  vStub := IndexOfText(vStmts, 'CREATE OR ALTER PROCEDURE "P1" ("X" INTEGER)' + sLineBreak + 'RETURNS ("R" VARCHAR(10))' + sLineBreak + 'AS' + sLineBreak + 'BEGIN SUSPEND; END');
  vBody := IndexOfText(vStmts, 'CREATE OR ALTER PROCEDURE "P1" ("X" INTEGER)' + sLineBreak + 'RETURNS ("R" VARCHAR(10))' + sLineBreak + 'AS' + sLineBreak + 'DECLARE L INTEGER;');
  vView := IndexOfText(vStmts, 'CREATE OR ALTER VIEW "V1" ("I", "B") AS' + sLineBreak + 'SELECT ID, A FROM T');
  vTrig := IndexOfText(vStmts, 'CREATE OR ALTER TRIGGER "T_BIU" FOR "T" ACTIVE BEFORE INSERT OR UPDATE POSITION 3' + sLineBreak + 'AS BEGIN NEW.A = UPPER(NEW.A); END');
  vPkgHead := IndexOfText(vStmts, 'CREATE OR ALTER PACKAGE "PK" AS' + sLineBreak + 'BEGIN FUNCTION G RETURNS INTEGER; END');
  vPkgBody := IndexOfText(vStmts, 'RECREATE PACKAGE BODY "PK" AS' + sLineBreak + 'BEGIN FUNCTION G');
  Check('A4 exception first', (Length(vStmts) > 0) and (vStmts[0] = 'CREATE OR ALTER EXCEPTION "E_BAD" ''bad thing'''), (if Length(vStmts) > 0 then vStmts[0] else '<none>'));
  Check('A4b stub before view before body (the empty-body pass)', (vStub >= 0) and (vStub < vView) and (vView < vBody),
    Format('stub=%d view=%d body=%d', [vStub, vView, vBody]));
  Check('A4c function stub returns NULL, body keeps DETERMINISTIC',
    (IndexOfText(vStmts, 'CREATE OR ALTER FUNCTION "F1" ("X" INTEGER) RETURNS INTEGER DETERMINISTIC' + sLineBreak + 'AS' + sLineBreak + 'BEGIN RETURN NULL; END') >= 0)
    and (IndexOfText(vStmts, 'DETERMINISTIC' + sLineBreak + 'AS' + sLineBreak + 'BEGIN RETURN X + 1; END') >= 0));
  Check('A4d package header before views, body after the bodies', (vPkgHead >= 0) and (vPkgHead < vView) and (vPkgBody > vBody), Format('head=%d body=%d', [vPkgHead, vPkgBody]));
  Check('A4e trigger last, with type text and position', (vTrig = High(vStmts)) and (vTrig > vPkgBody), IntToStr(vTrig));
  Check('A4f statement count = 1 exc + 2 stubs + 1 pkg head + 1 view + 2 bodies + 1 pkg body + 1 trigger', Length(vStmts) = 9, IntToStr(Length(vStmts)));
  vExtract.Objects[2].SkipReason := 'told to skip';
  vStmts := ProceduralStatements(vExtract);
  Check('A4g a skipped object gets no statement', (IndexOfText(vStmts, '"P1"') < 0) and (Length(vStmts) = 7), IntToStr(Length(vStmts)));
  vExtract := SampleExtract;
  vExtract.Objects[0].TriggerType := TT_DDL_ANY;
  Check('A4h an undecodable trigger type that is not skipped is refused', Raises(procedure begin ProceduralStatements(vExtract) end, 'T_BIU'));
  vStmts := GrantStatements(SampleExtract);
  Check('A4i grants: CREATE ROLE then GRANT', (Length(vStmts) = 2) and (vStmts[0] = 'CREATE ROLE "R_READ"') and (vStmts[1] = 'GRANT SELECT ON "T" TO ROLE "R_READ"'),
    string.Join(' | ', vStmts));
  vStmts := CommentStatements(SampleExtract);
  Check('A4j comments: quotes doubled', (Length(vStmts) = 1) and (vStmts[0] = 'COMMENT ON PROCEDURE "P1" IS ''it''''s a proc'''), string.Join(' | ', vStmts));
  vScript := ScriptText(['SELECT 1' + #10 + 'FROM RDB$DATABASE', 'SELECT 2']);
  Check('A4k script: SET TERM, ^ terminators, CRLF only',
    vScript = 'SET TERM ^ ;' + #13#10 + #13#10 + 'SELECT 1' + #13#10 + 'FROM RDB$DATABASE' + #13#10 + '^' + #13#10 + #13#10 + 'SELECT 2' + #13#10 + '^' + #13#10 + #13#10 + 'SET TERM ; ^' + #13#10,
    vScript.Replace(#13#10, '\r\n').Replace(#10, '\n'));
  Check('A4l script is deterministic', ScriptText(ProceduralStatements(SampleExtract)) = ScriptText(ProceduralStatements(SampleExtract)));
end;

procedure TestCompare;
var
  vSource, vRebuilt: TRgExtract;
  vDiffs: TArray<TRgDifference>;
  vFacts: TArray<TRgFact>;
begin
  vSource := SampleExtract;
  vFacts := ExtractFacts(vSource);
  Check('A5 facts exist for every part (objects, role, grant, comment, dependency)', Length(vFacts) >= 12, IntToStr(Length(vFacts)));
  vRebuilt := SampleExtract;
  vRebuilt.Objects[2].Source := vRebuilt.Objects[2].Source.Replace(#10, #13#10 + '   ');
  vDiffs := CompareExtracts(vSource, vRebuilt);
  Check('A5b equal extracts (whitespace aside) give no difference', Length(vDiffs) = 0, DiffLines(vDiffs));
  { positive controls: every kind of difference must be FOUND }
  vRebuilt := SampleExtract;
  Delete(vRebuilt.Objects, 2, 1);
  vDiffs := CompareExtracts(vSource, vRebuilt);
  Check('A5c a missing procedure is one MISS by name', DiffLines(vDiffs) = 'MISS PROCEDURE P1', DiffLines(vDiffs));
  vDiffs := CompareExtracts(vRebuilt, vSource);
  Check('A5d an object only the rebuilt has is an EXTRA', DiffLines(vDiffs) = 'EXTRA PROCEDURE P1', DiffLines(vDiffs));
  vRebuilt := SampleExtract;
  vRebuilt.Objects[0].Inactive := True;
  vRebuilt.Objects[0].Position := 4;
  vDiffs := CompareExtracts(vSource, vRebuilt);
  Check('A5e trigger active flag and position are compared', DiffLines(vDiffs) = 'CHANGED TRIGGER T_BIU: active: 1 -> 0 | CHANGED TRIGGER T_BIU: position: 3 -> 4', DiffLines(vDiffs));
  vRebuilt := SampleExtract;
  vRebuilt.Objects[2].Source := vRebuilt.Objects[2].Source.Replace('R = X', 'R = X || ''!''');
  vRebuilt.Objects[2].Params[0].Declaration := 'BIGINT';
  vDiffs := CompareExtracts(vSource, vRebuilt);
  Check('A5f a changed body and a changed parameter type are CHANGED', (Length(vDiffs) = 2) and DiffLines(vDiffs).Contains('CHANGED PROCEDURE P1: params:')
    and DiffLines(vDiffs).Contains('CHANGED PROCEDURE P1: source:'), DiffLines(vDiffs));
  vRebuilt := SampleExtract;
  vRebuilt.Grants := nil;
  vRebuilt.Roles := nil;
  vRebuilt.Comments[0].Text := 'other';
  vRebuilt.Dependencies := nil;
  vDiffs := CompareExtracts(vSource, vRebuilt);
  Check('A5g grant, role, comment and dependency differences are found',
    (Length(vDiffs) = 4) and DiffLines(vDiffs).Contains('MISS GRANT S|0:T||13:R_READ|0') and DiffLines(vDiffs).Contains('MISS ROLE R_READ')
    and DiffLines(vDiffs).Contains('CHANGED COMMENT ON PROCEDURE "P1": text:') and DiffLines(vDiffs).Contains('MISS DEPENDENCY 1:V1 -> 0:T.A'), DiffLines(vDiffs));
  vRebuilt := SampleExtract;
  vRebuilt.Objects[2].SkipReason := 'told to skip';
  vDiffs := CompareExtracts(vSource, vRebuilt);
  Check('A5h a skip mark alone is not a difference (the facts are the catalog''s)', Length(vDiffs) = 0, DiffLines(vDiffs));
end;

{ ---------- F: live, private embedded Firebird ---------- }

function ScratchConn(const pFile: string): string;
begin
  Result := 'DriverID=FB;Database=' + pFile + ';User_Name=SYSDBA;Password=unused';
end;

function OpenConn(const pFile: string; pCreate: Boolean): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  Result.LoginPrompt := False;
  Result.Params.Text := StringReplace(ScratchConn(pFile), ';', sLineBreak, [rfReplaceAll]) + sLineBreak + 'CharacterSet=UTF8' +
    (if pCreate then sLineBreak + 'OpenMode=Create' + sLineBreak + 'PageSize=8192' + sLineBreak + 'SQLDialect=3' else '');
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
  Result.ResourceOptions.EscapeExpand := False;
  Result.ResourceOptions.ParamCreate := False;
  Result.ResourceOptions.ParamExpand := False;
  Result.Open;
end;

function FixtureStatements(const pFile: string): TArray<string>;
var
  vLine, vCurrent: string;
  vList: TArray<string>;
begin
  vList := nil;
  vCurrent := '';
  for vLine in TFile.ReadAllLines(pFile) do
  begin
    if vLine.StartsWith('--') then
      Continue;
    if vLine.Trim = '^' then
    begin
      if vCurrent.Trim <> '' then
        vList := vList + [vCurrent.Trim];
      vCurrent := '';
    end
    else
      vCurrent := vCurrent + vLine + sLineBreak;
  end;
  Result := vList;
end;

{ What "the source is unchanged" can mean on Firebird: the size, every catalog fact and the rows. Bytes and mtime
  are NOT a usable check: a read-only attachment with a read-only transaction rewrites the header page (measured
  on FB 4.0 embedded, 2026-12-01), so a byte hash would fail on a perfectly read-only use. }
function SourceState(const pFile: string): string;
var
  vConn: TFDConnection;
  vFact: TRgFact;
begin
  vConn := OpenConn(pFile, False);
  try
    Result := Format('size=%d rows=%s|', [TFile.GetSize(pFile), VarToStr(vConn.ExecSQLScalar('SELECT COUNT(*) FROM ITEM')) + '/' + VarToStr(vConn.ExecSQLScalar('SELECT COUNT(*) FROM AUDIT_LOG'))]);
    for vFact in ExtractFacts(ReadProceduralObjects(vConn, [])) do
      Result := Result + vFact.Key + '#' + vFact.Field + '#' + vFact.Value + '|';
  finally
    vConn.Free;
  end;
end;

function FindObject(const pExtract: TRgExtract; const pName: string; out pObject: TRgObject): Boolean;
var
  vObj: TRgObject;
begin
  for vObj in pExtract.Objects do
    if vObj.Name = pName then
    begin
      pObject := vObj;
      Exit(True);
    end;
  pObject := Default(TRgObject);
  Result := False;
end;

function GrantList(const pExtract: TRgExtract): string;
var
  vGrant: TRgGrant;
begin
  Result := '';
  for vGrant in pExtract.Grants do
    Result := Result + vGrant.Statement + ';';
end;

procedure TestExtract(const pSourceFile: string);
var
  vConn: TFDConnection;
  vExtract, vAgain: TRgExtract;
  vObj: TRgObject;
  vGrants: string;
  vShell: TArray<string>;
begin
  vConn := OpenConn(pSourceFile, False);
  try
    vExtract := ReadProceduralObjects(vConn, ['P_SKIP']);
    vAgain := ReadProceduralObjects(vConn, ['P_SKIP']);
    vShell := ReadShellStatements(vConn);
  finally
    vConn.Free;
  end;
  Check('F2 all 17 fixture objects read (2 exceptions, 5 procedures, 1 function, 1 package, 4 views, 4 triggers)', Length(vExtract.Objects) = FIXTURE_OBJECTS,
    IntToStr(Length(vExtract.Objects)));
  Check('F2b P_SKIP is present and marked, not dropped', FindObject(vExtract, 'P_SKIP', vObj) and (vObj.SkipReason <> ''), vObj.SkipReason);
  Check('F2c P_ITEMS parameters: NOT NULL, TYPE OF domain with =, TYPE OF COLUMN with DEFAULT, outputs',
    FindObject(vExtract, 'P_ITEMS', vObj) and (Length(vObj.Params) = 6)
    and (vObj.Params[0].Declaration = 'INTEGER NOT NULL')
    and (vObj.Params[1].Declaration = 'TYPE OF "D_CODE" = ''A%''')
    and (vObj.Params[2].Declaration = 'TYPE OF COLUMN "ITEM"."NAME" DEFAULT ''%''')
    and vObj.Params[3].IsOutput and (vObj.Params[4].Declaration = '"D_CODE"'),
    (if Length(vObj.Params) = 6 then vObj.Params[0].Declaration + ' / ' + vObj.Params[1].Declaration + ' / ' + vObj.Params[2].Declaration + ' / ' + vObj.Params[4].Declaration else IntToStr(Length(vObj.Params))));
  Check('F2d trigger facts: relation, type, position, inactive', FindObject(vExtract, 'ITEM_OFF', vObj) and (vObj.Relation = 'ITEM') and vObj.Inactive
    and (vObj.Position = POS_3) and vObj.Source.StartsWith('AS'), vObj.Relation + ' ' + IntToStr(vObj.TriggerType));
  Check('F2e database trigger has no relation', FindObject(vExtract, 'DB_CONNECT', vObj) and (vObj.Relation = '') and (vObj.TriggerType = TT_ON_CONNECT));
  Check('F2f view on view knows its dependency', FindObject(vExtract, 'AA_TOP', vObj) and (string.Join(',', vObj.DependsOn) = 'V_ITEM_A')
    and (string.Join(',', vObj.ViewColumns) = 'ID'), string.Join(',', vObj.DependsOn));
  Check('F2g function: return, deterministic', FindObject(vExtract, 'F_DOUBLE', vObj) and (vObj.Returns = 'NUMERIC(15,2)') and vObj.Deterministic, vObj.Returns);
  Check('F2h package: header + body, members are not separate objects', FindObject(vExtract, 'PK_UTIL', vObj) and vObj.BodySource.Contains('NEXT VALUE FOR G_ITEM')
    and not FindObject(vExtract, 'NEXT_ID', vObj));
  vGrants := GrantList(vExtract);
  Check('F2i grants: role, WITH GRANT OPTION, package grantee, PUBLIC, column, membership',
    vGrants.Contains('GRANT SELECT ON "ITEM" TO ROLE "R_READ";') and vGrants.Contains('GRANT INSERT ON "ITEM" TO ROLE "R_WRITE" WITH GRANT OPTION;')
    and vGrants.Contains('GRANT UPDATE ("STAMP") ON "ITEM" TO PACKAGE "PK_UTIL";') and vGrants.Contains('GRANT EXECUTE ON PROCEDURE "P_ITEMS" TO PUBLIC;')
    and vGrants.Contains('GRANT USAGE ON SEQUENCE "G_ITEM" TO ROLE "R_WRITE";') and vGrants.Contains('GRANT "R_READ" TO USER "RG_TESTER";')
    and vGrants.Contains('GRANT USAGE ON EXCEPTION "E_NEGATIVE" TO ROLE "R_WRITE";'), vGrants);
  Check('F2j implicit owner rights are not grants', not vGrants.Contains('TO USER "SYSDBA"'), vGrants);
  Check('F2k roles and 13 comments', (string.Join(',', vExtract.Roles) = 'R_READ,R_WRITE') and (Length(vExtract.Comments) = 13),
    string.Join(',', vExtract.Roles) + ' comments=' + IntToStr(Length(vExtract.Comments)));
  Check('F2l extraction is deterministic', ScriptText(ProceduralStatements(vExtract) + GrantStatements(vExtract) + CommentStatements(vExtract))
    = ScriptText(ProceduralStatements(vAgain) + GrantStatements(vAgain) + CommentStatements(vAgain)));
  Check('F2m shell: domains, sequence, tables with PK, GTT kind',
    (IndexOfText(vShell, 'CREATE DOMAIN "D_CODE"') >= 0) and (IndexOfText(vShell, 'CREATE SEQUENCE "G_ITEM"') >= 0)
    and (IndexOfText(vShell, 'CONSTRAINT "PK_ITEM" PRIMARY KEY ("ID")') >= 0) and (IndexOfText(vShell, 'ON COMMIT DELETE ROWS') >= 0), string.Join(' | ', vShell));
end;

procedure TestRebuild(const pSourceFile: string);
var
  vStamp: string;
  vResult: TRgRebuildResult;
  vDiff: TRgDifference;
  vAllSkip: Boolean;
begin
  vStamp := SourceState(pSourceFile);
  vResult := RebuildAndCompare(ScratchConn(pSourceFile), ScratchConn(TPath.Combine(GDir, 'rebuilt.fdb')), []);
  Check('F3 rebuild: every statement ran', (Length(vResult.Failures) = 0) and (vResult.Applied > 50), string.Join(' | ', vResult.Failures) + ' applied=' + IntToStr(vResult.Applied));
  Check('F3b rebuild: 0 differences between source and rebuilt (non-vacuous: 17 objects compared)',
    (Length(vResult.Differences) = 0) and (Length(vResult.Rebuilt.Objects) = FIXTURE_OBJECTS), DiffLines(vResult.Differences));
  vResult := RebuildAndCompare(ScratchConn(pSourceFile), ScratchConn(TPath.Combine(GDir, 'skipped.fdb')), ['P_SKIP']);
  Check('F4 positive control: the skipped P_SKIP is a MISS by name', DiffLines(vResult.Differences).Contains('MISS PROCEDURE P_SKIP'), DiffLines(vResult.Differences));
  vAllSkip := Length(vResult.Differences) > 0;
  for vDiff in vResult.Differences do
    vAllSkip := vAllSkip and DifferenceText(vDiff).Contains('P_SKIP') and (vDiff.Kind = rdkMiss);
  Check('F4b every difference of the skip run is a MISS about P_SKIP (grant, comment too)', vAllSkip and DiffLines(vResult.Differences).Contains('MISS COMMENT ON PROCEDURE "P_SKIP"'),
    DiffLines(vResult.Differences));
  Check('F5 an existing target is refused', Raises(procedure begin RebuildAndCompare(ScratchConn(pSourceFile), ScratchConn(TPath.Combine(GDir, 'rebuilt.fdb')), []) end, 'exists'));
  Check('F5b the source as target is refused', Raises(procedure begin RebuildAndCompare(ScratchConn(pSourceFile), ScratchConn(pSourceFile), []) end, ''));
  Check('F5c a server target is refused', Raises(procedure begin RebuildAndCompare(ScratchConn(pSourceFile), ScratchConn('localhost:' + TPath.Combine(GDir, 'srv.fdb')), []) end, 'local'));
  Check('F5d OpenMode in the target is refused', Raises(procedure begin RebuildAndCompare(ScratchConn(pSourceFile), ScratchConn(TPath.Combine(GDir, 'om.fdb')) + ';OpenMode=Create', []) end, 'OpenMode'));
  Check('F5e a relative target is refused', Raises(procedure begin RebuildAndCompare(ScratchConn(pSourceFile), ScratchConn('rel.fdb'), []) end, 'local'));
  Check('F5f CreateDatabase in the source is refused', Raises(procedure begin RebuildAndCompare(ScratchConn(pSourceFile) + ';CreateDatabase=Yes', ScratchConn(TPath.Combine(GDir, 'cd.fdb')), []) end, 'CreateDatabase')
    and not TFile.Exists(TPath.Combine(GDir, 'cd.fdb')));
  Check('F6 the source is unchanged (size, every catalog fact, row counts) after two rebuilds and the refusals', (SourceState(pSourceFile) = vStamp) and vStamp.Contains('PROCEDURE P_ITEMS#source#'));
end;

procedure TestLive;
var
  vEmbed, vSourceFile, vSql: string;
  vConn: TFDConnection;
begin
  vEmbed := GetEnvironmentVariable('DL_TEST_FB_EMBED');
  if (vEmbed = '') or not TFile.Exists(TPath.Combine(vEmbed, 'fbclient.dll')) then
  begin
    Writeln('SKIP F no private embedded Firebird (DL_TEST_FB_EMBED)');
    Exit;
  end;
  Check('F0 the private engine allows no remote provider', TFile.ReadAllText(TPath.Combine(vEmbed, 'firebird.conf')).Contains('Providers = Engine13'));
  GFbLink := TFDPhysFBDriverLink.Create(nil);
  GFbLink.VendorLib := TPath.Combine(vEmbed, 'fbclient.dll');
  vSourceFile := TPath.Combine(GDir, 'source.fdb');
  vConn := OpenConn(vSourceFile, True);
  try
    for vSql in FixtureStatements(TPath.Combine(ExtractFilePath(ParamStr(0)), 'source.sql')) do
      vConn.ExecSQL(vSql);
    vConn.Close;
  finally
    vConn.Free;
  end;
  Check('F1 fixture source database created', TFile.Exists(vSourceFile));
  TestExtract(vSourceFile);
  TestRebuild(vSourceFile);
end;

{ ---- C: lane v166 RG-C -- legacy UDF declarations and orphaned grants (found by the ORM3 rehearsal) ---- }

function UdfArg(pPosition, pMechanism, pType, pSubType, pLength, pScale, pPrecision: Integer; const pCharset: string;
  pBytes: Integer): TRgUdfArg;
begin
  Result.Position := pPosition;
  Result.Mechanism := pMechanism;
  Result.FieldType := pType;
  Result.SubType := pSubType;
  Result.Length := pLength;
  Result.Scale := pScale;
  Result.Precision := pPrecision;
  Result.Charset := pCharset;
  Result.BytesPerChar := pBytes;
end;

procedure TestRgcLegacy;
var
  VSql, VWhy: string;
  VOk: Boolean;
  VExtract, VAlt: TRgExtract;
  VUdf, VProc: TRgObject;
  VStatements: TArray<string>;
  VFacts: TArray<TRgFact>;
  VKnown: TArray<string>;
  VHasExternal: Boolean;
begin
  { catalog rows exactly as the ORM3 copy holds them (RDB$FUNCTION_ARGUMENTS, probe 2026-12-03); args out of order }
  VOk := UdfDeclaration('SUBSTR', 'ib_udf', 'IB_UDF_substr', 0, [UdfArg(2, 1, 7, 0, 2, 0, 0, '', 1),
    UdfArg(0, -1, 40, 0, 1020, 0, 0, 'UTF8', 4), UdfArg(1, 5, 40, 0, 1020, 0, 0, 'UTF8', 4), UdfArg(3, 1, 7, 0, 2, 0, 0, '', 1)], VSql, VWhy);
  Check('C1 SUBSTR: FREE_IT return, NULL argument, CSTRING length in characters + charset', VOk and (VSql =
    'DECLARE EXTERNAL FUNCTION "SUBSTR" CSTRING(255) CHARACTER SET UTF8 NULL, SMALLINT, SMALLINT RETURNS CSTRING(255) ' +
    'CHARACTER SET UTF8 FREE_IT ENTRY_POINT ''IB_UDF_substr'' MODULE_NAME ''ib_udf'''), VSql + ' / ' + VWhy);
  VOk := UdfDeclaration('SNVL', 'fbudf', 'sNvl', 3, [UdfArg(1, 2, 37, 0, 400, 0, 0, 'UTF8', 4),
    UdfArg(2, 2, 37, 0, 400, 0, 0, 'UTF8', 4), UdfArg(3, 2, 37, 0, 400, 0, 0, 'UTF8', 4)], VSql, VWhy);
  Check('C2 SNVL: BY DESCRIPTOR arguments, RETURNS PARAMETER 3', VOk and (VSql =
    'DECLARE EXTERNAL FUNCTION "SNVL" VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR, VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR, ' +
    'VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR RETURNS PARAMETER 3 ENTRY_POINT ''sNvl'' MODULE_NAME ''fbudf'''), VSql + ' / ' + VWhy);
  VOk := UdfDeclaration('DIV', 'ib_udf', 'IB_UDF_div', 0, [UdfArg(0, 0, 27, 0, 8, 0, 0, '', 1),
    UdfArg(1, 1, 8, 0, 4, 0, 0, '', 1), UdfArg(2, 1, 8, 0, 4, 0, 0, '', 1)], VSql, VWhy);
  Check('C3 DIV: BY VALUE return', VOk and (VSql =
    'DECLARE EXTERNAL FUNCTION "DIV" INTEGER, INTEGER RETURNS DOUBLE PRECISION BY VALUE ENTRY_POINT ''IB_UDF_div'' MODULE_NAME ''ib_udf'''),
    VSql + ' / ' + VWhy);
  VOk := UdfDeclaration('I64NULLIF', 'fbudf', 'iNullIf', 0, [UdfArg(0, 2, 16, 1, 8, -4, 18, '', 1),
    UdfArg(1, 2, 16, 1, 8, -4, 18, '', 1), UdfArg(2, 2, 16, 1, 8, -4, 18, '', 1)], VSql, VWhy);
  Check('C4 I64NULLIF: NUMERIC(18,4) BY DESCRIPTOR return; STRING2BLOB-style BLOB argument', VOk and (VSql =
    'DECLARE EXTERNAL FUNCTION "I64NULLIF" NUMERIC(18,4) BY DESCRIPTOR, NUMERIC(18,4) BY DESCRIPTOR RETURNS NUMERIC(18,4) BY DESCRIPTOR ' +
    'ENTRY_POINT ''iNullIf'' MODULE_NAME ''fbudf''') and UdfDeclaration('STRING2BLOB', 'fbudf', 'string2blob', 2,
    [UdfArg(1, 2, 37, 0, 1200, 0, 0, 'UTF8', 4), UdfArg(2, 3, 261, 0, 8, 0, 0, '', 1)], VWhy, VWhy) and
    VWhy.EndsWith('VARCHAR(300) CHARACTER SET UTF8 BY DESCRIPTOR, BLOB RETURNS PARAMETER 2 ENTRY_POINT ''string2blob'' MODULE_NAME ''fbudf'''), VSql + ' / ' + VWhy);
  { POSITIVE CONTROL: a type the syntax has no word for is refused with a reason, never written half }
  VOk := UdfDeclaration('ODD', 'm', 'e', 0, [UdfArg(0, 1, 9, 0, 8, 0, 0, '', 1)], VSql, VWhy);
  Check('C5 POSITIVE CONTROL: an undeclarable type (9 = QUAD) gives False, no statement and a reason', (not VOk) and (VSql = '') and
    VWhy.Contains('type 9'), VSql + ' / ' + VWhy);
  VKnown := ['FF1', 'PP_LIVE', 'RHEATBOOK', 'TTR1'];
  Check('C6 orphaned grants: grantee procedure gone -> reason; live grantee / object, user, PUBLIC -> none; object gone -> reason',
    OrphanGrantReason(5, 'SP_GET_HEATBOOK_ID', 0, 'HEATBOOK', VKnown).Contains('SP_GET_HEATBOOK_ID') and
    (OrphanGrantReason(5, 'P_LIVE', 0, 'HEATBOOK', VKnown) = '') and (OrphanGrantReason(2, 'TR1', 0, 'HEATBOOK', VKnown) = '') and
    (OrphanGrantReason(8, 'ALICE', 0, 'HEATBOOK', VKnown) = '') and (OrphanGrantReason(8, 'PUBLIC', 5, 'P_LIVE', VKnown) = '') and
    OrphanGrantReason(8, 'ALICE', 0, 'GONE_TABLE', VKnown).Contains('object'), '');
  VExtract := Default(TRgExtract);
  VUdf := Default(TRgObject);
  VUdf.Kind := rgkFunction;
  VUdf.Name := 'DIV';
  VUdf.Declaration := 'DECLARE EXTERNAL FUNCTION "DIV" INTEGER, INTEGER RETURNS DOUBLE PRECISION BY VALUE ENTRY_POINT ''IB_UDF_div'' MODULE_NAME ''ib_udf''';
  VProc := Default(TRgObject);
  VProc.Kind := rgkProcedure;
  VProc.Name := 'A_FIRST_BY_NAME';
  VProc.Source := 'BEGIN END';
  VExtract.Objects := [VProc, VUdf];
  VStatements := ProceduralStatements(VExtract);
  Check('C7 70-procedural: the UDF declaration comes first and is the only statement for it', (Length(VStatements) = 3) and
    (VStatements[0] = VUdf.Declaration) and not VStatements[1].Contains('"DIV"'), string.Join(' | ', VStatements));
  VFacts := ExtractFacts(VExtract);
  VHasExternal := False;
  for var VFact in VFacts do
    VHasExternal := VHasExternal or ((VFact.Key = 'FUNCTION DIV') and (VFact.Field = 'external') and (VFact.Value = VUdf.Declaration));
  VAlt := VExtract;
  VAlt.Objects := Copy(VExtract.Objects);
  VAlt.Objects[1].Declaration := StringReplace(VUdf.Declaration, 'IB_UDF_div', 'other_div', []);
  Check('C8 the declaration is compared as the fact external (equal = none; a changed entry point = a difference)', VHasExternal and
    (Length(CompareExtracts(VExtract, VExtract)) = 0) and (Length(CompareExtracts(VExtract, VAlt)) = 1), '');
  { ORM3 2017 copy: 216 USAGE rows on domains (object type 9) that Firebird 4 has no GRANT for; USAGE on a sequence
    (14) or an exception (7) and SELECT on a table stay grantable (positive control) }
  Check('C9 USAGE on a domain is ungrantable; USAGE on a sequence / exception and SELECT on a table are not',
    (UngrantableReason('G', 9) <> '') and (UngrantableReason('G', 14) = '') and (UngrantableReason('G', 7) = '') and
    (UngrantableReason('S', 0) = ''), UngrantableReason('G', 9));
end;

begin
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-regenproc-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(GDir);
  try
    try
      TestTriggerTypes;
      TestBasics;
      TestOrder;
      TestStatements;
      TestCompare;
      TestRgcLegacy;
      TestLive;
    except
      on E: Exception do
        Check('X unexpected exception', False, E.ClassName + ': ' + E.Message);
    end;
  finally
    FreeAndNil(GFbLink);
    try
      TDirectory.Delete(GDir, True);
    except
      Writeln('note: scratch folder kept: ', GDir);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
