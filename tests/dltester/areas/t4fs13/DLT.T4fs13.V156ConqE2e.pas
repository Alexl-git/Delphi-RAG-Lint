unit DLT.T4fs13.V156ConqE2e;

/// <summary>Twin of run_v156_CONQ_e2e.ps1 (drag-lint 1.56 lanes CON-I + CON-Q end to end): `index --project` (the repository copy pass) fills the concept tables of a scratch DB from a real fixture and `query --concept` answers from them. E-A caption tiers, E-B field links (persistent fields, grid columns, edit controls, forms, code and by-name-only links), E-C place on every hit (text and JSON, places[], --place, a library DB), E-D the life of the copy (fresh, stale, re-index, no repository, directory-scan and pre-1.56 notes).</summary>
/// <remarks>Twin of run_v156_CONQ_e2e.ps1; 46 checks as the runner (1:1; the four runner labels that carry the interpolated "$how" are registered with "(*)" in its place: the twin prints seeded or emitted in the detail). Fixture tests\fixtures\v156\CONCEPT\app copied twice into the scratch folder; the sqlite edits of the runner (DlSqlite.ps1) are DLT.T4fs8.Common TS8Sql over the engine's sqlite3.dll. No real DB. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_CONQ_e2e.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13V156ConqE2eTest = class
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
    procedure T1S13ConqCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common;

const
  IdSet1 = 'setup: repo restore builds the repository file';
  IdSet2 = 'setup: index --project exits 0 and prints "repository: copied 6 fields"';
  IdSet3 = 'setup: the project with no repository indexes and says "repository: not configured"';
  IdA1 = 'E-A1 "customer name" (the repository caption): rank 1 = repo-field CUSTOMERS.NAME, place repository, tier 2, matched caption';
  IdA1b = 'E-A1 the method CustomerNameChanged follows it: place project, tier 3';
  IdA1c = 'E-A1 the field carries the repository facts (caption, type string(40), visible)';
  IdA2 = 'E-A2 "client name" (a DisplayLabel of uMain.dfm): CUSTOMERS.NAME, tier 2, matched display-label; field.caption stays the repository caption';
  IdA3 = 'E-A3 "cust name" (grid caption "Cust. &name", the & dropped at index time): tier 2, matched grid-caption';
  IdA4 = 'E-A4 "supplier old grid" (TDBGrid Title.Caption): SUPPLIERS.NAME, tier 2, matched grid-caption';
  IdA5 = 'E-A5 "legal name buyer" (words of the description only): tier 3, matched description, allTerms';
  IdA6 = 'E-A6 "buyers shop" (the table description): repo-table CUSTOMERS, place repository, tier 3, no links key';
  IdA7 = 'E-A7 "credit_limit" (a FIELD_NAME): tier 1, matched name';
  IdA8 = 'E-A8 "name": tier 1 = the symbol Name (project), then both fields named NAME (repository)';
  IdA9 = 'E-A9 control: "supplier name" ranks SUPPLIERS.NAME first in tier 2; CUSTOMERS.NAME is not a caption-tier hit';
  IdA10 = 'E-A10 control: a placeholder text of the repository ("Summary here") is no hit';
  IdA11 = 'E-A11 tiers never go down in five queries';
  IdB1 = 'E-B1 CUSTOMERS.NAME: 1 persistent field = frmMain.qryCustomersNAME of qryCustomers, via sql, caption "Client name", at its DFM line';
  IdB1b = 'E-B1 2 grid columns (colName, colName2), 1 edit control (edtName), 1 form (TfrmMain)';
  IdB2 = 'E-B2 SUPPLIERS.NAME: persistent fields via origin (frmJoin) and table-name (frmMain); 2 forms';
  IdB2b = 'E-B2 its grid columns: colOther through the repository grid row, the TDBGrid column through TableName; no edit control';
  IdB2c = 'E-B2 control: no link of one field stands under the other';
  IdB4 = 'E-B4 --links 0: the counts stay, no rows';
  IdC1 = 'E-C1 JSON: every hit of five queries has place and tier 1..4';
  IdC2 = 'E-C2 text: every hit line ends with " place=<p>"; the lines are as many as the header says';
  IdC2b = 'E-C2 text: both places are there';
  IdC3 = 'E-C3 places[]: project ok, repository copied with the path of the file index --project read, library not-configured';
  IdC4 = 'E-C4 --place project: no repository hit, the method still there';
  IdC4b = 'E-C4 --place repository: only repository hits, CUSTOMERS.NAME first';
  IdC5 = 'E-C5 with a library DB: the same method is a hit of place library, after the project one';
  IdD1 = 'E-D1 right after index --project the copy is NOT stale (size and mtime as the index stored them)';
  IdD2 = 'E-D2 no repository: exit 0, stderr "repository: not configured", no repository hit';
  IdD2b = 'E-D2 the DisplayLabel still finds the field as a dfm-caption hit: place project, tier 2, its DFM file, its link';
  IdB3s = 'E-B3 setup: call_literal_args has the FieldByName rows (*)';
  IdB3i = 'E-B3 setup: the re-index derives the links again and leaves the repository copy alone';
  IdB3c = 'E-B3 code (*): qryCustomers.FieldByName(NAME) is under CUSTOMERS.NAME, in TfrmMain.CustomerNameChanged of uMain.pas';
  IdB3f = 'E-B3 code (*): tblSuppliers.FindField(NAME) is under SUPPLIERS.NAME and not under CUSTOMERS.NAME';
  IdB3n = 'E-B3 by name only (*): pDs.FieldByName(NAME) of uTools.CopyName stands under BOTH NAME fields, candidateTables 2, in neither code list';
  IdB3t = 'E-B3 text: the counts line and the code / by name only rows';
  IdD3 = 'E-D3 changed repository file: ONE stderr note "repository: copy from <when> is stale (<path> changed since); refresh: drag-lint index --project <dproj> --db <db>"';
  IdD3b = 'E-D3 the stale copy still answers with the OLD caption';
  IdD4 = 'E-D4 control: before the re-index the NEW caption "buyer name" is not a caption-tier hit';
  IdD5 = 'E-D5 after index --project: copied again, "buyer name" finds CUSTOMERS.NAME in tier 2 by caption, no stale note';
  IdD5b = 'E-D5 and "customer name" is no caption-tier hit any more (the old caption is gone from the copy)';
  IdD6 = 'E-D6 directory-scan index: note "repository: not copied (this index was made by a directory scan ...)", state not-copied-yet, symbol hits answer';
  IdD6b = 'E-D6 it neither says "made before 1.56" nor tells the user to run index --project INTO the directory-scan DB';
  IdD7 = 'E-D7 control: a PROJECT index with no repo_copy row keeps the 1.56 note and its index --project --db advice';
  Absent = -999999;
  MinHits = 20;
  MinLines = 5;
  Tier2 = 2;
  Tier3 = 3;
  MaxTier = 4;
  SleepMs = 1200;

