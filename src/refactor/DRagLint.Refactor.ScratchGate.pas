unit DRagLint.Refactor.ScratchGate;

// ---------------------------------------------------------------------------
// The gate of a NEW, design-stage rewrite: the rewrite builds on a mirror of the project BEFORE it reaches the tree, then
// goes through the ordinary compile gate. Spec: docs\superpowers\specs\2026-11-06-extract-interface-lazy-init.md
// ---------------------------------------------------------------------------

interface

uses
  FireDAC.Comp.Client,
  DRagLint.Refactor.CompileGate;  // dl:ok uses-global-census@4ebc -- the CompileGate globals travel with the gated refactor verbs by design (R3 / G3P compile gate)

const
  /// <summary>Refusal kind: the files have no common folder (two drives), so no mirror keeps their relative paths.</summary>
  CScratchUnavailable = 'scratch-unavailable';
  /// <summary>Refusal kind: the mirror builds without the rewrite and fails with it.</summary>
  CScratchCompileError = 'scratch-compile-error';
  /// <summary>Refusal kind: the mirror does not build even without the rewrite: the mirror cannot prove anything.</summary>
  CScratchUnusable = 'scratch-unusable';

/// <summary>Builds a rewrite on a scratch mirror of the project and, only when that passes, hands it to ApplyGated.</summary>
/// <param name="pConn">The project index: its `files` rows name the folders to mirror.</param>
/// <param name="pReq">The rewrite. LogDir is the scratch: the mirror lives in it, it must not exist or may be empty.</param>
/// <returns>The gate's outcome; Refusal is one of the CScratch* kinds when the mirror refused, in which case nothing in the
/// tree was written and Detail names the first dcc line.</returns>
/// <exception cref="EInOutError"><!-- drag-lint:auto exc -->via DRagLint.Refactor.CompileGate.ApplyGated: nothing staged for %s</exception>
/// <remarks>
/// The mirror is the project's folder plus every folder holding an indexed file, source and resource extensions only,
/// under their common ancestor. Output folders are forced into the scratch on the msbuild line, so an absolute output path
/// in the project cannot overwrite its real exe. A unit reached by an absolute search path builds from the original: that is
/// why ApplyGated still follows. Never raises for a build or copy failure. Not thread-safe (the gate's globals).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.VerbShape.ApplyOneFileThroughScratch (DRagLint.Refactor.VerbShape.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.Refactor.CompileGate.ApplyGated, DRagLint.Refactor.CompileGate.CompilerAvailable, DRagLint.Refactor.ScratchGate.BuildMirror, DRagLint.Refactor.ScratchGate.FoldersToMirror, DRagLint.Refactor.ScratchGate.MirrorProject, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetEnumerator, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, System.SysUtils.IncludeTrailingPathDelimiter</para>
/// <para>Returns: Default(TGateOutcome); ApplyGated(pReq)</para>
/// <para>Catches: ECompileGateCancelled (swallowed); Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.ApplyGated"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.CompilerAvailable"/>
/// <seealso cref="DRagLint.Refactor.ScratchGate.BuildMirror"/>
/// <seealso cref="DRagLint.Refactor.ScratchGate.FoldersToMirror"/>
/// <seealso cref="DRagLint.Refactor.ScratchGate.MirrorProject"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyThroughScratch(pConn: TFDConnection; const pReq: TGateRequest): TGateOutcome;

/// <summary>GATE-B (1.66): proves a rewrite on a scratch mirror of the project and NEVER writes the tree: the mirror goes
/// through the ordinary compile gate (ApplyGated: build 1, write, build 2, GATE-A's build proof), every output forced
/// into the scratch, and the mirror is deleted again.</summary>
/// <param name="pIndexedFiles">The project index's file paths: their folders, and the project's, are mirrored (source
/// and resource extensions only, each folder flat, under their common ancestor).</param>
/// <param name="pReq">The rewrite. Project and every Files path must lie under the mirrored folders; LogDir is the
/// scratch and must not exist or be empty -- it is deleted on return. NoBackup and AlsoProjects are ignored (the
/// mirror needs no backup; one project is built).</param>
/// <returns>The gate's outcome on the mirror: Applied = the rewrite builds and build 2 compiled every rewritten
/// source file (Proof = gpProved); else a CGate* refusal (compile-error, not-compiled, dirty-baseline, ...) or
/// CScratchUnavailable. Detail, Proved and Unproved name the TREE's paths, never the mirror's.</returns>
/// <remarks>
/// A unit the mirror reaches through an absolute search path builds from the original, which carries no proof
/// directive: that is a not-compiled refusal, never a false proof. Used by the LSP `textDocument/rename` with
/// renameCompileGate. Never raises for a build or copy failure. Not thread-safe (the gate's globals).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Feature.Rename.CompileGateReason (DRagLint.LSP.Feature.Rename.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.Refactor.CompileGate.ApplyGated, DRagLint.Refactor.ScratchGate.FoldersOf, DRagLint.Refactor.ScratchGate.IntoMirror, DRagLint.Refactor.ScratchGate.MirrorProject, DRagLint.Refactor.ScratchGate.OutOfMirror, System.SysUtils.IncludeTrailingPathDelimiter, Writeln</para>
/// <para>Returns: Default(TGateOutcome); ApplyGated(MReq)</para>
/// <para>Catches: ECompileGateCancelled (swallowed); EInOutError (swallowed); Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.ApplyGated"/>
/// <seealso cref="DRagLint.Refactor.ScratchGate.FoldersOf"/>
/// <seealso cref="DRagLint.Refactor.ScratchGate.IntoMirror"/>
/// <seealso cref="DRagLint.Refactor.ScratchGate.MirrorProject"/>
/// <seealso cref="DRagLint.Refactor.ScratchGate.OutOfMirror"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProveInScratch(const pIndexedFiles: TArray<string>; const pReq: TGateRequest): TGateOutcome;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.StrUtils, System.RegularExpressions,
  System.Generics.Collections;

