program LibSkipHarness;

{ PERF3.1 (1.62): pins DRagLint.Core.LintBudget.IsLibrarySourceFile, the ONE
  predicate the IDE plugin asks before it lints or requests diagnostics for a
  file. A unit under the RAD Studio install root, or one whose every owning
  index is a platform-library index, is read-only library code: no live lint,
  no LSP request. Prints one "PASS <name>" or "FAIL <name>" line per case;
  exits 1 on any failure. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils
  , DRagLint.Core.LintBudget in '..\..\..\..\src\core\DRagLint.Core.LintBudget.pas'
  ;

const
  STUDIO_ROOT = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\';
  DS_DESIGN   = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\source\data\dsnap\DSDesign.pas';
  PROJECT_PAS = 'C:\Projects\DB\ORM3\CLIENT\uCustomersForm.pas';
  LIB_DB      = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';
  PROJECT_DB  = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';

var
  GFailed: Boolean = False;

procedure Check(const AName: string; AGot, AWant: Boolean);
begin
  if AGot = AWant then Writeln('PASS ', AName)
  else
  begin
    Writeln('FAIL ', AName, ' -- got ', BoolToStr(AGot, True), ' want ', BoolToStr(AWant, True));
    GFailed:= True;
  end;
end;

begin
  Check('file under the Studio root -> library',
    IsLibrarySourceFile(DS_DESIGN, [STUDIO_ROOT], nil), True);
  Check('root without trailing delimiter, other case -> library',
    IsLibrarySourceFile(DS_DESIGN, ['c:\program files (x86)\embarcadero\studio\37.0'], nil), True);
  Check('sibling folder sharing the root prefix -> not library',
    IsLibrarySourceFile('C:\Program Files (x86)\Embarcadero\Studio\37.0-mine\X.pas', [STUDIO_ROOT], nil), False);
  { POSITIVE CONTROL: an ordinary project file stays analysable. }
  Check('project file, no roots, no owners -> not library',
    IsLibrarySourceFile(PROJECT_PAS, [], nil), False);
  Check('project file under no root, project owner -> not library',
    IsLibrarySourceFile(PROJECT_PAS, [STUDIO_ROOT], [PROJECT_DB]), False);
  Check('every owner a library index -> library',
    IsLibrarySourceFile('D:\ThirdParty\DevExpress\cxGrid.pas', [STUDIO_ROOT], [LIB_DB, 'C:\X\library-Win64.sqlite']), True);
  Check('a shared unit owned by a library AND a project index -> not library',
    IsLibrarySourceFile('D:\ThirdParty\Shared.pas', [STUDIO_ROOT], [LIB_DB, PROJECT_DB]), False);
  Check('an empty root entry is ignored',
    IsLibrarySourceFile(PROJECT_PAS, [''], nil), False);
  Check('empty path -> not library',
    IsLibrarySourceFile('', [STUDIO_ROOT], [LIB_DB]), False);
  if GFailed then ExitCode:= 1;
end.
