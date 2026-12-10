unit DLT.T4fs9.RegisterProjectGuard;

/// <summary>Twin of run_register_project_guard.ps1 (1.68 DTEST4F slice 9): `register-project` adds a NEW project to the index manifest as a DRY RUN by default (reports, names both manifest copies, writes nothing), refuses an already-owned project even with --apply, and with --apply writes EVERY manifest copy (dll-win64 and dll-win32 stay byte-identical), keeps the pre-existing section, a key the reader does not model (_comment) and the settings, and the registered section can then be indexed (`index --all --only Thing` builds the DB and `query --name Answer` answers from it).</summary>
/// <remarks>Twin of run_register_project_guard.ps1, check for check (17 labels, loop-free; the last label runs only when the index built the database, as in the runner). Everything happens in a scratch install under the TC4Fx folder: two sibling engine dirs with their own manifest copy, the private engine's exe and dll files copied into dll-win64 (the engine locates its manifest beside itself). Every engine call is a spawned process (stdout + stderr merged). The real manifests are never read or written. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_register_project_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9RegisterProjectGuardTest = class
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
    procedure T9RegisterCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdStaged = 'scratch engine staged';
  IdIdent = 'the two manifest copies start identical';
  IdDryName = 'dry run names the section it would add';
  IdDryBoth = 'dry run names BOTH manifest copies';
  IdDryNone = 'dry run wrote NOTHING';
  IdOwnReg = 'an owned project is reported as already registered';
  IdOwnName = 'and it names the owning section';
  IdOwnNone = 'and it wrote NOTHING even with --apply';
  IdAppRep = 'apply reports the section as registered';
  IdAppBoth = 'BOTH copies changed';
  IdAppSame = 'and they are still byte-identical to each other';
  IdSecNew = 'the new section is present';
  IdSecOld = 'the pre-existing section survived';
  IdKeyKept = 'a key the READER does not model survived the write';
  IdSetKept = 'settings survived the write';
  IdDbBuilt = 'index --all --only <Section> built the database';
  IdDbAnswer = 'and the index answers a symbol from that project';
  UnitThing = 'unit uThing;'#10'interface'#10'const'#10'  Answer = 42;'#10'implementation'#10'end.'#10;
  DprThing = 'program Thing;'#10'uses'#10'  uThing in ''uThing.pas'';'#10'begin'#10'end.'#10;
  DprOwned = 'program Owned;'#10'begin'#10'end.'#10;
  ManifestFmt = '{'#13#10 +
    '  "_comment": "a key the reader does not model -- it must survive a write",'#13#10 +
    '  "settings": { "defaultPlatform": "Win64" },'#13#10 +
    '  "indexes": {'#13#10 +
    '    "outDir": "%s",'#13#10 +
    '    "sections": ['#13#10 +
    '      { "name": "AlreadyOwned", "include": ["%s"] }'#13#10 +
    '    ]'#13#10 +
    '  }'#13#10 +
    '}'#13#10;

function Sha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

function Esc(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

{ The sections of a manifest file with the given name. }
function SectionCount(const pManifest, pName: string): Integer;
begin
  Result:= 0;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pManifest));
  try
    var Ix: TJSONValue:= nil;
    if J is TJSONObject then
      Ix:= TJSONObject(J).GetValue('indexes');
    var Secs: TJSONValue:= nil;
    if Ix is TJSONObject then
      Secs:= TJSONObject(Ix).GetValue('sections');
    if Secs is TJSONArray then
      for var S: TJSONValue in TJSONArray(Secs) do
        if (S is TJSONObject) and (TJSONObject(S).GetValue('name') <> nil) and (TJSONObject(S).GetValue('name').Value = pName) then
          Inc(Result);
  finally
    J.Free;
  end;
end;

