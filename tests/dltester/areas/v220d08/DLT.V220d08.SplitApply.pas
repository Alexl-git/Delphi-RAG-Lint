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
    function Edits(const pDir: string; pPart: Integer = 1; const pNewName: string = ''; const pHash: string = ''): TObject;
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
    if (Length(pBytes) > 0) and (pBytes[0] = $FF) then ObjectResourceToText(Src, Txt)
    else if (Length(pBytes) > 3) and (pBytes[0] = Ord('T')) and (pBytes[1] = Ord('P')) then ObjectBinaryToText(Src, Txt)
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
    if not pB.ContainsKey(Pair.Key) or (pB[Pair.Key] <> Pair.Value) then pWhy:= pWhy + ' changed: ' + Pair.Key;
  Result:= pWhy = '';
end;

function Codes(const pE: TDmSplitEditSet): string;
begin
  Result:= '';
  for var R: TDmSplitRefusal in pE.Refusals do
    Result:= Result + R.Code + ' ';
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
  Result:= FFx.P(pSub);
  FFx.CopyFixture(FIXTURE, pSub);
  if pFile <> '' then
  begin
    var T: string:= TFile.ReadAllText(TPath.Combine(Result, pFile), TEncoding.ANSI);
    Assert.IsTrue(T.Contains(pFrom), 'the fixture has the text to replace: ' + pFrom);
    TFile.WriteAllText(TPath.Combine(Result, pFile), T.Replace(pFrom, pTo), TEncoding.ANSI);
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

function TDLV220d08SplitApplyTest.Edits(const pDir: string; pPart: Integer; const pNewName, pHash: string): TObject;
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
          Assert.IsTrue(B < 128, '7-bit: ' + F.Path);
    var After: TSnap:= Snapshot(Dir);
    try
      var Why: string;
      Assert.IsTrue(SameSnap(Before, After, Why), 'the edit set wrote nothing:' + Why);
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
      Assert.IsTrue(SameSnap(Before, After, Why), 'every old file byte- and mtime-equal:' + Why);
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
  var Box: TBox:= TBox(Edits(Dir, 3));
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

initialization
  TDUnitX.RegisterTestFixture(TDLV220d08SplitApplyTest);

end.
