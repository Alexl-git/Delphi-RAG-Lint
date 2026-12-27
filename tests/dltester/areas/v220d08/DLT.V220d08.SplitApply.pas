unit DLT.V220d08.SplitApply;

/// <summary>`datamodule split --apply` engine (2.2 D08), white box over DRagLint.Refactor.DmSplitApply on scratch copies
/// of tests\fixtures\v220\DMSPLIT-APPLY (a console project: DmFat + four consumer forms, one of them with a BINARY .dfm
/// made at copy time). Part 1 of DmFat (customer atom + OpenCustomer) gives a new uDmFatPart1.pas / .dfm, the module's
/// unit and .dfm lose it, the consumers name DmFatPart1, the .dpr creates it right after DmFat; every written .dfm LOADS
/// through the RTL with the expected objects; through the gate the project BUILDS, the preview applied to the originals
/// is the written bytes and the reindexed copy's data-module model shows the components in the new module; a consumer
/// made uncompilable rolls back byte- and mtime-exact with the new files gone; FindComponent / with / cast / stale /
/// staying code that names a moved routine refuse by name, each beside a positive control.</summary>
/// <remarks>The two build tests hold a TT4eDcc slot and pass (SKIP text) without rsvars.bat. Category v220d08.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The edit set, its preview and its gated apply on fixture copies.</summary>
  [TestFixture]
  [Category('v220d08')]
  TDLV220d08SplitApplyTest = class
  strict private
    FFx: TT4e7Fx;
    function Copy(const pSub: string; const pFrom: string = ''; const pTo: string = ''; const pFile: string = ''): string;
    function CopyEdited(const pSub: string; const pEdits: TArray<string>): string;
  public
    /// <summary>Makes the scratch owner.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Part 1: two created files, the changed files exactly the module, its .dfm, the consumers of part 1 and
    /// the project files (uFrmOrder, a part-2 consumer, untouched); the new unit's class, declarations, moved bodies
    /// with DmFat.conMain / DmFat.LogIt; the new .dfm with Connection = DmFat.conMain and the bare internal links;
    /// consumers name DmFatPart1 and use uDmFatPart1; the binary .dfm stays binary; CreateForm right after DmFat;
    /// nothing written.</summary>
    [Test] procedure PartOneEditSet;
    /// <summary>Every .dfm of the edit set loads through the RTL (text -> binary -> text) and holds the expected objects.</summary>
    [Test] procedure WrittenFormsLoad;
    /// <summary>Through the gate: applied (baseline + after build), bytes on disk = the edit set, the preview of the same
    /// set applied to the originals = the bytes, the reindexed copy's model has the part's components in DmFatPart1.</summary>
    [Test] procedure ApplyBuildsPreviewIsApplyModelMoves;
    /// <summary>A consumer made uncompilable: compile-error, rolled back, every old file byte- and mtime-equal, the two
    /// new files gone.</summary>
    [Test] procedure ForcedFailureRollsBack;
    /// <summary>FindComponent('qryCust') in a consumer: dynamic-reference naming the file and line; control:
    /// FindComponent('qryOrder') (part 2) applies.</summary>
    [Test] procedure FindComponentOfMovedRefuses;
    /// <summary>`with DmFat do` and a cast TDmFat(...) in a consumer: dynamic-reference each, with the line.</summary>
    [Test] procedure WithAndCastRefuse;
    /// <summary>The module's unit changed after the index: stale-plan; a wrong plan hash: stale-plan; the right hash: ok.</summary>
    [Test] procedure StalePlanRefuses;
    /// <summary>no-such-part (part 3), single-part (threshold 0), name-taken (new name DmFat), cross-part-code (code
    /// that stays calls the moved OpenCustomer); a refused set has no files and its preview is refused (exit 2).</summary>
    [Test] procedure OtherRefusals;
    /// <summary>`qryCountry, qryOrder: TFDQuery;` (a moved field grouped with one that stays): grouped-declaration on
    /// the module's unit; control: two staying fields grouped (`qryOrderItems, qryLog`) applies.</summary>
    [Test] procedure GroupedDeclarationRefuses;
    /// <summary>The moved qryCustOrders block inside the staying qryLog block: nested-component on the module's .dfm;
    /// control: the same block inside the moved qryCust applies.</summary>
    [Test] procedure NestedComponentRefuses;
    /// <summary>The staying updShared names the moved qryCust in the .dfm: core-links-part; control: it names the
    /// staying qryOrder and applies.</summary>
    [Test] procedure CoreLinksPartRefuses;
    /// <summary>The moved OpenCustomer declares a local qryLog (a component that stays): local-shadow; control: a local
    /// named Count applies.</summary>
    [Test] procedure LocalShadowRefuses;
    /// <summary>The moved OpenCustomer names a constant of the module unit's implementation section:
    /// unit-private-reference; control: the same constant in the interface section applies.</summary>
    [Test] procedure UnitPrivateReferenceRefuses;
    /// <summary>The .dpr does not auto-create DmFat: not-auto-created on the .dpr; control: the fixture's .dpr
    /// applies (PartOneEditSet).</summary>
    [Test] procedure NotAutoCreatedRefuses;
    /// <summary>2.9: a file of the split that is UTF-16 is refused as that, also a unit that only uses the module; the encoding is
    /// not changed.</summary>
    [Test] procedure Utf16Refuses;
    /// <summary>2.9: the new unit has the UTF-8 mark exactly when the old unit has it; without it the compiler would read the
    /// moved literals in another encoding.</summary>
    [Test] procedure NewUnitKeepsUtf8Mark;
    /// <summary>The .dpr creates DmFat in two places, the second inside a one-line `begin ... end` (a start-up branch):
    /// the new module is created right after EACH of them, on its own line after a line-start one and inline after an
    /// inline one; a CreateForm of DmFat with no `;` after it (`... then Application.CreateForm(TDmFat, DmFat) else`)
    /// refuses project-file (no place for a statement).</summary>
    [Test] procedure EveryCreateFormGetsTheNewModule;
    /// <summary>Opt-in (DLTESTER_V220D08_REAL = `&lt;copy .dproj&gt;|&lt;copy index&gt;|&lt;module&gt;|&lt;part&gt;`): one part of a module
    /// of a COPY of a real project: the edit set is Ok, every written .dfm loads, the gate builds the copy before and
    /// after, the bytes on disk are the edit set and the reindexed copy's model has the part in the new module. Writes
    /// summary.txt beside the copy's index. SKIP (pass) when unset or without rsvars.bat.</summary>
    [Test] procedure RealProjectCopyApplies;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.DateUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T2c4.Common,
  DLT.T4e.Dcc,
  DRagLint.Charts.Index,
  DRagLint.Charts.DataModule,
  DRagLint.Refactor.DmSplit,
  DRagLint.Refactor.DmSplitApply,
  DRagLint.Refactor.CompileGate,
  DRagLint.Refactor.Preview;

