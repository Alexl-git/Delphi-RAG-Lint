unit DLT.V311Census.Sample;

/// <summary>The sample of area v311census: a Delphi 5 style program (a .dpr, no .dproj) with a text form, a descendant form and a binary
/// form, and beside it a component library with an old and a new button, in an index of its own.</summary>

interface

uses
  System.JSON,
  DLT.T2c4.Common;

const
  /// <summary>The library index.</summary>
  LIB_DB = 'lib.sqlite';
  /// <summary>The project index.</summary>
  APP_DB = 'app.sqlite';

/// <summary>Writes the sample and builds both indexes.</summary>
/// <param name="pTag">Name of the work folder.</param>
/// <returns>The work folder; the caller frees it.</returns>
function CensusSample(const pTag: string): TC4Fx;

/// <summary>The item of a JSON list whose field has a value.</summary>
/// <param name="pList">The list.</param>
/// <param name="pField">The field.</param>
/// <param name="pValue">Its value.</param>
/// <returns>The item; the test fails when there is none.</returns>
function ItemWith(const pList: TJSONValue; const pField, pValue: string): TJSONObject;

implementation

uses
  System.Classes,
  System.SysUtils,
  DUnitX.TestFramework;

const
  { the ancestors of both buttons; Parent and Popup lead to other components, SubLabel is a part of the button }
  BASE_UNIT = 'unit MiniBase;'#10'interface'#10'type'#10'  TPersistent = class'#10'  end;'#10'  TComponent = class(TPersistent)'#10'  end;'#10 +
    '  TNotifyEvent = procedure(Sender: TObject) of object;'#10 +
    '  TFont = class(TPersistent)'#10'  private'#10'    FColor: Integer;'#10'  published'#10'    property Color: Integer read FColor write FColor;'#10'  end;'#10 +
    '  TGlyph = class(TPersistent)'#10'  end;'#10 +
    '  TCanvas = class(TPersistent)'#10'  private'#10'    FFont: TFont;'#10'  published'#10'    property CanvasFont: TFont read FFont write FFont;'#10'  end;'#10 +
    '  TSubLabel = class(TComponent)'#10'  private'#10'    FText: string;'#10'  published'#10'    property SubText: string read FText write FText;'#10'  end;'#10 +
    '  TMiniCtl = class(TComponent)'#10'  private'#10'    FSub: TSubLabel;'#10'    FParent: TMiniCtl;'#10'    FCanvas: TCanvas;'#10'    FFont: TFont;'#10'    FTag: Integer;'#10'  public'#10 +
    '    constructor Create(AOwner: TComponent);'#10 +
    '    property Drawer: TCanvas read FCanvas write FCanvas;'#10'    property Parent: TMiniCtl read FParent write FParent;'#10'    property IsControl: Integer read FTag write FTag;'#10'    property Canvas: TCanvas read FCanvas write FCanvas;'#10'  published'#10 +
    '    property Popup: TMiniCtl read FParent write FParent;'#10'    property SubLabel: TSubLabel read FSub;'#10 +
    '    property Font: TFont read FFont write FFont;'#10'    property Tag: Integer read FTag write FTag;'#10'  end;'#10 +
    'const'#10'  MiniVersion = 3;'#10'implementation'#10'constructor TMiniCtl.Create(AOwner: TComponent);'#10'begin'#10'end;'#10'end.'#10;
  OLD_UNIT = 'unit OldCtl;'#10'interface'#10'uses MiniBase;'#10'type'#10'  TOldKind = (okA, okB);'#10 +
    '  TDropEvent = procedure(Sender: TObject; X: Integer) of object;'#10 +
    '  TOldButton = class(TMiniCtl)'#10'  private'#10'    FCaption: string;'#10'    FFlat: Boolean;'#10'    FGroup: Integer;'#10'    FGlyph: TGlyph;'#10 +
    '    FKind: TOldKind;'#10'    FClick: TNotifyEvent;'#10'    FDrop: TDropEvent;'#10'    FHint: string;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'    property Flat: Boolean read FFlat write FFlat;'#10 +
    '    property GroupIndex: Integer read FGroup write FGroup;'#10'    property Glyph: TGlyph read FGlyph write FGlyph;'#10 +
    '    property Kind: TOldKind read FKind write FKind;'#10'    property Hint: string read FHint write FHint;'#10 +
    '    property OnClick: TNotifyEvent read FClick write FClick;'#10'    property OnDrop: TDropEvent read FDrop write FDrop;'#10'  end;'#10 +
    '  TOldLabel = class(TMiniCtl)'#10'  private'#10'    FCaption: string;'#10'  published'#10'    property Caption: string read FCaption write FCaption;'#10'  end;'#10 +
    'implementation'#10'end.'#10;
  NEW_UNIT = 'unit NewCtl;'#10'interface'#10'uses MiniBase;'#10'type'#10'  TNewKind = (nkA, nkB);'#10 +
    '  TDropEvent = procedure(Sender: TObject; const X, Y: Integer) of object;'#10 +
    '  TNewOptions = class(TPersistent)'#10'  private'#10'    FGroup: Integer;'#10'  published'#10'    property GroupIndex: Integer read FGroup write FGroup;'#10'  end;'#10 +
    '  TNewButton = class(TMiniCtl)'#10'  public'#10'  type'#10'    TOldLabel = class'#10'    end;'#10'  private'#10'    FCaption: string;'#10'    FGlyph: TGlyph;'#10'    FKind: TNewKind;'#10'    FClick: TNotifyEvent;'#10 +
    '    FDrop: TDropEvent;'#10'    FOptions: TNewOptions;'#10'    FHint: string;'#10'  public'#10'    property Hint: string read FHint write FHint;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'    property Glyph: TGlyph read FGlyph write FGlyph;'#10 +
    '    property Kind: TNewKind read FKind write FKind;'#10'    property Options: TNewOptions read FOptions write FOptions;'#10 +
    '    property OnClick: TNotifyEvent read FClick write FClick;'#10'    property OnDrop: TDropEvent read FDrop write FDrop;'#10'  end;'#10 +
    'implementation'#10'end.'#10;
  { a second class of the same name }
  TWIN_UNIT = 'unit OtherCtl;'#10'interface'#10'uses MiniBase;'#10'type'#10'  TTwinButton = class(TMiniCtl)'#10'  end;'#10'implementation'#10'end.'#10;
  { gives no component and no type }
  IDLE_UNIT = 'unit MiniTools;'#10'interface'#10'type'#10'  TTool = class'#10'  end;'#10'function ToolText: string;'#10'implementation'#10 +
    'function ToolText: string;'#10'begin'#10'  Result := '''';'#10'end;'#10'end.'#10;
  APP_TEXT = 'program App;'#10'uses'#10'  uMain in ''uMain.pas'' {FormMain},'#10'  uChild in ''uChild.pas'' {FormChild},'#10 +
    '  uBin in ''uBin.pas'' {FormBin};'#10'begin'#10'end.'#10;
  MAIN_UNIT = 'unit uMain;'#10'interface'#10'uses MiniBase, OldCtl, MiniTools, Nowhere;'#10'type'#10'  TFormMain = class(TForm)'#10 +
    '    Button1: TOldButton;'#10'    Button2: TOldButton;'#10'    Label1: TOldLabel;'#10'    procedure Button1Click(Sender: TObject);'#10'    procedure Drop(Sender: TObject; X: Integer);'#10'  end;'#10 +
    '  THolder = class'#10'  end;'#10'implementation'#10'{$R *.dfm}'#10'procedure TFormMain.Button1Click(Sender: TObject);'#10'var'#10'  B: TOldButton;'#10'  M: TMiniCtl;'#10'  H: THolder;'#10'begin'#10 +
    '  Button1.Flat := True;'#10'  Button1.Font.Color := 1;'#10'  if Button1.Caption = ToolText then'#10'    Button2.Caption := '''';'#10 +
    '  { Button2.Kind := okB; }'#10'  B := TOldButton.Create(Self);'#10'  B.Hint := '''';'#10'  M := TMiniCtl.Create(Self);'#10'  H := THolder.Create;'#10'end;'#10 +
    'procedure TFormMain.Drop(Sender: TObject; X: Integer);'#10'begin'#10'end;'#10'end.'#10;
  MAIN_DFM = 'object FormMain: TFormMain'#10'  Caption = ''object Trap: TOldButton'''#10'  object Button1: TOldButton'#10'    Left = 8'#10'    Caption = ''One'''#10 +
    '    GroupIndex = 1'#10'    IsControl = True'#10'    Flat = True'#10'    Glyph.Data = {'#10'      0102}'#10'    Font.Color = 3'#10'    OnClick = Button1Click'#10'    OnDrop = Drop'#10'  end'#10 +
    '  object Panel1: TMiniCtl'#10'    object Button2: TOldButton'#10'      Caption = ''Two'''#10'      GroupIndex = 1'#10'      Kind = okB'#10'    end'#10 +
    '    object TOldLabel'#10'      Caption = ''no name'''#10'    end'#10'  end'#10'  object Label1: TOldLabel'#10'    Caption = ''L'''#10'  end'#10'end'#10;
  CHILD_DFM = 'inherited FormChild: TFormChild'#10'  inherited Button1: TOldButton'#10'    Caption = ''Child'''#10'  end'#10'  object Button3: TOldButton'#10 +
    '    GroupIndex = 2'#10'  end'#10'end'#10;
  BIN_DFM = 'object FormBin: TFormBin'#13#10'  object Button4: TOldButton'#13#10'    GroupIndex = 4'#13#10'  end'#13#10'end'#13#10;
  FORM_UNIT = 'unit %s;'#10'interface'#10'uses OldCtl, uMain;'#10'type'#10'  T%s = class(%s)'#10'    %s: TOldButton;'#10'  end;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10;

