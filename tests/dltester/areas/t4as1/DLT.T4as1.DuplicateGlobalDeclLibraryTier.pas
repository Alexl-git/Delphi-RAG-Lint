unit DLT.T4as1.DuplicateGlobalDeclLibraryTier;

/// <summary>Twin of run_duplicate_global_decl_library_tier.ps1: duplicate-global-decl with a second (library) DB reports a project unit that USES the library unit declaring the same name (interface or implementation uses, unit-scope suffix), stays silent for a unit that does not use it, reports the stronger 3-declaration message, and keeps the project tier unchanged.</summary>
/// <remarks>Same 19 checks as the runner (one test per Check line). The fixture library and project are written by the twin exactly as the runner writes them; the engine is SPAWNED (lint-all findings depend on fresh-process state), cwd = the project folder, two --db arguments as the runner. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_duplicate_global_decl_library_tier.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1DuplicateGlobalDeclLibraryTierTest = class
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
    procedure T1DupLibTierCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T4as1.Common;

/// <summary>Messages of the duplicate-global-decl findings that start with a name.</summary>
function Msgs(const pDup: TArray<TTwinFind>; const pName: string): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pDup do
    if TRegEx.IsMatch(F.Msg, '^' + pName + '\b') then
      Result:= Result + [F.Msg];
end;

/// <summary>The findings of one rule.</summary>
function OfRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

