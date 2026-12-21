unit DLT.V210refprev.Verbs;

/// <summary>refactor-preview/1 through the engine (2.1 F01): every wired verb prints the document for --preview-json on a
/// fixture, matching its golden hunks, writing nothing; the preview applied to the original is the bytes --apply writes;
/// a verb refusal and a stale file give `refused` with files = [] and exit 2; a verb that is not wired refuses the flag.</summary>
/// <remarks>Fixtures: tests\fixtures\refactor\refprev (rename, safe-delete, extract-method, create-enum-helper, unwith) and
/// the lazyinit / extractiface / narrowparam fixtures, copied and indexed in a scratch folder. Golden files:
/// golden\&lt;verb&gt;.txt beside this unit (paths relative to the copy); a mismatch writes &lt;verb&gt;.actual.txt there.
/// rename needs the platform library (its proof refuses without one): skipped with a message when it is missing.
/// RED: the 2.0 engine answers every --preview-json with error[unknown-flag]. Category v210refprev.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>--preview-json per verb.</summary>
  [TestFixture]
  [Category('v210refprev')]
  TDLV210RefPrevVerbsTest = class
  strict private
    FWork: string;
    function Copy(const pFixture, pName, pDproj: string): string;
    function Run(const pDir: string; const pArgs: array of string): TDLProcResult;
    procedure CheckGolden(const pVerb, pDir: string; const pArgs: array of string);
    procedure CheckByteEqual(const pName: string; const pPreviewArgs, pApplyArgs: array of string);
  public
    /// <summary>Copies and indexes the fixtures.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>create-enum-helper: golden preview, nothing written.</summary>
    [Test] procedure EnumHelperGolden;
    /// <summary>safe-delete: golden preview, nothing written.</summary>
    [Test] procedure SafeDeleteGolden;
    /// <summary>extract-method: golden preview, nothing written.</summary>
    [Test] procedure ExtractMethodGolden;
    /// <summary>unwith: golden preview, nothing written.</summary>
    [Test] procedure UnwithGolden;
    /// <summary>rename: golden preview, nothing written (needs the platform library).</summary>
    [Test] procedure RenameGolden;
    /// <summary>lazy-init: golden preview, nothing written.</summary>
    [Test] procedure LazyInitGolden;
    /// <summary>extract-interface: golden preview, nothing written.</summary>
    [Test] procedure ExtractInterfaceGolden;
    /// <summary>narrow-param: golden preview, nothing written.</summary>
    [Test] procedure NarrowParamGolden;
    /// <summary>Preview hunks on the original = the bytes --apply --no-compile-gate writes (create-enum-helper, safe-delete, extract-method).</summary>
    [Test] procedure PreviewIsApplyBytes;
    /// <summary>A verb refusal: extract-method on a partial statement is refused with its code, files = [], exit 2.</summary>
    [Test] procedure VerbRefusalIsRefusedPreview;
    /// <summary>A file changed after indexing: rename refuses stale-file, files = []; the unchanged copy previews (positive control: RenameGolden).</summary>
    [Test] procedure StaleFileRefuses;
    /// <summary>A verb without the contract refuses --preview-json as an unknown argument.</summary>
    [Test] procedure OtherVerbRefusesFlag;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Temp,
  DLT.T3s1.Common,
  DRagLint.Refactor.TextEdit,
  DRagLint.Refactor.Preview;

const
  FX = 'tests\fixtures\refactor\';
  AREA = 'tests\dltester\areas\v210refprev\golden\';
  LIB_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';
  EXIT_REFUSED = 2;

function TreeHash(const pDir: string): string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(pDir, '*.*', TSearchOption.soAllDirectories) do
    if not F.Contains('.sqlite') then
      Result:= Result + ExtractRelativePath(IncludeTrailingPathDelimiter(pDir), F) + '=' + THashSHA1.GetHashStringFromFile(F) + #10;
end;

function ParseDoc(const pOut: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pOut);
  if Result = nil then raise Exception.Create('not JSON: ' + pOut);  // dl:ok raise-bare-exception -- test abort, the message is the contract
end;