const
  CMirrorExtensions: array[0..15] of string = ('.pas', '.dpr', '.dpk', '.dproj', '.inc', '.dfm', '.fmx', '.res', '.rc', '.dcr',
    '.optset', '.obj', '.o', '.a', '.lib', '.tlb');
  CMirrorFolder = 'mirror';

// The longest folder both paths lie in, each with a trailing delimiter; '' when there is none.
function CommonFolder(const pA, pB: string): string;
begin
  Result:= '';
  for var Part in pA.Split([PathDelim]) do
  begin
    if Part = '' then Continue;
    var Next:= Result + Part + PathDelim;
    if not StartsText(Next, pB) then Break;
    Result:= Next;
  end;
end;

// Every folder to mirror, distinct: the project's and each existing file's.
function FoldersOf(const pProject: string; const pPaths: TArray<string>): TArray<string>;
begin
  var Seen:= TDictionary<string, string>.Create;
  try
    var Add:= procedure(const pDir: string)
      begin
        var D:= IncludeTrailingPathDelimiter(pDir);
        if not Seen.ContainsKey(LowerCase(D)) then Seen.Add(LowerCase(D), D);
      end;
    Add(ExtractFilePath(pProject));
    for var P in pPaths do
    begin
      var Dir:= ExtractFilePath(P);
      if (Dir <> '') and TDirectory.Exists(Dir) then Add(Dir);
    end;
    Result:= Seen.Values.ToArray;
  finally
    Seen.Free;
  end;
end;

