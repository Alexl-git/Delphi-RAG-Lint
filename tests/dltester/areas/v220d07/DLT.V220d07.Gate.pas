unit DLT.V220d07.Gate;

/// <summary>The compile gate with CREATED files (2.2 D07), white box over ApplyGated on scratch copies of
/// fixtures\gn: a new data-module pair (.pas + .dfm, in a new folder) registered in the .dpr / .dproj is applied and
/// recovery.txt names the new files; the preview of the same request, applied to the originals, is the bytes on disk; a
/// new unit that does not compile rolls back -- the new files and their folder are gone, every old file is byte- and
/// mtime-equal, recovery.txt as before; a new path that exists (or is also a changed file) refuses file-exists before
/// any build, nothing written. Black box: extract-interface --own-unit --preview-json lists the new unit as created,
/// with the very text the plan writes, beside the files it edits.</summary>
/// <remarks>The build tests hold a TT4eDcc slot and pass (SKIP text) without rsvars.bat. Category v220d07.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e8.Common,
  DLT.T4e8.RefactLab;

type
  /// <summary>ApplyGated with NewFiles, and the preview of a created file through a verb.</summary>
  [TestFixture]
  [Category('v220d07')]
  TDLV220d07GateTest = class
  strict private
    FFx: TT4e8Fx;
    function CopyFixture(const pName: string): string;
  public
    /// <summary>Makes the scratch owner.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>New dm\GnDm.pas + dm\GnDm.dfm, .dpr uses `{GnDm}`, .dproj Form reference: applied, the bytes as asked,
    /// recovery.txt names both new files; the preview of the request applied to the originals = the bytes on disk.</summary>
    [Test] procedure CreatesAPairAndPreviewIsApply;
    /// <summary>The same pair with a new unit that does not compile: compile-error, rolled back, both new files and the dm
    /// folder gone, every old file byte- and mtime-equal, no recovery.txt left.</summary>
    [Test] procedure FailedBuildDeletesCreatedOnly;
    /// <summary>A new path that exists, or one also in Files: file-exists before any build, nothing written. Control: the
    /// first test applies the same request on a fresh path.</summary>
    [Test] procedure ExistingNewPathRefusesBeforeBuild;
    /// <summary>extract-interface --own-unit --preview-json: the new unit is a created file whose '+' lines are the plan's
    /// own_unit.text; the edited source unit, .dpr and .dproj are listed too, not created; nothing written.</summary>
    [Test] procedure OwnUnitPreviewListsTheCreatedFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.StrUtils,
  System.DateUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T4e.Dcc,
  DRagLint.Refactor.CompileGate,
  DRagLint.Refactor.Preview;

const
  CRLF = #13#10;
  FIXTURE = 'tests\dltester\areas\v220d07\fixtures\gn';
  EI2_FIXTURE = 'tests\dltester\areas\v210f26\fixtures\ei2';
  SKIP_TEXT = 'SKIP the build half: no rsvars.bat';
  DM_PAS =
    'unit GnDm;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  System.Classes;' + CRLF + CRLF + 'type' + CRLF +
    '  TGnDm = class(TDataModule)' + CRLF + '  end;' + CRLF + CRLF + 'var' + CRLF + '  DmGn: TGnDm;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF + '{$R *.dfm}' + CRLF + CRLF + 'end.' + CRLF;
  DM_BROKEN = 'procedure Broken;' + CRLF + 'begin' + CRLF + '  NoSuchIdentifierD07;' + CRLF + 'end;' + CRLF + CRLF;
  DM_DFM = 'object GnDm: TGnDm' + CRLF + '  Height = 150' + CRLF + '  Width = 215' + CRLF + 'end' + CRLF;

type
  TSnap = TDictionary<string, string>;