const
  FIXTURE = 'tests\fixtures\v220\DMSPLIT-APPLY';
  SKIP_TEXT = 'SKIP the build half: no rsvars.bat';
  BROKEN = 'NoSuchIdentifierD08;';
  EDIT_STRIDE = 3;           // (file, from, to)
  SPEC_FIELDS = 4;           // dproj|db|module|part
  NO_SUCH_PART = 3;          // the plan has two
  RES_MARK = $FF;            // a .dfm resource starts with it
  FILER_SIG_LEN = 3;         // TPF of a bare filer stream
  ASCII_LIMIT = 128;
  VER_INFO_RX = '<VerInfo_(Build|Keys)>[^<]*</VerInfo_\1>';
  PART1: TArray<string> = ['dsCust', 'qryCountry', 'qryCust', 'qryCustCOUNTRY', 'qryCustNAME', 'qryCustOrders'];

type
  TBox = class
    E: TDmSplitEditSet;
  end;
  TSnap = TDictionary<string, string>;

function Ansi(const pBytes: TBytes): string;
begin
  SetLength(Result, Length(pBytes));
  for var I: Integer:= 0 to High(pBytes) do
    Result[I + 1]:= Char(pBytes[I]);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function NamesOf(const pFiles: TArray<TGateFile>): string;
begin
  var L: TArray<string>:= nil;
  for var F: TGateFile in pFiles do
    L:= L + [ExtractFileName(F.Path)];
  TArray.Sort<string>(L);
  Result:= string.Join(' ', L);
end;

function BytesOf(const pFiles: TArray<TGateFile>; const pName: string): TBytes;
begin
  for var F: TGateFile in pFiles do
    if SameText(ExtractFileName(F.Path), pName) then Exit(F.Bytes);
  Result:= nil;
end;