// Every folder to mirror: the project's and those of the index's `files` rows.
function FoldersToMirror(pConn: TFDConnection; const pProject: string): TArray<string>;
begin
  var Paths: TArray<string>:= nil;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT path FROM files';
    Q.Open;
    while not Q.Eof do
    begin
      Paths:= Paths + [Q.Fields[0].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  Result:= FoldersOf(pProject, Paths);
end;

// Copies the folders under pTarget and returns the common ancestor; '' when they have none.
function MirrorProject(const pFolders: TArray<string>; const pTarget: string): string;
begin
  Result:= '';
  if Length(pFolders) = 0 then Exit;
  Result:= pFolders[0];
  for var Dir in pFolders do
  begin
    Result:= CommonFolder(Result, Dir);
    if Result = '' then Exit;
  end;
  for var Dir in pFolders do
  begin
    var Into:= TPath.Combine(pTarget, Copy(Dir, Length(Result) + 1, MaxInt));
    TDirectory.CreateDirectory(Into);
    for var F in TDirectory.GetFiles(Dir) do
      if MatchText(ExtractFileExt(F), CMirrorExtensions) then
        TFile.Copy(F, TPath.Combine(Into, ExtractFileName(F)), True);
  end;
end;

// The msbuild run on the mirror: the gate's recipe, with the outputs forced into the scratch.
function BuildMirror(const pProject, pPlatform, pScratch, pTag: string): TArray<string>;
const
  CDccError = '\b(error E\d+|fatal F\d+|E\d{4}\b.*\[dcc|error MSB\d+)';
begin
  Result:= nil;
  var Platform:= if pPlatform = '' then 'Win64' else pPlatform;
  var Out_:= TPath.Combine(pScratch, 'out_' + pTag);
  TDirectory.CreateDirectory(Out_);
  var Bat:= TPath.Combine(pScratch, pTag + '.bat');
  var Log:= TPath.Combine(pScratch, pTag + '.log');
  var Text:= '@echo off'#13#10 + 'call "' + BuildEnvBat + '"'#13#10 + 'cd /d "' + ExtractFilePath(pProject) + '"'#13#10 +
    'msbuild /t:Build /p:Config=Debug /p:Platform=' + Platform + ' /v:minimal' +
    ' "/p:DCC_ExeOutput=' + Out_ + '" "/p:DCC_DcuOutput=' + Out_ + '" "/p:DCC_BplOutput=' + Out_ + '" "/p:DCC_DcpOutput=' + Out_ + '"' +
    ' "' + ExtractFileName(pProject) + '"'#13#10 + 'exit /b %ERRORLEVEL%'#13#10;
  TFile.WriteAllText(Bat, Text, TEncoding.ASCII);
  var TimedOut: Boolean;
  var Code:= RunBounded('scratch build', 'cmd.exe /c "' + Bat + '"', Log, BuildTimeoutMs(pProject), TimedOut);
  if TimedOut then
  begin
    Result:= ['the scratch build ran past --build-timeout'];
    Exit;
  end;
  if TFile.Exists(Log) then
    for var L in TFile.ReadAllLines(Log) do
      if TRegEx.IsMatch(L, CDccError, [roIgnoreCase]) then Result:= Result + [Trim(L)];
  if (Code <> 0) and (Length(Result) = 0) then Result:= [Format('msbuild exited %d; see %s', [Code, Log])];
end;

function ApplyThroughScratch(pConn: TFDConnection; const pReq: TGateRequest): TGateOutcome;
begin
  Result:= Default(TGateOutcome);
  GGateVerb:= if pReq.Verb <> '' then pReq.Verb else GGateVerb;
  GRsVars  := pReq.RsVars;
  { 2.2 D07: a new file that exists refuses before the scratch build (ApplyGated checks it again, on the same terms) }
  for var F in pReq.NewFiles do
    if TFile.Exists(F.Path) or TDirectory.Exists(F.Path) then
    begin
      Result.Refusal:= CGateFileExists;
      Result.Detail := Format('the rewrite creates %s, which exists already; nothing written', [F.Path]);
      Exit;
    end;
  if not CompilerAvailable then
  begin
    Result.Refusal:= CGateCompilerUnavailable;
    Result.Detail := 'the RAD Studio build environment was not found: the compile gate cannot run; nothing written';
    Exit;
  end;
  var Scratch:= IncludeTrailingPathDelimiter(pReq.LogDir);
  var Mirror := TPath.Combine(Scratch, CMirrorFolder);
  try
    var Root:= MirrorProject(FoldersToMirror(pConn, pReq.Project), Mirror);
    if Root = '' then
    begin
      Result.Refusal:= CScratchUnavailable;
      Result.Detail := 'the project''s files have no common folder (two drives?); no mirror keeps their relative paths; nothing written';
      Exit;
    end;
    var Originals:= TDictionary<string, TBytes>.Create;
    try
      for var F in pReq.Files do
      begin
        var Into:= TPath.Combine(Mirror, Copy(ExpandFileName(F.Path), Length(Root) + 1, MaxInt));
        Originals.Add(Into, TFile.ReadAllBytes(Into));
        TFile.WriteAllBytes(Into, F.Bytes);
      end;
      var Created: TArray<string>:= nil;
      for var F in pReq.NewFiles do
      begin
        var Into:= TPath.Combine(Mirror, Copy(ExpandFileName(F.Path), Length(Root) + 1, MaxInt));
        TDirectory.CreateDirectory(ExtractFilePath(Into));  // dl:ok taint-path-traversal@e727 -- REVIEWED 2026-12-21 v210 INTLINT: the path root is the Delphi install folder read from the registry (TStudioEnv.ReadRegistryRoot), a trusted machine setting, not user input
        TFile.WriteAllBytes(Into, F.Bytes);  // dl:ok taint-path-traversal@59a7 -- REVIEWED 2026-12-21 v210 INTLINT: the path root is the Delphi install folder read from the registry (TStudioEnv.ReadRegistryRoot), a trusted machine setting, not user input
        Created:= Created + [Into];
      end;
      var MirrorProj:= TPath.Combine(Mirror, Copy(ExpandFileName(pReq.Project), Length(Root) + 1, MaxInt));
      var Errors:= BuildMirror(MirrorProj, pReq.Platform, Scratch, 'scratch-after');
      if Length(Errors) > 0 then
      begin
        for var Pair in Originals do TFile.WriteAllBytes(Pair.Key, Pair.Value);
        for var P in Created do TFile.Delete(P);  // dl:ok taint-path-traversal@0db5 -- REVIEWED 2026-12-21 v210 INTLINT: the path root is the Delphi install folder read from the registry (TStudioEnv.ReadRegistryRoot), a trusted machine setting, not user input
        var Plain:= BuildMirror(MirrorProj, pReq.Platform, Scratch, 'scratch-baseline');
        Result.Refusal:= if Length(Plain) = 0 then CScratchCompileError else CScratchUnusable;
        Result.Detail := Format('the scratch build refused (%d line(s), first: %s); nothing written', [Length(Errors), Errors[0]]);
        Exit;
      end;
    finally
      Originals.Free;
    end;
  except
    on E: ECompileGateCancelled do
    begin
      Result.Refusal:= CGateCancelled;
      Result.Detail := 'cancelled -- nothing written';
      Exit;
    end;
    on E: Exception do
    begin
      Result.Refusal:= CScratchUnavailable;
      Result.Detail := 'the scratch copy could not be made or built: ' + E.Message + '; nothing written';
      Exit;
    end;
  end;
  Result:= ApplyGated(pReq);
end;

const
  CProofMirrorFolder = 'out';  // the mirror builds' exe / dcu / bpl / dcp folder, inside the scratch
  CProofGateFolder   = 'gate'; // the gate's own .bat files and logs, inside the scratch

// pPath under pRoot, moved under pMirror; '' when it does not lie under pRoot.
function IntoMirror(const pRoot, pMirror, pPath: string): string;
begin
  var Full:= ExpandFileName(pPath);
  Result:= if StartsText(pRoot, Full) then TPath.Combine(pMirror, Copy(Full, Length(pRoot) + 1, MaxInt)) else '';
end;

// The mirror's paths in pText named by the tree's again.
function OutOfMirror(const pText, pRoot, pMirror: string): string;
begin
  Result:= ReplaceText(pText, IncludeTrailingPathDelimiter(pMirror), pRoot);
end;

function ProveInScratch(const pIndexedFiles: TArray<string>; const pReq: TGateRequest): TGateOutcome;
begin
  Result:= Default(TGateOutcome);
  var Scratch:= IncludeTrailingPathDelimiter(pReq.LogDir);
  var Mirror := TPath.Combine(Scratch, CMirrorFolder);
  var Root   := '';
  try
    try
      var Paths:= Copy(pIndexedFiles);
      for var F in pReq.Files do Paths:= Paths + [F.Path];
      for var F in pReq.NewFiles do Paths:= Paths + [F.Path];
      Root:= MirrorProject(FoldersOf(pReq.Project, Paths), Mirror);
      var MReq:= pReq;
      MReq.Project := if Root <> '' then IntoMirror(Root, Mirror, pReq.Project) else '';
      MReq.NoBackup:= True;
      MReq.AlsoProjects:= nil;
      MReq.LogDir  := TPath.Combine(Scratch, CProofGateFolder);
      MReq.Files   := Copy(pReq.Files);
      MReq.NewFiles:= Copy(pReq.NewFiles);
      for var I:= 0 to High(MReq.Files) do
        if MReq.Project <> '' then MReq.Files[I].Path:= IntoMirror(Root, Mirror, pReq.Files[I].Path);
      for var I:= 0 to High(MReq.NewFiles) do
        if MReq.Project <> '' then MReq.NewFiles[I].Path:= IntoMirror(Root, Mirror, pReq.NewFiles[I].Path);
      if (MReq.Project = '') or not TFile.Exists(MReq.Project) then
      begin
        Result.Refusal:= CScratchUnavailable;
        Result.Detail := 'the project and its files have no common folder (two drives?), so no mirror keeps their relative paths; nothing written';
        Exit;
      end;
      GGateOutputDir:= TPath.Combine(Scratch, CProofMirrorFolder);
      try
        Result:= ApplyGated(MReq);
      finally
        GGateOutputDir:= '';
      end;
      Result.Detail:= OutOfMirror(Result.Detail, Root, Mirror);
      for var I:= 0 to High(Result.Proved) do Result.Proved[I]:= OutOfMirror(Result.Proved[I], Root, Mirror);
      for var I:= 0 to High(Result.Unproved) do Result.Unproved[I]:= OutOfMirror(Result.Unproved[I], Root, Mirror);
    except
      on E: ECompileGateCancelled do
      begin
        Result.Refusal:= CGateCancelled;
        Result.Detail := 'cancelled -- nothing written';
      end;
      on E: Exception do
      begin
        Result.Refusal:= CScratchUnavailable;
        Result.Detail := 'the scratch mirror could not be made or built: ' + OutOfMirror(E.Message, Root, Mirror) + '; nothing written';
      end;
    end;
  finally
    try
      if TDirectory.Exists(Scratch) then TDirectory.Delete(Scratch, True);
    except
      on EInOutError do Writeln(ErrOutput, 'drag-lint: note: scratch not deleted: ', Scratch); // a locked log must not change the result
    end;
  end;
end;

end.