function NoGuid(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\{[0-9A-Fa-f-]{36}\}', '{GUID}');
end;

function Ansi(const pText: string): TBytes;
begin
  Result:= TEncoding.ANSI.GetBytes(pText);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function GateFile(const pPath: string; const pBytes: TBytes): TGateFile;
begin
  Result.Path:= pPath;
  Result.Bytes:= pBytes;
end;

{ every source file of the copy: path -> its text + its mtime (ISO 8601, ms) }
function Snapshot(const pDir: string): TSnap;
begin
  Result:= TSnap.Create;
  for var F: string in TDirectory.GetFiles(pDir) do
    if MatchStr(LowerCase(ExtractFileExt(F)), ['.pas', '.dpr', '.dproj', '.dfm', '.txt']) then
      Result.Add(LowerCase(F), TEncoding.ANSI.GetString(TFile.ReadAllBytes(F)) + '|' +
        DateToISO8601(TFile.GetLastWriteTimeUtc(F)));
end;

function SameSnap(pA, pB: TSnap; out pWhy: string): Boolean;
begin
  pWhy:= '';
  if pA.Count <> pB.Count then pWhy:= Format('%d files before, %d after', [pA.Count, pB.Count]);
  for var Pair in pA do
    if not pB.ContainsKey(Pair.Key) or (pB[Pair.Key] <> Pair.Value) then pWhy:= pWhy + ' changed: ' + Pair.Key;
  Result:= pWhy = '';
end;

function Request(const pDir: string; const pDmPas: string): TGateRequest;
var
  Dpr, Dproj: string;
begin
  Result:= Default(TGateRequest);
  Result.Project:= TPath.Combine(pDir, 'Gn.dproj');
  Result.Platform:= 'win64';
  Result.Verb:= 'v220d07';
  Result.Header:= '[v220d07] new data module GnDm';
  Result.LogDir:= TPath.Combine(pDir, '..\' + ExtractFileName(pDir) + '_logs');
  Dpr:= TFile.ReadAllText(TPath.Combine(pDir, 'Gn.dpr'), TEncoding.ANSI)
    .Replace('  GnMain in ''GnMain.pas'';', '  GnDm in ''dm\GnDm.pas'' {GnDm},' + CRLF + '  GnMain in ''GnMain.pas'';');
  Dproj:= TFile.ReadAllText(TPath.Combine(pDir, 'Gn.dproj'), TEncoding.ANSI)
    .Replace('<DCCReference Include="GnMain.pas"/>', '<DCCReference Include="GnMain.pas"/>' + CRLF +
      '        <DCCReference Include="dm\GnDm.pas">' + CRLF + '            <Form>GnDm</Form>' + CRLF +
      '            <FormType>dfm</FormType>' + CRLF + '            <DesignClass>TDataModule</DesignClass>' + CRLF +
      '        </DCCReference>');
  Result.Files:= [GateFile(TPath.Combine(pDir, 'Gn.dpr'), Ansi(Dpr)), GateFile(TPath.Combine(pDir, 'Gn.dproj'), Ansi(Dproj))];
  Result.NewFiles:= [GateFile(TPath.Combine(pDir, 'dm\GnDm.pas'), Ansi(pDmPas)),
    GateFile(TPath.Combine(pDir, 'dm\GnDm.dfm'), Ansi(DM_DFM))];
end;

function TDLV220d07GateTest.CopyFixture(const pName: string): string;
begin
  Result:= FFx.P(pName);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Result);
  TDirectory.CreateDirectory(TPath.Combine(FFx.P(''), pName + '_logs'));
end;

procedure TDLV220d07GateTest.SetupFixture;
begin
  FFx:= TT4e8Fx.Create('v220d07');
end;

procedure TDLV220d07GateTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV220d07GateTest.CreatesAPairAndPreviewIsApply;
var
  Applied: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir:= CopyFixture('pair');
  var Req:= Request(Dir, DM_PAS);
  { the preview first: it writes nothing }
  var P: TRefactorPreview:= TRefactorPreview.Make('v220d07', 'GnDm', 'x --apply');
  for var F in Req.NewFiles do PreviewAddCreate(P, F.Path, F.Bytes);
  for var F in Req.Files do PreviewAddRewrite(P, F.Path, F.Bytes);
  Assert.IsFalse(P.IsRefused, P.Refusal.Reason);
  Assert.AreEqual<Int64>(4, Length(P.Files), 'four preview files');
  var Olds:= TDictionary<string, string>.Create;
  try
    for var F in P.Files do
      Olds.Add(F.Path, if F.Created then '' else TFile.ReadAllText(F.Path, TEncoding.ANSI));
    Assert.IsFalse(TDirectory.Exists(TPath.Combine(Dir, 'dm')), 'the preview made no folder');
    var O: TGateOutcome;
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
    try
      O:= ApplyGated(Req);
    finally
      Held:= nil;
    end;
    Assert.IsTrue(O.Applied, O.Refusal + ': ' + O.Detail);
    for var F in Req.NewFiles do Assert.IsTrue(SameBytes(F.Bytes, TFile.ReadAllBytes(F.Path)), 'new file bytes: ' + F.Path);
    for var F in Req.Files do Assert.IsTrue(SameBytes(F.Bytes, TFile.ReadAllBytes(F.Path)), 'changed file bytes: ' + F.Path);
    var Rec:= TFile.ReadAllText(TPath.Combine(Dir, 'recovery.txt'));
    Assert.IsTrue(Rec.Contains('new: ' + TPath.Combine(Dir, 'dm\GnDm.pas') + ' (delete it to undo)'), Rec);
    Assert.IsTrue(Rec.Contains('new: ' + TPath.Combine(Dir, 'dm\GnDm.dfm')), Rec);
    { preview == apply: each file's hunks applied to its original are the written bytes }
    for var F in P.Files do
    begin
      Assert.IsTrue(TryApplyPreviewHunks(Olds[F.Path], F.Hunks, F.LineBreak, Applied, F.Created), 'applies: ' + F.Path);
      Assert.IsTrue(SameBytes(Ansi(Applied), TFile.ReadAllBytes(F.Path)), 'preview = apply: ' + F.Path);
    end;
  finally
    Olds.Free;
  end;
end;

procedure TDLV220d07GateTest.FailedBuildDeletesCreatedOnly;
var
  Why: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir:= CopyFixture('rollback');
  var Before:= Snapshot(Dir);
  try
    var Req:= Request(Dir, DM_PAS.Replace('{$R *.dfm}' + CRLF + CRLF, '{$R *.dfm}' + CRLF + CRLF + DM_BROKEN));
    var O: TGateOutcome;
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
    try
      O:= ApplyGated(Req);
    finally
      Held:= nil;
    end;
    Assert.IsFalse(O.Applied, 'not applied');
    Assert.AreEqual<string>(CGateCompileError, O.Refusal, O.Detail);
    Assert.IsTrue(O.RolledBack, 'rolled back: ' + O.Detail);
    Assert.IsFalse(TFile.Exists(TPath.Combine(Dir, 'dm\GnDm.pas')), 'the new .pas is gone');
    Assert.IsFalse(TFile.Exists(TPath.Combine(Dir, 'dm\GnDm.dfm')), 'the new .dfm is gone');
    Assert.IsFalse(TDirectory.Exists(TPath.Combine(Dir, 'dm')), 'the folder made for them is gone');
    var After:= Snapshot(Dir);
    try
      Assert.IsTrue(SameSnap(Before, After, Why), 'every old file byte- and mtime-equal:' + Why);
    finally
      After.Free;
    end;
    Assert.AreEqual<Int64>(0, Length(TDirectory.GetFiles(Dir, '*.BCK*')), 'the backups are removed with the rollback');
  finally
    Before.Free;
  end;
end;

procedure TDLV220d07GateTest.ExistingNewPathRefusesBeforeBuild;
var
  Why: string;
begin
  var Dir:= CopyFixture('exists');
  TDirectory.CreateDirectory(TPath.Combine(Dir, 'dm'));
  TFile.WriteAllText(TPath.Combine(Dir, 'dm\GnDm.dfm'), 'hand-made', TEncoding.ANSI);
  var Before:= Snapshot(Dir);
  try
    var O:= ApplyGated(Request(Dir, DM_PAS));
    Assert.AreEqual<string>(CGateFileExists, O.Refusal, O.Detail);
    Assert.IsFalse(O.Applied, 'not applied');
    Assert.IsFalse(O.BeforeBuilt, 'no build ran');
    Assert.AreEqual<Int64>(0, Length(O.Tx.Written), 'nothing written');
    Assert.IsFalse(TFile.Exists(TPath.Combine(Dir, 'dm\GnDm.pas')), 'the other new file was not written');
    Assert.AreEqual<string>('hand-made', TFile.ReadAllText(TPath.Combine(Dir, 'dm\GnDm.dfm')), 'the existing file is untouched');
    var After:= Snapshot(Dir);
    try
      Assert.IsTrue(SameSnap(Before, After, Why), 'nothing changed:' + Why);
    finally
      After.Free;
    end;
    { a new path that is also a changed file }
    var Req:= Request(Dir, DM_PAS);
    Req.NewFiles:= [GateFile(TPath.Combine(Dir, 'Gn.dpr'), Ansi('program Gn;'))];
    var O2:= ApplyGated(Req);
    Assert.AreEqual<string>(CGateFileExists, O2.Refusal, O2.Detail);
    Assert.IsFalse(O2.BeforeBuilt, 'no build ran (also changed)');
  finally
    Before.Free;
  end;
end;

procedure TDLV220d07GateTest.OwnUnitPreviewListsTheCreatedFile;
begin
  var Lab:= TT4e8Refact.Create(FFx, EI2_FIXTURE, 'Ei2.dproj');
  try
    var Proj:= Lab.NewProject('ei2');
    var Hash:= TT4e8Refact.TreeHash(Proj.Dir);
    var Base: TArray<string>:= ['extract-interface', '--db', Proj.Db, '--project', Proj.Proj, '--library-db', 'none',
      '--class', 'TCircle,TSquare', '--name', 'IShape', '--own-unit', 'Ei2ShapeIntf'];
    var Plan: TC4Res:= Lab.RunJson(Base + ['--format', 'json', '--plan']);
    Assert.AreEqual(0, Plan.Code, Plan.Out);
    var UnitText:= TT4e8Refact.Str(Plan.J, 'own_unit.text');
    Assert.IsTrue(UnitText.Contains('IShape = interface'), 'control: the plan has the new unit: ' + UnitText);
    var Pv: TC4Res:= Lab.RunJson(Base + ['--preview-json']);
    Assert.AreEqual(0, Pv.Code, Pv.Out);
    var Files:= TT4e8Refact.Arr(Pv.J, 'files');
    Assert.IsNotNull(Files, Pv.Out);
    var Created:= 0;
    var Names:= '';
    for var V: TJSONValue in Files do
    begin
      var Path:= V.GetValue<string>('path');
      Names:= Names + ExtractFileName(Path) + ' ';
      if TJSONObject(V).GetValue('created') is not TJSONTrue then Continue;
      Inc(Created);
      Assert.IsTrue(Path.EndsWith('\Ei2ShapeIntf.pas', True), Path);
      var Hunks:= V.GetValue<TJSONArray>('hunks');
      Assert.AreEqual(1, Hunks.Count, 'one hunk');
      var Applied: string;
      var H: TPreviewHunk:= Default(TPreviewHunk);
      H.OldStart:= Hunks.Items[0].GetValue<Integer>('old_start');
      H.OldLines:= Hunks.Items[0].GetValue<Integer>('old_lines');
      H.NewStart:= Hunks.Items[0].GetValue<Integer>('new_start');
      H.NewLines:= Hunks.Items[0].GetValue<Integer>('new_lines');
      H.Text    := Hunks.Items[0].GetValue<string>('text');
      Assert.IsTrue(TryApplyPreviewHunks('', [H], V.GetValue<string>('line_break'), Applied, True), 'applies');
      { the GUID is fresh per run: compare without it }
      Assert.AreEqual(NoGuid(UnitText), NoGuid(Applied), 'the created text is the plan''s');
    end;
    Assert.AreEqual(1, Created, 'one created file: ' + Names);
    for var Tail in ['Ei2Shapes.pas ', 'Ei2.dpr ', 'Ei2.dproj '] do
      Assert.IsTrue(Names.Contains(Tail), 'listed: ' + Tail + ' in ' + Names);
    Assert.AreEqual(Hash, TT4e8Refact.TreeHash(Proj.Dir), 'the preview wrote nothing');
  finally
    Lab.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d07GateTest);

end.
