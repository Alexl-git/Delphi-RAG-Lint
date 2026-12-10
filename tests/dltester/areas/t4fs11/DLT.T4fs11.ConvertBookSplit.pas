unit DLT.T4fs11.ConvertBookSplit;

/// <summary>Twin of run_convert_book_split.ps1 (D2 guard): BDE-to-FireDAC.rules plus DataDB-to-FireDAC.rules must together plan and produce exactly what the pre-split single book did: A the dry-run plans (items, warnings, converted, unlinked, uses; the identifier #migrate renames apart), B the bytes of an --apply of the pre-split book vs the BDE book followed by the Data.DB book (.dfm identical, .pas identical after dropping the audit stamps and sorting the FireDAC uses), C positive controls that a damaged book makes A or B go red.</summary>
/// <remarks>Twin of run_convert_book_split.ps1, check for check: 14 labels. The runner reads the library DB read-only; the twin reads a scratch copy (TT3s5bLib, one copy per process) and skips every check when the library DB is absent, as the runner exits 0 with SKIP. The pre-split book is read from git history (git show 5bcc1ac5:convrules/BDE-to-FireDAC.rules, spawned as the runner does); the fixture tests\autotest\fixtures\bdesplit is copied, never written. Every engine call is a spawned private-engine process on scratch DBs. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_book_split.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11ConvertBookSplitTest = class
  strict private
    FRec: TC4Rec;
    FSkip: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BookSplitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs11.H2Common;

const
  LabA0 = 'A0 the three dry runs answer (ok, apply/1)';
  LabA1 = 'A1 the fixture converts all 8 From instances (positive control for the comparison)';
  LabA2 = 'A2 BDE UNION Data.DB plans exactly the pre-split items / warnings / converted / unlinked / uses';
  LabA4 = 'A4 expected difference (Q4b): only the split BDE book applies the UpdateRecordTypes member migrate, exactly once';
  LabA3 = 'A3 identifier #migrate (1.38): the split books rename every site the pre-split book renames (non-vacuous: >= 15)';
  LabA3b = 'A3b expected difference: only the split Data.DB book renames TDBScreenCursor (the pre-split line spells TDBScreenCursors, which resolves nowhere)';
  LabC1 = 'C1 control: a BDE book with one #link deleted is detected (A2 goes red)';
  LabC1Built = 'C1 control book built';
  LabC2 = 'C2 control: a Data.DB book with one TAutoIncField #link deleted is detected (A2 goes red)';
  LabC2Built = 'C2 control book built';
  LabB0 = 'B0 both apply sequences ran';
  LabB1 = 'B1 .dfm after BDE book then Data.DB book is byte-identical to the pre-split single book';
  LabB2 = 'B2 .pas identical after dropping audit stamps and sorting the FireDAC uses units';
  LabB4 = 'B4 expected difference (Q4b): only the split sequence rewrote UpdateRecordTypes to FilterChanges in the .pas';
  LabB3 = 'B3 the TAutoIncField lost its BDE-format Origin; the unconverted TStringField kept its own';
  LabC3 = 'C3 control: without "#remove DFM: Origin" in Book-2 the stale Origin survives (B1/B3 go red)';
  PreRef = '5bcc1ac5';
  Crlf = #13#10;
  ExpectedInstances = 8;
  MinItemKeys = 40;
  MinMigrates = 15;

