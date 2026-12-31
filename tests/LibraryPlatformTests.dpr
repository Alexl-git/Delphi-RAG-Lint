program LibraryPlatformTests;
{$APPTYPE CONSOLE}
{ L-C20 (wave 146 k5): a non-Windows project must not silently bind library-Win32.
  PlatformOfDproj and ChooseLibraryPlatform (DRagLint.CLI.LibraryReady) accept every
  token of KnownPlatforms; a Win32/Win64 dproj and fingerprint keep their old answer
  (positive control). Recipe: tests\autotest\run_library_platform_tokens.ps1. }
uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.CLI.LibraryReady,
  DRagLint.Analysis.Purity in '..\src\analysis\DRagLint.Analysis.Purity.pas',
  DRagLint.Core.ControlChannel in '..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FileTime in '..\src\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.ForwardStub in '..\src\core\DRagLint.Core.ForwardStub.pas',
  DRagLint.Core.IndexRunState in '..\src\core\DRagLint.Core.IndexRunState.pas',
  DRagLint.Core.Interfaces in '..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.Model in '..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.OutputEncoding in '..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.Versions in '..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Index.CallResolver in '..\src\index\DRagLint.Index.CallResolver.pas',
  DRagLint.Index.DispatchResolver in '..\src\index\DRagLint.Index.DispatchResolver.pas',
  DRagLint.Index.Freshness in '..\src\index\DRagLint.Index.Freshness.pas',
  DRagLint.Index.LibraryOracle.Lookup in '..\src\index\DRagLint.Index.LibraryOracle.Lookup.pas',
  DRagLint.Index.LibraryOracle in '..\src\index\DRagLint.Index.LibraryOracle.pas',
  DRagLint.Preprocess.Decls in '..\src\preprocess\DRagLint.Preprocess.Decls.pas',
  DRagLint.Preprocess.Expr in '..\src\preprocess\DRagLint.Preprocess.Expr.pas',
  DRagLint.Preprocess.Lexer in '..\src\preprocess\DRagLint.Preprocess.Lexer.pas',
  DRagLint.Preprocess in '..\src\preprocess\DRagLint.Preprocess.pas',
  DRagLint.Project.LegacyOptions in '..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Preprocess.Profile in '..\src\preprocess\DRagLint.Preprocess.Profile.pas',
  DRagLint.Preprocess.Tolerance in '..\src\preprocess\DRagLint.Preprocess.Tolerance.pas',
  DRagLint.Preprocess.Types in '..\src\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Sql.WideBind in '..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.Query.Callers in '..\src\query\DRagLint.Query.Callers.pas',
  DRagLint.Query.IdentWords in '..\src\query\DRagLint.Query.IdentWords.pas',
  DRagLint.Storage.FastRows in '..\src\storage\DRagLint.Storage.FastRows.pas',
  DRagLint.Storage.FileMembership in '..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\src\storage\DRagLint.Storage.Schema.pas',
  DRagLint.Storage.SQLite in '..\src\storage\DRagLint.Storage.SQLite.pas',
  TreeSitter in '..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Core.FormText in '..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Index.AncestorScope in '..\src\index\DRagLint.Index.AncestorScope.pas',
  DRagLint.Index.AnonScopes in '..\src\index\DRagLint.Index.AnonScopes.pas',
  DRagLint.Index.OverloadChoice in '..\src\index\DRagLint.Index.OverloadChoice.pas',
  DRagLint.Index.NonUnit in '..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\src\core\DRagLint.Core.ThreadEnd.pas';

var
  Failed: Integer = 0;
  Dir   : string;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  if AOk then Writeln('  [PASS] ', AName)
  else begin Writeln('  [FAIL] ', AName, '  ', ADetail); Inc(Failed); end;
end;

function MakeDproj(const AName, APlat: string): string;
begin
  Result:= TPath.Combine(Dir, AName + '.dproj');
  TFile.WriteAllText(Result, '<Project><PropertyGroup><Platform Condition="' + QuotedStr('$(Platform)') + '==' + QuotedStr('') + '">'
    + APlat + '</Platform></PropertyGroup></Project>');
end;

procedure CheckChoice(const AName, AArg, AFp, ADproj, AWantPlat, AWantSrc: string);
var
  Src: string;
  Got: string;
begin
  Got:= ChooseLibraryPlatform(AArg, AFp, ADproj, 'Win32', Src);
  Check(AName, (Got = AWantPlat) and (Src = AWantSrc), 'got ' + Got + '/' + Src + ' want ' + AWantPlat + '/' + AWantSrc);
end;

begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'drag-lint-libplat-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(Dir);
  try
    CheckChoice('control: dproj Win64', '', '', MakeDproj('a64', 'Win64'), 'Win64', 'dproj');
    CheckChoice('control: dproj Win32', '', '', MakeDproj('a32', 'Win32'), 'Win32', 'dproj');
    CheckChoice('control: fingerprint win64', '', 'v1;plat=win64;x', '', 'Win64', 'db-fingerprint');
    CheckChoice('control: no evidence -> manifest default', '', '', '', 'Win32', 'default');
    CheckChoice('dproj Linux64', '', '', MakeDproj('l64', 'Linux64'), 'Linux64', 'dproj');
    CheckChoice('dproj OSXARM64', '', '', MakeDproj('oa', 'OSXARM64'), 'OSXARM64', 'dproj');
    CheckChoice('dproj Android64', '', '', MakeDproj('an', 'Android64'), 'Android64', 'dproj');
    CheckChoice('fingerprint plat=osx64', '', 'v1;plat=osx64;x', '', 'OSX64', 'db-fingerprint');
    CheckChoice('fingerprint beats dproj', '', 'v1;plat=linux64;x', MakeDproj('w', 'Win64'), 'Linux64', 'db-fingerprint');
    CheckChoice('unknown dproj token stays default', '', '', MakeDproj('zz', 'Plan9'), 'Win32', 'default');
  finally
    TDirectory.Delete(Dir, True);
  end;
  if Failed > 0 then begin Writeln(Failed, ' FAILED'); Halt(1); end;
  Writeln('all passed');
end.
