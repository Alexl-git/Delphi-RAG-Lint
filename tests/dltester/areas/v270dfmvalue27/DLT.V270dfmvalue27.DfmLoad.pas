unit DLT.V270dfmvalue27.DfmLoad;

/// <summary>DFMVALUE27: the three rules that ask whether TReader gets through a .dfm. dfm-invalid-property-value reports a
/// value the type of an enumeration, Boolean or set property does not have; dfm-property-not-declared also reports a
/// property that is declared but never published; dfm-class-not-component reports an object whose class is no component or
/// exists nowhere. Every shape that loads although it looks wrong has a silent control.</summary>
/// <remarks>The component classes live in a library index, as the VCL does. The checks were compared with TReader itself
/// (System.Classes, Delphi 13).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Reported and silent shapes of the .dfm load rules.</summary>
  [TestFixture]
  [Category('v270dfmvalue27')]
  TDLTV270DfmLoadTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it once per rule and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V270DfmLoadCheck(const pId: string);
  end;

implementation

// positive-control: dfm-invalid-property-value
// positive-control: dfm-class-not-component

uses
  System.SysUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CValueRule = 'dfm-invalid-property-value';
  CPropRule  = 'dfm-property-not-declared';
  CClassRule = 'dfm-class-not-component';

  { Component names in the fixture say what they stand for: Bad* must be reported, Ok* must not. }
  CBadValues: array[0..7] of string = ('BadEnum', 'BadBool', 'BadNumber', 'BadSet', 'BadAlias', 'BadPath', 'BadInherited', 'BadRoot');
  COkValues: array[0..16] of string = ('OkEnum', 'OkCase', 'OkAliasType', 'OkSet', 'OkEmptySet', 'OkValueAlias', 'OkTwoTypes', 'OkRange',
    'OkInt', 'OkHoles', 'OkStreamed', 'OkUnknownChain', 'OkItems', 'OkRestated', 'OkStale', 'OkNestedInAncestor', 'OkOtherBranchValue');
  CBadProps: array[0..3] of string = ('BadPublic', 'BadProtected', 'BadPrivate', 'BadBesideHelper');
  COkProps: array[0..6] of string = ('OkHelperPrefix', 'OkStreamedPublic', 'OkHiddenAgain', 'OkUnlabelled', 'OkUnknownPublic', 'OkRedeclared', 'OkOtherBranch');
  CBadClasses: array[0..2] of string = ('BadItemClass', 'BadNoClass', 'BadInline');
  COkClasses: array[0..4] of string = ('OkComp', 'OkRegisteredAlias', 'OkTypeAlias', 'OkTwoClasses', 'OkBroken');

  CClasses = '''
    unit System.Classes;
    interface
    type
      TPersistent = class
      end;
      TCollectionItem = class(TPersistent)
      end;
      TComponent = class(TPersistent)
      end;
    procedure RegisterClassAlias(AClass: Integer; const AAlias: string);
    implementation
    procedure RegisterClassAlias(AClass: Integer; const AAlias: string);
    begin
    end;
    end.
    ''';

  CTypes = '''
    unit Lib.Types;
    interface
    type
      TSide = (sdNone, sdTop, sdBottom);
      TSides = set of TSide;
      THoles = (hoOne = 1, hoFive = 5);
      TRange = sdNone..sdTop;
      TShade = -5..5;
      TDepth = (deLow {$IFDEF LIB_NEW}, deHigh{$ENDIF});
    procedure AddEnumElementAliases(AInfo: Pointer; const ANames: array of string);
    implementation
    procedure AddEnumElementAliases(AInfo: Pointer; const ANames: array of string);
    begin
    end;
    initialization
      AddEnumElementAliases(nil, ['sdOldTop']);
    end.
    ''';

  COther = '''
    unit Lib.Other;
    interface
    type
      TMode = (moA, moB);
    implementation
    end.
    ''';

  COther2 = '''
    unit Lib.Other2;
    interface
    type
      TMode = (moC, moD);
    implementation
    end.
    ''';

  CComps = '''
    unit Lib.Comps;
    interface
    uses
      System.Classes, Lib.Types, Lib.Other, Lib.Other2;
    type
      TSideAlias = Lib.Types.TSide;
      TStyle = class(TPersistent)
      private
        FSide: TSide;
        FSides: TSides;
      published
        property Side: TSide read FSide write FSide;
        property Sides: TSides read FSides write FSides;
      end;
      TLook = (loFlat, loNew);
      TBase = class(TComponent)
      public type
        TLook = (loPush, loSplit);
      private
        FSide: TSide;
        FSides: TSides;
        FAlias: TSideAlias;
        FMode: TMode;
        FRange: TRange;
        FShade: TShade;
        FHoles: THoles;
        FOn: Boolean;
        FStyle: TStyle;
        FItems: TCollectionItem;
        FHand: TSide;
        property PrivateSide: TSide read FSide write FSide;
      protected
        procedure DefineProperties(AFiler: Pointer);
        property ProtectedSide: TSide read FSide write FSide;
        property ProtectedDock: TSide read FSide write FSide;
      public
        property PublicSide: TSide read FSide write FSide;
        property Side: TSide read FSide write FSide;
        property Hand: TSide read FHand write FHand;
      published
        property Alias: TSideAlias read FAlias write FAlias;
        property Mode: TMode read FMode write FMode;
        property Range: TRange read FRange write FRange;
        property Shade: TShade read FShade write FShade;
        property Holes: THoles read FHoles write FHoles;
        property IsOn: Boolean read FOn write FOn;
        property Style: TStyle read FStyle write FStyle;
        property Sides: TSides read FSides write FSides;
        property Items: TCollectionItem read FItems write FItems;
      end;
      TComp = class(TBase)
      private
        FLook: TLook;
        FDepth: TDepth;
      published
        {$IFDEF LIB_NEW}
        property ProtectedDock;
        {$ENDIF}
        property Depth: TDepth read FDepth write FDepth;
        property Side;
        property Look: TLook read FLook write FLook;
      end;
      TCompAgain = class(TComp)
      public
        property Side: TSide read FSide write FSide;
      end;
      TLead = class(TBase)
        property PublicSide;
      end;
      TOldComp = class(TComponent)
      private
        FSide: Integer;
      published
        property Side: Integer read FSide write FSide;
      end;
      TLost = class(TNowhere)
      private
        FSide: TSide;
      public
        property Side: TSide read FSide write FSide;
      end;
      TItemThing = class(TCollectionItem)
      end;
      TTwice = class(TPersistent)
      end;
      TNewName = class(TComponent)
      end;
      TOtherName = TNewName;
      TCompFrame = class(TPersistent)
      end;
    implementation
    procedure TBase.DefineProperties(AFiler: Pointer);
    begin
      Define(AFiler, 'Hand');
      { the DevExpress shape: a helper composes the streamed names from the literal }
      DefineColorProperty('Tint', AFiler, True);
      DefineProperty('Raw', AFiler, True);
    end;
    initialization
      RegisterClassAlias(1, 'TRenamed');
    end.
    ''';

  CTwice = '''
    unit Lib.Twice;
    interface
    uses
      System.Classes;
    type
      TTwice = class(TComponent)
      end;
    implementation
    end.
    ''';

  CBasePas = '''
    unit uBase;
    interface
    uses
      System.Classes, Lib.Types, Lib.Comps;
    type
      TBaseForm = class(TComp)
      published
        BadInherited: TComp;
        OkStale: TOldComp;
      end;
    implementation
    end.
    ''';

  CBaseDfm = '''
    object BaseForm: TBaseForm
      object BadInherited: TComp
        Side = sdTop
      end
      object OkStale: TOldComp
        Side = 1
      end
    end
    ''';

  CFormPas = '''
    unit uForm;
    interface
    uses
      System.Classes, Lib.Types, Lib.Comps, uBase;
    type
      TBadRoot = class(TBaseForm)
      published
        OkEnum: TComp;
      end;
    implementation
    end.
    ''';

  CFormDfm = '''
    inherited BadRoot: TBadRoot
      Side = sdRootless
      inherited BadInherited: TComp
        Side = alTop
      end
      inherited OkStale: TComp
        Side = 1
      end
      object BadEnum: TComp
        Side = alTop
      end
      object BadBool: TComp
        IsOn = sdTop
      end
      object BadNumber: TComp
        Side = 1
      end
      object BadSet: TComp
        Sides = [sdTop, sdMiddle]
      end
      object BadAlias: TComp
        Alias = alTop
      end
      object BadPath: TComp
        Style.Side = alTop
      end
      object OkEnum: TComp
        Side = sdTop
        IsOn = True
      end
      object OkCase: TComp
        Side = SDTOP
      end
      object OkAliasType: TComp
        Alias = sdBottom
      end
      object OkSet: TComp
        Sides = [sdTop, sdBottom]
        Style.Sides = [sdNone]
      end
      object OkEmptySet: TComp
        Sides = []
      end
      object OkValueAlias: TComp
        Side = sdOldTop
      end
      object OkTwoTypes: TComp
        Mode = moA
      end
      object OkRange: TComp
        Range = sdBottom
      end
      object OkInt: TComp
        Shade = 3
      end
      object OkHoles: TComp
        Holes = hoTwo
      end
      object OkStreamed: TComp
        Hand = 7
      end
      object OkUnknownChain: TLost
        Side = alTop
      end
      object OkItems: TComp
        Items = <
          item
            Side = alTop
          end>
      end
      object OkNestedInAncestor: TComp
        Look = loNew
      end
      object OkOtherBranchValue: TComp
        Depth = deHigh
      end
      object OkRestated: TCompAgain
        Side = sdBottom
      end
    end
    ''';

  CPropsPas = '''
    unit uProps;
    interface
    uses
      System.Classes, Lib.Types, Lib.Comps;
    type
      TPropsForm = class(TComponent)
      end;
    implementation
    end.
    ''';

  CPropsDfm = '''
    object PropsForm: TPropsForm
      object OkHelperPrefix: TComp
        TintType = 1
        TintValue = 2
      end
      object BadBesideHelper: TComp
        RawType = 1
      end
      object BadPublic: TComp
        PublicSide = sdTop
      end
      object BadProtected: TComp
        ProtectedSide = sdTop
      end
      object BadPrivate: TComp
        PrivateSide = sdTop
      end
      object OkStreamedPublic: TComp
        Hand = sdTop
      end
      object OkHiddenAgain: TCompAgain
        Side = sdTop
      end
      object OkUnlabelled: TLead
        PublicSide = sdTop
      end
      object OkUnknownPublic: TLost
        Side = sdTop
      end
      object OkOtherBranch: TComp
        ProtectedDock = sdTop
      end
      object OkRedeclared: TComp
        Side = sdTop
      end
    end
    ''';

  CClassDfm = '''
    object ClassForm: TClassForm
      object BadItemClass: TItemThing
      end
      object BadNoClass: TNoSuchThing
      end
      inline BadInline: TCompFrame
      end
      object OkComp: TComp
        object OkRegisteredAlias: TRenamed
        end
      end
      object OkTypeAlias: TOtherName
      end
      object OkTwoClasses: TTwice
      end
      object OkBroken: TLost
      end
    end
    ''';

  { The same missing class, in a form that uses a unit no index has. }
  CForeignDfm = '''
    object ForeignForm: TForeignForm
      object OkForeign: TNoSuchThing
      end
    end
    ''';