type
  TSig = record
    Items, Warn, Conv, Unl, UsesList: string;
  end;

  TBookSplitRun = class  // dl:ok high-response@2c11 -- REVIEWED 2026-12-09 DTEST4F: one helper class per twin run; its methods mirror the runner's helper functions 1:1
  strict private
    FFx: TC4Fx;
    FLibDb: string;
    FOwn: TObjectList<TJSONValue>;
    function Fmt(pV: TJSONValue): string;
    function Fld(pO: TJSONValue; const pKey: string): string;
    function Arr(pJ: TJSONValue; const pKey: string): TArray<TJSONValue>;
    function Sorted(const pList: TArray<string>; pUnique: Boolean): string;
    function LineCount(const pM: TMatch): string;
    function BookLines(const pText: string): string;
    function ItemKeys(pJ: TJSONValue): TArray<string>;
    function WarnKeys(pJ: TJSONValue): TArray<string>;
    function MigKeys(pJ: TJSONValue): TArray<string>;
    function UsesKeys(pJ: TJSONValue): TArray<string>;
    function UnlKeys(pJ: TJSONValue): TArray<string>;
    function PasNorm(const pPath: string): string;
  public
    /// <summary>Creates the runner state over a scratch folder and the scratch library DB.</summary>
    /// <param name="pFx">Scratch folder (owned by the caller).</param>
    /// <param name="pLibDb">Scratch copy of the library DB.</param>
    constructor Create(pFx: TC4Fx; const pLibDb: string);
    /// <summary>Frees the parsed JSON.</summary>
    destructor Destroy; override;
    /// <summary>The runner's Copy-Fixture: copies the bdesplit fixture to a named folder and indexes it.</summary>
    /// <param name="pName">Folder name under the scratch root.</param>
    /// <returns>The folder path.</returns>
    function CopyFixture(const pName: string): string;
    /// <summary>The runner's Apply: convert-apply --json on BdeSplitForm.pas, stdout only.</summary>
    /// <param name="pDir">Fixture folder.</param>
    /// <param name="pRules">Rule book.</param>
    /// <param name="pWrite">True adds --apply.</param>
    /// <returns>The parsed JSON (owned by this object) or nil.</returns>
    function Apply(const pDir, pRules: string; pWrite: Boolean): TJSONValue;
    /// <summary>The runner's Sig: the multiset signature of the union of up to two results.</summary>
    /// <param name="pJ1">First result.</param>
    /// <param name="pJ2">Second result or nil.</param>
    /// <returns>The signature.</returns>
    function Sig(pJ1, pJ2: TJSONValue): TSig;
    /// <summary>The runner's SigDiff: names of the differing signature parts, comma-joined.</summary>
    /// <param name="pA">First signature.</param>
    /// <param name="pB">Second signature.</param>
    /// <returns>The differing parts.</returns>
    function SigDiff(const pA, pB: TSig): string;
    /// <summary>Number of item keys of a result (A1 non-vacuity).</summary>
    /// <param name="pJ">The result.</param>
    /// <returns>The count.</returns>
    function ItemKeyCount(pJ: TJSONValue): Integer;
    /// <summary>The runner's MigKeys.</summary>
    /// <param name="pJ">The result.</param>
    /// <returns>The keys.</returns>
    function Migs(pJ: TJSONValue): TArray<string>;
    /// <summary>How many items of kind migrate-applied have text matching a pattern.</summary>
    /// <param name="pJ">The result.</param>
    /// <param name="pPattern">Case-insensitive pattern.</param>
    /// <returns>The count.</returns>
    function AppliedCount(pJ: TJSONValue; const pPattern: string): Integer;
    /// <summary>The runner's Run-Sequence: apply a list of books one after the other with a reindex before each.</summary>
    /// <param name="pName">Folder name.</param>
    /// <param name="pBooks">Rule books in order.</param>
    /// <returns>The folder, or '' when a book did not apply ok.</returns>
    function RunSequence(const pName: string; const pBooks: array of string): string;
    /// <summary>The runner's PasNorm on a file.</summary>
    /// <param name="pPath">The .pas path.</param>
    /// <returns>The normalised text.</returns>
    function Norm(const pPath: string): string;
  end;

constructor TBookSplitRun.Create(pFx: TC4Fx; const pLibDb: string);
begin
  inherited Create;
  FFx:= pFx;
  FLibDb:= pLibDb;
  FOwn:= TObjectList<TJSONValue>.Create(True);
end;

destructor TBookSplitRun.Destroy;
begin
  FOwn.Free;
  inherited;
end;

function TBookSplitRun.Fmt(pV: TJSONValue): string;  // dl:ok method-could-be-static@1c65 -- REVIEWED 2026-12-09 DTEST4F: private helper kept beside its siblings of the runner port
begin
  if (pV = nil) or (pV is TJSONNull) then
    Exit('');
  if pV is TJSONString then
    Exit(TJSONString(pV).Value);
  if pV is TJSONTrue then
    Exit('True');
  if pV is TJSONFalse then
    Exit('False');
  Result:= pV.ToJSON;
end;

function TBookSplitRun.Fld(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pO is TJSONObject then
    Result:= Fmt(TJSONObject(pO).GetValue(pKey));
end;

function TBookSplitRun.Arr(pJ: TJSONValue; const pKey: string): TArray<TJSONValue>;  // dl:ok method-could-be-static@b1db -- REVIEWED 2026-12-09 DTEST4F: private helper kept beside its siblings of the runner port
begin
  Result:= nil;
  if pJ is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pJ).GetValue(pKey);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E]
  else if (V <> nil) and (V is not TJSONNull) then
    Result:= [V];