procedure TDLT4as1DuplicateGlobalDeclLibraryTierTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1dupgl');
  try
    var Lib: string:= Fx.P('lib');
    var Prj: string:= Fx.P('proj');
    Fx.Put('lib\LibUnitA.pas', TT4.Ln(['unit LibUnitA;', '', 'interface', '', 'const', '  CMaxThings = 10;', '', 'type', '  TWidget = class', '  end;', '',
      'procedure Frob;', '', 'implementation', '', 'procedure Frob;', 'begin', 'end;', '', 'end.']));
    Fx.Put('lib\LibUnitB.pas', TT4.Ln(['unit LibUnitB;', '', 'interface', '', 'var', '  GLibOnly: Integer;', '', 'implementation', '', 'end.']));
    Fx.Put('lib\Scope.Suffixed.pas', TT4.Ln(['unit Scope.Suffixed;', '', 'interface', '', 'const', '  CScoped = 1;', '', 'implementation', '', 'end.']));
    Fx.Put('proj\UsesA.pas', TT4.Ln(['unit UsesA;', '', 'interface', '', 'uses', '  LibUnitA;', '', 'const', '  CMaxThings = 20;', '', 'implementation', '', 'end.']));
    Fx.Put('proj\NoUse.pas', TT4.Ln(['unit NoUse;', '', 'interface', '', 'type', '  TWidget = class', '  end;', '', 'implementation', '', 'end.']));
    Fx.Put('proj\Three1.pas', TT4.Ln(['unit Three1;', '', 'interface', '', 'uses', '  LibUnitA;', '', 'procedure Frob;', '', 'implementation', '', 'procedure Frob;', 'begin', 'end;', '', 'end.']));
    Fx.Put('proj\Three2.pas', TT4.Ln(['unit Three2;', '', 'interface', '', 'procedure Frob;', '', 'implementation', '', 'procedure Frob;', 'begin', 'end;', '', 'end.']));
    Fx.Put('proj\Dup1.pas', TT4.Ln(['unit Dup1;', '', 'interface', '', 'const', '  CProjOnly = 1;', '', 'implementation', '', 'end.']));
    Fx.Put('proj\Dup2.pas', TT4.Ln(['unit Dup2;', '', 'interface', '', 'const', '  CProjOnly = 1;', '', 'implementation', '', 'end.']));
    Fx.Put('proj\ImplUse.pas', TT4.Ln(['unit ImplUse;', '', 'interface', '', 'var', '  GLibOnly: Integer;', '', 'implementation', '', 'uses', '  LibUnitB;', '', 'end.']));
    Fx.Put('proj\Scoped.pas', TT4.Ln(['unit Scoped;', '', 'interface', '', 'uses', '  Suffixed;', '', 'const', '  CScoped = 2;', '', 'implementation', '', 'end.']));
    var LibDb: string:= Fx.P('library-fixture.sqlite');
    var PrjDb: string:= Fx.P('proj.sqlite');
    FRec.Add('library index exits 0', TT4.Go(Fx, ['index', Lib, '--db', LibDb]).ExitCode = 0);
    FRec.Add('project index exits 0', TT4.Go(Fx, ['index', Prj, '--db', PrjDb]).ExitCode = 0);
    Fx.Cwd:= Prj;
    var All: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint-all', '--db', PrjDb, '--db', LibDb, '--quiet', '--enable', 'duplicate-global-decl']);
    FRec.Add('lint-all --json parses', Length(All) > 0, 'no findings parsed');
    var Dup: TArray<TTwinFind>:= OfRule(All, 'duplicate-global-decl');

    var M: TArray<string>:= Msgs(Dup, 'CMaxThings');
    FRec.Add('CMaxThings (UsesA uses LibUnitA): REPORTED', Length(M) = 1, 'n=' + IntToStr(Length(M)));
    var Joined: string:= TTwinKit.Join(M);
    FRec.Add('  ... names library unit LibUnitA and the masking site', Joined.Contains('library unit LibUnitA') and TRegEx.IsMatch(Joined, 'UsesA\.pas:\d+ uses LibUnitA'), Joined);
    var Warn: Integer:= 0;
    var InUsesA: Integer:= 0;
    for var F: TTwinFind in Dup do
      if TRegEx.IsMatch(F.Msg, '^CMaxThings\b') then
      begin
        if F.Severity = 'warning' then
          Inc(Warn);
        if SameText(F.FileName, 'UsesA.pas') then
          Inc(InUsesA);
      end;
    FRec.Add('  ... severity warning', Warn = 1);
    FRec.Add('  ... anchored in UsesA.pas', InUsesA = 1);
    M:= Msgs(Dup, 'TWidget');
    FRec.Add('TWidget (NoUse does NOT use LibUnitA): SILENT -- the uses-filter', Length(M) = 0, TTwinKit.Join(M));
    M:= Msgs(Dup, 'GLibOnly');
    FRec.Add('GLibOnly (ImplUse uses LibUnitB in IMPLEMENTATION): REPORTED', Length(M) = 1, 'n=' + IntToStr(Length(M)));
    M:= Msgs(Dup, 'CScoped');
    FRec.Add('CScoped (uses Suffixed vs library Scope.Suffixed): REPORTED by unit-scope suffix', Length(M) = 1, 'n=' + IntToStr(Length(M)));
    M:= Msgs(Dup, 'Frob');
    var Three: TArray<string>:= nil;
    var ProjTier: Integer:= 0;
    for var S: string in M do
    begin
      if S.Contains('project units AND in library unit LibUnitA') then
        Three:= Three + [S];
      if S.Contains('declared at interface level in 2 units') then
        Inc(ProjTier);
    end;
    FRec.Add('Frob (Three1+Three2+library): the stronger 3-declaration message', Length(Three) = 1, TTwinKit.Join(M));
    FRec.Add('  ... it counts 2 project units', TTwinKit.Join(Three).Contains('in 2 project units'), TTwinKit.Join(Three));
    FRec.Add('Frob: the project tier STILL reports the project duplicate (unchanged)', ProjTier = 1, TTwinKit.Join(M));

    M:= Msgs(Dup, 'CProjOnly');
    FRec.Add('CProjOnly (Dup1+Dup2, not in library): reported exactly as today', Length(M) = 1, 'n=' + IntToStr(Length(M)));
    FRec.Add('  ... with NO library wording', not TTwinKit.Join(M).Contains('library'), TTwinKit.Join(M));
    var NoUseHit: Boolean:= False;
    for var F: TTwinFind in Dup do
      if F.Msg.Contains('NoUse.pas') then
        NoUseHit:= True;
    FRec.Add('no finding mentions a library unit the file does not use', not NoUseHit);

    var All2: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint-all', '--db', PrjDb, '--quiet', '--enable', 'duplicate-global-decl']);
    FRec.Add('project-only lint-all parses', Length(All2) > 0);
    var Dup2: TArray<TTwinFind>:= OfRule(All2, 'duplicate-global-decl');
    FRec.Add('no CMaxThings/GLibOnly/CScoped finding without the fixture library',
      (Length(Msgs(Dup2, 'CMaxThings')) + Length(Msgs(Dup2, 'GLibOnly')) + Length(Msgs(Dup2, 'CScoped'))) = 0);
    FRec.Add('CProjOnly still reported', Length(Msgs(Dup2, 'CProjOnly')) = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1DuplicateGlobalDeclLibraryTierTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1DuplicateGlobalDeclLibraryTierTest.T1DupLibTierCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DupLibTierCheck', ['library index exits 0', 'project index exits 0', 'lint-all --json parses', 'CMaxThings (UsesA uses LibUnitA): REPORTED',
    '  ... names library unit LibUnitA and the masking site', '  ... severity warning', '  ... anchored in UsesA.pas',
    'TWidget (NoUse does NOT use LibUnitA): SILENT -- the uses-filter', 'GLibOnly (ImplUse uses LibUnitB in IMPLEMENTATION): REPORTED',
    'CScoped (uses Suffixed vs library Scope.Suffixed): REPORTED by unit-scope suffix', 'Frob (Three1+Three2+library): the stronger 3-declaration message',
    '  ... it counts 2 project units', 'Frob: the project tier STILL reports the project duplicate (unchanged)',
    'CProjOnly (Dup1+Dup2, not in library): reported exactly as today', '  ... with NO library wording', 'no finding mentions a library unit the file does not use',
    'project-only lint-all parses', 'no CMaxThings/GLibOnly/CScoped finding without the fixture library', 'CProjOnly still reported']);
  TDUnitX.RegisterTestFixture(TDLT4as1DuplicateGlobalDeclLibraryTierTest);

end.
