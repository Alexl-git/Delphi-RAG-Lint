unit DLT.V314effects.Makers;

/// <summary>2.14 LAZYFIX314. lazy-init --defer moves a section that only makes an object, also one of a library class, and refuses one
/// whose constructor puts the object into a list of others, writes a global or class variable, or gives Self away.</summary>
/// <remarks>RED on the engine before, both ways. Refused: own_library_two_levels, own_library_owner_nil*, rtl_stringlist, rtl_objectlist. Planned
/// although the object registers itself: ten of the refuse_project_*, refuse_library_init_below, refuse_library_after, rtl_thread. The other
/// checks are positive controls. Category v314effects.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One unit per class; each is planned with the class in the project index and with the class in the library index.</summary>
  [TestFixture]
  [Category('v314effects')]
  TDLTV314effectsMakersTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    procedure PutUser(const pFolder, pUnit, pUses, pType, pMake: string);
    procedure PutHeir(const pUnit, pUses: string);
    procedure CheckPlan(const pId, pUnit, pDb, pLibrary: string; pIsPlanned: Boolean);
    procedure CheckRtl;
  public
    /// <summary>Indexes the class unit as a library and as a part of the project, and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V314effectsMakersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs5.Common;

type
  TMaker = record
    Id, TypeName, Make: string;
  end;

const
  AREA = 'v314effects_make';
  FIXTURE = 'tests\dltester\areas\v314effects\fixture\make';
  RTL_LIBRARY = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';
  NONE = 'none';
  OWN: array[0..3] of TMaker = (
    (Id: 'plain'; TypeName: 'TBase'; Make: 'TBase.Create'),
    (Id: 'two_levels'; TypeName: 'TTwoLevels'; Make: 'TTwoLevels.Create'),
    (Id: 'owner_nil'; TypeName: 'TOwned'; Make: 'TOwned.Create(nil)'),
    (Id: 'owner_nil_below'; TypeName: 'TOwnedBelow'; Make: 'TOwnedBelow.Create(nil)'));
  REFUSED: array[0..12] of TMaker = (
    (Id: 'in_list'; TypeName: 'TInList'; Make: 'TInList.Create'),
    (Id: 'in_list_below'; TypeName: 'TInListBelow'; Make: 'TInListBelow.Create'),
    (Id: 'in_class_list'; TypeName: 'TInClassList'; Make: 'TInClassList.Create'),
    (Id: 'class_var'; TypeName: 'TCounted'; Make: 'TCounted.Create'),
    (Id: 'global_var'; TypeName: 'TNamesLast'; Make: 'TNamesLast.Create'),
    (Id: 'gives_self'; TypeName: 'TGivesSelf'; Make: 'TGivesSelf.Create'),
    (Id: 'gives_method'; TypeName: 'TGivesMethod'; Make: 'TGivesMethod.Create'),
    (Id: 'init_below'; TypeName: 'TInitBelow'; Make: 'TInitBelow.Create'),
    (Id: 'after'; TypeName: 'TAfter'; Make: 'TAfter.Create'),
    (Id: 'makes_one'; TypeName: 'TMakesOne'; Make: 'TMakesOne.Create'),
    (Id: 'into_other'; TypeName: 'TIntoOther'; Make: 'TIntoOther.Create'),
    (Id: 'owner_other'; TypeName: 'TOwned'; Make: 'TOwned.Create(AllObjects)'),
    (Id: 'owner_other_below'; TypeName: 'TOwnedBelow'; Make: 'TOwnedBelow.Create(AllObjects)'));
  RTL: array[0..3] of TMaker = (
    (Id: 'stringlist'; TypeName: 'TStringList'; Make: 'TStringList.Create'),
    (Id: 'objectlist'; TypeName: 'TObjectList'; Make: 'TObjectList.Create'),
    (Id: 'dictionary'; TypeName: 'TDictionary<string, Integer>'; Make: 'TDictionary<string, Integer>.Create'),
    (Id: 'thread'; TypeName: 'TThread'; Make: 'TThread.Create(False)'));
  RTL_REFUSED = 'thread';

{ A unit whose initialization only makes one object. }
procedure TDLTV314effectsMakersTest.PutUser(const pFolder, pUnit, pUses, pType, pMake: string);
begin
  FFx.Put(pFolder + '\' + pUnit + '.pas', string.Join(#13#10, ['unit ' + pUnit + ';', '', 'interface', '', 'function Given: TObject;', '', 'implementation', '',
    'uses', '  ' + pUses + ';', '', 'var', '  G' + pUnit + ': ' + pType + ';', '', 'function Given: TObject;', 'begin', '  Result:= G' + pUnit + ';', 'end;', '',
    'initialization', '  G' + pUnit + ':= ' + pMake + ';', 'end.', '']));
end;

{ A project class below TMiddle, which two units of the library declare; the initialization makes one. }
procedure TDLTV314effectsMakersTest.PutHeir(const pUnit, pUses: string);
begin
  FFx.Put('use\' + pUnit + '.pas', string.Join(#13#10, ['unit ' + pUnit + ';', '', 'interface', '', 'function Given: TObject;', '', 'implementation', '',
    'uses', '  ' + pUses + ';', '', 'type', '  THeir = class(TMiddle)', '  private', '    FMore: Integer;', '  public', '    constructor Create;', '  end;', '',
    'var', '  G' + pUnit + ': THeir;', '', 'constructor THeir.Create;', 'begin', '  inherited Create;', '  FMore:= 1;', 'end;', '',
    'function Given: TObject;', 'begin', '  Result:= G' + pUnit + ';', 'end;', '', 'initialization', '  G' + pUnit + ':= THeir.Create;', 'end.', '']));
end;