procedure TDLT4fs9RegisterProjectGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-regproj');
  try
    var Work: string:= Fx.Work;
    var E64: string:= Fx.P('third_party\dll-win64');
    var E32: string:= Fx.P('third_party\dll-win32');
    TDirectory.CreateDirectory(E64);
    TDirectory.CreateDirectory(E32);
    Fx.Put('proj\uThing.pas', UnitThing);
    Fx.Put('proj\Thing.dpr', DprThing);
    var ProjFile: string:= Fx.P('proj\Thing.dpr');
    Fx.Put('owned\Owned.dpr', DprOwned);
    var OwnedFile: string:= Fx.P('owned\Owned.dpr');
    var M64: string:= TPath.Combine(E64, 'drag-lint.json');
    var M32: string:= TPath.Combine(E32, 'drag-lint.json');
    var Manifest: string:= Format(ManifestFmt, [Esc(Work), Esc(OwnedFile)]);
    TFile.WriteAllText(M64, Manifest, TEncoding.ASCII);
    TFile.WriteAllText(M32, Manifest, TEncoding.ASCII);

    // the engine must run FROM the scratch dir (it locates manifests beside itself): copy the exes and dlls
    var EngDir: string:= ExtractFilePath(TT3.Exe);
    for var F: string in TDirectory.GetFiles(EngDir) do
      if SameText(TPath.GetExtension(F), '.exe') or SameText(TPath.GetExtension(F), '.dll') then
        TFile.Copy(F, TPath.Combine(E64, ExtractFileName(F)), True);
    var Scratch: string:= TPath.Combine(E64, 'drag-lint.exe');
    FRec.Add(IdStaged, TFile.Exists(Scratch), Scratch);
    var Before64: string:= Sha(M64);
    FRec.Add(IdIdent, Sha(M64) = Sha(M32));

    // DRY RUN BY DEFAULT
    var Dry: string:= TDLProcess.Run(Scratch, ['register-project', ProjFile], Work).Both;
    FRec.Add(IdDryName, ContainsText(Dry, 'WOULD register section "Thing"'), Dry);
    FRec.Add(IdDryBoth, ContainsText(Dry, 'dll-win64') and ContainsText(Dry, 'dll-win32'), Dry);
    FRec.Add(IdDryNone, (Sha(M64) = Before64) and (Sha(M32) = Before64), 'both copies unchanged');

    // REFUSAL
    var Own: string:= TDLProcess.Run(Scratch, ['register-project', OwnedFile, '--apply'], Work).Both;
    FRec.Add(IdOwnReg, ContainsText(Own, 'already registered'), Own);
    FRec.Add(IdOwnName, ContainsText(Own, 'AlreadyOwned'), Own);
    FRec.Add(IdOwnNone, (Sha(M64) = Before64) and (Sha(M32) = Before64));

    // APPLY: every copy, or none
    var App: string:= TDLProcess.Run(Scratch, ['register-project', ProjFile, '--apply'], Work).Both;
    FRec.Add(IdAppRep, ContainsText(App, 'registered section "Thing"'), App);
    FRec.Add(IdAppBoth, (Sha(M64) <> Before64) and (Sha(M32) <> Before64));
    FRec.Add(IdAppSame, Sha(M64) = Sha(M32), 'a split manifest is the defect this guards');
    FRec.Add(IdSecNew, SectionCount(M64, 'Thing') = 1);
    FRec.Add(IdSecOld, SectionCount(M64, 'AlreadyOwned') = 1);
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M64));
    try
      FRec.Add(IdKeyKept, (Doc is TJSONObject) and (TJSONObject(Doc).GetValue('_comment') <> nil), 'the _comment block');
      var Settings: TJSONValue:= nil;
      if Doc is TJSONObject then
        Settings:= TJSONObject(Doc).GetValue('settings');
      FRec.Add(IdSetKept, (Settings is TJSONObject) and (TJSONObject(Settings).GetValue('defaultPlatform') <> nil)
        and (TJSONObject(Settings).GetValue('defaultPlatform').Value = 'Win64'));
    finally
      Doc.Free;
    end;

    // THE POINT: the registered project can now be indexed
    TDLProcess.Run(Scratch, ['index', '--all', '--only', 'Thing'], Work);
    var Db: string:= TT4fDb.Guard(Fx.P('proj\_D-RAG\Thing.sqlite'));
    FRec.Add(IdDbBuilt, TFile.Exists(Db), 'db=' + Db);
    if TFile.Exists(Db) then
    begin
      var Q: string:= TDLProcess.Run(Scratch, ['query', '--name', 'Answer', '--db', Db, '--json'], Work).Both;
      FRec.Add(IdDbAnswer, C4Rx(Q, '"name"\s*:\s*"Answer"'), 'const Answer: ' + Q);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9RegisterProjectGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9RegisterProjectGuardTest.T9RegisterCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T9RegisterCheck', [IdStaged, IdIdent, IdDryName, IdDryBoth, IdDryNone, IdOwnReg, IdOwnName, IdOwnNone, IdAppRep, IdAppBoth, IdAppSame, IdSecNew, IdSecOld,
    IdKeyKept, IdSetKept, IdDbBuilt, IdDbAnswer]);
  TDUnitX.RegisterTestFixture(TDLT4fs9RegisterProjectGuardTest);

end.
