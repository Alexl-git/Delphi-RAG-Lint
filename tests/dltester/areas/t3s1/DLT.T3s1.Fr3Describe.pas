unit DLT.T3s1.Fr3Describe;

/// <summary>Twin of run_v162_FR3_DESCRIBE.ps1 (FR3-CLI 1.62): `repo describe`, the frozen reader contract of FR3-SDK / FR3-FDGP. R fixtures restore and back up byte-equal; G 18 goldens (6 cases x schema 4 / 6 / 7: exact text with `repo` blanked, ONE LF-terminated line without CR); C positive controls (overlay, caption source, unbound offer, schema 4); E errors (exit codes, stderr, --json error object, text mode); B3 a schema-7 text backup restores to the current schema (9 since 1.67 TT-1); B1 CRLF inside a stored PROPERTIES value is emitted as LF.</summary>
/// <remarks>Same 39 checks as the runner (R x3, G x18, C x7, E x6, B3 x3, B1 x2 -> 39 tests). Fixtures are read in place from tests\fixtures\fr3 (all ASCII, so the spawned engine's UTF-8 stdout decode equals the runner's Latin1 read). The engine is SPAWNED, stdout and stderr apart. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_FR3_DESCRIBE.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1Fr3DescribeTest = class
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
    procedure T1Fr3DescribeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

const
  Schemas: array[0..2] of Integer = (4, 6, 7);
  CaseNames: array[0..5] of string = ('plain', 'overlay', 'overlay-other', 'nooverlay', 'kinds-all', 'kinds-table');

var
  Ids: TArray<string>;