type
  /// One `query --concept` run, as the runner's Run-Concept returns it.
  TCr = record
    Rc: Integer;
    Lines: TArray<string>;
    Err: string;
    Json: TJSONValue;
    Hits: TArray<TJSONValue>;
  end;

var
  GKeep: TObjectList<TJSONValue>;
  GEng: string;
  GWork: string;

{ A member by dotted path; nil when any step is absent or not an object. }
function PathVal(pV: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= pV;
  for var K: string in pPath.Split(['.']) do
  begin
    if not (Result is TJSONObject) then  // dl:ok is-not-operator@916f -- REVIEWED 2026-12-09 DTEST4F: negated type test mirrors the runner; behaviour identical
      Exit(nil);
    Result:= TJSONObject(Result).GetValue(K);
  end;
end;

function S(pV: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= PathVal(pV, pPath);
  Result:= (if (V = nil) or (V is TJSONNull) then '' else V.Value);
end;

function NF(pV: TJSONValue; const pPath: string): Double;
begin
  var V: TJSONValue:= PathVal(pV, pPath);
  Result:= (if (V = nil) or (V is TJSONNull) then Absent else StrToFloatDef(V.Value, Absent, TFormatSettings.Invariant));
end;

function N(pV: TJSONValue; const pPath: string): Integer;
begin
  Result:= Round(NF(pV, pPath));
end;

function IsTrue(pV: TJSONValue; const pPath: string): Boolean;
begin
  var V: TJSONValue:= PathVal(pV, pPath);
  Result:= (V is TJSONBool) and TJSONBool(V).AsBoolean;
end;

function IsFalse(pV: TJSONValue; const pPath: string): Boolean;
begin
  var V: TJSONValue:= PathVal(pV, pPath);
  Result:= (V is TJSONBool) and not TJSONBool(V).AsBoolean;
end;

function Arr(pV: TJSONValue; const pPath: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= PathVal(pV, pPath);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E];
end;

{ The runner's `@($x.key) -contains 'v'`. }
function HasStr(pV: TJSONValue; const pPath, pWant: string): Boolean;
begin
  Result:= False;
  for var E: TJSONValue in Arr(pV, pPath) do
    if E.Value = pWant then
      Exit(True);
end;

function Like(const pText, pNeedle: string): Boolean;
begin
  Result:= pText.ToLower.Contains(pNeedle.ToLower);
end;

function EndsLike(const pText, pTail: string): Boolean;
begin
  Result:= pText.ToLower.EndsWith(pTail.ToLower);
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roMultiLine, roIgnoreCase]);
end;

function RunEng(const pArgs: TArray<string>; out pOut: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run(GEng, pArgs, GWork);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

function RunConcept(const pDb, pWords: string; const pMore: TArray<string>; pText: Boolean = False): TCr;  // dl:ok boolean-flag-parameter@2c6c -- REVIEWED 2026-12-09 DTEST4F: helper flag mirrors the runner's -Text switch
begin
  var Args: TArray<string>:= ['query', '--concept', pWords, '--db', TT4fDb.Guard(pDb)] + pMore;
  if not pText then
    Args:= Args + ['--json'];
  var R: TDLProcResult:= TDLProcess.Run(GEng, Args, GWork);
  Result.Rc:= R.ExitCode;
  Result.Err:= R.StdErr;
  Result.Lines:= (if R.StdOut = '' then nil else R.StdOut.Replace(#13#10, #10).TrimRight([#10]).Split([#10]));
  Result.Json:= nil;
  Result.Hits:= nil;
  if not pText then
  begin
    Result.Json:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
    if Result.Json <> nil then
      GKeep.Add(Result.Json);
    Result.Hits:= Arr(Result.Json, 'hits');
  end;
end;

function HitOf(const pR: TCr; const pQName: string): TJSONValue;
begin
  Result:= nil;
  for var H: TJSONValue in pR.Hits do
    if S(H, 'qname') = pQName then
      Exit(H);
end;

function FirstHit(const pR: TCr): TJSONValue;
begin
  Result:= (if Length(pR.Hits) > 0 then pR.Hits[0] else nil);
end;

function TiersSorted(const pR: TCr): Boolean;
begin
  Result:= Length(pR.Hits) > 0;
  for var I: Integer:= 1 to High(pR.Hits) do
    if N(pR.Hits[I], 'tier') < N(pR.Hits[I - 1], 'tier') then
      Result:= False;
end;

function LineOfMarker(const pFile, pMarker: string): Integer;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pMarker) then
      Exit(I + 1);
  Result:= -1;
end;

procedure EditFile(const pFile, pOld, pNew: string);
begin
  var T: string:= TFile.ReadAllText(pFile);
  if not T.Contains(pOld) then
    raise EInvalidOpException.Create('fixture text not found in ' + pFile + ': ' + pOld);
  TFile.WriteAllText(pFile, T.Replace(pOld, pNew), TEncoding.ASCII);
end;

function LastLines(const pText: string; pCount: Integer): string;
begin
  var Ls: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  Result:= '';
  for var I: Integer:= Length(Ls) - pCount to High(Ls) do
    if I >= 0 then
      Result:= Result + Ls[I] + ' | ';
end;

function PlaceState(const pR: TCr; const pPlace: string): TJSONValue;
begin
  Result:= nil;
  for var P: TJSONValue in Arr(pR.Json, 'places') do
    if S(P, 'place') = pPlace then
      Exit(P);
end;

function SqlScalar(const pDb, pSql: string): Int64;
begin
  Result:= StrToInt64Def(TS8Sql.Scalar(pDb, pSql), 0);
end;

function CountWhere(const pRows: TArray<TJSONValue>; const pKey, pValue: string): Integer;
begin
  Result:= 0;
  for var X: TJSONValue in pRows do
    if S(X, pKey) = pValue then
      Inc(Result);
end;

procedure TDLT4fs13V156ConqE2eTest.SetupFixture;  // dl:ok method-too-long@e501, cyclomatic-complexity@ee8b, cognitive-complexity@c9fb -- REVIEWED 2026-12-09 DTEST4F: one twin method per runner section, kept 1:1 with the runner for parity
begin
  FRec:= TC4Rec.Create;
  GKeep:= TObjectList<TJSONValue>.Create(True);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-conq');
  try
    GEng:= TT3.Exe;
    GWork:= Fx.Work;
    Fx.CopyFixture('tests\fixtures\v156\CONCEPT\app', 'app');
    Fx.CopyFixture('tests\fixtures\v156\CONCEPT\app', 'norepo');
    TFile.WriteAllText(Fx.P('norepo\_D-RAG\drag-lint-project.json'), '{ }'#13#10, TEncoding.ASCII);
    var Backup: string:= Fx.P('app\repo\App.txt');
    var DlRepo: string:= Fx.P('app\repo\App.dlrepo');
    var Dproj: string:= Fx.P('app\App.dproj');
    var MainDfm: string:= Fx.P('app\uMain.dfm');
    var Out1: string;
    var Rc: Integer:= RunEng(['repo', 'restore', '--in', Backup, '--repo', DlRepo], Out1);
    FRec.Add(IdSet1, (Rc = 0) and TFile.Exists(DlRepo), '(rc ' + IntToStr(Rc) + ') ' + Out1);
    var A: string:= TT4fDb.Guard(Fx.P('app.sqlite'));
    var Nr: string:= TT4fDb.Guard(Fx.P('norepo.sqlite'));
    Rc:= RunEng(['index', '--project', Dproj, '--db', A], Out1);
    FRec.Add(IdSet2, (Rc = 0) and Rx(Out1, '^repository: copied 6 fields'), '(rc ' + IntToStr(Rc) + ') ' + LastLines(Out1, 4));  // dl:ok magic-literal@66e0 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    var OutN: string;
    var RcN: Integer:= RunEng(['index', '--project', Fx.P('norepo\App.dproj'), '--db', Nr], OutN);
    FRec.Add(IdSet3, (RcN = 0) and Rx(OutN, '^repository: not configured'), '(rc ' + IntToStr(RcN) + ')');

    // E-A caption tiers
    var R: TCr:= RunConcept(A, 'customer name', []);
    var H: TJSONValue:= FirstHit(R);
    FRec.Add(IdA1, (R.Rc = 0) and (H <> nil) and (S(H, 'qname') = 'CUSTOMERS.NAME') and (S(H, 'kind') = 'repo-field') and (S(H, 'place') = 'repository') and (N(H, 'tier') = Tier2) and  // dl:ok boolean-expression-complexity@1c9e -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
      HasStr(H, 'matched', 'caption') and (NF(H, 'score') <= 0), '(rc ' + IntToStr(R.Rc) + ', first ' + S(H, 'qname') + ' place ' + S(H, 'place') + ' tier ' + S(H, 'tier') + ')');
    var Sym: TJSONValue:= nil;
    for var X: TJSONValue in R.Hits do
      if EndsLike(S(X, 'qname'), 'CustomerNameChanged') then
      begin
        Sym:= X;
        Break;
      end;
    FRec.Add(IdA1b, (Sym <> nil) and (S(Sym, 'place') = 'project') and (N(Sym, 'tier') = Tier3) and (N(Sym, 'rank') > N(H, 'rank')), '(tier ' + S(Sym, 'tier') + ' place ' + S(Sym, 'place') + ')');
    FRec.Add(IdA1c, (H <> nil) and (S(H, 'field.caption') = 'Customer name') and (S(H, 'field.type') = 'string(40)') and IsTrue(H, 'field.visible') and SameText(S(H, 'file'), DlRepo));
    R:= RunConcept(A, 'client name', []);
    H:= FirstHit(R);
    FRec.Add(IdA2, (H <> nil) and (S(H, 'qname') = 'CUSTOMERS.NAME') and (N(H, 'tier') = Tier2) and (S(H, 'place') = 'repository') and HasStr(H, 'matched', 'display-label') and (S(H, 'field.caption') = 'Customer name'), '(first ' + S(H, 'qname') + ' tier ' + S(H, 'tier') + ')');  // dl:ok boolean-expression-complexity@419b -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
    R:= RunConcept(A, 'cust name', []);
    H:= HitOf(R, 'CUSTOMERS.NAME');
    var GcN: Integer:= 0;
    for var T: TJSONValue in Arr(H, 'texts') do
      if (S(T, 'kind') = 'grid-caption') and (S(T, 'text') = 'Cust. name') and (N(T, 'uses') = Tier2) and (S(T, 'place') = 'project') then
        Inc(GcN);
    FRec.Add(IdA3, (H <> nil) and (N(H, 'tier') = Tier2) and HasStr(H, 'matched', 'grid-caption') and (GcN = 1), '(tier ' + S(H, 'tier') + ')');
    R:= RunConcept(A, 'supplier old grid', []);
    H:= FirstHit(R);
    FRec.Add(IdA4, (H <> nil) and (S(H, 'qname') = 'SUPPLIERS.NAME') and (N(H, 'tier') = Tier2) and HasStr(H, 'matched', 'grid-caption'), '(first ' + S(H, 'qname') + ' tier ' + S(H, 'tier') + ')');
    R:= RunConcept(A, 'legal name buyer', []);
    H:= HitOf(R, 'CUSTOMERS.NAME');
    FRec.Add(IdA5, (H <> nil) and (N(H, 'tier') = Tier3) and HasStr(H, 'matched', 'description') and IsTrue(H, 'allTerms') and (NF(H, 'score') > 0), '(tier ' + S(H, 'tier') + ')');
    R:= RunConcept(A, 'buyers shop', []);
    H:= FirstHit(R);
    FRec.Add(IdA6, (H <> nil) and (S(H, 'qname') = 'CUSTOMERS') and (S(H, 'kind') = 'repo-table') and (S(H, 'place') = 'repository') and (N(H, 'tier') = Tier3) and  // dl:ok boolean-expression-complexity@4c89 -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
      HasStr(H, 'matched', 'table-description') and (TJSONObject(H).GetValue('links') = nil), '(first ' + S(H, 'qname') + ' kind ' + S(H, 'kind') + ' tier ' + S(H, 'tier') + ')');
    R:= RunConcept(A, 'credit_limit', []);
    H:= FirstHit(R);
    FRec.Add(IdA7, (H <> nil) and (S(H, 'qname') = 'CUSTOMERS.CREDIT_LIMIT') and (N(H, 'tier') = 1) and HasStr(H, 'matched', 'name'), '(first ' + S(H, 'qname') + ' tier ' + S(H, 'tier') + ')');
    R:= RunConcept(A, 'name', []);
    var T1: TArray<string>:= nil;
    for var X: TJSONValue in R.Hits do
      if N(X, 'tier') = 1 then
        T1:= T1 + [S(X, 'qname') + '@' + S(X, 'place')];
    FRec.Add(IdA8, (Length(T1) = 3) and (T1[0] = 'uMain.TfrmMain.Name@project') and (T1[1] = 'CUSTOMERS.NAME@repository') and (T1[2] = 'SUPPLIERS.NAME@repository'), '(' + string.Join(' | ', T1) + ')');  // dl:ok magic-literal@9fb4 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    R:= RunConcept(A, 'supplier name', []);
    H:= FirstHit(R);
    var Other: TJSONValue:= HitOf(R, 'CUSTOMERS.NAME');
    FRec.Add(IdA9, (H <> nil) and (S(H, 'qname') = 'SUPPLIERS.NAME') and (N(H, 'tier') = Tier2) and ((Other = nil) or (N(Other, 'tier') > Tier2)), '(first ' + S(H, 'qname') + ', other tier ' + S(Other, 'tier') + ')');
    R:= RunConcept(A, 'summary here', []);
    FRec.Add(IdA10, CountWhere(R.Hits, 'place', 'repository') = 0, '(hits ' + IntToStr(Length(R.Hits)) + ')');
    var SortedAll: Boolean:= True;
    for var Q: string in ['customer name', 'name', 'limit', 'supplier old grid', 'legal name buyer'] do
      if not TiersSorted(RunConcept(A, Q, [])) then
        SortedAll:= False;
    FRec.Add(IdA11, SortedAll);

    // E-B links
    R:= RunConcept(A, 'name', ['--kind', 'repo-field']);
    var C: TJSONValue:= HitOf(R, 'CUSTOMERS.NAME');
    var Sp: TJSONValue:= HitOf(R, 'SUPPLIERS.NAME');
    var Cl: TJSONValue:= PathVal(C, 'links');
    var Sl: TJSONValue:= PathVal(Sp, 'links');
    var Pf: TJSONValue:= nil;
    if Length(Arr(Cl, 'persistentFields.rows')) > 0 then
      Pf:= Arr(Cl, 'persistentFields.rows')[0];
    FRec.Add(IdB1, (Cl <> nil) and (N(Cl, 'persistentFields.count') = 1) and (Pf <> nil) and (S(Pf, 'component') = 'qryCustomersNAME') and (S(Pf, 'form') = 'frmMain') and (S(Pf, 'dataset') = 'qryCustomers') and  // dl:ok boolean-expression-complexity@3714 -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
      (S(Pf, 'via') = 'sql') and (S(Pf, 'caption') = 'Client name') and SameText(S(Pf, 'file'), MainDfm) and (N(Pf, 'line') = LineOfMarker(MainDfm, 'object qryCustomersNAME')), '(count ' + S(Cl, 'persistentFields.count') + ' line ' + S(Pf, 'line') + ')');
    var Gc: string:= ',';
    for var X: TJSONValue in Arr(Cl, 'gridColumns.rows') do
      Gc:= Gc + S(X, 'component') + ',';
    var Ec: TArray<TJSONValue>:= Arr(Cl, 'editControls.rows');
    var Fm: TArray<TJSONValue>:= Arr(Cl, 'forms.rows');
    FRec.Add(IdB1b, (Cl <> nil) and (N(Cl, 'gridColumns.count') = Tier2) and Gc.Contains(',colName,') and Gc.Contains(',colName2,') and (N(Cl, 'editControls.count') = 1) and (Length(Ec) > 0) and (S(Ec[0], 'component') = 'edtName') and  // dl:ok boolean-expression-complexity@fa95 -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
      (N(Cl, 'forms.count') = 1) and (Length(Fm) > 0) and (S(Fm[0], 'class') = 'TfrmMain'), '(grid ' + Gc + ' edit ' + S(Cl, 'editControls.count') + ' forms ' + S(Cl, 'forms.count') + ')');
    var Vias: string:= '|';
    for var X: TJSONValue in Arr(Sl, 'persistentFields.rows') do
      Vias:= Vias + S(X, 'component') + ':' + S(X, 'via') + '|';
    var Sg: string:= '|';
    for var X: TJSONValue in Arr(Sl, 'gridColumns.rows') do
      Sg:= Sg + S(X, 'component') + ':' + S(X, 'via') + '|';
    FRec.Add(IdB2, (Sl <> nil) and (N(Sl, 'persistentFields.count') = Tier2) and Vias.Contains('|qryJoinNAME:origin|') and Vias.Contains('|tblSuppliersNAME:table-name|') and (N(Sl, 'forms.count') = Tier2), '(' + Vias + ')');
    FRec.Add(IdB2b, (Sl <> nil) and (N(Sl, 'gridColumns.count') = Tier2) and Sg.Contains('|colOther:repo-grid|') and Sg.Contains('|grdOld.Columns[0]:table-name|') and (N(Sl, 'editControls.count') = 0), '(' + Sg + ')');
    var CrossA: Integer:= 0;
    for var X: TJSONValue in Arr(Cl, 'persistentFields.rows') do
      if Like(S(X, 'component'), 'Suppliers') then
        Inc(CrossA);
    var CrossB: Integer:= 0;
    for var X: TJSONValue in Arr(Sl, 'gridColumns.rows') do
      if S(X, 'component').ToLower.StartsWith('colname') then
        Inc(CrossB);
    FRec.Add(IdB2c, (CrossA = 0) and (CrossB = 0));
    var R0: TCr:= RunConcept(A, 'customer name', ['--links', '0']);
    var H0: TJSONValue:= HitOf(R0, 'CUSTOMERS.NAME');
    FRec.Add(IdB4, (H0 <> nil) and (N(H0, 'links.gridColumns.count') = Tier2) and (Length(Arr(H0, 'links.gridColumns.rows')) = 0) and (Length(Arr(H0, 'links.persistentFields.rows')) = 0));

    // E-C place on every hit
    var Total: Integer:= 0;
    var Bad: Integer:= 0;
    for var Q: string in ['customer name', 'name', 'limit', 'vendor', 'buyers shop'] do
    begin
      var Rq: TCr:= RunConcept(A, Q, []);
      for var X: TJSONValue in Rq.Hits do
      begin
        Inc(Total);
        var Pl: string:= S(X, 'place');
        if not ((Pl = 'project') or (Pl = 'repository') or (Pl = 'library')) or (N(X, 'tier') < 1) or (N(X, 'tier') > MaxTier) then
          Inc(Bad);
      end;
    end;
    FRec.Add(IdC1, (Total >= MinHits) and (Bad = 0), '(' + IntToStr(Total) + ' hits, ' + IntToStr(Bad) + ' without)');
    var Tx: TCr:= RunConcept(A, 'customer name', [], True);
    var HitLines: Integer:= 0;
    var NoPlace: Integer:= 0;
    var RepoL: Integer:= 0;
    var ProjL: Integer:= 0;
    for var L: string in Tx.Lines do
      if TRegEx.IsMatch(L, '^  \d+  \d+[.,]\d\d  ') then
      begin
        Inc(HitLines);
        if not TRegEx.IsMatch(L, ' place=(project|repository|library)$') then
          Inc(NoPlace);
        if TRegEx.IsMatch(L, ' place=repository$') then
          Inc(RepoL);
        if TRegEx.IsMatch(L, ' place=project$') then
          Inc(ProjL);
      end;
    var Said: Integer:= -1;
    if (Length(Tx.Lines) > 0) and TRegEx.IsMatch(Tx.Lines[0], '^concept "customer name": (\d+) hit\(s\)') then
      Said:= StrToInt(TRegEx.Match(Tx.Lines[0], '^concept "customer name": (\d+) hit\(s\)').Groups[1].Value);
    FRec.Add(IdC2, (HitLines > MinLines) and (NoPlace = 0) and (HitLines = Said), '(' + IntToStr(HitLines) + ' lines, ' + IntToStr(NoPlace) + ' without, header ' + IntToStr(Said) + ')');
    FRec.Add(IdC2b, (RepoL >= 1) and (ProjL >= 1));
    R:= RunConcept(A, 'customer name', []);
    var Pp: TJSONValue:= PlaceState(R, 'project');
    var Rp: TJSONValue:= PlaceState(R, 'repository');
    var Lp: TJSONValue:= PlaceState(R, 'library');
    FRec.Add(IdC3, (Pp <> nil) and (Rp <> nil) and (Lp <> nil) and (S(Pp, 'state') = 'ok') and (S(Rp, 'state') = 'copied') and SameText(S(Rp, 'path'), DlRepo) and (S(Lp, 'state') = 'not-configured'), '(repository ' + S(Rp, 'state') + ' ' + S(Rp, 'path') + ')');  // dl:ok boolean-expression-complexity@327c -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
    R:= RunConcept(A, 'customer name', ['--place', 'project']);
    var NotProj: Integer:= Length(R.Hits) - CountWhere(R.Hits, 'place', 'project');
    var Meth: Integer:= 0;
    for var X: TJSONValue in R.Hits do
      if EndsLike(S(X, 'qname'), 'CustomerNameChanged') then
        Inc(Meth);
    FRec.Add(IdC4, (NotProj = 0) and (Meth = 1), '(hits ' + IntToStr(Length(R.Hits)) + ')');
    R:= RunConcept(A, 'customer name', ['--place', 'repository']);
    FRec.Add(IdC4b, (Length(R.Hits) >= 1) and (CountWhere(R.Hits, 'place', 'repository') = Length(R.Hits)) and (S(FirstHit(R), 'qname') = 'CUSTOMERS.NAME'), '(hits ' + IntToStr(Length(R.Hits)) + ')');
    var LibDir: string:= Fx.P('lib');
    TDirectory.CreateDirectory(LibDir);
    var LibDb: string:= TT4fDb.Guard(TPath.Combine(LibDir, 'library-Win64.sqlite'));
    TFile.Copy(Nr, LibDb, True);
    R:= RunConcept(A, 'customer name', ['--db', LibDb]);
    var Pi: TArray<string>:= nil;
    for var X: TJSONValue in R.Hits do
      Pi:= Pi + [S(X, 'qname') + '@' + S(X, 'place')];
    var IdxP: Integer:= TArray.IndexOf<string>(Pi, 'uMain.TfrmMain.CustomerNameChanged@project');
    var IdxL: Integer:= TArray.IndexOf<string>(Pi, 'uMain.TfrmMain.CustomerNameChanged@library');
    FRec.Add(IdC5, (IdxP >= 0) and (IdxL > IdxP) and not Rx(R.Err, 'library:'), '(err: ' + R.Err.Trim + ')');

    // E-D the life of the copy
    R:= RunConcept(A, 'customer name', ['--project', Dproj]);
    Rp:= PlaceState(R, 'repository');
    FRec.Add(IdD1, Rx(R.Err, '^repository: copy from \d{4}-\d\d-\d\d \d\d:\d\d of ') and not Rx(R.Err, 'is stale') and (Rp <> nil) and IsFalse(Rp, 'stale'), '(err: ' + R.Err.Trim + ')');
    R:= RunConcept(Nr, 'client name', []);
    H:= HitOf(R, 'CUSTOMERS.NAME');
    FRec.Add(IdD2, (R.Rc = 0) and Rx(R.Err, '^repository: not configured') and (CountWhere(R.Hits, 'place', 'repository') = 0), '(rc ' + IntToStr(R.Rc) + '; err: ' + R.Err.Trim + ')');
    FRec.Add(IdD2b, (H <> nil) and (S(H, 'kind') = 'dfm-caption') and (S(H, 'place') = 'project') and (N(H, 'tier') = Tier2) and EndsLike(S(H, 'file'), 'uMain.dfm') and (N(H, 'line') > 0) and (N(H, 'links.persistentFields.count') = 1),  // dl:ok boolean-expression-complexity@5e2c -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
      '(kind ' + S(H, 'kind') + ' place ' + S(H, 'place') + ' file ' + S(H, 'file') + ')');

    // E-B3 code links: seeded when the engine does not emit call_literal_args rows itself
    var SeedRc: Integer:= 0;
    var Have: Int64:= SqlScalar(A, 'SELECT COUNT(*) FROM call_literal_args WHERE callee_name IN (''FieldByName'', ''FindField'')');
    if Have = 0 then
    begin
      var FileId: TFunc<string, Int64>:= function(pName: string): Int64
        begin
          Result:= SqlScalar(A, 'SELECT id FROM files WHERE lower(path) LIKE ''%' + pName + '''');  // dl:ok sql-injection-concat@b255 -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
        end;
      var SymId: TFunc<string, Int64>:= function(pName: string): Int64
        begin
          Result:= SqlScalar(A, 'SELECT id FROM symbols WHERE name = ''' + pName + ''' AND kind IN (''method'', ''procedure'', ''function'') ORDER BY id');  // dl:ok sql-injection-concat@1b3d -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
        end;
      const Cols = 'file_id, ordinal, symbol_id, call_line, call_col, callee_name, receiver_text, arg_index, arg_count, lit_line, lit_col, lit_kind, value';
      var Rows: TArray<string>:= [
        Format('%d, 0, %d, 40, 24, ''FieldByName'', ''qryCustomers'', 0, 1, 40, 36, ''string'', ''NAME''', [FileId('umain.pas'), SymId('CustomerNameChanged')]),
        Format('%d, 1, %d, 42, 26, ''FindField'', ''tblSuppliers'', 0, 1, 42, 36, ''string'', ''NAME''', [FileId('umain.pas'), SymId('CustomerNameChanged')]),
        Format('%d, 0, %d, 13, 7, ''FieldByName'', ''pDs'', 0, 1, 13, 19, ''string'', ''NAME''', [FileId('utools.pas'), SymId('CopyName')])];
      var Sql: string:= '';
      for var Row: string in Rows do
        Sql:= Sql + 'INSERT INTO call_literal_args (' + Cols + ') VALUES (' + Row + '); ';
      SeedRc:= TS8Sql.Exec(A, Sql.Trim);
    end;
    var How: string:= (if Have = 0 then 'seeded' else 'emitted');
    FRec.Add(IdB3s, SeedRc = 0, '(' + How + ')');
    EditFile(Fx.P('app\uJoin.dfm'), 'Caption = ''Join''', 'Caption = ''Join 2''');
    var Out2: string;
    var Rc2: Integer:= RunEng(['index', '--project', Dproj, '--db', A], Out2);
    FRec.Add(IdB3i, (Rc2 = 0) and Rx(Out2, '^concepts: \d+ project texts') and Rx(Out2, '^repository: unchanged'), LastLines(Out2, 4));  // dl:ok magic-literal@9442 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    R:= RunConcept(A, 'name', ['--kind', 'repo-field']);
    C:= HitOf(R, 'CUSTOMERS.NAME');
    Sp:= HitOf(R, 'SUPPLIERS.NAME');
    var Cc: TArray<TJSONValue>:= nil;
    for var X: TJSONValue in Arr(C, 'links.code.rows') do
      if S(X, 'via') = 'FieldByName' then
        Cc:= Cc + [X];
    var Sc: TArray<TJSONValue>:= nil;
    for var X: TJSONValue in Arr(Sp, 'links.code.rows') do
      if S(X, 'via') = 'FindField' then
        Sc:= Sc + [X];
    FRec.Add(IdB3c, (Length(Cc) = 1) and Like(S(Cc[0], 'in'), 'TfrmMain.CustomerNameChanged') and EndsLike(S(Cc[0], 'file'), 'uMain.pas') and (N(Cc[0], 'line') > 0), '(rows ' + IntToStr(Length(Cc)) + '; code.count ' + S(C, 'links.code.count') + ')');
    FRec.Add(IdB3f, (Length(Sc) = 1) and (CountWhere(Arr(C, 'links.code.rows'), 'via', 'FindField') = 0) and (CountWhere(Arr(Sp, 'links.code.rows'), 'via', 'FieldByName') = 0), '(rows ' + IntToStr(Length(Sc)) + ')');
    var Cb: TJSONValue:= PathVal(C, 'links.codeByNameOnly');
    var Sb: TJSONValue:= PathVal(Sp, 'links.codeByNameOnly');
    var CbRows: TArray<TJSONValue>:= Arr(Cb, 'rows');
    var ToolsInCode: Integer:= 0;
    for var X: TJSONValue in Arr(C, 'links.code.rows') do
      if EndsLike(S(X, 'file'), 'uTools.pas') then
        Inc(ToolsInCode);
    FRec.Add(IdB3n, (Cb <> nil) and (Sb <> nil) and (N(Cb, 'count') = 1) and (N(Sb, 'count') = 1) and (N(Cb, 'candidateTables') = Tier2) and (Length(CbRows) > 0) and (S(CbRows[0], 'receiver') = 'pDs') and  // dl:ok boolean-expression-complexity@43f8 -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
      EndsLike(S(CbRows[0], 'in'), 'CopyName') and (ToolsInCode = 0), '(c ' + S(Cb, 'count') + ' s ' + S(Sb, 'count') + ' tables ' + S(Cb, 'candidateTables') + ')');
    Tx:= RunConcept(A, 'customer name', [], True);
    var All: string:= string.Join(#10, Tx.Lines);
    FRec.Add(IdB3t, Rx(All, '^       persistent fields 1, grid columns 2, edit controls 1, forms 1, code \d+, by name only 1 \(2 tables\)$') and
      Rx(All, '^         code              uMain\.TfrmMain\.CustomerNameChanged   .+uMain\.pas:\d+   FieldByName$') and
      Rx(All, '^         by name only      uTools\.CopyName   .+uTools\.pas:\d+   pDs\.FieldByName$'));

    // E-D3..D5 the repository changes after the copy
    Sleep(SleepMs);
    EditFile(Backup, 'DISPLAY_LABEL=Customer name', 'DISPLAY_LABEL=Buyer name');
    var RestOut: string;
    var RestRc: Integer:= RunEng(['repo', 'restore', '--in', Backup, '--repo', DlRepo, '--replace'], RestOut);
    R:= RunConcept(A, 'customer name', ['--project', Dproj]);
    Rp:= PlaceState(R, 'repository');
    var RepoNotes: Integer:= 0;
    for var L: string in R.Err.Replace(#13#10, #10).Split([#10]) do
      if L.StartsWith('repository:') then
        Inc(RepoNotes);
    FRec.Add(IdD3, (RestRc = 0) and R.Err.Contains('is stale (' + DlRepo + ' changed since); refresh: drag-lint index --project ' + Dproj + ' --db ' + A) and (RepoNotes = 1) and (Rp <> nil) and IsTrue(Rp, 'stale'),
      '(restore ' + IntToStr(RestRc) + '; err: ' + R.Err.Trim + ')');
    FRec.Add(IdD3b, (S(FirstHit(R), 'qname') = 'CUSTOMERS.NAME') and (S(FirstHit(R), 'field.caption') = 'Customer name'));
    R:= RunConcept(A, 'buyer name', []);
    H:= HitOf(R, 'CUSTOMERS.NAME');
    FRec.Add(IdD4, (H = nil) or (N(H, 'tier') > Tier2), '(tier ' + S(H, 'tier') + ')');
    var Out3: string;
    RunEng(['index', '--project', Dproj, '--db', A], Out3);
    R:= RunConcept(A, 'buyer name', []);
    H:= FirstHit(R);
    FRec.Add(IdD5, Rx(Out3, '^repository: copied 6 fields') and (H <> nil) and (S(H, 'qname') = 'CUSTOMERS.NAME') and (N(H, 'tier') = Tier2) and HasStr(H, 'matched', 'caption') and (S(H, 'field.caption') = 'Buyer name') and not Rx(R.Err, 'is stale'),  // dl:ok boolean-expression-complexity@fe96 -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
      '(first ' + S(H, 'qname') + ' tier ' + S(H, 'tier') + '; err: ' + R.Err.Trim + ')');
    R:= RunConcept(A, 'customer name', []);
    H:= HitOf(R, 'CUSTOMERS.NAME');
    FRec.Add(IdD5b, (H = nil) or ((N(H, 'tier') > Tier2) and (S(H, 'field.caption') = 'Buyer name')), '(tier ' + S(H, 'tier') + ' caption ' + S(H, 'field.caption') + ')');

    // E-D6 / E-D7 an index with no repo_copy row
    var D: string:= TT4fDb.Guard(Fx.P('dirscan.sqlite'));
    var OutD: string;
    var RcD: Integer:= RunEng(['index', Fx.P('norepo'), '--db', D], OutD);
    R:= RunConcept(D, 'customer name', ['--project', Dproj]);
    Rp:= PlaceState(R, 'repository');
    FRec.Add(IdD6, (RcD = 0) and (R.Rc = 0) and Rx(R.Err, '^repository: not copied \(this index was made by a directory scan and has no project file\); repository hits need a project index: drag-lint index --project ') and  // dl:ok boolean-expression-complexity@d59f -- REVIEWED 2026-12-09 DTEST4F: check condition copied 1:1 from the runner so the twin accepts exactly what it accepts
      (Rp <> nil) and (S(Rp, 'state') = 'not-copied-yet') and (CountWhere(R.Hits, 'place', 'project') >= 1), '(index rc ' + IntToStr(RcD) + '; err: ' + R.Err.Trim + ')');
    FRec.Add(IdD6b, not Rx(R.Err, 'made before 1\.56') and not R.Err.Contains('--db ' + D) and not Rx(S(Rp, 'note'), '--db'), '(err: ' + R.Err.Trim + ')');
    var Pre: string:= TT4fDb.Guard(Fx.P('pre156.sqlite'));
    TFile.Copy(Nr, Pre, True);
    var DelRc: Integer:= TS8Sql.Exec(Pre, 'DELETE FROM repo_copy');
    var DelOut: string:= TS8Sql.Scalar(Pre, 'SELECT COUNT(*) FROM repo_copy');
    R:= RunConcept(Pre, 'customer name', ['--project', Dproj]);
    FRec.Add(IdD7, (DelRc = 0) and (DelOut.Trim = '0') and R.Err.Contains('repository: not copied yet (index made before 1.56); run: drag-lint index --project ' + Dproj + ' --db ' + Pre), '(py ' + DelOut + '; err: ' + R.Err.Trim + ')');
  finally
    GKeep.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs13V156ConqE2eTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13V156ConqE2eTest.T1S13ConqCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S13ConqCheck', [IdSet1, IdSet2, IdSet3, IdA1, IdA1b, IdA1c, IdA2, IdA3, IdA4, IdA5, IdA6, IdA7, IdA8, IdA9, IdA10, IdA11, IdB1, IdB1b, IdB2, IdB2b, IdB2c, IdB4,
    IdC1, IdC2, IdC2b, IdC3, IdC4, IdC4b, IdC5, IdD1, IdD2, IdD2b, IdB3s, IdB3i, IdB3c, IdB3f, IdB3n, IdB3t, IdD3, IdD3b, IdD4, IdD5, IdD5b, IdD6, IdD6b, IdD7]);
  TDUnitX.RegisterTestFixture(TDLT4fs13V156ConqE2eTest);

end.