function CensusSample(const pTag: string): TC4Fx;
begin
  Result:= TC4Fx.Create(pTag);
  Result.Put('ctl\MiniBase.pas', BASE_UNIT);
  Result.Put('ctl\OldCtl.pas', OLD_UNIT);
  Result.Put('ctl\NewCtl.pas', NEW_UNIT);
  Result.Put('ctl\MiniTools.pas', IDLE_UNIT);
  Result.Put('ctl\OtherCtl.pas', TWIN_UNIT);
  Result.Put('ctl\ThirdCtl.pas', TWIN_UNIT.Replace('OtherCtl', 'ThirdCtl'));
  Result.Put('app\App.dpr', APP_TEXT);
  Result.Put('app\uMain.pas', MAIN_UNIT);
  Result.Put('app\uMain.dfm', MAIN_DFM);
  Result.Put('app\uChild.pas', Format(FORM_UNIT, ['uChild', 'FormChild', 'TFormMain', 'Button3']));
  Result.Put('app\uChild.dfm', CHILD_DFM);
  Result.Put('app\uBin.pas', Format(FORM_UNIT, ['uBin', 'FormBin', 'TForm', 'Button4']));
  var Source:= TStringStream.Create(BIN_DFM, TEncoding.ASCII);
  var Target:= TFileStream.Create(Result.P('app\uBin.dfm'), fmCreate);
  try
    ObjectTextToResource(Source, Target);
  finally
    Target.Free;
    Source.Free;
  end;
  Result.Index(Result.P('ctl'), Result.P(LIB_DB));
  var Run: TC4Res:= Result.Run(['index', '--project', Result.P('app\App.dpr'), '--db', Result.P(APP_DB), '--library-db', Result.P(LIB_DB)]);
  Assert.AreEqual(0, Run.Code, Run.Out);
end;

function ItemWith(const pList: TJSONValue; const pField, pValue: string): TJSONObject;
begin
  Result:= nil;
  for var Item: TJSONValue in pList as TJSONArray do
    if SameText(Item.GetValue<string>(pField), pValue) then
      Exit(Item as TJSONObject);
  Assert.Fail(Format('no item with %s = %s in %s', [pField, pValue, pList.ToJSON]));
end;

end.