procedure TDLTV314effectsMakersTest.CheckPlan(const pId, pUnit, pDb, pLibrary: string; pIsPlanned: Boolean);
begin
  var Res: TC4Res:= FFx.Run(['lazy-init', '--unit', pUnit, '--plan', '--defer', '--db', pDb, '--library-db', pLibrary]);
  FRec.Add(pId, if pIsPlanned then (Res.Code = 0) and ContainsText(Res.Out, 'entry point') and not ContainsText(Res.Out, 'refused')
    else ContainsText(Res.Out, 'effect-elsewhere'), Res.Out);
end;

{ The real classes, with the library index of this machine, opened read-only. Without it there is nothing to ask. }
procedure TDLTV314effectsMakersTest.CheckRtl;
begin
  var HasLibrary: Boolean:= FileExists(RTL_LIBRARY);
  var Db: string:= FFx.P('rtl.sqlite');
  if HasLibrary then
  begin
    for var Maker: TMaker in RTL do
      PutUser('rtl', 'EfRtl_' + Maker.Id, if Maker.Id = 'objectlist' then 'System.Contnrs' else 'System.Classes, System.Generics.Collections', Maker.TypeName, Maker.Make);
    S5Go(FFx, FFx.Work, ['index', FFx.P('rtl'), '--deep', '--db', Db, '--library-db', RTL_LIBRARY]);
  end;
  for var Maker: TMaker in RTL do
    if HasLibrary then CheckPlan('rtl_' + Maker.Id, 'EfRtl_' + Maker.Id, Db, RTL_LIBRARY, Maker.Id <> RTL_REFUSED)
    else FRec.Add('rtl_' + Maker.Id, True, 'no library index on this machine');
end;

procedure TDLTV314effectsMakersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create(AREA);
  try
    var LibDb: string:= FFx.P('lib.sqlite');
    var UseDb: string:= FFx.P('use.sqlite');
    var AllDb: string:= FFx.P('all.sqlite');
    FFx.CopyFixture(FIXTURE, 'lib');
    FFx.CopyFixture(FIXTURE, 'all');
    for var Folder: string in ['use', 'all'] do
    begin
      for var Maker: TMaker in OWN do PutUser(Folder, 'EfUse_' + Maker.Id, 'EfMakeLib', Maker.TypeName, Maker.Make);
      for var Maker: TMaker in REFUSED do PutUser(Folder, 'EfUse_' + Maker.Id, 'EfMakeLib', Maker.TypeName, Maker.Make);
    end;
    FFx.Put('use\EfLists.pas', string.Join(#13#10, ['unit EfLists;', '', 'interface', '', 'uses', '  EfMakeLib;', '', 'var', '  OtherList: TOpenObjs;', '', 'implementation', '', 'end.', '']));
    PutUser('use', 'EfOther_append', 'EfMakeLib, EfLists', 'TObjs', 'TObjs.Create;'#13#10'  OtherList.Append(nil)');
    PutUser('use', 'EfOther_has', 'EfMakeLib, EfLists', 'TObjs', 'TObjs.Create;'#13#10'  OtherList.Has(nil)');
    PutHeir('EfHeir_plain', 'EfMakeLib');
    PutHeir('EfHeir_in_list', 'EfMakeTwin');
    S5Go(FFx, FFx.Work, ['index', FFx.P('lib'), '--deep', '--db', LibDb, '--library-db', NONE]);
    S5Go(FFx, FFx.Work, ['index', FFx.P('use'), '--deep', '--db', UseDb, '--library-db', LibDb]);
    S5Go(FFx, FFx.Work, ['index', FFx.P('all'), '--deep', '--db', AllDb, '--library-db', NONE]);
    for var Maker: TMaker in OWN do
    begin
      CheckPlan('own_library_' + Maker.Id, 'EfUse_' + Maker.Id, UseDb, LibDb, True);
      CheckPlan('own_project_' + Maker.Id, 'EfUse_' + Maker.Id, AllDb, NONE, True);
    end;
    for var Maker: TMaker in REFUSED do
    begin
      CheckPlan('refuse_library_' + Maker.Id, 'EfUse_' + Maker.Id, UseDb, LibDb, False);
      CheckPlan('refuse_project_' + Maker.Id, 'EfUse_' + Maker.Id, AllDb, NONE, False);
    end;
    CheckPlan('other_list_append', 'EfOther_append', UseDb, LibDb, False);
    CheckPlan('other_list_has', 'EfOther_has', UseDb, LibDb, True);
    CheckPlan('heir_plain', 'EfHeir_plain', UseDb, LibDb, True);
    CheckPlan('heir_in_list', 'EfHeir_in_list', UseDb, LibDb, False);
    CheckRtl;
    { without the source of the library nothing tells the two kinds apart }
    DeleteFile(FFx.P('lib\EfMakeLib.pas'));
    CheckPlan('no_source_refused', 'EfUse_in_list', UseDb, LibDb, False);
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLTV314effectsMakersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV314effectsMakersTest.V314effectsMakersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

{ One id per check of SetupFixture. }
function CheckIds: TArray<string>;
begin
  Result:= ['no_source_refused', 'heir_plain', 'heir_in_list', 'other_list_append', 'other_list_has'];
  for var Maker: TMaker in OWN do Result:= Result + ['own_library_' + Maker.Id, 'own_project_' + Maker.Id];
  for var Maker: TMaker in REFUSED do Result:= Result + ['refuse_library_' + Maker.Id, 'refuse_project_' + Maker.Id];
  for var Maker: TMaker in RTL do Result:= Result + ['rtl_' + Maker.Id];
end;

initialization
  TC4Registry.Add('V314effectsMakersCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV314effectsMakersTest);

end.