function FormUnit(const pUnit, pClass, pUses: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#10'interface'#10'uses'#10'  System.Classes, Lib.Comps' + pUses + ';'#10'type'#10'  ' + pClass +
    ' = class(TComponent)'#10'  end;'#10'implementation'#10'end.'#10;
end;

function CheckIds: TArray<string>;
begin
  Result:= ['project index exit 0', 'library index exit 0'];
  for var S: string in CBadValues  do Result:= Result + ['value: reported ' + S];
  for var S: string in COkValues   do Result:= Result + ['value: silent ' + S];
  for var S: string in CBadProps   do Result:= Result + ['property: reported ' + S];
  for var S: string in COkProps    do Result:= Result + ['property: silent ' + S];
  for var S: string in CBadClasses do Result:= Result + ['class: reported ' + S];
  for var S: string in COkClasses  do Result:= Result + ['class: silent ' + S];
  Result:= Result + ['class: silent OkForeign', 'value: exact count', 'property: exact count', 'class: exact count', 'the two new rules are OFF by default'];
end;

procedure TDLTV270DfmLoadTest.SetupFixture;
var
  Fx: TC4Fx;

  function Hits(const pRule: string): TArray<string>;
  begin
    Result:= nil;
    var Args: TArray<string>:= ['lint-all', '--db', Fx.P('proj.sqlite'), '--library-db', Fx.P('lib.sqlite')];
    if pRule <> '' then Args:= Args + ['--rule', pRule];
    for var L: string in TTwinKit.Eng(Fx, Args).StdOut.Split([#10]) do
      if L.Contains('.dfm ') and ((pRule = '') or L.Contains(pRule)) then Result:= Result + [L];
  end;

  procedure Judge(const pKind, pRule: string; const pBad, pOk: array of string);
  begin
    var All: string:= string.Join(#10, Hits(pRule));
    for var S: string in pBad do FRec.Add(pKind + ': reported ' + S, All.Contains(S), 'got: ' + All);
    for var S: string in pOk  do FRec.Add(pKind + ': silent ' + S, not All.Contains(S), 'got: ' + All);
    FRec.Add(pKind + ': exact count', Length(All.Split([#10], TStringSplitOptions.ExcludeEmpty)) = Length(pBad), 'got: ' + All);
  end;

begin
  FRec:= TC4Rec.Create;
  Fx  := TC4Fx.Create('v270dfmvalue27');
  try
    Fx.Put('lib\System.Classes.pas', CClasses);
    Fx.Put('lib\Lib.Types.pas', CTypes);
    Fx.Put('lib\Lib.Other.pas', COther);
    Fx.Put('lib\Lib.Other2.pas', COther2);
    Fx.Put('lib\Lib.Comps.pas', CComps);
    Fx.Put('lib\Lib.Twice.pas', CTwice);
    Fx.Put('lib\System.pas', 'unit System;'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('src\uBase.pas', CBasePas);
    Fx.Put('src\uBase.dfm', CBaseDfm);
    Fx.Put('src\uForm.pas', CFormPas);
    Fx.Put('src\uForm.dfm', CFormDfm);
    Fx.Put('src\uProps.pas', CPropsPas);
    Fx.Put('src\uProps.dfm', CPropsDfm);
    Fx.Put('src\uClass.pas', FormUnit('uClass', 'TClassForm', ''));
    Fx.Put('src\uClass.dfm', CClassDfm);
    Fx.Put('src\uForeign.pas', FormUnit('uForeign', 'TForeignForm', ', Vendor.Closed'));
    Fx.Put('src\uForeign.dfm', CForeignDfm);
    FRec.Add('project index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.P('proj.sqlite')]).ExitCode = 0, 'the project index failed');
    FRec.Add('library index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]).ExitCode = 0, 'the library index failed');
    Judge('value', CValueRule, CBadValues, COkValues);
    Judge('property', CPropRule, CBadProps, COkProps);
    Judge('class', CClassRule, CBadClasses, COkClasses);
    FRec.Add('class: silent OkForeign', not string.Join(#10, Hits(CClassRule)).Contains('OkForeign'), 'a form with an unindexed unit was judged');
    var Plain: string:= string.Join(#10, Hits(''));
    FRec.Add('the two new rules are OFF by default', Plain.Contains(CPropRule) and not Plain.Contains(CValueRule) and not Plain.Contains(CClassRule), Plain);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV270DfmLoadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV270DfmLoadTest.V270DfmLoadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V270DfmLoadCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV270DfmLoadTest);

end.
