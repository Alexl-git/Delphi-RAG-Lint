unit DLT.T4ds3.LintGlobalOnlyUsesEdge;

/// <summary>Twin of run_lint_global_only_uses_edge.ps1: the project-wide rule global-only-uses-edge (a unit used only to read one global) reports a lone reader -> declaring-unit edge with advice that offers relocation (and injection only when the carrying global is interface-typed), stays silent for a second link, a shadowing declaration, an ambiguous declaration, a code-linked form member and a real importable second link (rule E), still reports constructors, fields, member methods, parameters, wrong receivers and self-declared names, annotates a .dfm-linked reader as re-created at design time only for resource members (data, mixed, method and unresolved members are not demoted), and honours the off switch while being ON by default.</summary>
/// <remarks>All 38 checks (1:1; the runner's foreach over four demotion cases is unrolled with the same names). 38 fixture units and forms under fixtures\global_only_uses_edge are written into src and indexed through a manifest (index --all --config --only SecEdge); lint-all runs three times (enabled, disabled, empty config) with --quiet. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_global_only_uses_edge.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintGlobalOnlyUsesEdgeTest = class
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
    procedure T1LintGlobalOnlyUsesEdgeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

const
  FIXTURES: array[0..37] of string = ('uAmbigDecl.pas', 'uAmbigReader.pas', 'uCodeLinkReader.dfm', 'uCodeLinkReader.pas', 'uCtorReader.pas', 'uDataB.dfm', 'uDataB.pas', 'uDataReader.dfm', 'uDataReader.pas', 'uDfmReader.dfm', 'uDfmReader.pas', 'uEKillReader.pas', 'uFieldReader.pas', 'uGlobalsB.pas', 'uIfaceMixedReader.pas', 'uIfaceReader.pas', 'uMemberMethodReader.pas', 'uMethodReader.dfm', 'uMethodReader.pas', 'uMixedB.dfm', 'uMixedB.pas', 'uMixedReader.dfm', 'uMixedReader.pas', 'uOtherDecl.pas', 'uParamReader.pas', 'uPlainReader.dfm', 'uPlainReader.pas', 'uReaderA.pas', 'uRecvReader.pas', 'uSecondLink.pas', 'uSelfReader.pas', 'uShadow.pas', 'uStyleB.dfm', 'uStyleB.pas', 'uUnresB.dfm', 'uUnresB.pas', 'uUnresReader.dfm', 'uUnresReader.pas');