{ the text form of a .dfm's bytes, as the RTL reads them (binary resource, bare binary or text) }
function LoadForm(const pBytes: TBytes): string;
begin
  var Src: TBytesStream:= TBytesStream.Create(pBytes);
  var Bin: TMemoryStream:= TMemoryStream.Create;
  var Txt: TStringStream:= TStringStream.Create('', TEncoding.ANSI);
  try
    if (Length(pBytes) > 0) and (pBytes[0] = RES_MARK) then ObjectResourceToText(Src, Txt)
    else if (Length(pBytes) > FILER_SIG_LEN) and (pBytes[0] = Ord('T')) and (pBytes[1] = Ord('P')) then ObjectBinaryToText(Src, Txt)
    else
    begin
      ObjectTextToBinary(Src, Bin);
      Bin.Position:= 0;
      ObjectBinaryToText(Bin, Txt);
    end;
    Result:= Txt.DataString;
  finally
    Txt.Free;
    Bin.Free;
    Src.Free;
  end;
end;

function ObjectsOf(const pFormText: string): string;
begin
  var L: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(pFormText, '^\s*(object|inherited|inline)\s+(\w+)', [roMultiLine]) do
    L:= L + [M.Groups[2].Value];
  TArray.Sort<string>(L, TStringComparer.Ordinal);
  Result:= string.Join(',', L);
end;

function Snapshot(const pDir: string): TSnap;
begin
  Result:= TSnap.Create;
  for var F: string in TDirectory.GetFiles(pDir) do
    if MatchStr(LowerCase(ExtractFileExt(F)), ['.pas', '.dpr', '.dproj', '.dfm']) then
      Result.Add(LowerCase(F), Ansi(TFile.ReadAllBytes(F)) + '|' + DateToISO8601(TFile.GetLastWriteTimeUtc(F)));
end;

function SameSnap(pA, pB: TSnap; out pWhy: string): Boolean;
begin
  pWhy:= '';
  if pA.Count <> pB.Count then pWhy:= Format('%d files before, %d after', [pA.Count, pB.Count]);
  for var Pair in pA do
    if not pB.ContainsKey(Pair.Key) or (pB[Pair.Key] <> Pair.Value) then pWhy:= pWhy + ' changed: ' + Pair.Key;  // dl:ok concat-in-loop@72da -- REVIEWED 2026-12-21 LZ22-7: test helper joins a handful of fixture strings, quadratic cost is irrelevant
  Result:= pWhy = '';
end;

function Codes(const pE: TDmSplitEditSet): string;
begin
  Result:= '';
  for var R: TDmSplitRefusal in pE.Refusals do
    Result:= Result + R.Code + ' ';  // dl:ok concat-in-loop@f88f -- REVIEWED 2026-12-21 LZ22-7: test helper joins a handful of fixture strings, quadratic cost is irrelevant
  Result:= Trim(Result);
end;

function GateOf(const pDir: string): TGateRequest;
begin
  Result:= Default(TGateRequest);
  Result.Project:= TPath.Combine(pDir, 'App.dproj');
  Result.Platform:= 'win64';
  Result.LogDir:= pDir + '_logs';
  TDirectory.CreateDirectory(Result.LogDir);
end;

{ ---- the test ---- }

procedure TDLV220d08SplitApplyTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v220d08');
end;

procedure TDLV220d08SplitApplyTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ a fixture copy in pSub, the binary .dfm made from its text source, pFile's pFrom replaced by pTo, indexed }
function TDLV220d08SplitApplyTest.Copy(const pSub, pFrom, pTo, pFile: string): string;
begin
  var Edit: TArray<string>:= nil;
  if pFile <> '' then Edit:= [pFile, pFrom, pTo];
  Result:= CopyEdited(pSub, Edit);
end;

{ as Copy, with any number of (file, from, to) triples applied in order }
function TDLV220d08SplitApplyTest.CopyEdited(const pSub: string; const pEdits: TArray<string>): string;
begin
  Result:= FFx.P(pSub);
  FFx.CopyFixture(FIXTURE, pSub);
  var I: Integer:= 0;  // dl:ok index-possibly-out-of-range@3235 -- I starts at 0 and grows by EDIT_STRIDE; the loop condition keeps I + EDIT_STRIDE - 1 within High(pEdits)
  while I + EDIT_STRIDE - 1 <= High(pEdits) do
  begin
    var Path: string:= TPath.Combine(Result, pEdits[I]);
    var T: string:= TFile.ReadAllText(Path, TEncoding.ANSI);
    Assert.IsTrue(T.Contains(pEdits[I + 1]), 'the fixture has the text to replace: ' + pEdits[I + 1]);
    TFile.WriteAllText(Path, T.Replace(pEdits[I + 1], pEdits[I + 2]), TEncoding.ANSI);
    Inc(I, EDIT_STRIDE);
  end;
  var Src: TFileStream:= TFileStream.Create(TPath.Combine(Result, 'uFrmBin.binsrc'), fmOpenRead);
  var Dst: TFileStream:= TFileStream.Create(TPath.Combine(Result, 'uFrmBin.dfm'), fmCreate);
  try
    ObjectTextToResource(Src, Dst);
  finally
    Dst.Free;
    Src.Free;
  end;
  var R: TC4Res:= FFx.IndexProj(TPath.Combine(Result, 'App.dproj'), Result + '.sqlite', ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

{ the edit set of part pPart of DmFat in the copy pDir, in a box the caller frees }
function Edits(const pDir: string; pPart: Integer = 1; const pNewName: string = ''; const pHash: string = ''): TObject;
begin
  var Req: TDmSplitApplyRequest:= Default(TDmSplitApplyRequest);
  Req.Db:= pDir + '.sqlite';
  Req.Project:= TPath.Combine(pDir, 'App.dproj');
  Req.Module:= 'DmFat';
  Req.Part:= pPart;
  Req.Threshold:= DMSPLIT_DEFAULT_THRESHOLD;
  Req.NewName:= pNewName;
  Req.PlanHash:= pHash;
  var B: TBox:= TBox.Create;
  B.E:= DmSplitApplyEdits(Req);
  Result:= B;
end;

procedure TDLV220d08SplitApplyTest.PartOneEditSet;
begin
  var Dir: string:= Copy('set');
  var Before: TSnap:= Snapshot(Dir);
  var Box: TBox:= TBox(Edits(Dir));
  try
    var E: TDmSplitEditSet:= Box.E;
    Assert.IsTrue(E.Ok, E.RefusalText);
    Assert.AreEqual('uDmFatPart1.dfm uDmFatPart1.pas', NamesOf(E.NewFiles), 'created');
    Assert.AreEqual('App.dpr App.dproj uDmFat.dfm uDmFat.pas uFrmBin.dfm uFrmBin.pas uFrmCust.dfm uFrmCust.pas uFrmReport.dfm',
      NamesOf(E.Files), 'changed (uFrmOrder names part 2 only; uFrmReport.pas names qryOrderItems, part 2)');
    var Pas: string:= Ansi(BytesOf(E.NewFiles, 'uDmFatPart1.pas'));
    for var S: string in ['unit uDmFatPart1;', 'TDmFatPart1 = class(TDataModule)', '    qryCust: TFDQuery;',
      '    qryCustNAME: TStringField;', '    procedure qryCustBeforePost(DataSet: TDataSet);', '  public',
      '    procedure OpenCustomer;', 'DmFatPart1: TDmFatPart1;', 'procedure TDmFatPart1.OpenCustomer;',
      '  DmFat.conMain.Connected:= True;', '  qryCust.Open;', '  DmFat.LogIt(''customers open'');',
      'if qryCustNAME.AsString', '{%CLASSGROUP ''System.Classes.TPersistent''}', 'uses'#13#10'  uDmFat;',
      '/// <summary>Connects and opens the customers.</summary>'] do
      Assert.IsTrue(Pas.Contains(S), 'new unit has: ' + S + #10 + Pas);
    Assert.IsFalse(Pas.Contains('qryOrder'), 'no part-2 member in the new unit');
    Assert.IsFalse(Pas.Contains(#10#10#10), 'no doubled blank lines');
    var Dfm: string:= Ansi(BytesOf(E.NewFiles, 'uDmFatPart1.dfm'));
    for var S: string in ['object DmFatPart1: TDmFatPart1', '  Height = 300', '    Connection = DmFat.conMain',
      '    UpdateObject = DmFat.updShared', '    MasterSource = dsCust', '      LookupDataSet = qryCountry',
      '    BeforePost = qryCustBeforePost', '    DataSet = qryCust'] do
      Assert.IsTrue(Dfm.Contains(S), 'new form has: ' + S + #10 + Dfm);
    var Orig: string:= Ansi(BytesOf(E.Files, 'uDmFat.pas'));
    for var S: string in ['    qryCust: TFDQuery;', '    qryCountry: TFDQuery;', '    procedure OpenCustomer;',
      'procedure TDmFat.qryCustBeforePost', 'procedure TDmFat.OpenCustomer', 'Connects and opens'] do
      Assert.IsFalse(Orig.Contains(S), 'the module lost: ' + S + #10 + Orig);
    for var S: string in ['    qryOrder: TFDQuery;', 'procedure TDmFat.LogIt', 'procedure TDmFat.qryOrderAfterOpen'] do
      Assert.IsTrue(Orig.Contains(S), 'the module keeps: ' + S);
    var Cust: string:= Ansi(BytesOf(E.Files, 'uFrmCust.pas'));
    for var S: string in ['  DmFatPart1.qryCust.Open;', '  DmFatPart1.OpenCustomer;', 'uDmFat, uDmFatPart1;'] do
      Assert.IsTrue(Cust.Contains(S), 'consumer has: ' + S + #10 + Cust);
    Assert.IsTrue(Ansi(BytesOf(E.Files, 'uFrmCust.dfm')).Contains('DataSource = DmFatPart1.dsCust'), 'binding moved');
    Assert.IsTrue(Ansi(BytesOf(E.Files, 'uFrmReport.dfm')).Contains('DataSet = DmFatPart1.qryCustOrders'), 'report binding');
    var Bin: TBytes:= BytesOf(E.Files, 'uFrmBin.dfm');
    Assert.AreEqual<Integer>($FF, Bin[0], 'the binary form stays binary');
    Assert.IsTrue(LoadForm(Bin).Contains('DataSet = DmFatPart1.qryCust'), 'binary binding moved: ' + LoadForm(Bin));
    var Dpr: string:= Ansi(BytesOf(E.Files, 'App.dpr'));
    Assert.IsTrue(Dpr.Contains('  Application.CreateForm(TDmFat, DmFat);'#13#10'  Application.CreateForm(TDmFatPart1, DmFatPart1);'),
      'created right after DmFat: ' + Dpr);
    Assert.IsTrue(Dpr.Contains('uDmFatPart1 in ''uDmFatPart1.pas'' {DmFatPart1: TDataModule}'), 'dpr uses: ' + Dpr);
    var Proj: string:= Ansi(BytesOf(E.Files, 'App.dproj'));
    Assert.IsTrue(Proj.Contains('<DCCReference Include="uDmFatPart1.pas">') and Proj.Contains('<Form>DmFatPart1</Form>'),
      'dproj reference: ' + Proj);
    for var F: TGateFile in E.Files + E.NewFiles do
      if not SameText(ExtractFileName(F.Path), 'uFrmBin.dfm') then
        for var B: Byte in F.Bytes do
          Assert.IsTrue(B < ASCII_LIMIT, '7-bit: ' + F.Path);
    var After: TSnap:= Snapshot(Dir);
    try
      var Why: string;
      var Same: Boolean:= SameSnap(Before, After, Why);
      Assert.IsTrue(Same, 'the edit set wrote nothing:' + Why);
    finally
      After.Free;
    end;
  finally
    Box.Free;
    Before.Free;
  end;
end;

procedure TDLV220d08SplitApplyTest.WrittenFormsLoad;
begin
  var Box: TBox:= TBox(Edits(Copy('load')));
  try
    Assert.IsTrue(Box.E.Ok, Box.E.RefusalText);
    var Expect: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      Expect.Add('uDmFatPart1.dfm', 'DmFatPart1,dsCust,qryCountry,qryCust,qryCustCOUNTRY,qryCustNAME,qryCustOrders');
      Expect.Add('uDmFat.dfm', 'DmFat,conMain,dsOrder,qryLog,qryOrder,qryOrderItems,trnMain,updShared');
      Expect.Add('uFrmCust.dfm', 'FrmCust,grdCust');
      Expect.Add('uFrmReport.dfm', 'FrmReport,dsRep');
      Expect.Add('uFrmBin.dfm', 'FrmBin,dsBin');
      var Seen: Integer:= 0;
      for var F: TGateFile in Box.E.Files + Box.E.NewFiles do
      begin
        if not SameText(ExtractFileExt(F.Path), '.dfm') then Continue;
        var Txt: string:= LoadForm(F.Bytes);
        Assert.AreEqual(Expect[ExtractFileName(F.Path)], ObjectsOf(Txt), 'objects of ' + F.Path + #10 + Txt);
        Inc(Seen);
      end;
      Assert.AreEqual(5, Seen, 'every written form was loaded');
    finally
      Expect.Free;
    end;
  finally
    Box.Free;
  end;
end;

procedure TDLV220d08SplitApplyTest.ApplyBuildsPreviewIsApplyModelMoves;
var
  Applied: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir: string:= Copy('apply');
  var Box: TBox:= TBox(Edits(Dir));
  var Olds: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    var E: TDmSplitEditSet:= Box.E;
    Assert.IsTrue(E.Ok, E.RefusalText);
    var P: TRefactorPreview:= DmSplitApplyPreview(E, 'drag-lint datamodule split --apply');
    Assert.IsFalse(P.IsRefused, P.Refusal.Reason);
    Assert.AreEqual<Int64>(Length(E.Files) + Length(E.NewFiles), Length(P.Files), 'one preview file per written file');
    for var F in P.Files do
      if F.Created then Olds.Add(F.Path, '')
      else if F.Encoding = 'binary-dfm' then Olds.Add(F.Path, LoadForm(TFile.ReadAllBytes(F.Path)))
      else Olds.Add(F.Path, Ansi(TFile.ReadAllBytes(F.Path)));
    var O: TGateOutcome;
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
    try
      O:= DmSplitApplyGated(E, GateOf(Dir));
    finally
      Held:= nil;
    end;
    Assert.IsTrue(O.Applied, O.Refusal + ': ' + O.Detail);
    Assert.IsTrue(O.BeforeBuilt and O.AfterBuilt, 'built before and after');
    for var F in E.Files + E.NewFiles do
      Assert.IsTrue(SameBytes(F.Bytes, TFile.ReadAllBytes(F.Path)), 'bytes on disk: ' + F.Path);
    for var F in P.Files do
    begin
      var Disk: TBytes:= TFile.ReadAllBytes(F.Path);
      Assert.IsTrue(TryApplyPreviewHunks(Olds[F.Path], F.Hunks, F.LineBreak, Applied, F.Created), 'applies: ' + F.Path);
      { binary-dfm: the hunks are over the RTL text form, so the written bytes are compared in that form }
      var Want: string:= if F.Encoding = 'binary-dfm' then LoadForm(Disk) else Ansi(Disk);
      Assert.AreEqual(Want, Applied, 'preview = apply: ' + F.Path);
    end;
    { the reindexed copy: the model has the part in the new module }
    var Db2: string:= Dir + '-after.sqlite';
    var R: TC4Res:= FFx.IndexProj(TPath.Combine(Dir, 'App.dproj'), Db2, ['--library-db', 'none']);
    Assert.AreEqual(0, R.Code, 'reindex: ' + R.Out);
    var Index: TChartsIndex:= TChartsIndex.Create(Db2);
    var Model: TDataModuleModel:= TDataModuleModel.Create(Index);
    try
      var NewRep: TDataModuleReport:= Model.Find('DmFatPart1');
      var OldRep: TDataModuleReport:= Model.Find('DmFat');
      try
        Assert.IsNotNull(NewRep, 'the model finds DmFatPart1');
        var Names: TArray<string>:= nil;
        for var C: TDmComponent in NewRep.Components do
          Names:= Names + [C.Obj.Name];
        TArray.Sort<string>(Names, TStringComparer.Ordinal);
        Assert.AreEqual(string.Join(',', PART1), string.Join(',', Names), 'components of the new module');
        for var C: TDmComponent in OldRep.Components do
          Assert.IsFalse(MatchText(C.Obj.Name, PART1), 'left the old module: ' + C.Obj.Name);
      finally
        OldRep.Free;
        NewRep.Free;
      end;
    finally
      Model.Free;
      Index.Free;
    end;
  finally
    Olds.Free;
    Box.Free;
  end;
end;

procedure TDLV220d08SplitApplyTest.ForcedFailureRollsBack;
var
  Why: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir: string:= Copy('rollback');
  var Before: TSnap:= Snapshot(Dir);
  var Box: TBox:= TBox(Edits(Dir));
  try
    Assert.IsTrue(Box.E.Ok, Box.E.RefusalText);
    var E: TDmSplitEditSet:= Box.E;
    var Hit: Boolean:= False;
    for var I: Integer:= 0 to High(E.Files) do
      if SameText(ExtractFileName(E.Files[I].Path), 'uFrmCust.pas') then
      begin
        E.Files[I].Bytes:= TEncoding.ANSI.GetBytes(Ansi(E.Files[I].Bytes).Replace('  DmFatPart1.OpenCustomer;',
          '  DmFatPart1.OpenCustomer;'#13#10'  ' + BROKEN));
        Hit:= True;
      end;
    Assert.IsTrue(Hit, 'the consumer is in the edit set');
    var O: TGateOutcome;
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
    try
      O:= DmSplitApplyGated(E, GateOf(Dir));
    finally
      Held:= nil;
    end;
    Assert.IsFalse(O.Applied, 'not applied');
    Assert.AreEqual<string>(CGateCompileError, O.Refusal, O.Detail);
    Assert.IsTrue(O.RolledBack, 'rolled back: ' + O.Detail);
    for var F in E.NewFiles do
      Assert.IsFalse(TFile.Exists(F.Path), 'the new file is gone: ' + F.Path);
    var After: TSnap:= Snapshot(Dir);
    try
      var Same: Boolean:= SameSnap(Before, After, Why);
      Assert.IsTrue(Same, 'every old file byte- and mtime-equal:' + Why);
    finally
      After.Free;
    end;
  finally
    Box.Free;
    Before.Free;
  end;
end;

procedure TDLV220d08SplitApplyTest.FindComponentOfMovedRefuses;
begin
  var Box: TBox:= TBox(Edits(Copy('findcomp', '  DmFat.qryOrderItems.Refresh;',
    '  DmFat.qryOrderItems.Refresh;'#13#10'  DmFat.FindComponent(''qryCust'');', 'uFrmOrder.pas')));
  try
    Assert.AreEqual('dynamic-reference', Codes(Box.E), Box.E.RefusalText);
    Assert.IsTrue(Box.E.Refusals[0].Subject.EndsWith('uFrmOrder.pas', True), Box.E.RefusalText);
    Assert.AreEqual(24, Box.E.Refusals[0].Line, 'the FindComponent line');
    Assert.AreEqual<Int64>(0, Length(Box.E.Files) + Length(Box.E.NewFiles), 'no files');
  finally
    Box.Free;
  end;
  { positive control: the same line naming a component that stays }
  Box:= TBox(Edits(Copy('findcomp-ok', '  DmFat.qryOrderItems.Refresh;',
    '  DmFat.qryOrderItems.Refresh;'#13#10'  DmFat.FindComponent(''qryOrder'');', 'uFrmOrder.pas')));
  try
    Assert.IsTrue(Box.E.Ok, Box.E.RefusalText);
  finally
    Box.Free;
  end;
end;

procedure TDLV220d08SplitApplyTest.WithAndCastRefuse;
begin
  var Box: TBox:= TBox(Edits(Copy('with', '  DmFat.qryOrderItems.Refresh;',
    '  DmFat.qryOrderItems.Refresh;'#13#10'  with DmFat do'#13#10'    qryOrderItems.Refresh;', 'uFrmOrder.pas')));
  try
    Assert.AreEqual('dynamic-reference', Codes(Box.E), Box.E.RefusalText);
    Assert.AreEqual(24, Box.E.Refusals[0].Line, 'the with line');
  finally
    Box.Free;
  end;
  Box:= TBox(Edits(Copy('cast', '  DmFat.qryOrderItems.Refresh;', '  DmFat.qryOrderItems.Refresh;'#13#10'  TDmFat(Owner).qryOrderItems.Refresh;', 'uFrmOrder.pas')));
  try
    Assert.IsTrue(Codes(Box.E).StartsWith('dynamic-reference'), Box.E.RefusalText);
    Assert.IsTrue(Box.E.RefusalText.Contains('cast'), Box.E.RefusalText);
  finally
    Box.Free;
  end;
end;

procedure TDLV220d08SplitApplyTest.StalePlanRefuses;
begin
  var Dir: string:= Copy('stale');
  var Box: TBox:= TBox(Edits(Dir));
  try
    Assert.IsTrue(Box.E.Ok, 'control: the fresh index applies: ' + Box.E.RefusalText);
    var Hash: string:= DmSplitPlanHash(Box.E.Plan);
    Box.Free;
    Box:= TBox(Edits(Dir, 1, '', Hash));
    Assert.IsTrue(Box.E.Ok, 'the reviewed hash matches: ' + Box.E.RefusalText);
    Box.Free;
    Box:= TBox(Edits(Dir, 1, '', '0123456789abcdef'));
    Assert.AreEqual('stale-plan', Codes(Box.E), 'a plan other than the reviewed one');
    FreeAndNil(Box);
    TFile.AppendAllText(TPath.Combine(Dir, 'uDmFat.pas'), '{ edited after the index }'#13#10, TEncoding.ANSI);
    Box:= TBox(Edits(Dir));
    Assert.AreEqual('stale-plan', Codes(Box.E), Box.E.RefusalText);
    Assert.IsTrue(Box.E.Refusals[0].Subject.EndsWith('uDmFat.pas', True), Box.E.RefusalText);
  finally
    Box.Free;
  end;
end;

procedure TDLV220d08SplitApplyTest.OtherRefusals;
begin
  var Dir: string:= Copy('other');
  var Box: TBox:= TBox(Edits(Dir, NO_SUCH_PART));
  try
    Assert.AreEqual('no-such-part', Codes(Box.E), Box.E.RefusalText);
    var P: TRefactorPreview:= DmSplitApplyPreview(Box.E, 'x');
    Assert.IsTrue(P.IsRefused, 'a refused set gives a refused preview');
    Assert.AreEqual(2, P.ExitCode, 'refused preview exit');
    Assert.AreEqual<Int64>(0, Length(P.Files), 'refused preview lists no file');
  finally
    Box.Free;
  end;
  Box:= TBox(Edits(Dir, 1, 'DmFat'));
  try
    Assert.IsTrue(Codes(Box.E).StartsWith('name-taken'), Box.E.RefusalText);
  finally
    Box.Free;
  end;
  { threshold 0: one part }
  var Req: TDmSplitApplyRequest:= Default(TDmSplitApplyRequest);
  Req.Db:= Dir + '.sqlite';
  Req.Project:= TPath.Combine(Dir, 'App.dproj');
  Req.Module:= 'DmFat';
  Req.Part:= 1;
  Req.Threshold:= 0;
  Assert.AreEqual('single-part', Codes(DmSplitApplyEdits(Req)), 'threshold 0');
  { code that stays calls a moved routine (the plan sees components only) }
  Box:= TBox(Edits(Copy('crosscall', '  qryLog.ExecSQL;', '  qryLog.ExecSQL;'#13#10'  OpenCustomer;', 'uDmFat.pas')));
  try
    Assert.AreEqual('cross-part-code', Codes(Box.E), Box.E.RefusalText);
    Assert.IsTrue(Box.E.RefusalText.Contains('OpenCustomer'), Box.E.RefusalText);
  finally
    Box.Free;
  end;
end;

{ the edit set out of the box Edits made; the box is freed }
function Taken(pBox: TObject): TDmSplitEditSet;
begin
  var B: TBox:= TBox(pBox);
  try
    Result:= B.E;
  finally
    B.Free;
  end;
end;

{ every refusal is pCode on pFile, there is at least one, and nothing would be written }
procedure RefusesOnly(const pE: TDmSplitEditSet; const pCode, pFile: string);
begin
  Assert.IsTrue(Length(pE.Refusals) > 0, pCode + ' expected, the set is Ok');
  for var R: TDmSplitRefusal in pE.Refusals do
  begin
    Assert.AreEqual(pCode, R.Code, pE.RefusalText);
    Assert.IsTrue(R.Subject.EndsWith(pFile, True), pFile + ' expected: ' + pE.RefusalText);
  end;
  Assert.AreEqual<Int64>(0, Length(pE.Files) + Length(pE.NewFiles), 'a refused set has no files');
end;

procedure TDLV220d08SplitApplyTest.Utf16Refuses;
begin
  for var Name: string in TArray<string>.Create('uDmFat.pas', 'uFrmOrder.pas') do
  begin
    var Dir: string:= Copy('utf16' + ChangeFileExt(Name, ''));
    var Path: string:= TPath.Combine(Dir, Name);
    TFile.WriteAllText(Path, TFile.ReadAllText(Path, TEncoding.ANSI), TEncoding.Unicode);
    var R: TC4Res:= FFx.IndexProj(TPath.Combine(Dir, 'App.dproj'), Dir + '.sqlite', ['--library-db', 'none']);
    Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
    RefusesOnly(Taken(Edits(Dir)), 'utf16-file', Name);
  end;
end;

procedure TDLV220d08SplitApplyTest.NewUnitKeepsUtf8Mark;
begin
  for var Marked: Boolean in TArray<Boolean>.Create(False, True) do
  begin
    var Dir: string:= Copy(if Marked then 'mark' else 'nomark');
    var Path: string:= TPath.Combine(Dir, 'uDmFat.pas');
    var Mark: TBytes:= if Marked then TEncoding.UTF8.GetPreamble else nil;
    TFile.WriteAllBytes(Path, Mark + TFile.ReadAllBytes(Path));
    var R: TC4Res:= FFx.IndexProj(TPath.Combine(Dir, 'App.dproj'), Dir + '.sqlite', ['--library-db', 'none']);
    Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
    var E: TDmSplitEditSet:= Taken(Edits(Dir));
    Assert.IsTrue(E.Ok, E.RefusalText);
    for var F: TGateFile in E.NewFiles do
      if F.Path.EndsWith('.pas', True) then
        Assert.AreEqual(Marked, Ansi(F.Bytes).StartsWith(TEncoding.ANSI.GetString(TEncoding.UTF8.GetPreamble)), F.Path);
  end;
end;

{ a .dproj without its build-number elements, blanks collapsed (what a re-save by the build keeps) }
function DprojShape(const pText: string): string;
begin
  Result:= TRegEx.Replace(TRegEx.Replace(pText, VER_INFO_RX, ''), '\s+', ' ');
end;

{ the positive control: Ok, with the new .pas and .dfm }
procedure Applies(const pE: TDmSplitEditSet; const pWhat: string);
begin
  Assert.IsTrue(pE.Ok, 'control (' + pWhat + '): ' + pE.RefusalText);
  Assert.AreEqual<Int64>(2, Length(pE.NewFiles), 'control (' + pWhat + '): the new .pas and .dfm');
end;

procedure TDLV220d08SplitApplyTest.GroupedDeclarationRefuses;
begin
  RefusesOnly(Taken(Edits(Copy('grouped', '    qryCountry: TFDQuery;'#13#10'    qryOrder: TFDQuery;',
    '    qryCountry, qryOrder: TFDQuery;', 'uDmFat.pas'))), 'grouped-declaration', 'uDmFat.pas');
  Applies(Taken(Edits(Copy('grouped-ok', '    qryOrderItems: TFDQuery;'#13#10'    qryLog: TFDQuery;',
    '    qryOrderItems, qryLog: TFDQuery;', 'uDmFat.pas'))), 'two staying fields grouped');
end;

procedure TDLV220d08SplitApplyTest.NestedComponentRefuses;
const
  BLOCK = '  object qryCustOrders: TFDQuery'#13#10'    Connection = conMain'#13#10'    MasterSource = dsCust'#13#10 +
    '    MasterFields = ''ID'''#13#10'    SQL.Strings = ('#13#10'      ''select * from ORDERS where CUST_ID = :ID'')'#13#10 +
    '    Left = 96'#13#10'    Top = 112'#13#10'  end'#13#10;
  LOG_END = '      ''insert into APP_LOG (MSG) values (:MSG)'')'#13#10'    Left = 256'#13#10'    Top = 16'#13#10;
  CUST_END = '      Lookup = True'#13#10'    end'#13#10;
begin
  { the block taken out and put, indented one level, before the end of qryLog (stays) / of qryCust (moves) }
  var Inner: string:= '  ' + BLOCK.Replace(#13#10, #13#10'  ').TrimRight([' ']);
  { the nested block is not given away, so its own link to dsCust also reads core-links-part: both name the .dfm }
  var E: TDmSplitEditSet:= Taken(Edits(CopyEdited('nested', ['uDmFat.dfm', BLOCK, '', 'uDmFat.dfm', LOG_END, LOG_END + Inner])));
  Assert.IsTrue(Length(E.Refusals) > 0, 'nested-component expected, the set is Ok');
  Assert.AreEqual('nested-component', E.Refusals[0].Code, E.RefusalText);
  Assert.IsTrue(E.Refusals[0].Detail.Contains('qryCustOrders sits in qryLog'), E.RefusalText);
  for var R: TDmSplitRefusal in E.Refusals do
    Assert.IsTrue(R.Subject.EndsWith('uDmFat.dfm', True) and MatchStr(R.Code, ['nested-component', 'core-links-part']), E.RefusalText);
  Assert.AreEqual<Int64>(0, Length(E.Files) + Length(E.NewFiles), 'a refused set has no files');
  Applies(Taken(Edits(CopyEdited('nested-ok', ['uDmFat.dfm', BLOCK, '', 'uDmFat.dfm', CUST_END, CUST_END + Inner]))),
    'nested in a moved block');
end;

procedure TDLV220d08SplitApplyTest.CoreLinksPartRefuses;
const
  UPD = '  object updShared: TFDUpdateSQL'#13#10'    Connection = conMain'#13#10;
begin
  RefusesOnly(Taken(Edits(Copy('corelink', UPD, UPD + '    DataSet = qryCust'#13#10, 'uDmFat.dfm'))), 'core-links-part', 'uDmFat.dfm');
  Applies(Taken(Edits(Copy('corelink-ok', UPD, UPD + '    DataSet = qryOrder'#13#10, 'uDmFat.dfm'))), 'names a staying block');
end;

procedure TDLV220d08SplitApplyTest.LocalShadowRefuses;
const
  HEAD = 'procedure TDmFat.OpenCustomer;'#13#10'begin';
begin
  RefusesOnly(Taken(Edits(Copy('shadow', HEAD, 'procedure TDmFat.OpenCustomer;'#13#10'var'#13#10'  qryLog: Integer;'#13#10'begin',
    'uDmFat.pas'))), 'local-shadow', 'uDmFat.pas');
  Applies(Taken(Edits(Copy('shadow-ok', HEAD, 'procedure TDmFat.OpenCustomer;'#13#10'var'#13#10'  Count: Integer;'#13#10'begin',
    'uDmFat.pas'))), 'a local of its own name');
end;

procedure TDLV220d08SplitApplyTest.UnitPrivateReferenceRefuses;
const
  CALL = '  LogIt(''customers open'');';
  CONST_DECL = 'const'#13#10'  CUST_MSG = ''customers open'';'#13#10#13#10;
  RES = '{$R *.dfm}'#13#10;
  VARS = 'var'#13#10'  DmFat: TDmFat;';
begin
  RefusesOnly(Taken(Edits(CopyEdited('private', ['uDmFat.pas', RES, RES + #13#10 + CONST_DECL, 'uDmFat.pas', CALL,
    '  LogIt(CUST_MSG);']))), 'unit-private-reference', 'uDmFat.pas');
  Applies(Taken(Edits(CopyEdited('private-ok', ['uDmFat.pas', VARS, CONST_DECL + VARS, 'uDmFat.pas', CALL,
    '  LogIt(CUST_MSG);']))), 'the constant in the interface');
end;

procedure TDLV220d08SplitApplyTest.NotAutoCreatedRefuses;
begin
  RefusesOnly(Taken(Edits(Copy('noauto', '  Application.CreateForm(TDmFat, DmFat);'#13#10, '', 'App.dpr'))), 'not-auto-created', 'App.dpr');
end;

procedure TDLV220d08SplitApplyTest.EveryCreateFormGetsTheNewModule;
const
  ORIG = '  Application.CreateForm(TDmFat, DmFat);'#13#10;
  BRANCH = '  if ParamCount > 1 then begin Application.CreateForm(TDmFat, DmFat); Application.Run; end;'#13#10;
  NEW_STMT = 'Application.CreateForm(TDmFatPart1, DmFatPart1);';
begin
  var E: TDmSplitEditSet:= Taken(Edits(Copy('twice', ORIG, ORIG + BRANCH, 'App.dpr')));
  Assert.IsTrue(E.Ok, E.RefusalText);
  var Dpr: string:= Ansi(BytesOf(E.Files, 'App.dpr'));
  Assert.IsTrue(Dpr.Contains(ORIG + '  ' + NEW_STMT + #13#10), 'after the line-start one, on its own line:'#10 + Dpr);
  Assert.IsTrue(Dpr.Contains('begin Application.CreateForm(TDmFat, DmFat); ' + NEW_STMT + ' Application.Run; end;'),
    'inline after the inline one:'#10 + Dpr);
  Assert.AreEqual(2, TRegEx.Matches(Dpr, TRegEx.Escape(NEW_STMT)).Count, 'one per CreateForm of DmFat:'#10 + Dpr);
  { no ; after the statement: no place for a second one }
  RefusesOnly(Taken(Edits(Copy('twice-noterm', ORIG, ORIG +
    '  if ParamCount > 1 then Application.CreateForm(TDmFat, DmFat) else Application.Run;'#13#10, 'App.dpr'))),
    'project-file', 'App.dpr');
end;

procedure TDLV220d08SplitApplyTest.RealProjectCopyApplies;
begin
  var Spec: TArray<string>:= GetEnvironmentVariable('DLTESTER_V220D08_REAL').Split(['|']);
  if Length(Spec) <> SPEC_FIELDS then
  begin
    Assert.Pass('SKIP: DLTESTER_V220D08_REAL unset (opt-in: <copy .dproj>|<copy index>|<module>|<part>)');
    Exit;
  end;
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Req: TDmSplitApplyRequest:= Default(TDmSplitApplyRequest);
  Req.Project:= Spec[0];
  Req.Db:= Spec[1];
  Req.Module:= Spec[2];
  Req.Part:= StrToInt(Spec[3]);
  Req.Threshold:= DMSPLIT_DEFAULT_THRESHOLD;
  var E: TDmSplitEditSet:= DmSplitApplyEdits(Req);
  Assert.IsTrue(E.Ok, E.RefusalText);
  var Lines: TArray<string>:= ['module ' + Req.Module + ' part ' + Spec[3] + ' -> ' + E.NewModule + ' (' + E.NewUnit + ')',
    'components ' + string.Join(',', E.Part.Components)];
  { every written .dfm loads; the new one holds exactly the root and the part's components (and their children) }
  for var F: TGateFile in E.Files + E.NewFiles do
  begin
    Lines:= Lines + [Format('%s %s %d bytes', [if F.Path.EndsWith('.dfm', True) then 'form' else 'file',
      F.Path, Length(F.Bytes)])];
    if not SameText(ExtractFileExt(F.Path), '.dfm') then Continue;
    var Txt: string:= LoadForm(F.Bytes);
    for var C: string in E.Part.Components do
      if SameText(ExtractFileName(F.Path), E.NewUnit + '.dfm') then
        Assert.IsTrue(TRegEx.IsMatch(Txt, '^\s*object\s+' + C + '\s*:', [roMultiLine, roIgnoreCase]), C + ' in the new form')
      else if SameText(TPath.GetFileNameWithoutExtension(F.Path), ExtractFileName(E.Plan.UnitPath).Replace('.pas', '', [rfIgnoreCase])) then
        Assert.IsFalse(TRegEx.IsMatch(Txt, '^\s*object\s+' + C + '\s*:', [roMultiLine, roIgnoreCase]), C + ' left the module''s form');
  end;
  var Gate: TGateRequest:= Default(TGateRequest);
  Gate.Project:= Req.Project;
  Gate.Platform:= 'win64';
  Gate.LogDir:= Req.Db + '_logs';
  TDirectory.CreateDirectory(Gate.LogDir);
  var O: TGateOutcome;
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
  try
    O:= DmSplitApplyGated(E, Gate);
  finally
    Held:= nil;
  end;
  Lines:= Lines + [Format('gate applied=%s before=%s after=%s refusal=%s %s', [BoolToStr(O.Applied, True),
    BoolToStr(O.BeforeBuilt, True), BoolToStr(O.AfterBuilt, True), O.Refusal, O.Detail])];
  TFile.WriteAllText(Req.Db + '.summary.txt', string.Join(#13#10, Lines) + #13#10, TEncoding.ASCII);
  Assert.IsTrue(O.Applied, O.Refusal + ': ' + O.Detail);
  Assert.IsTrue(O.BeforeBuilt and O.AfterBuilt, 'built before and after');
  { a project with an auto-incremented build number has its .dproj re-saved by the after build: VerInfo_Build /
    VerInfo_Keys bumped and the XML re-indented, so the .dproj is compared without them and with blanks collapsed }
  for var F in E.Files + E.NewFiles do
    if SameText(ExtractFileExt(F.Path), '.dproj') then
      Assert.AreEqual(DprojShape(Ansi(F.Bytes)), DprojShape(Ansi(TFile.ReadAllBytes(F.Path))), 'the .dproj on disk: ' + F.Path)
    else Assert.IsTrue(SameBytes(F.Bytes, TFile.ReadAllBytes(F.Path)), 'bytes on disk: ' + F.Path);
  { every start-up path that creates the module creates the new one }
  var Dpr: string:= Ansi(BytesOf(E.Files, ExtractFileName(ChangeFileExt(Req.Project, '.dpr'))));
  Assert.AreEqual(TRegEx.Matches(Dpr, 'CreateForm\s*\(\s*\w+\s*,\s*' + Req.Module + '\s*\)', [roIgnoreCase]).Count,
    TRegEx.Matches(Dpr, 'CreateForm\s*\(\s*\w+\s*,\s*' + E.NewModule + '\s*\)', [roIgnoreCase]).Count, 'one CreateForm per CreateForm of ' + Req.Module);
  { the reindexed copy: the model has the part in the new module }
  var Db2: string:= Req.Db.Replace('.sqlite', '-after.sqlite', [rfIgnoreCase]);
  var R: TC4Res:= FFx.IndexProj(Req.Project, Db2, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'reindex: ' + R.Out);
  var Index: TChartsIndex:= TChartsIndex.Create(Db2);
  var Model: TDataModuleModel:= TDataModuleModel.Create(Index);
  try
    var NewRep: TDataModuleReport:= Model.Find(E.NewModule);
    var OldRep: TDataModuleReport:= Model.Find(Req.Module);
    try
      Assert.IsNotNull(NewRep, 'the model finds ' + E.NewModule);
      Assert.IsNotNull(OldRep, 'the model still finds ' + Req.Module);
      var Names: TArray<string>:= nil;
      for var C: TDmComponent in NewRep.Components do
        Names:= Names + [C.Obj.Name];
      for var C: string in E.Part.Components do
        Assert.IsTrue(MatchText(C, Names), C + ' is in ' + E.NewModule);
      for var C: TDmComponent in OldRep.Components do
        Assert.IsFalse(MatchText(C.Obj.Name, E.Part.Components), 'left the old module: ' + C.Obj.Name);
      TFile.AppendAllText(Req.Db + '.summary.txt', 'reindexed: ' + E.NewModule + ' has ' + string.Join(',', Names) + #13#10,
        TEncoding.ASCII);
    finally
      OldRep.Free;
      NewRep.Free;
    end;
  finally
    Model.Free;
    Index.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d08SplitApplyTest);

end.