end;

function TBookSplitRun.Sorted(const pList: TArray<string>; pUnique: Boolean): string;  // dl:ok method-could-be-static@0b4f, boolean-flag-parameter@0b4f -- REVIEWED 2026-12-09 DTEST4F: private helper kept beside its siblings of the runner port
begin
  var L: TArray<string>:= Copy(pList);
  TArray.Sort<string>(L, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  var Seen: string:= '';
  var Res: TStringBuilder:= TStringBuilder.Create;
  try
    var First: Boolean:= True;
    for var S: string in L do
    begin
      if pUnique and not First and SameText(S, Seen) then
        Continue;
      if not First then
        Res.Append(#10);
      Res.Append(S);
      First:= False;
      Seen:= S;
    end;
    Result:= Res.ToString;
  finally
    Res.Free;
  end;
end;

function TBookSplitRun.LineCount(const pM: TMatch): string;
begin
  Result:= 'at line(s) x' + IntToStr(Length(pM.Groups[1].Value.Split([','])));
end;

function TBookSplitRun.BookLines(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, 'at line\(s\) ([\d, ]+)', LineCount);
  Result:= TRegEx.Replace(Result, 'at line \d+', 'at line N', [roIgnoreCase]);
end;

function TBookSplitRun.ItemKeys(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var It: TJSONValue in Arr(pJ, 'items') do
  begin
    var Kind: string:= Fld(It, 'kind');
    if SameText(Kind, 'migrate-check') or SameText(Kind, 'migrate-applied') then
      Continue;
    var FieldV: string:= Fld(It, 'field');
    var FileV: string:= Fld(It, 'file');
    var Leaf: string:= (if (FileV <> '') and not SameText(FieldV, 'warnings') then ExtractFileName(FileV.Replace('/', '\')) else '');
    var LineV: string:= (if SameText(FieldV, 'warnings') then '0' else Fld(It, 'line'));
    Result:= Result + [Kind + '|' + Fld(It, 'instance') + '|' + Fld(It, 'path') + '|' + Fld(It, 'value') + '|' + Fld(It, 'old_value') + '|' + FieldV +
      '|' + Fld(It, 'from_type') + '|' + Fld(It, 'to_type') + '|' + Leaf + '|' + LineV + '|' +
      BookLines(TRegEx.Replace(Fld(It, 'text'), '^line \d+: ', '', [roIgnoreCase]))];
  end;
end;

function TBookSplitRun.WarnKeys(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var W: TJSONValue in Arr(pJ, 'warnings') do
  begin
    var S: string:= Fmt(W);
    if not TH2.Match(S, '#migrate ') then
      Result:= Result + [TRegEx.Replace(S, '^line \d+: ', '', [roIgnoreCase])];
  end;
end;

function TBookSplitRun.MigKeys(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var It: TJSONValue in Arr(pJ, 'items') do
    if SameText(Fld(It, 'kind'), 'migrate-applied') and not TH2.Match(Fld(It, 'text'), 'UpdateRecordTypes') then
      Result:= Result + [Fld(It, 'path') + '->' + Fld(It, 'value') + '@' + Fld(It, 'line')];
end;

function TBookSplitRun.UsesKeys(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var U: TJSONValue in Arr(pJ, 'uses') do
    Result:= Result + [Fld(U, 'action') + '|' + Fld(U, 'unit') + '|' + Fld(U, 'section')];
end;

function TBookSplitRun.UnlKeys(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var U: TJSONValue in Arr(pJ, 'unlinked') do
    Result:= Result + [Fld(U, 'from_type') + '|' + Fld(U, 'path') + '|' + Fld(U, 'sites') + '|' + Fld(U, 'instances')];
end;

function TBookSplitRun.PasNorm(const pPath: string): string;
begin
  var Res: TArray<string>:= nil;
  for var L: string in TFile.ReadAllLines(pPath, TEncoding.ASCII) do
  begin
    if TH2.Match(L, '^// drag-lint convert-apply ') or TH2.Match(L, '^//   backup: ') then
      Continue;
    if TH2.Match(L, '^  .*FireDAC\.Comp\.') then
    begin
      var Parts: TArray<string>:= TRegEx.Split(L.Trim.TrimRight([';']), ',\s*');
      Res:= Res + ['  ' + string.Join(', ', Sorted(Parts, False).Split([#10])) + ';'];
    end
    else
      Res:= Res + [L];
  end;
  Result:= string.Join(#10, Res);
  Result:= TRegEx.Replace(Result, '\bFilterChanges\b', 'UpdateRecordTypes', [roIgnoreCase]);
  Result:= TRegEx.Replace(Result, '\bTFDGUIxScreenCursor\b', 'TDBScreenCursor', [roIgnoreCase]);
end;

function TBookSplitRun.CopyFixture(const pName: string): string;
begin
  FFx.CopyFixture('tests\autotest\fixtures\bdesplit', pName);
  Result:= FFx.P(pName);
  TT3.Go(FFx, ['index', Result, '--db', TT4fDb.Guard(Result + '.sqlite')]);
end;

function TBookSplitRun.Apply(const pDir, pRules: string; pWrite: Boolean): TJSONValue;  // dl:ok boolean-flag-parameter@318d -- REVIEWED 2026-12-09 DTEST4F: the runner's Apply -Write switch: a two-way choice named at both call sites
begin
  var A: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(pDir, 'BdeSplitForm.pas'), '--rules', pRules, '--db', TT4fDb.Guard(pDir + '.sqlite'),
    '--db', FLibDb, '--no-reindex', '--json'];
  if pWrite then
    A:= A + ['--apply'];
  Result:= TH2.JsonOf(TT3.Go(FFx, A).StdOut);
  if Result <> nil then
    FOwn.Add(Result);
end;

function TBookSplitRun.Sig(pJ1, pJ2: TJSONValue): TSig;
begin
  var Items: TArray<string>:= ItemKeys(pJ1);
  var Warn: TArray<string>:= WarnKeys(pJ1);
  var Conv: TArray<string>:= nil;
  for var C: TJSONValue in Arr(pJ1, 'converted') do
    Conv:= Conv + [Fmt(C)];
  var Unl: TArray<string>:= UnlKeys(pJ1);
  var UsesL: TArray<string>:= UsesKeys(pJ1);
  if pJ2 <> nil then
  begin
    Items:= Items + ItemKeys(pJ2);
    Warn:= Warn + WarnKeys(pJ2);
    for var C: TJSONValue in Arr(pJ2, 'converted') do
      Conv:= Conv + [Fmt(C)];
    Unl:= Unl + UnlKeys(pJ2);
    UsesL:= UsesL + UsesKeys(pJ2);
  end;
  Result.Items:= Sorted(Items, False);
  Result.Warn:= Sorted(Warn, False);
  Result.Conv:= Sorted(Conv, False);
  Result.Unl:= Sorted(Unl, False);
  Result.UsesList:= Sorted(UsesL, True);
end;

function TBookSplitRun.SigDiff(const pA, pB: TSig): string;  // dl:ok method-could-be-static@7d14 -- REVIEWED 2026-12-09 DTEST4F: private helper kept beside its siblings of the runner port
begin
  Result:= '';
  if not SameText(pA.Items, pB.Items) then
    Result:= Result + ',Items';
  if not SameText(pA.Warn, pB.Warn) then
    Result:= Result + ',Warn';
  if not SameText(pA.Conv, pB.Conv) then
    Result:= Result + ',Conv';
  if not SameText(pA.Unl, pB.Unl) then
    Result:= Result + ',Unl';
  if not SameText(pA.UsesList, pB.UsesList) then
    Result:= Result + ',Uses';
  Result:= Result.TrimLeft([',']);
end;

function TBookSplitRun.ItemKeyCount(pJ: TJSONValue): Integer;
begin
  Result:= Length(ItemKeys(pJ));
end;

function TBookSplitRun.Migs(pJ: TJSONValue): TArray<string>;
begin
  Result:= MigKeys(pJ);
end;

function TBookSplitRun.AppliedCount(pJ: TJSONValue; const pPattern: string): Integer;
begin
  Result:= 0;
  for var It: TJSONValue in Arr(pJ, 'items') do
    if SameText(Fld(It, 'kind'), 'migrate-applied') and TH2.Match(Fld(It, 'text'), pPattern) then
      Inc(Result);
end;

function TBookSplitRun.RunSequence(const pName: string; const pBooks: array of string): string;
begin
  Result:= CopyFixture(pName);
  for var B: string in pBooks do
  begin
    TT3.Go(FFx, ['index', Result, '--db', TT4fDb.Guard(Result + '.sqlite')]);
    var R: TJSONValue:= Apply(Result, B, True);
    if (R = nil) or (R.FindValue('ok') is not TJSONTrue) then
      Exit('');
  end;
end;

function TBookSplitRun.Norm(const pPath: string): string;
begin
  Result:= PasNorm(pPath);
end;

function IsOk(pJ: TJSONValue): Boolean;
begin
  Result:= (pJ <> nil) and (pJ.FindValue('ok') is TJSONTrue);
end;

function Contains(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

function CountLike(const pList: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if S.StartsWith(pPrefix, True) then
      Inc(Result);
end;

procedure TDLT4fs11ConvertBookSplitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= not TH2.LibAvailable;
  if FSkip then
    Exit;
  var LibDb: string:= TT4fDb.Guard(TH2.LibPath);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-booksplit');
  try
    var Run: TBookSplitRun:= TBookSplitRun.Create(Fx, LibDb);
    try
      var Root: string:= TDLPaths.RepoRoot;
      var Bde: string:= TDLPaths.Repo('convrules\BDE-to-FireDAC.rules');
      var DD: string:= TDLPaths.Repo('convrules\DataDB-to-FireDAC.rules');
      var Pre: string:= Fx.P('pre-split.rules');
      var G: TDLProcResult:= TDLProcess.Run('git.exe', ['show', PreRef + ':convrules/BDE-to-FireDAC.rules'], Root);
      Assert.IsTrue(G.StdOut <> '', 'FATAL: git show ' + PreRef + ' failed: ' + G.StdErr);
      var GitText: string:= G.StdOut;
      if GitText.EndsWith(#10) then
        GitText:= GitText.Substring(0, GitText.Length - 1);
      TFile.WriteAllText(Pre, string.Join(Crlf, TH2.Lines(GitText)) + Crlf, TEncoding.ASCII);

      // ---- A: dry runs
      var FxA: string:= Run.CopyFixture('fxA');
      var Base: TJSONValue:= Run.Apply(FxA, Pre, False);
      var Jb: TJSONValue:= Run.Apply(FxA, Bde, False);
      var J2: TJSONValue:= Run.Apply(FxA, DD, False);
      FRec.Add(LabA0, IsOk(Base) and IsOk(Jb) and IsOk(J2), 'a dry run returned no JSON or ok=false');
      var Sb: TSig;
      if (Base <> nil) and (Jb <> nil) and (J2 <> nil) then
      begin
        FRec.Add(LabA1, (TH2.Cnt(Base, 'converted') = ExpectedInstances) and (Run.ItemKeyCount(Base) > MinItemKeys), 'converted=' + IntToStr(TH2.Cnt(Base, 'converted')));
        Sb:= Run.Sig(Base, nil);
        var Su: TSig:= Run.Sig(Jb, J2);
        FRec.Add(LabA2, Run.SigDiff(Sb, Su) = '', 'differs in: ' + Run.SigDiff(Sb, Su));
        FRec.Add(LabA4, (Run.AppliedCount(Base, 'UpdateRecordTypes') = 0) and (Run.AppliedCount(Jb, 'UpdateRecordTypes -> .*FilterChanges') = 1));
        var MPre: TArray<string>:= Run.Migs(Base);
        var MSplit: TArray<string>:= Run.Migs(Jb) + Run.Migs(J2);
        var Lost: string:= '';
        var LostN: Integer:= 0;
        for var M: string in MPre do
          if not Contains(MSplit, M) then
          begin
            Inc(LostN);
            Lost:= Lost + M + ', ';
          end;
        FRec.Add(LabA3, (Length(MPre) >= MinMigrates) and (LostN = 0), 'pre=' + IntToStr(Length(MPre)) + ' lost: ' + Lost);
        FRec.Add(LabA3b, (CountLike(MSplit, 'TDBScreenCursor->TFDGUIxScreenCursor@') = 1) and (CountLike(MPre, 'TDBScreenCursor') = 0), string.Join(', ', MSplit));

        // C1: a BDE book with one #link deleted must FAIL A2
        var T: string:= TFile.ReadAllText(Bde, TEncoding.ASCII);
        var Link: string:= '#link Active <- Active' + Crlf;
        var K: Integer:= Pos(Link, T) - 1;
        FRec.Add(LabC1Built, K >= 0, 'no "#link Active <- Active" in the BDE book');
        if K >= 0 then
        begin
          var Broken: string:= Fx.P('bde-nolink.rules');
          TFile.WriteAllText(Broken, T.Remove(K, Length(Link)), TEncoding.ASCII);
          var Jx: TJSONValue:= Run.Apply(FxA, Broken, False);
          FRec.Add(LabC1, (Jx <> nil) and (Run.SigDiff(Sb, Run.Sig(Jx, J2)) <> ''));
        end;

        // C2: Book-2 with one TAutoIncField #link deleted must FAIL A2
        var T2: string:= TFile.ReadAllText(DD, TEncoding.ASCII);
        var Hdr: string:= '#convert Data.DB.TAutoIncField -> FireDAC.Comp.DataSet.TFDAutoIncField, FireDAC.Comp.DataSet';
        var Lnk: string:= '#link FieldName <- FieldName' + Crlf;
        var H2i: Integer:= Pos(Hdr, T2) - 1;
        var K2: Integer:= (if H2i >= 0 then PosEx(Lnk, T2, H2i + 1) - 1 else -1);
        FRec.Add(LabC2Built, K2 >= 0, 'no TAutoIncField #link FieldName in the Data.DB book');  // dl:ok duplicate-code@3368 -- REVIEWED 2026-12-09 DTEST4F: the SetupFixture/TearDown/test-case scaffold every twin fixture repeats by design
        if K2 >= 0 then
        begin
          var Broken2: string:= Fx.P('dd-nounit.rules');
          TFile.WriteAllText(Broken2, T2.Remove(K2, Length(Lnk)), TEncoding.ASCII);
          var Jy: TJSONValue:= Run.Apply(FxA, Broken2, False);
          FRec.Add(LabC2, (Jy <> nil) and (Run.SigDiff(Sb, Run.Sig(Jb, Jy)) <> ''));
        end;
      end;

      // ---- B: bytes
      var DS: string:= Run.RunSequence('fxS', [Pre]);
      var DT: string:= Run.RunSequence('fxT', [Bde, DD]);
      FRec.Add(LabB0, (DS <> '') and (DT <> ''));
      if (DS <> '') and (DT <> '') then
      begin
        var DfmS: string:= TFile.ReadAllText(TPath.Combine(DS, 'BdeSplitForm.dfm'), TEncoding.ASCII);
        var DfmT: string:= TFile.ReadAllText(TPath.Combine(DT, 'BdeSplitForm.dfm'), TEncoding.ASCII);
        FRec.Add(LabB1, SameText(DfmS, DfmT), 'dfm differs');
        FRec.Add(LabB2, SameText(Run.Norm(TPath.Combine(DS, 'BdeSplitForm.pas')), Run.Norm(TPath.Combine(DT, 'BdeSplitForm.pas'))), 'pas differs');
        FRec.Add(LabB4, TH2.Match(TFile.ReadAllText(TPath.Combine(DT, 'BdeSplitForm.pas'), TEncoding.ASCII), 'Table1\.FilterChanges') and
          not TH2.Match(TFile.ReadAllText(TPath.Combine(DS, 'BdeSplitForm.pas'), TEncoding.ASCII), 'FilterChanges'));
        FRec.Add(LabB3, not TH2.Match(DfmT, 'DBDEMOS\.customer\.CustNo') and TH2.Match(DfmT, 'Origin = ''DBDEMOS\.customer\.Company'''));
        // C3: Book-2 without '#remove DFM: Origin' leaves the stale Origin
        var T3: string:= TFile.ReadAllText(DD, TEncoding.ASCII).Replace(Crlf + '#remove DFM: Origin' + Crlf, Crlf);
        var NoOrigin: string:= Fx.P('dd-noorigin.rules');
        TFile.WriteAllText(NoOrigin, T3, TEncoding.ASCII);
        var DU: string:= Run.RunSequence('fxU', [Bde, NoOrigin]);
        FRec.Add(LabC3, (DU <> '') and TH2.Match(TFile.ReadAllText(TPath.Combine(DU, 'BdeSplitForm.dfm'), TEncoding.ASCII), 'DBDEMOS\.customer\.CustNo'));
      end;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11ConvertBookSplitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11ConvertBookSplitTest.T1BookSplitCheck(const pId: string);
begin
  if FSkip then
    Assert.Pass('SKIP: no library DB');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BookSplitCheck', [LabA0, LabA1, LabA2, LabA4, LabA3, LabA3b, LabC1Built, LabC1, LabC2Built, LabC2, LabB0, LabB1, LabB2, LabB4, LabB3, LabC3]);
  TDUnitX.RegisterTestFixture(TDLT4fs11ConvertBookSplitTest);

end.
