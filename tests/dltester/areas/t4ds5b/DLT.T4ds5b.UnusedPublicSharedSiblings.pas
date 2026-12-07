unit DLT.T4ds5b.UnusedPublicSharedSiblings;

/// <summary>Twin of run_unused_public_shared_siblings.ps1: unused-public-symbol consults the sibling projects a shared unit own dl:shared header names: linting AppOne (references neither routine) still REPORTS DeadRoutine, SUPPRESSES LiveRoutine (referenced from AppTwo) and words the finding as 'nor in the project(s) its unit is shared with'.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner Check names). Spawned engine; two project folders, the shared unit and a manifest naming the sections written in Delphi (JSON-escaped paths: an unescaped manifest is silently ignored and then the engine drops BOTH shared-unit findings); --rules-dir is this tree rules folder. Category t4ds5b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_public_shared_siblings.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5b')]
  TDLT4ds5bUnusedPublicSharedSiblingsTest = class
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
    procedure T1UnusedPublicSharedSiblingsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  DLT.Paths;

const
  IDS: array[0..7] of string = (
    'index AppOne.sqlite',
    'index AppTwo.sqlite',
    'precondition: AppTwo really does reference LiveRoutine',
    'precondition: AppTwo does NOT reference DeadRoutine',
    'precondition: the rule fired at all on this fixture',
    'ASSERT: DeadRoutine is still REPORTED',
    'ASSERT: LiveRoutine is SUPPRESSED (it is referenced in the named sibling)',
    'ASSERT: the message says the siblings were CHECKED, not that the reader should check');


procedure TDLT4ds5bUnusedPublicSharedSiblingsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5bunusedpublic');
  try
    var Shared: string:= TT5.Src(['unit Shared.Lib;   // dl:shared AppOne, AppTwo', '', 'interface', '',
      'function LiveRoutine(const A: Integer): Integer;', 'function DeadRoutine(const A: Integer): Integer;', '', 'implementation', '',
      'function LiveRoutine(const A: Integer): Integer;', 'begin', '  Result := A * 2;', 'end;', '',
      'function DeadRoutine(const A: Integer): Integer;', 'begin', '  Result := A + 1;', 'end;', '', 'end.']);
    TT5.Put(Fx, 'AppOne\Shared.Lib.pas', Shared);
    TT5.Put(Fx, 'AppTwo\Shared.Lib.pas', Shared);
    TT5.Put(Fx, 'AppOne\AppOneMain.pas', TT5.Src(['unit AppOneMain;', '', 'interface', '', 'uses Shared.Lib;', '', 'procedure RunOne;', '',
      'implementation', '', 'procedure RunOne;', 'begin', 'end;', '', 'end.']));
    TT5.Put(Fx, 'AppTwo\AppTwoMain.pas', TT5.Src(['unit AppTwoMain;', '', 'interface', '', 'uses Shared.Lib;', '', 'procedure RunTwo;', '',
      'implementation', '', 'procedure RunTwo;', 'var', '  N: Integer;', 'begin', '  N := LiveRoutine(21);', '  if N > 0 then Exit;',
      'end;', '', 'end.']));
    var DbOne: string:= Fx.P('AppOne.sqlite');
    var DbTwo: string:= Fx.P('AppTwo.sqlite');
    var Manifest: string:= Fx.P('drag-lint.json');
    TT5.Put(Fx, 'drag-lint.json', TT5.Src(['{', '  "settings": { "defaultPlatform": "Win64" },', '  "indexes": {',
      '    "outDir": "' + Fx.Work.Replace('\', '\\') + '",', '    "sections": [',
      '      { "name": "AppOne", "include": ["' + Fx.P('AppOne').Replace('\', '\\') + '"] },',
      '      { "name": "AppTwo", "include": ["' + Fx.P('AppTwo').Replace('\', '\\') + '"] }', '    ]', '  }', '}']));
    FRec.Add(IDS[0], TT5.Code(Fx, ['index', Fx.P('AppOne'), '--db', DbOne, '--quiet']) = 0);
    FRec.Add(IDS[1], TT5.Code(Fx, ['index', Fx.P('AppTwo'), '--db', DbTwo, '--quiet']) = 0);
    var CallsLive: string:= TT5.Both(Fx, ['query', 'find-callers', '--name', 'LiveRoutine', '--db', DbTwo, '--quiet']);
    FRec.Add(IDS[2], TT5.Rx(CallsLive, 'AppTwoMain'), CallsLive);
    var CallsDead: string:= TT5.Both(Fx, ['query', 'find-callers', '--name', 'DeadRoutine', '--db', DbTwo, '--quiet']);
    FRec.Add(IDS[3], not TT5.Rx(CallsDead, 'AppTwoMain'), CallsDead);
    var Lint: string:= TT5.Both(Fx, ['lint-all', '--output', Fx.P('lintall.txt'), '--db', DbOne, '--config', Manifest,
      '--rules-dir', TDLPaths.Repo('rules'), '--quiet']);
    var Ups: string:= string.Join(#10, TT5.Grep(Lint, 'unused-public-symbol'));
    FRec.Add(IDS[4], Length(TT5.Grep(Lint, 'unused-public-symbol')) >= 1, 'unused-public-symbol lines=0 -- the rule never ran: ' + Lint);
    FRec.Add(IDS[5], TT5.Rx(Ups, 'DeadRoutine'), Ups);
    FRec.Add(IDS[6], not TT5.Rx(Ups, 'LiveRoutine'), Ups);
    FRec.Add(IDS[7], TT5.Rx(Ups, 'nor in the project\(s\) its unit is shared with'), Ups);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5bUnusedPublicSharedSiblingsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5bUnusedPublicSharedSiblingsTest.T1UnusedPublicSharedSiblingsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedPublicSharedSiblingsCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5bUnusedPublicSharedSiblingsTest);

end.