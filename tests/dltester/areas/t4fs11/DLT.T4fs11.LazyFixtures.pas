unit DLT.T4fs11.LazyFixtures;

/// <summary>Fixture sources of the twin of run_convert_lazy_paths.ps1: the LibLazy classes, the two form units and .dfm files, the three reemit blocks and the synthetic TQuery unit, copied verbatim from the runner's here-strings.</summary>
/// <remarks>Data only (constants); no behaviour. Each constant has no trailing line end, as the runner's here-strings have none. Category t4fs11.</remarks>

interface

const
  LibLazyPas =
    'unit LibLazy;' + #13#10 +
    '' + #13#10 +
    'interface' + #13#10 +
    '' + #13#10 +
    'uses' + #13#10 +
    '  Classes;' + #13#10 +
    '' + #13#10 +
    'type' + #13#10 +
    '  TP8 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FLeaf: Integer;' + #13#10 +
    '  published' + #13#10 +
    '    property Leaf: Integer read FLeaf write FLeaf;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TP7 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FP8: TP8;' + #13#10 +
    '  published' + #13#10 +
    '    property P8: TP8 read FP8 write FP8;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TP6 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FP7: TP7;' + #13#10 +
    '  published' + #13#10 +
    '    property P7: TP7 read FP7 write FP7;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TP5 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FP6: TP6;' + #13#10 +
    '  published' + #13#10 +
    '    property P6: TP6 read FP6 write FP6;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TP4 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FP5: TP5;' + #13#10 +
    '  published' + #13#10 +
    '    property P5: TP5 read FP5 write FP5;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TP3 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FP4: TP4;' + #13#10 +
    '    FLeaf3: Integer;' + #13#10 +
    '  published' + #13#10 +
    '    property P4: TP4 read FP4 write FP4;' + #13#10 +
    '    property Leaf3: Integer read FLeaf3 write FLeaf3 default 11;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TP2 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FP3: TP3;' + #13#10 +
    '    FLeaf2: Integer;' + #13#10 +
    '  published' + #13#10 +
    '    property P3: TP3 read FP3 write FP3;' + #13#10 +
    '    property Leaf2: Integer read FLeaf2 write FLeaf2 default 5;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TP1 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FP2: TP2;' + #13#10 +
    '  published' + #13#10 +
    '    property P2: TP2 read FP2 write FP2;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TLazyItem = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FName: string;' + #13#10 +
    '  published' + #13#10 +
    '    property Name: string read FName write FName;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TLazyConn = class(TComponent)' + #13#10 +
    '  private' + #13#10 +
    '    FParams: TLazyItem;' + #13#10 +
    '  published' + #13#10 +
    '    property Params: TLazyItem read FParams write FParams;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TLazySrc = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FP1: TP1;' + #13#10 +
    '    FSecret: Integer;' + #13#10 +
    '    FItems: TLazyItem;' + #13#10 +
    '    FProt: TLazyItem;' + #13#10 +
    '    FPub: Integer;' + #13#10 +
    '    FConn: TLazyConn;' + #13#10 +
    '    FShade: Integer;' + #13#10 +
    '    property Secret: Integer read FSecret write FSecret;' + #13#10 +
    '  protected' + #13#10 +
    '    property ProtPart: TLazyItem read FProt write FProt;' + #13#10 +
    '  public' + #13#10 +
    '    property Items: TLazyItem read FItems write FItems;' + #13#10 +
    '    property PubLeaf: Integer read FPub write FPub;' + #13#10 +
    '  published' + #13#10 +
    '    property P1: TP1 read FP1 write FP1;' + #13#10 +
    '    property Conn: TLazyConn read FConn write FConn;' + #13#10 +
    '    property Shade: Integer read FShade write FShade default 3;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TLazyDst = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FTitle: Integer;' + #13#10 +
    '    FHue: Integer;' + #13#10 +
    '    FName: string;' + #13#10 +
    '    FDeep: Integer;' + #13#10 +
    '  published' + #13#10 +
    '    property Title: Integer read FTitle write FTitle;' + #13#10 +
    '    property Hue: Integer read FHue write FHue;' + #13#10 +
    '    property Name: string read FName write FName;' + #13#10 +
    '    property Deep: Integer read FDeep write FDeep;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TPartF = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FShade: Integer;' + #13#10 +
    '  published' + #13#10 +
    '    property Shade: Integer read FShade write FShade;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TPartT = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FHue: Integer;' + #13#10 +
    '  published' + #13#10 +
    '    property Hue: Integer read FHue write FHue;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  // Ruling R11 / T2h: a descendant''s PRIVATE redeclaration shadows the' + #13#10 +
    '  // ancestor''s member -- a published property AND a public field.' + #13#10 +
    '  TShBase = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FColor: Integer;' + #13#10 +
    '  public' + #13#10 +
    '    FPubF: Integer;' + #13#10 +
    '  published' + #13#10 +
    '    property Color: Integer read FColor write FColor;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TShDesc = class(TShBase)' + #13#10 +
    '  private' + #13#10 +
    '    FPubF: Integer;' + #13#10 +
    '    property Color;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  // Fix round 1: #mapping branches with an unreachable target / source.' + #13#10 +
    '  TMapSrc = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FKind: Integer;' + #13#10 +
    '    FPKind: Integer;' + #13#10 +
    '  protected' + #13#10 +
    '    property PKind: Integer read FPKind write FPKind;' + #13#10 +
    '  published' + #13#10 +
    '    property Kind: Integer read FKind write FKind;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TMapSrc2 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FKind: Integer;' + #13#10 +
    '  published' + #13#10 +
    '    property Kind: Integer read FKind write FKind;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TMapDst = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FA: Integer;' + #13#10 +
    '    FB: Integer;' + #13#10 +
    '    FC: Integer;' + #13#10 +
    '    FPubT: Integer;' + #13#10 +
    '  public' + #13#10 +
    '    property PubT: Integer read FPubT write FPubT;' + #13#10 +
    '  published' + #13#10 +
    '    property A: Integer read FA write FA;' + #13#10 +
    '    property B: Integer read FB write FB;' + #13#10 +
    '    property C: Integer read FC write FC;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  // The same member names as TMapDst, but A is only PUBLIC here.' + #13#10 +
    '  TMapDst2 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FA: Integer;' + #13#10 +
    '  public' + #13#10 +
    '    property A: Integer read FA write FA;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    '  TUnrDst = class(TPersistent)' + #13#10 +
    '  private' + #13#10 +
    '    FTitle: Integer;' + #13#10 +
    '    FPubTo: Integer;' + #13#10 +
    '  public' + #13#10 +
    '    property PubTo: Integer read FPubTo write FPubTo;' + #13#10 +
    '  published' + #13#10 +
    '    property Title: Integer read FTitle write FTitle;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    'implementation' + #13#10 +
    '' + #13#10 +
    'end.';
  LazyFormPas =
    'unit LazyForm;' + #13#10 +
    '' + #13#10 +
    'interface' + #13#10 +
    '' + #13#10 +
    'uses' + #13#10 +
    '  Classes, LibLazy;' + #13#10 +
    '' + #13#10 +
    'type' + #13#10 +
    '  TLazyForm = class(TForm)' + #13#10 +
    '    src1: TLazySrc;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    'implementation' + #13#10 +
    '' + #13#10 +
    '{$R *.dfm}' + #13#10 +
    '' + #13#10 +
    'end.';
  MapFormPas =
    'unit MapForm;' + #13#10 +
    '' + #13#10 +
    'interface' + #13#10 +
    '' + #13#10 +
    'uses' + #13#10 +
    '  Classes, LibLazy;' + #13#10 +
    '' + #13#10 +
    'type' + #13#10 +
    '  TMapForm = class(TForm)' + #13#10 +
    '    m1: TMapSrc;' + #13#10 +
    '    m2: TMapSrc2;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    'implementation' + #13#10 +
    '' + #13#10 +
    '{$R *.dfm}' + #13#10 +
    '' + #13#10 +
    'end.';
  MapFormDfm =
    'object MapForm: TMapForm' + #13#10 +
    '  object m1: TMapSrc' + #13#10 +
    '    Kind = 1' + #13#10 +
    '  end' + #13#10 +
    '  object m2: TMapSrc2' + #13#10 +
    '    Kind = 1' + #13#10 +
    '  end' + #13#10 +
    'end';
  LazyFormDfm =
    'object LazyForm: TLazyForm' + #13#10 +
    '  object src1: TLazySrc' + #13#10 +
    '  end' + #13#10 +
    'end';
  UnrDfm =
    'object src1: TLazySrc' + #13#10 +
    '  Shade = 7' + #13#10 +
    'end';
  PartDfm =
    'object src1: TLazySrc' + #13#10 +
    '  object part1: TPartF' + #13#10 +
    '  end' + #13#10 +
    'end';
  HDfm =
    'object src1: TLazySrc' + #13#10 +
    '  Shade = 7' + #13#10 +
    '  P1.P2.Leaf2 = 9' + #13#10 +
    '  object part1: TPartF' + #13#10 +
    '    Shade = 4' + #13#10 +
    '  end' + #13#10 +
    'end';
  QryUnitPas =
    'unit QryUnit;' + #13#10 +
    '' + #13#10 +
    'interface' + #13#10 +
    '' + #13#10 +
    'uses' + #13#10 +
    '  System.Classes, Data.DB, Bde.DBTables;' + #13#10 +
    '' + #13#10 +
    'type' + #13#10 +
    '  TdmQry = class(TDataModule)' + #13#10 +
    '    qry1: TQuery;' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    'var' + #13#10 +
    '  dmQry: TdmQry;' + #13#10 +
    '' + #13#10 +
    'implementation' + #13#10 +
    '' + #13#10 +
    '{$R *.dfm}' + #13#10 +
    '' + #13#10 +
    'end.';
  QryUnitDfm =
    'object dmQry: TdmQry' + #13#10 +
    '  object qry1: TQuery' + #13#10 +
    '    DatabaseName = ''MAIN''' + #13#10 +
    '    SQL.Strings = (' + #13#10 +
    '      ''select 1 from rdb$database'')' + #13#10 +
    '  end' + #13#10 +
    'end';

implementation

end.