/// <summary>The finding lines (of the enabled run) that name a reader unit.</summary>
function EdgeLines(const pLines: TArray<string>; const pReader: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pLines do
    if TT43.Rx(S, TRegEx.Escape(pReader)) then
      Result:= Result + [S];
end;

/// <summary>The lines joined with a blank (the runner's -join ' ').</summary>
function Join(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' ', pLines);
end;

procedure TDLT4ds3LintGlobalOnlyUsesEdgeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3globaledge');
  try
    for var N: string in FIXTURES do
      Fx.Put('src\' + N, TT43.Fix('global_only_uses_edge\' + N + '.txt'));
    Fx.Put('on.json', '{ "enabled": [ "global-only-uses-edge" ] }');
    Fx.Put('off.json', '{ "disabled": [ "global-only-uses-edge" ] }');
    Fx.Put('default.json', '{ }');
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    Fx.Put('manifest.drag-lint.json', '{'#10 +
      '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": [ { "name": "SecEdge", "db": "edge.sqlite", "include": ["src"] } ] }'#10 + '}');
    var Db: string:= Fx.P('out\edge.sqlite');
    TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecEdge', '--jobs', '1']);
    if not TFile.Exists(Db) then
      raise EFileNotFoundException.Create('index did not produce ' + Db);
    var OnOut, OffOut, DefOut: string;
    TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable }
    try
      OnOut:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', Fx.P('on.json'), '--quiet']).Both;
      OffOut:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', Fx.P('off.json'), '--quiet']).Both;
      DefOut:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', Fx.P('default.json'), '--quiet']).Both;
    finally
      TDLProcess.PlainDefaults:= False;
    end;
    var Lines: TArray<string>:= nil;
    for var S: string in OnOut.Replace(#13, '').Split([#10]) do
      if TT43.Rx(S, 'global-only-uses-edge') then
        Lines:= Lines + [S];
    var EdgeFor: TFunc<string, TArray<string>>:=
      function(pReader: string): TArray<string>
      begin
        Result:= EdgeLines(Lines, pReader);
      end;
    var A: TArray<string>:= EdgeFor('uReaderA.pas');
    var Ifc: TArray<string>:= EdgeFor('uIfaceReader.pas');
    var IfMix: TArray<string>:= EdgeFor('uIfaceMixedReader.pas');
    var Dfm: TArray<string>:= EdgeFor('uDfmReader.pas');
    var Plain: TArray<string>:= EdgeFor('uPlainReader.pas');
    var Dat: TArray<string>:= EdgeFor('uDataReader.pas');
    var Mix: TArray<string>:= EdgeFor('uMixedReader.pas');
    var Mth: TArray<string>:= EdgeFor('uMethodReader.pas');
    var Unr: TArray<string>:= EdgeFor('uUnresReader.pas');
    FRec.Add('POSITIVE: uReaderA -> uGlobalsB is reported', Length(A) = 1, 'got ' + IntToStr(Length(A)) + ' line(s)');
    FRec.Add('the finding names the declaring unit', TT43.Rx(Join(A), 'uGlobalsB'));
    FRec.Add('the finding names the carrying global', TT43.Rx(Join(A), 'gOnlyLink'));
    FRec.Add('the advice offers RELOCATING, not only injecting', TT43.Rx(Join(A), 'relocat'), 'SkipRefresh is fixed by moving the variable, not by a container');
    FRec.Add('a Boolean-carried edge NEVER says inject', not TT43.Rx(Join(A), 'inject'), 'you cannot register a Boolean in a container; relocation is the only cure');
    FRec.Add('INTERFACE ARM: the interface-carried edge is reported', Length(Ifc) = 1, 'got ' + IntToStr(Length(Ifc)) + ' line(s)');
    FRec.Add('and it names the type as the reason injection applies', TT43.Rx(Join(Ifc), 'interface-typed'), 'RED means the arm is unconditional wording again, not a type decision');
    FRec.Add('and it does offer injecting', TT43.Rx(Join(Ifc), 'inject'));
    FRec.Add('MIXED: one interface + one Boolean is reported', Length(IfMix) = 1, 'got ' + IntToStr(Length(IfMix)) + ' line(s)');
    FRec.Add('and MIXED does NOT say inject', not TT43.Rx(Join(IfMix), 'inject'), 'injecting only the interface half leaves the Boolean carrying the edge');
    FRec.Add('SECOND LINK: a type reference too -> SILENT', Length(EdgeFor('uSecondLink.pas')) = 0, 'RED here means the rule degraded into "flag global reads"');
    FRec.Add('SHADOW: the reader declares the name itself -> SILENT', Length(EdgeFor('uShadow.pas')) = 0);
    FRec.Add('AMBIGUITY: the name is declared in a third unit -> SILENT', Length(EdgeFor('uAmbigReader.pas')) = 0);
    FRec.Add('CODE LINK: a form MEMBER touched in code -> SILENT', Length(EdgeFor('uCodeLinkReader.pas')) = 0, 'RED means .dfm files are counted as declarations again');
    FRec.Add('E-KILL: a real importable second link on an ambiguous name -> SILENT', Length(EdgeFor('uEKillReader.pas')) = 0, 'the ONLY positive control for rule E -- red here means the probe never ran');
    FRec.Add('CTOR: the used unit''s constructor is not an import -> reported', Length(EdgeFor('uCtorReader.pas')) = 1);
    FRec.Add('FIELD: a class field of the used unit -> reported', Length(EdgeFor('uFieldReader.pas')) = 1);
    FRec.Add('MEMBER METHOD: a method of the used unit''s class -> reported', Length(EdgeFor('uMemberMethodReader.pas')) = 1);
    FRec.Add('PARAM: a parameter of a routine in the used unit -> reported', Length(EdgeFor('uParamReader.pas')) = 1);
    FRec.Add('WRONG RECEIVER: FGrid.RefreshView is TLocalGrid''s -> reported', Length(EdgeFor('uRecvReader.pas')) = 1, 'RED means E was reduced back to a bare name join over the importable surface');
    FRec.Add('SELF-DECLARED: the reader declares ResetAll itself -> reported', Length(EdgeFor('uSelfReader.pas')) = 1, 'a name the reader declares cannot be an import of the used unit');
    FRec.Add('the .dfm-linked reader is still reported', Length(Dfm) = 1, 'got ' + IntToStr(Length(Dfm)) + ' line(s)');
    FRec.Add('and it is annotated as re-created at design time', TT43.Rx(Join(Dfm), 'design time'), 'RED here means the .dfm text scan was dropped');
    FRec.Add('the twin WITHOUT a .dfm link is reported', Length(Plain) = 1, 'got ' + IntToStr(Length(Plain)) + ' line(s)');
    FRec.Add('and carries NO design-time annotation', not TT43.Rx(Join(Plain), 'design time'), 'otherwise the annotation is unconditional and proves nothing');
    FRec.Add('DATA       (member is a TDataSet descendant) is still reported', Length(Dat) = 1, 'got ' + IntToStr(Length(Dat)) + ' line(s)');
    FRec.Add('DATA       (member is a TDataSet descendant) is NOT demoted', not TT43.Rx(Join(Dat), 'design time'), 'RED means the demotion went unconditional again -- it would bless a data coupling');
    FRec.Add('MIXED      (module also holds a dataset) is still reported', Length(Mix) = 1, 'got ' + IntToStr(Length(Mix)) + ' line(s)');
    FRec.Add('MIXED      (module also holds a dataset) is NOT demoted', not TT43.Rx(Join(Mix), 'design time'), 'RED means the demotion went unconditional again -- it would bless a data coupling');
    FRec.Add('METHOD     (event binding, not a resource) is still reported', Length(Mth) = 1, 'got ' + IntToStr(Length(Mth)) + ' line(s)');
    FRec.Add('METHOD     (event binding, not a resource) is NOT demoted', not TT43.Rx(Join(Mth), 'design time'), 'RED means the demotion went unconditional again -- it would bless a data coupling');
    FRec.Add('UNRESOLVED (type declared nowhere) is still reported', Length(Unr) = 1, 'got ' + IntToStr(Length(Unr)) + ' line(s)');
    FRec.Add('UNRESOLVED (type declared nowhere) is NOT demoted', not TT43.Rx(Join(Unr), 'design time'), 'RED means the demotion went unconditional again -- it would bless a data coupling');
    FRec.Add('the behavioural note names the cure (a container), not deletion', TT43.Rx(Join(Dat), 'container'), 'silence would hide that deleting the edge breaks the form in the IDE');
    FRec.Add('QUESTION 4 PIN: a datamodule that merely HAS a method still demotes', TT43.Rx(Join(Dfm), 'design time'), 'TdmFix now declares DoThing; counting methods would make the demotion arm dead code');
    FRec.Add('an explicit "disabled" entry reports nothing', not TT43.Rx(OffOut, 'global-only-uses-edge'));
    FRec.Add('POSITIVE CONTROL: the off run still produced other findings', TT43.Rx(OffOut, ':\d+:\d+'), 'a silent run would pass the check above for the wrong reason');
    FRec.Add('OFF BY DEFAULT since 2.8: an EMPTY config is silent', not TT43.Rx(DefOut, 'global-only-uses-edge'), '8 of 20 findings read in the source were right; a rule is on from 90 of 100');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintGlobalOnlyUsesEdgeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintGlobalOnlyUsesEdgeTest.T1LintGlobalOnlyUsesEdgeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintGlobalOnlyUsesEdgeCheck', ['POSITIVE: uReaderA -> uGlobalsB is reported',
    'the finding names the declaring unit',
    'the finding names the carrying global',
    'the advice offers RELOCATING, not only injecting',
    'a Boolean-carried edge NEVER says inject',
    'INTERFACE ARM: the interface-carried edge is reported',
    'and it names the type as the reason injection applies',
    'and it does offer injecting',
    'MIXED: one interface + one Boolean is reported',
    'and MIXED does NOT say inject',
    'SECOND LINK: a type reference too -> SILENT',
    'SHADOW: the reader declares the name itself -> SILENT',
    'AMBIGUITY: the name is declared in a third unit -> SILENT',
    'CODE LINK: a form MEMBER touched in code -> SILENT',
    'E-KILL: a real importable second link on an ambiguous name -> SILENT',
    'CTOR: the used unit''s constructor is not an import -> reported',
    'FIELD: a class field of the used unit -> reported',
    'MEMBER METHOD: a method of the used unit''s class -> reported',
    'PARAM: a parameter of a routine in the used unit -> reported',
    'WRONG RECEIVER: FGrid.RefreshView is TLocalGrid''s -> reported',
    'SELF-DECLARED: the reader declares ResetAll itself -> reported',
    'the .dfm-linked reader is still reported',
    'and it is annotated as re-created at design time',
    'the twin WITHOUT a .dfm link is reported',
    'and carries NO design-time annotation',
    'DATA       (member is a TDataSet descendant) is still reported',
    'DATA       (member is a TDataSet descendant) is NOT demoted',
    'MIXED      (module also holds a dataset) is still reported',
    'MIXED      (module also holds a dataset) is NOT demoted',
    'METHOD     (event binding, not a resource) is still reported',
    'METHOD     (event binding, not a resource) is NOT demoted',
    'UNRESOLVED (type declared nowhere) is still reported',
    'UNRESOLVED (type declared nowhere) is NOT demoted',
    'the behavioural note names the cure (a container), not deletion',
    'QUESTION 4 PIN: a datamodule that merely HAS a method still demotes',
    'an explicit "disabled" entry reports nothing',
    'POSITIVE CONTROL: the off run still produced other findings',
    'OFF BY DEFAULT since 2.8: an EMPTY config is silent']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintGlobalOnlyUsesEdgeTest);

end.