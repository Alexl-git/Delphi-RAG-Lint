unit DLT.V260xfp261.DfmClassScope;

/// <summary>XFP26-1: dfm-property-not-declared reads a .dfm class name as the class the form unit sees. A class nested in
/// another one, an FMX class or a class of a unit the form does not use is not that class, a name with no visible class
/// is not judged, and a DefineProperties that hands its filer to another object streams that object's names too. A
/// property the visible class neither declares nor streams is still reported.</summary>
/// <remarks>The component classes live in a library index, as the VCL does. The classes have implicit roots on purpose:
/// an explicit `class(TObject)` would leave an unresolved ancestor, which silences the rule.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The class lookup and streamed-name checks of dfm-property-not-declared.</summary>
  [TestFixture]
  [Category('v260xfp261')]
  TDLTV260DfmClassScopeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260DfmClassScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'dfm-property-not-declared';
  CIds: array[0..9] of string = (
    'project index exit 0',
    'library index exit 0',
    'NEG: a property of the visible class, not of the nested class with its name',
    'NEG: a class of a unit the form does not use is not judged',
    'NEG: a name streamed through another object''s DefineProperties',
    'NEG: the part of a dotted path after a declared property',
    'PC: a misspelt property of the visible class fires',
    'PC: a misspelt property on a plain button fires',
    'PC: a misspelt streamed name fires',
    'PC: exactly the three misspelt properties are reported');

  CActs = '''
    unit Vcl.Acts;
    interface
    type
      TCustomActX = class
      private
        FCaption: string;
      public
        property Caption: string read FCaption write FCaption;
      end;
      TActX = class(TCustomActX)
      published
        property Caption;
      end;
    implementation
    end.
    ''';

  CFmxActs = '''
    unit FMX.Acts;
    interface
    type
      TActX = class
      end;
    implementation
    end.
    ''';

  CFlow = '''
    unit Flow.Edit;
    interface
    type
      TChartX = class
      end;
    implementation
    end.
    ''';

  CButtons = '''
    unit Vcl.Btns;
    interface
    type
      TPlainBtn = class
      private
        FCaption: string;
        FFont: Integer;
      published
        property Caption: string read FCaption write FCaption;
        property Font: Integer read FFont write FFont;
      end;
    implementation
    end.
    ''';

  CFire = '''
    unit Fire.Comp;
    interface
    type
      TStreamX = class
        procedure DefineProperty(const AName: string);
      end;
      TCmdX = class
      public
        procedure DefineProperties(AFiler: TStreamX);
      end;
      TDataX = class
      private
        FCommand: TCmdX;
      protected
        procedure DefineProperties(AFiler: TStreamX);
      public
        property Command: TCmdX read FCommand;
      end;
      TQueryX = class(TDataX)
      end;
    implementation
    procedure TStreamX.DefineProperty(const AName: string);
    begin
    end;
    procedure TCmdX.DefineProperties(AFiler: TStreamX);
    begin
      AFiler.DefineProperty('ParamData');
    end;
    procedure TDataX.DefineProperties(AFiler: TStreamX);
    begin
      Command.DefineProperties(AFiler);
    end;
    end.
    ''';

  CNested = '''
    unit uNested;
    interface
    type
      TRichOptions = class
      type
        TActX = class
        end;
      end;
    implementation
    end.
    ''';

  CFormPas = '''
    unit uForm;
    interface
    uses
      Acts, uNested, Fire.Comp, Vcl.Btns;
    type
      TMyForm = class
      published
        Act: TActX;
        Chart: TChartX;
        Query: TQueryX;
        Btn: TPlainBtn;
      end;
    implementation
    end.
    ''';

  CFormDfm = '''
    object MyForm: TMyForm
      object Act: TActX
        Caption = 'declared'
        ActCaptoin = 'misspelt'
      end
      object Chart: TChartX
        Legend.Visible = False
        MarginLeft = 0
      end
      object Query: TQueryX
        ParamData = <
          item
            Name = 'A'
          end>
        ParmData = 1
      end
      object Btn: TPlainBtn
        Caption = 'declared'
        Font.Unknown = 1
        BtnCaptoin = 'misspelt'
      end
    end
    ''';

procedure TDLTV260DfmClassScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260xfp261');
  try
    Fx.Put('lib\Vcl.Acts.pas', CActs);
    Fx.Put('lib\FMX.Acts.pas', CFmxActs);
    Fx.Put('lib\Flow.Edit.pas', CFlow);
    Fx.Put('lib\Vcl.Btns.pas', CButtons);
    Fx.Put('lib\Fire.Comp.pas', CFire);
    Fx.Put('src\uNested.pas', CNested);
    Fx.Put('src\uForm.pas', CFormPas);
    Fx.Put('src\uForm.dfm', CFormDfm);
    FRec.Add(CIds[0], TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.P('proj.sqlite')]).ExitCode = 0, 'the project index failed');
    FRec.Add(CIds[1], TTwinKit.Eng(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]).ExitCode = 0, 'the library index failed');
    var Hits: TArray<string>:= nil;
    for var L: string in TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.P('proj.sqlite'), '--library-db', Fx.P('lib.sqlite'), '--rule', CRule]).StdOut.Split([#10]) do
      if L.Contains(CRule) and L.Contains('.dfm sets') then Hits:= Hits + [L];
    var All: string:= string.Join(#10, Hits);
    FRec.Add(CIds[2], not All.Contains('"Caption"'), All);
    FRec.Add(CIds[3], not All.Contains('TChartX'), All);
    FRec.Add(CIds[4], not All.Contains('"ParamData"'), All);
    FRec.Add(CIds[5], not All.Contains('"Font.Unknown"'), All);
    FRec.Add(CIds[6], All.Contains('"ActCaptoin" on Act: TActX'), 'got: ' + All);
    FRec.Add(CIds[7], All.Contains('"BtnCaptoin" on Btn: TPlainBtn'), 'got: ' + All);
    FRec.Add(CIds[8], All.Contains('"ParmData" on Query: TQueryX'), 'got: ' + All);
    FRec.Add(CIds[9], Length(Hits) = 3, 'got: ' + All);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260DfmClassScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260DfmClassScopeTest.V260DfmClassScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260DfmClassScopeCheck', CIds);
  TDUnitX.RegisterTestFixture(TDLTV260DfmClassScopeTest);

end.