{ path relative to the copy + @@ header + hunk text, per file: the golden form }
function Normalized(pDoc: TJSONValue; const pDir: string): string;
begin
  Result:= '';
  for var F: TJSONValue in pDoc.GetValue<TJSONArray>('files') do
  begin
    Result:= Result + 'file ' + ExtractRelativePath(IncludeTrailingPathDelimiter(pDir), F.GetValue<string>('path')) + ' ' +
      F.GetValue<string>('encoding') + ' ' + F.GetValue<string>('line_break') + #10;
    for var H: TJSONValue in F.GetValue<TJSONArray>('hunks') do
      Result:= Result + Format('@@ -%d,%d +%d,%d @@', [H.GetValue<Integer>('old_start'), H.GetValue<Integer>('old_lines'),
        H.GetValue<Integer>('new_start'), H.GetValue<Integer>('new_lines')]) + #10 + H.GetValue<string>('text') + #10;
  end;
end;

function TDLV210RefPrevVerbsTest.Run(const pDir: string; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TT3.Exe, pArgs, pDir);
end;

function TDLV210RefPrevVerbsTest.Copy(const pFixture, pName, pDproj: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDirectory.Copy(TDLPaths.Repo(FX + pFixture), Result);
  var R: TDLProcResult:= Run(Result, ['index', '--project', TPath.Combine(Result, pDproj), '--db', TPath.Combine(Result, 'p.sqlite'),
    '--library-db', 'none']);
  if R.ExitCode <> 0 then raise Exception.Create('fixture ' + pName + ': index exit ' + IntToStr(R.ExitCode));  // dl:ok raise-bare-exception -- fixture abort
end;

procedure TDLV210RefPrevVerbsTest.SetupFixture;
begin
  FWork:= TDLTemp.NewTestDir('V210RefPrev', 'verbs');
  Copy('refprev', 'prev', 'RpProj.dproj');
  Copy('lazyinit', 'lazy', 'LiProj.dproj');
  Copy('extractiface', 'iface', 'EiProj.dproj');
  Copy('narrowparam', 'narrow', 'NarrowParam.dproj');
end;

procedure TDLV210RefPrevVerbsTest.TearDownFixture;
begin
  if TDirectory.Exists(FWork) then TDirectory.Delete(FWork, True);
end;

procedure TDLV210RefPrevVerbsTest.CheckGolden(const pVerb, pDir: string; const pArgs: array of string);
begin
  var Dir: string:= TPath.Combine(FWork, pDir);
  var Before: string:= TreeHash(Dir);
  var R: TDLProcResult:= Run(Dir, pArgs);
  Assert.AreEqual(0, R.ExitCode, pVerb + ': exit; ' + R.Both);
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    Assert.AreEqual(REFACTOR_PREVIEW_SCHEMA, Doc.GetValue<string>('schema'));
    Assert.AreEqual(pVerb, Doc.GetValue<string>('verb'));
    Assert.IsNull(Doc.FindValue('refused'), pVerb + ': not refused');
    Assert.IsTrue(Doc.GetValue<string>('apply_cmd').Contains(' --apply'), 'apply_cmd: ' + Doc.GetValue<string>('apply_cmd'));
    var Got: string:= Normalized(Doc, Dir);
    Assert.IsTrue(Got <> '', pVerb + ': at least one file');
    var GoldPath: string:= TDLPaths.Repo(AREA + pVerb + '.txt');
    var Want: string:= if TFile.Exists(GoldPath) then TFile.ReadAllText(GoldPath).Replace(#13#10, #10) else '';
    if Got <> Want then TFile.WriteAllText(TDLPaths.Repo(AREA + pVerb + '.actual.txt'), Got);
    Assert.AreEqual(Want, Got, pVerb + ': golden (see ' + pVerb + '.actual.txt)');
  finally
    Doc.Free;
  end;
  Assert.AreEqual(Before, TreeHash(Dir), pVerb + ': the preview wrote nothing');
end;

procedure TDLV210RefPrevVerbsTest.EnumHelperGolden;
begin
  CheckGolden('create-enum-helper', 'prev', ['create-enum-helper', '--qname', 'RpUnit.TRpColor', '--db', 'p.sqlite',
    '--preview-json']);
end;

procedure TDLV210RefPrevVerbsTest.SafeDeleteGolden;
begin
  CheckGolden('safe-delete', 'prev', ['safe-delete', '--name', 'RpUnit.RpDead', '--db', 'p.sqlite', '--preview-json']);
end;

procedure TDLV210RefPrevVerbsTest.ExtractMethodGolden;
begin
  CheckGolden('extract-method', 'prev', ['extract-method', '--file', TPath.Combine(FWork, 'prev\RpUnit.pas'), '--from-line', '37',
    '--to-line', '38', '--name', 'RpAdd', '--db', 'p.sqlite', '--preview-json']);
end;

procedure TDLV210RefPrevVerbsTest.UnwithGolden;
begin
  CheckGolden('unwith', 'prev', ['unwith', '--in', TPath.Combine(FWork, 'prev\RpUnit.pas'), '--line', '39', '--db', 'p.sqlite',
    '--library-db', 'none', '--project', TPath.Combine(FWork, 'prev\RpProj.dproj'), '--preview-json']);
end;

procedure TDLV210RefPrevVerbsTest.RenameGolden;
begin
  if not TFile.Exists(LIB_DB) then
  begin
    Assert.Pass('SKIP: no platform library ' + LIB_DB + ' (the rename proof refuses without one)');
    Exit;
  end;
  CheckGolden('rename', 'prev', ['rename', '--qname', 'RpUnit.RpOldName', '--to', 'RpNewName', '--db', 'p.sqlite', '--library-db',
    LIB_DB, '--preview-json']);
end;

procedure TDLV210RefPrevVerbsTest.LazyInitGolden;
begin
  CheckGolden('lazy-init', 'lazy', ['lazy-init', '--unit', 'LiHeavy', '--db', 'p.sqlite', '--library-db', 'none', '--project',
    TPath.Combine(FWork, 'lazy\LiProj.dproj'), '--preview-json']);
end;

procedure TDLV210RefPrevVerbsTest.ExtractInterfaceGolden;
begin
  CheckGolden('extract-interface', 'iface', ['extract-interface', '--class', 'TEiWidget', '--db', 'p.sqlite', '--library-db', 'none',
    '--project', TPath.Combine(FWork, 'iface\EiProj.dproj'), '--preview-json']);
end;

procedure TDLV210RefPrevVerbsTest.NarrowParamGolden;
begin
  CheckGolden('narrow-param', 'narrow', ['narrow-param', '--routine', 'NpUse.THost.ViaBase', '--db', 'p.sqlite', '--library-db',
    'none', '--project', TPath.Combine(FWork, 'narrow\NarrowParam.dproj'), '--preview-json']);
end;

procedure TDLV210RefPrevVerbsTest.CheckByteEqual(const pName: string; const pPreviewArgs, pApplyArgs: array of string);
begin
  var Dir: string:= Copy('refprev', pName, 'RpProj.dproj');
  var R: TDLProcResult:= Run(Dir, pPreviewArgs);
  Assert.AreEqual(0, R.ExitCode, pName + ' preview: ' + R.Both);
  var Expect: TDictionary<string, TBytes>:= TDictionary<string, TBytes>.Create;
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    for var F: TJSONValue in Doc.GetValue<TJSONArray>('files') do
    begin
      var Path: string:= F.GetValue<string>('path');
      var Old, New: string;
      var Fmt: TTextFileFormat:= TTextFileFormat.ReadFile(Path, Old);
      var Hunks: TArray<TPreviewHunk>:= nil;
      for var H: TJSONValue in F.GetValue<TJSONArray>('hunks') do
      begin
        var PH: TPreviewHunk;
        PH.OldStart:= H.GetValue<Integer>('old_start');
        PH.OldLines:= H.GetValue<Integer>('old_lines');
        PH.NewStart:= H.GetValue<Integer>('new_start');
        PH.NewLines:= H.GetValue<Integer>('new_lines');
        PH.Text:= H.GetValue<string>('text');
        Hunks:= Hunks + [PH];
      end;
      Assert.IsTrue(TryApplyPreviewHunks(Old, Hunks, F.GetValue<string>('line_break'), New), pName + ': hunks apply');
      Expect.Add(Path, Fmt.Encode(New));
    end;
    Assert.IsTrue(Expect.Count > 0, pName + ': a file to compare');
    R:= Run(Dir, pApplyArgs);
    Assert.AreEqual(0, R.ExitCode, pName + ' apply: ' + R.Both);
    for var Pair: TPair<string, TBytes> in Expect do
      Assert.AreEqual<TBytes>(Pair.Value, TFile.ReadAllBytes(Pair.Key), pName + ': preview = apply bytes for ' + Pair.Key);
  finally
    Doc.Free;
    Expect.Free;
  end;
end;

procedure TDLV210RefPrevVerbsTest.PreviewIsApplyBytes;
begin
  CheckByteEqual('be-enum', ['create-enum-helper', '--qname', 'RpUnit.TRpColor', '--db', 'p.sqlite', '--preview-json'],
    ['create-enum-helper', '--qname', 'RpUnit.TRpColor', '--db', 'p.sqlite', '--apply', '--no-compile-gate', '--no-backup']);
  CheckByteEqual('be-del', ['safe-delete', '--name', 'RpUnit.RpDead', '--db', 'p.sqlite', '--preview-json'],
    ['safe-delete', '--name', 'RpUnit.RpDead', '--db', 'p.sqlite', '--apply', '--no-compile-gate', '--no-backup']);
  var U: string:= TPath.Combine(FWork, 'be-ext\RpUnit.pas');
  CheckByteEqual('be-ext', ['extract-method', '--file', U, '--from-line', '37', '--to-line', '38', '--name', 'RpAdd', '--db',
    'p.sqlite', '--preview-json'], ['extract-method', '--file', U, '--from-line', '37', '--to-line', '38', '--name', 'RpAdd',
    '--db', 'p.sqlite', '--apply', '--no-compile-gate', '--no-backup']);
end;

procedure TDLV210RefPrevVerbsTest.VerbRefusalIsRefusedPreview;
begin
  var Dir: string:= TPath.Combine(FWork, 'prev');
  var R: TDLProcResult:= Run(Dir, ['extract-method', '--file', TPath.Combine(Dir, 'RpUnit.pas'), '--from-line', '37', '--to-line',
    '41', '--name', 'RpBad', '--db', 'p.sqlite', '--preview-json']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    Assert.AreEqual('extract-method-refused', Doc.GetValue<string>('refused.code'));
    Assert.IsTrue(Doc.GetValue<string>('refused.reason') <> '', 'a reason');
    Assert.AreEqual(0, Doc.GetValue<TJSONArray>('files').Count, 'refused: files = []');
  finally
    Doc.Free;
  end;
end;

procedure TDLV210RefPrevVerbsTest.StaleFileRefuses;
begin
  if not TFile.Exists(LIB_DB) then
  begin
    Assert.Pass('SKIP: no platform library ' + LIB_DB);
    Exit;
  end;
  var Dir: string:= Copy('refprev', 'stale', 'RpProj.dproj');
  var U: string:= TPath.Combine(Dir, 'RpUnit.pas');
  TFile.WriteAllText(U, '{ moved }'#13#10 + TFile.ReadAllText(U), TEncoding.ANSI);  // every ref one line lower than indexed
  var R: TDLProcResult:= Run(Dir, ['rename', '--qname', 'RpUnit.RpOldName', '--to', 'RpNewName', '--db', 'p.sqlite', '--library-db',
    LIB_DB, '--preview-json']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    Assert.AreEqual(PREVIEW_REFUSE_STALE_FILE, Doc.GetValue<string>('refused.code'));
    Assert.AreEqual(0, Doc.GetValue<TJSONArray>('files').Count, 'refused: files = []');
  finally
    Doc.Free;
  end;
end;

procedure TDLV210RefPrevVerbsTest.OtherVerbRefusesFlag;
begin
  var R: TDLProcResult:= Run(TPath.Combine(FWork, 'prev'), ['find-unit', '--name', 'TRpColor', '--db', 'p.sqlite', '--preview-json']);
  Assert.AreNotEqual(0, R.ExitCode);
  Assert.IsTrue(R.Both.Contains('unknown-flag'), R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RefPrevVerbsTest);

end.