/// <summary>The DL_FIELDS_INFO / DL_GRID_COLUMNS sections of a text backup (header, meta and trailers left out).</summary>
function DataSections(const pFile: string): string;
begin
  var O: TStringList:= TStringList.Create;
  try
    var Keep: Boolean:= False;
    for var L: string in TFile.ReadAllLines(pFile, TEncoding.ANSI) do
    begin
      var M: TMatch:= TRegEx.Match(L, '^\[(\S+)');
      if M.Success then
        Keep:= SameText(M.Groups[1].Value, 'DL_FIELDS_INFO') or SameText(M.Groups[1].Value, 'DL_GRID_COLUMNS');
      if Keep then
        O.Add(L);
      if L.StartsWith('#end ') then
        Keep:= False;
    end;
    O.LineBreak:= #10;
    Result:= O.Text.TrimRight([#10]);
  finally
    O.Free;
  end;
end;

/// <summary>The runner's Blank: the repo path inside a describe JSON replaced by a marker.</summary>
function Blank(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '"repo":"(?:[^"\\]|\\.)*"', '"repo":"<REPO>"');
end;

/// <summary>A field of a described table by name (case-insensitive, as PowerShell -eq); nil when absent.</summary>
function Fld(pDoc: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  var A: TJSONValue:= (if pDoc = nil then nil else pDoc.FindValue('fields'));
  if A is TJSONArray then
    for var V: TJSONValue in TJSONArray(A) do
      if SameText(C4Str(V, 'field'), pName) then
        Exit(V);
end;

/// <summary>Whether a path is absent or JSON null (PowerShell $null -eq x).</summary>
function IsNull(pJ: TJSONValue; const pPath: string): Boolean;
begin
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pPath));
  Result:= (V = nil) or (V is TJSONNull);
end;

/// <summary>Element count of the fields array.</summary>
function FieldCount(pDoc: TJSONValue): Integer;
begin
  var A: TJSONValue:= (if pDoc = nil then nil else pDoc.FindValue('fields'));
  Result:= (if A is TJSONArray then TJSONArray(A).Count else -1);
end;

procedure TDLT3s1Fr3DescribeTest.SetupFixture;  // dl:ok cyclomatic-complexity@ad9e -- REVIEWED 2026-12-05 DTEST3: one fixture setup mirrors the runner linear Check list 1:1; splitting it would hide the runner correspondence
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1fr3desc');
  var Docs: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    var Fix: string:= TDLPaths.Repo('tests\fixtures\fr3');
    var Repos: array[4..7] of string;
    // Doc: the parsed `repo describe --json` of a schema repository (owned by Docs).
    var Doc: TFunc<Integer, TArray<string>, TJSONValue>:=
      function(pV: Integer; pArgs: TArray<string>): TJSONValue
      begin
        var A: TArray<string>:= ['repo', 'describe', '--repo', Repos[pV]];
        A:= A + pArgs + ['--json'];
        var R: TDLProcResult:= TT3.Go(Fx, A);
        Result:= TJSONObject.ParseJSONValue(R.StdOut);
        if Result <> nil then
          Docs.Add(Result);
      end;

    for var V: Integer in Schemas do
    begin
      Repos[V]:= Fx.P('fr3-s' + IntToStr(V) + '.dlrepo');
      var X: TDLProcResult:= TT3.Go(Fx, ['repo', 'restore', '--in', Fix + '\fr3-s' + IntToStr(V) + '.txt', '--repo', Repos[V], '--format', 'text']);
      var B: string:= Fx.P('back-s' + IntToStr(V) + '.txt');
      var Y: TDLProcResult:= TT3.Go(Fx, ['repo', 'backup', '--repo', Repos[V], '--output', B]);
      var Same: Boolean:= TFile.Exists(B);
      if Same then
        Same:= (if V = 7 then DataSections(B) = DataSections(Fix + '\fr3-s7.txt')  // dl:ok magic-literal@2211 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
          else TFile.ReadAllText(B, TEncoding.ANSI) = TFile.ReadAllText(Fix + '\fr3-s' + IntToStr(V) + '.txt', TEncoding.ANSI));
      FRec.Add('R' + IntToStr(V) + ' fixture schema ' + IntToStr(V) + ' restores and backs up byte-equal', (X.ExitCode = 0) and (Y.ExitCode = 0) and Same,
        'restore=' + IntToStr(X.ExitCode) + ' ' + X.StdErr + ' backup=' + IntToStr(Y.ExitCode));
    end;

    var Args: array[0..5] of TArray<string>;
    Args[0]:= ['--table', 'FOLDERS'];
    Args[1]:= ['--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridFolders'];
    Args[2]:= ['--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridOther'];
    Args[3]:= ['--table', 'FOLDERS', '--form', 'NoForm', '--view', 'noView'];
    Args[4]:= ['--table', 'FOLDERS', '--kinds', 'data,calc,lookup,internal-calc,aggregate,unbound'];
    Args[5]:= ['--table', 'KINDS'];
    for var V: Integer in Schemas do
      for var I: Integer:= 0 to High(CaseNames) do
      begin
        var GA: TArray<string>:= ['repo', 'describe', '--repo', Repos[V]];
        GA:= GA + Args[I] + ['--json'];
        var R: TDLProcResult:= TT3.Go(Fx, GA);
        var Gold: string:= TFile.ReadAllText(Fix + '\expected\s' + IntToStr(V) + '-' + CaseNames[I] + '.json', TEncoding.ANSI).TrimRight([#13, #10]);
        var Act: string:= Blank(R.StdOut);
        var OneLine: Boolean:= R.StdOut.EndsWith(#10) and not R.StdOut.Contains(#13) and (R.StdOut.TrimRight([#10]).IndexOf(#10) < 0);
        FRec.Add('G s' + IntToStr(V) + '-' + CaseNames[I], (R.ExitCode = 0) and OneLine and (Act.TrimRight([#10]) = Gold),
          'exit=' + IntToStr(R.ExitCode) + ' err=' + R.StdErr + ' out=' + Copy(R.StdOut, 1, 300));  // dl:ok large-magic-number@8a82, magic-literal@8a82 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      end;

    var Plain: TJSONValue:= Doc(7, Args[0]);  // dl:ok magic-literal@2257 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Ov: TJSONValue:= Doc(7, Args[1]);  // dl:ok magic-literal@fc8e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Q0: TJSONValue:= Fld(Plain, 'QTY');
    var Q1: TJSONValue:= Fld(Ov, 'QTY');
    FRec.Add('C1 overlay changes CAPTION / WIDTH of QTY', (Q0 <> nil) and (Q1 <> nil) and not SameText(C4Str(Q0, 'attrs.CAPTION'), C4Str(Q1, 'attrs.CAPTION')) and  // dl:ok boolean-expression-complexity@8dce -- REVIEWED 2026-12-05 DTEST3: one recorded check mirrors the runner single Check expression 1:1
      SameText(C4Str(Q1, 'source.CAPTION'), 'grid') and (C4Str(Q1, 'attrs.WIDTH') = '75') and (C4Str(Q0, 'attrs.WIDTH') = '63'));
    FRec.Add('C2 overlay adds COLUMN_NAME / COLUMN_INDEX only to QTY', (Q1 <> nil) and SameText(C4Str(Q1, 'attrs.COLUMN_NAME'), 'colQty') and IsNull(Q0, 'attrs.COLUMN_NAME') and
      IsNull(Fld(Ov, 'NAME'), 'attrs.COLUMN_NAME'));
    var C1: TJSONValue:= Fld(Plain, 'CREATED');
    FRec.Add('C3 positive control: CREATED has no ALIGNMENT / EVENTS / PROPERTIES_CLASS, QTY has all three', (C1 <> nil) and IsNull(C1, 'attrs.ALIGNMENT') and IsNull(C1, 'attrs.EVENTS') and  // dl:ok boolean-expression-complexity@fe57 -- REVIEWED 2026-12-05 DTEST3: one recorded check mirrors the runner single Check expression 1:1
      IsNull(C1, 'attrs.PROPERTIES_CLASS') and (C4Str(Q0, 'attrs.ALIGNMENT') = '1') and SameText(C4Str(Q0, 'attrs.EVENTS'), 'OnCustomDrawCell') and (C4Str(Q0, 'attrs.PROPERTIES_CLASS') <> ''));
    var Fid: TJSONValue:= Fld(Plain, 'FOLDER_ID');
    FRec.Add('C4 OQ3: caption "Folder_Id" equals the field name case-insensitively -> source default', (Fid <> nil) and (C4Str(Fid, 'attrs.CAPTION') = 'Folder_Id') and
      SameText(C4Str(Fid, 'source.CAPTION'), 'default') and SameText(C4Str(Fld(Plain, 'KIND_NAME'), 'source.CAPTION'), 'field'));
    var Bd: TJSONValue:= Fld(Plain, 'BADGE');
    FRec.Add('C5 unbound field: offer unchecked, UNBOUND_KIND graphic', (Bd <> nil) and SameText(C4Str(Bd, 'offer'), 'unchecked') and SameText(C4Str(Bd, 'attrs.UNBOUND_KIND'), 'graphic') and
      SameText(C4Str(Q0, 'offer'), 'checked'));
    var P4: TJSONValue:= Doc(4, Args[0]);  // dl:ok magic-literal@36de -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('C6 schema 4: no BADGE (no UNBOUND_KIND column), schema number 4', (P4 <> nil) and (C4Int(P4, 'schema') = 4) and (Fld(P4, 'BADGE') = nil) and (FieldCount(P4) = FieldCount(Plain) - 1));  // dl:ok magic-literal@c28c -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Cs: TJSONValue:= Doc(7, ['--table', 'folders']);  // dl:ok magic-literal@be99 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('C7 table matched case-insensitively, printed as stored', (Cs <> nil) and (C4Str(Cs, 'table') = 'FOLDERS') and (FieldCount(Cs) = FieldCount(Plain)));

    var E1: TDLProcResult:= TT3.Go(Fx, ['repo', 'describe', '--repo', Repos[7], '--table', 'FOLDRS', '--json']);
    FRec.Add('E1 unknown table: exit 2, nearest names, stderr line, --json error object', (E1.ExitCode = 2) and C4Rx(E1.StdErr, '^drag-lint repo describe: unknown table "FOLDRS"; nearest: .*FOLDERS') and
      C4Rx(E1.StdOut, '^\{"verb":"describe","error":"(?:[^"\\]|\\.)+","exit":2\}\n$'), E1.StdErr + ' | ' + E1.StdOut);
    var E2: TDLProcResult:= TT3.Go(Fx, ['repo', 'describe', '--repo', Repos[7]]);
    FRec.Add('E2 no --table: exit 2', (E2.ExitCode = 2) and C4Rx(E2.StdErr, 'drag-lint repo describe: '), E2.StdErr);
    var E3: TDLProcResult:= TT3.Go(Fx, ['repo', 'describe', '--repo', Repos[7], '--table', 'FOLDERS', '--form', 'FoldersForm']);
    FRec.Add('E3 --form without --view: exit 2', E3.ExitCode = 2);
    var E4: TDLProcResult:= TT3.Go(Fx, ['repo', 'describe', '--repo', Repos[7], '--table', 'FOLDERS', '--kinds', 'data,bogus']);
    FRec.Add('E4 unknown --kinds word: exit 2', (E4.ExitCode = 2) and C4Rx(E4.StdErr, 'bogus'));
    var E5: TDLProcResult:= TT3.Go(Fx, ['repo', 'describe', '--repo', Fx.P('missing.dlrepo'), '--table', 'FOLDERS', '--json']);
    FRec.Add('E5 missing repository: exit 1, error object', (E5.ExitCode = 1) and C4Rx(E5.StdOut, '^\{"verb":"describe","error":".+","exit":1\}\n$'), IntToStr(E5.ExitCode) + ' ' + E5.StdOut);
    var T: TDLProcResult:= TT3.Go(Fx, ['repo', 'describe', '--repo', Repos[7], '--table', 'FOLDERS', '--form', 'NoForm', '--view', 'noView']);
    var Tl: TArray<string>:= T.StdOut.Split([#10]);
    var HasField, HasRemark: Boolean;
    HasField:= False;
    HasRemark:= False;
    for var L: string in Tl do
    begin
      if C4Rx(L, '^FIELD QTY kind=data type=Integer size=0 caption="Qty" width=63 offer=checked$') then
        HasField:= True;
      if C4Rx(L, '^REMARK no grid rows for form NoForm view noView on table FOLDERS') then
        HasRemark:= True;
    end;
    FRec.Add('E6 text mode: TABLE line, FIELD lines, REMARK line', (T.ExitCode = 0) and (Length(Tl) > 0) and C4Rx(Tl[0], '^TABLE FOLDERS schema 12 repo ') and HasField and HasRemark, T.StdOut);

    var P7: TJSONValue:= Doc(7, Args[0]);  // dl:ok magic-literal@8f12 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B3a schema-7 backup restores to schema 12 (describe says 12)', (P7 <> nil) and (C4Int(P7, 'schema') = 12), 'schema=' + (if P7 = nil then '?' else IntToStr(C4Int(P7, 'schema'))));  // dl:ok magic-literal@a3ae -- REVIEWED 2026-12-15 TT-DFM-EVENTS: expected repository schema number, copied from the runner check
    var Info: TDLProcResult:= TT3.Go(Fx, ['repo', 'info', '--repo', Repos[7]]);
    FRec.Add('B3b info reports schema 12 and the 7 -> 12 data is intact (11 field rows, 8 described FOLDERS fields)', C4Rx(Info.StdOut, '(?m)^schema_version: 12') and
      C4Rx(Info.StdOut, '(?m)^DL_FIELDS_INFO: 11 rows') and (FieldCount(P7) = 8), Info.StdOut + ' fields=' + IntToStr(FieldCount(P7)));  // dl:ok magic-literal@c10b -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var P6: TJSONValue:= Doc(6, Args[0]);  // dl:ok magic-literal@fa02 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B3c control: the schema-6 fixture is not migrated by a restore', (P6 <> nil) and (C4Int(P6, 'schema') = 6));  // dl:ok magic-literal@544d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check

    // FR-BUGS B1: CRLF inside a stored PROPERTIES value is emitted as LF
    var CrlfTxt: string:= Fx.P('fr3-s7-crlf.txt');
    var Raw: string:= TFile.ReadAllText(Fix + '\fr3-s7.txt', TEncoding.ANSI);
    TFile.WriteAllText(CrlfTxt, Raw.Replace(' |MinValue=0'#13#10, ' |MinValue=0\r'#13#10), TEncoding.ANSI);
    var CrlfRepo: string:= Fx.P('crlf.dlrepo');
    var Rc: TDLProcResult:= TT3.Go(Fx, ['repo', 'restore', '--in', CrlfTxt, '--repo', CrlfRepo, '--format', 'text']);
    var Bk: string:= Fx.P('crlf-back.txt');
    TT3.Go(Fx, ['repo', 'backup', '--repo', CrlfRepo, '--output', Bk]);
    FRec.Add('B1a control: the repository really holds CR in PROPERTIES (the backup escapes it as \r)', (Rc.ExitCode = 0) and TFile.Exists(Bk) and
      TFile.ReadAllText(Bk, TEncoding.ANSI).Contains('MinValue=0\r'), IntToStr(Rc.ExitCode) + ' ' + Rc.StdErr);
    var Jr: TDLProcResult:= TT3.Go(Fx, ['repo', 'describe', '--repo', CrlfRepo, '--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridFolders', '--json']);
    FRec.Add('B1b describe --json emits LF, never CR, inside PROPERTIES', (Jr.ExitCode = 0) and Jr.StdOut.Contains('MinValue=0\nMaxValue=999') and
      not Jr.StdOut.Replace('\\', '/').Contains('\r'),  // the path of the repository may hold a folder that starts with r
      Copy(Jr.StdOut, 1, 200));  // dl:ok large-magic-number@a04c, magic-literal@a04c -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Docs.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s1Fr3DescribeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1Fr3DescribeTest.T1Fr3DescribeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  Ids:= nil;
  for var V: Integer in Schemas do
    Ids:= Ids + ['R' + IntToStr(V) + ' fixture schema ' + IntToStr(V) + ' restores and backs up byte-equal'];
  for var V: Integer in Schemas do
    for var N: string in CaseNames do
      Ids:= Ids + ['G s' + IntToStr(V) + '-' + N];
  Ids:= Ids + ['C1 overlay changes CAPTION / WIDTH of QTY', 'C2 overlay adds COLUMN_NAME / COLUMN_INDEX only to QTY',
    'C3 positive control: CREATED has no ALIGNMENT / EVENTS / PROPERTIES_CLASS, QTY has all three',
    'C4 OQ3: caption "Folder_Id" equals the field name case-insensitively -> source default', 'C5 unbound field: offer unchecked, UNBOUND_KIND graphic',
    'C6 schema 4: no BADGE (no UNBOUND_KIND column), schema number 4', 'C7 table matched case-insensitively, printed as stored',
    'E1 unknown table: exit 2, nearest names, stderr line, --json error object', 'E2 no --table: exit 2', 'E3 --form without --view: exit 2',
    'E4 unknown --kinds word: exit 2', 'E5 missing repository: exit 1, error object', 'E6 text mode: TABLE line, FIELD lines, REMARK line',
    'B3a schema-7 backup restores to schema 12 (describe says 12)', 'B3b info reports schema 12 and the 7 -> 12 data is intact (11 field rows, 8 described FOLDERS fields)',
    'B3c control: the schema-6 fixture is not migrated by a restore', 'B1a control: the repository really holds CR in PROPERTIES (the backup escapes it as \r)',
    'B1b describe --json emits LF, never CR, inside PROPERTIES'];
  TC4Registry.Add('T1Fr3DescribeCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s1Fr3DescribeTest);

end.
